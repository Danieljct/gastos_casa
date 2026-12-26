import 'dart:typed_data';

import 'cliente_ftp.dart';

/// Carpeta compartida. Las rutas son relativas a su raíz.
abstract interface class AlmacenRemoto {
  Future<List<String>> listar(String carpeta);
  Future<Uint8List> bajar(String ruta);
  Future<void> subir(String ruta, Uint8List datos);
  Future<void> cerrar();
}

class DatosFtp {
  const DatosFtp({
    required this.host,
    required this.usuario,
    required this.clave,
    this.puerto = 21,
    this.raiz,
  });
  final String host;
  final String usuario;
  final String clave;
  final int puerto;

  /// Carpeta de la app en la SD; nula hasta la primera conexión.
  final String? raiz;
}

class AlmacenFtp implements AlmacenRemoto {
  AlmacenFtp._(this._ftp, this.raiz);
  final ClienteFtp _ftp;
  final String raiz;
  final _creadas = <String>{};

  static Future<AlmacenFtp> abrir(
    DatosFtp d, {
    String nombre = 'gastos_casa',
  }) async {
    final ftp = await ClienteFtp.conectar(
      host: d.host,
      usuario: d.usuario,
      clave: d.clave,
      puerto: d.puerto,
    );
    try {
      final raiz = d.raiz;
      if (raiz != null) {
        // Nunca se recrea: si no está, falta la SD y escribiríamos en el
        // disco interno del módem.
        if (!await ftp.existeCarpeta(raiz)) {
          throw const ErrorFtp('No se encuentra la tarjeta SD en el módem');
        }
        return AlmacenFtp._(ftp, raiz);
      }
      return AlmacenFtp._(ftp, await _ubicar(ftp, nombre));
    } catch (_) {
      ftp.cortar();
      rethrow;
    }
  }

  static Future<String> _ubicar(ClienteFtp ftp, String nombre) async {
    final unidades = <String>[];
    for (final n in (await ftp.listar('/'))..sort()) {
      if (n == nombre) return '/$nombre';
      if (!n.startsWith('.') && await ftp.existeCarpeta('/$n')) unidades.add(n);
    }
    for (final u in unidades) {
      if (await ftp.existeCarpeta('/$u/$nombre')) return '/$u/$nombre';
    }
    // Primera vez: dentro de la unidad USB si el módem la muestra como
    // carpeta; si no, la raíz ya es la unidad.
    final usb = unidades.where(
      (u) => RegExp(r'^(usb|sd[a-z]|mnt)', caseSensitive: false).hasMatch(u),
    );
    final ruta = usb.isEmpty ? '/$nombre' : '/${usb.first}/$nombre';
    await ftp.crearCarpeta(ruta);
    return ruta;
  }

  @override
  Future<List<String>> listar(String carpeta) => ftp.listar('$raiz/$carpeta');
  @override
  Future<Uint8List> bajar(String ruta) => ftp.bajar('$raiz/$ruta');

  @override
  Future<void> subir(String ruta, Uint8List datos) async {
    final partes = ruta.split('/')..removeLast();
    var carpeta = raiz;
    for (final p in partes) {
      carpeta = '$carpeta/$p';
      if (_creadas.add(carpeta)) await _ftp.crearCarpeta(carpeta);
    }
    await _ftp.subir('$raiz/$ruta', datos);
  }

  ClienteFtp get ftp => _ftp;
  @override
  Future<void> cerrar() => _ftp.cerrar();
}
