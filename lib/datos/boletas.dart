import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

/// Fotos guardadas en el celular.
class Boletas {
  const Boletas(this.carpeta);
  final String carpeta;

  File archivo(String nombre) => File(p.join(carpeta, nombre));

  Future<void> guardar(String nombre, Uint8List datos) async {
    final f = archivo(nombre);
    await f.parent.create(recursive: true);
    // Temporal + renombrar: un corte no deja una foto dañada en la copia.
    final t = File('${f.path}.tmp');
    await t.writeAsBytes(datos, flush: true);
    await t.rename(f.path);
  }
}
