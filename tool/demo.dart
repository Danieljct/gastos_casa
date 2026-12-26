// Muestra la app con datos inventados y un FTP simulado:
//   flutter run -d windows -t tool/demo.dart
// Con --dart-define=CAPTURA=ruta.png guarda una imagen y se cierra.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:gastos_casa/datos/almacen_remoto.dart';
import 'package:gastos_casa/datos/base_local.dart';
import 'package:gastos_casa/datos/boletas.dart';
import 'package:gastos_casa/dominio/modelos.dart';
import 'package:gastos_casa/dominio/periodo.dart';
import 'package:gastos_casa/estado.dart';
import 'package:gastos_casa/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../test/ejemplos.dart';
import '../test/ftp_falso.dart';

const _captura = String.fromEnvironment('CAPTURA');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final ftp = FtpFalso();
  await ftp.iniciar();
  final base = await BaseLocal.abrir(databaseFactoryFfi, inMemoryDatabasePath);
  await base.guardarConfig(configEjemplo, pendiente: true);
  await base.guardarAjuste('yo', 'ana');
  const compras = [
    ('Supermercado', 86450, 'tc-beto', 20, null),
    ('Luz', 48200, 'db-beto', 0, null),
    ('Zapatillas', 54990, 'tc-beto', 0, 'ana'),
    ('Verduras', 18700, 'ef-carla', 20, null),
    ('Internet', 24990, 'tc-ana', 0, null),
    ('Jugo', 1890, 'ef-ana', 100, 'carla'),
  ];
  final hoy = DateTime.now();
  for (var m = 0; m < 10; m++) {
    for (final (i, x) in compras.indexed) {
      if ((m + i) % 5 == 4) continue;
      final f = DateTime(hoy.year, hoy.month - m, hoy.day - i);
      final j = gasto(
        'g$m-$i',
        x.$2 + (m * 37 + i * 11) % 13 * 2300,
        x.$3,
        para: x.$5,
        extra: x.$4,
        fecha: f,
      ).aJson();
      await base.guardarGasto(
        Gasto.desdeJson({
          ...j,
          'descripcion': x.$1,
          'carpeta': Periodo.de(f, 25).carpeta,
        }),
        pendiente: true,
      );
    }
  }
  final tmp = await Directory.systemTemp.createTemp('gastos_demo');
  final e = AppEstado(base, Boletas(tmp.path), const FlutterSecureStorage())
    ..ftp = DatosFtp(
      host: '127.0.0.1',
      usuario: 'demo',
      clave: 'buena',
      puerto: ftp.puerto,
    );
  await e.cargarLocal();
  final llave = GlobalKey();
  runApp(RepaintBoundary(key: llave, child: GastosApp(e)));
  if (_captura.isEmpty) return;
  await Future<void>.delayed(const Duration(seconds: 6));
  final r = llave.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final img = await r.toImage(pixelRatio: 1);
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  await File(_captura).writeAsBytes(png!.buffer.asUint8List());
  exit(0);
}
