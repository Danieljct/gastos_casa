import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gastos_casa/datos/almacen_remoto.dart';
import 'package:gastos_casa/datos/base_local.dart';
import 'package:gastos_casa/datos/boletas.dart';
import 'package:gastos_casa/datos/cliente_ftp.dart';
import 'package:gastos_casa/datos/sincronizador.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'ejemplos.dart';
import 'ftp_falso.dart';

void main() {
  late FtpFalso ftp;
  late Directory tmp;
  late (BaseLocal, Boletas) a, b;

  Future<AlmacenFtp> abrir({String clave = 'buena', String? raiz}) =>
      AlmacenFtp.abrir(
        DatosFtp(
          host: '127.0.0.1',
          usuario: 'casa',
          clave: clave,
          raiz: raiz,
          puerto: ftp.puerto,
        ),
      );
  Future<void> sincronizar((BaseLocal, Boletas) c) async {
    final r = await abrir();
    try {
      await Sincronizador(c.$1, c.$2).sincronizar(r);
    } finally {
      r.ftp.cortar();
    }
  }

  setUp(() async {
    sqfliteFfiInit();
    ftp = FtpFalso();
    await ftp.iniciar();
    tmp = await Directory.systemTemp.createTemp('gastos');
    Future<(BaseLocal, Boletas)> celular(String n) async => (
      await BaseLocal.abrir(databaseFactoryFfiNoIsolate, inMemoryDatabasePath),
      Boletas('${tmp.path}/$n'),
    );
    a = await celular('a');
    b = await celular('b');
  });
  tearDown(() async {
    await a.$1.cerrar();
    await b.$1.cerrar();
    await ftp.detener();
    await tmp.delete(recursive: true);
  });

  test('crea la carpeta dentro de la unidad USB', () async {
    final r = await abrir();
    expect(r.raiz, '/usb1/gastos_casa');
    await r.cerrar();
  });

  test('clave incorrecta y SD ausente dan error claro', () async {
    await expectLater(abrir(clave: 'mala'), throwsA(isA<ErrorFtp>()));
    await expectLater(
      abrir(raiz: '/usb1/gastos_casa'),
      throwsA(
        isA<ErrorFtp>().having((e) => e.mensaje, 'mensaje', contains('SD')),
      ),
    );
    expect(ftp.carpetas, isNot(contains('/usb1/gastos_casa')));
  });

  test('dos celulares agregan a la vez y ambos ven todo', () async {
    await a.$1.guardarConfig(configEjemplo, pendiente: true);
    await a.$1.guardarGasto(gasto('g1', 1000, 'tc-ana'), pendiente: true);
    await b.$1.guardarGasto(gasto('g2', 2000, 'tc-beto'), pendiente: true);
    await Future.wait([sincronizar(a), sincronizar(b)]);
    await Future.wait([sincronizar(a), sincronizar(b)]);
    for (final c in [a, b]) {
      expect({for (final g in await c.$1.gastos()) g.id}, {'g1', 'g2'});
      expect((await c.$1.config())!.personas, hasLength(3));
      expect(await c.$1.pendientes(), isEmpty);
    }
  });

  test('editar el mismo gasto a la vez termina igual en ambos', () async {
    await a.$1.guardarGasto(gasto('g', 1000, 'tc-ana'), pendiente: true);
    await sincronizar(a);
    await sincronizar(b);
    await a.$1.guardarGasto(
      gasto('g', 1111, 'tc-ana', rev: 2, uid: 'aa'),
      pendiente: true,
    );
    await b.$1.guardarGasto(
      gasto('g', 2222, 'tc-ana', rev: 2, uid: 'bb'),
      pendiente: true,
    );
    await sincronizar(a);
    await sincronizar(b);
    await sincronizar(a);
    expect((await a.$1.gastos()).single.monto, 2222);
    expect((await b.$1.gastos()).single.monto, 2222);
  });

  test('un borrado llega al otro celular', () async {
    await a.$1.guardarGasto(gasto('g', 1000, 'tc-ana'), pendiente: true);
    await sincronizar(a);
    await sincronizar(b);
    await b.$1.guardarGasto(
      gasto('g', 1000, 'tc-ana', rev: 2, borrado: true),
      pendiente: true,
    );
    await sincronizar(b);
    await sincronizar(a);
    expect((await a.$1.gastos()).single.borrado, isTrue);
  });

  for (final orden in ['STOR', 'SIZE', 'RNFR', 'RNTO']) {
    test('un corte en $orden no pierde ni duplica', () async {
      await a.$1.guardarGasto(gasto('g', 1000, 'tc-ana'), pendiente: true);
      ftp.cortarEn = orden;
      await expectLater(sincronizar(a), throwsA(anything));
      expect(await a.$1.pendientes(), hasLength(1));
      await sincronizar(b);
      expect(await b.$1.gastos(), isEmpty);
      await sincronizar(a);
      await sincronizar(b);
      expect(await a.$1.pendientes(), isEmpty);
      expect(await b.$1.gastos(), hasLength(1));
    });
  }

  test('la boleta viaja intacta', () async {
    final foto = Uint8List.fromList(List.generate(300000, (i) => i * 7 % 256));
    const nombre = '2026-12/g_f.jpg';
    await a.$2.guardar(nombre, foto);
    await a.$1.guardarGasto(
      gasto('g', 1000, 'tc-ana', boleta: nombre),
      pendiente: true,
      boletaNueva: true,
    );
    await sincronizar(a);
    expect(await a.$1.boletasPendientes(), isEmpty);
    final r = await abrir();
    expect(await r.bajar('boletas/$nombre'), foto);
    await r.cerrar();
  });

  test('un archivo dañado no frena a los demás', () async {
    await a.$1.guardarGasto(gasto('g', 1000, 'tc-ana'), pendiente: true);
    await sincronizar(a);
    const c = '/usb1/gastos_casa/gastos/2026-12';
    ftp.archivos['$c/a_1_x.json'] = utf8.encode('{"id":');
    ftp.archivos['$c/b_1_x.json'] = utf8.encode('{"id":5}');
    ftp.archivos['$c/z_1_x.json.tmp'] = utf8.encode('{}');
    await sincronizar(b);
    expect((await b.$1.gastos()).single.id, 'g');
  });
}
