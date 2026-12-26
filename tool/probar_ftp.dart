// Prueba el FTP del módem sin tocar los datos de la app:
//   dart run tool/probar_ftp.dart [ip]
// La clave se pide aquí, no se muestra ni se guarda.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:gastos_casa/datos/almacen_remoto.dart';

Future<void> main(List<String> args) async {
  stdout.write('Usuario FTP [admin]: ');
  final u = stdin.readLineSync()?.trim() ?? '';
  stdout.write('Clave FTP (no se ve al escribir): ');
  stdin.echoMode = false;
  final clave = stdin.readLineSync() ?? '';
  stdin.echoMode = true;
  stdout.writeln();

  AlmacenFtp? a;
  final reloj = Stopwatch()..start();
  void ok(String t) =>
      stdout.writeln('  OK  $t (${reloj.elapsedMilliseconds} ms)');
  try {
    a = await AlmacenFtp.abrir(
      DatosFtp(
        host: args.firstOrNull ?? '192.168.1.1',
        usuario: u.isEmpty ? 'admin' : u,
        clave: clave,
      ),
      nombre: 'gastos_casa_prueba',
    );
    ok('conectar; carpeta de prueba: ${a.raiz}');
    stdout.writeln('      raíz del FTP: ${await a.ftp.listar('/')}');
    final foto = Uint8List.fromList(
      List.generate(500000, (_) => Random().nextInt(256)),
    );
    await a.subir('sub/dato.json', utf8.encode('{"ñ":1}'));
    ok('crear carpeta, subir y renombrar');
    await a.subir('sub/foto.jpg', foto);
    ok('subir 500 KB');
    final lista = await a.listar('sub');
    if (!lista.contains('dato.json') || !lista.contains('foto.jpg')) {
      throw StateError('Listado incompleto: $lista');
    }
    ok('listar: $lista');
    final v = await a.bajar('sub/foto.jpg');
    if (base64Encode(v) != base64Encode(foto)) {
      throw StateError('Foto alterada');
    }
    ok('bajar, contenido idéntico');
    await a.ftp.borrar('${a.raiz}/sub/dato.json');
    await a.ftp.borrar('${a.raiz}/sub/foto.jpg');
    await a.ftp.borrarCarpeta('${a.raiz}/sub');
    await a.ftp.borrarCarpeta(a.raiz);
    ok('limpiar');
    stdout.writeln('RESULTADO: TODO BIEN');
  } catch (e) {
    stdout.writeln('RESULTADO: FALLO -> $e');
    exitCode = 1;
  } finally {
    await a?.cerrar();
  }
}
