import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

class ErrorFtp implements Exception {
  const ErrorFtp(this.mensaje, [this.codigo]);
  final String mensaje;
  final int? codigo;
  @override
  String toString() => mensaje;
}

/// Cliente FTP mínimo en modo pasivo. Rutas siempre absolutas.
class ClienteFtp {
  ClienteFtp._(this._host, this._control, this._espera)
    : _lineas = StreamIterator(
        _control
            .cast<List<int>>()
            .transform(const Utf8Decoder(allowMalformed: true))
            .transform(const LineSplitter()),
      );

  final String _host;
  final Socket _control;
  final Duration _espera;
  final StreamIterator<String> _lineas;

  static Future<ClienteFtp> conectar({
    required String host,
    required String usuario,
    required String clave,
    int puerto = 21,
    Duration espera = const Duration(seconds: 10),
  }) async {
    if (RegExp(r'[\r\n]').hasMatch('$usuario$clave')) {
      throw const ErrorFtp('Usuario o clave con caracteres no válidos');
    }
    final s = await Socket.connect(host, puerto, timeout: espera);
    final c = ClienteFtp._(host, s, espera);
    // Un corte del socket llega por la lectura; aquí solo se evita que
    // además aparezca como error sin atender.
    unawaited(s.done.then((_) {}, onError: (_) {}));
    try {
      c._exigir(await c._leer(), [220]);
      var r = await c._orden('USER $usuario');
      if (r.$1 == 331) r = await c._orden('PASS $clave');
      if (r.$1 != 230) throw ErrorFtp('Usuario o clave incorrectos', r.$1);
      c._exigir(await c._orden('TYPE I'), [200]);
      return c;
    } catch (_) {
      c.cortar();
      rethrow;
    }
  }

  Future<String> _linea() async {
    if (!await _lineas.moveNext().timeout(_espera)) {
      throw const ErrorFtp('El módem cerró la conexión');
    }
    return _lineas.current;
  }

  Future<(int, String)> _leer() async {
    final primera = await _linea();
    final codigo = primera.length < 3
        ? null
        : int.tryParse(primera.substring(0, 3));
    if (codigo == null) throw ErrorFtp('Respuesta inesperada: $primera');
    if (primera.length > 3 && primera[3] == '-') {
      while (!(await _linea()).startsWith('$codigo ')) {}
    }
    return (codigo, primera);
  }

  Future<(int, String)> _orden(String orden) {
    _control.add(utf8.encode('$orden\r\n'));
    return _leer();
  }

  void _exigir((int, String) r, List<int> codigos) {
    if (!codigos.contains(r.$1)) throw ErrorFtp(r.$2, r.$1);
  }

  Future<Socket> _abrirDatos() async {
    final r = await _orden('PASV');
    _exigir(r, [227]);
    final m = RegExp(r'\d+,\d+,\d+,\d+,(\d+),(\d+)').firstMatch(r.$2);
    if (m == null) throw ErrorFtp('Respuesta PASV inválida: ${r.$2}');
    final puerto = int.parse(m[1]!) * 256 + int.parse(m[2]!);
    return Socket.connect(_host, puerto, timeout: _espera);
  }

  Future<Uint8List> _recibir(String orden) async {
    final datos = await _abrirDatos();
    try {
      final r = await _orden(orden);
      _exigir(r, [125, 150, 226]);
      final b = BytesBuilder(copy: false);
      await for (final parte in datos.timeout(_espera)) {
        b.add(parte);
      }
      if (r.$1 != 226) _exigir(await _leer(), [226, 250]);
      return b.takeBytes();
    } finally {
      datos.destroy();
    }
  }

  Future<bool> existeCarpeta(String ruta) async =>
      (await _orden('CWD $ruta')).$1 == 250;

  /// Nombres dentro de la carpeta, o vacío si no existe.
  Future<List<String>> listar(String ruta) async {
    if (!await existeCarpeta(ruta)) return [];
    try {
      final texto = utf8.decode(await _recibir('NLST'), allowMalformed: true);
      return [
        for (final l in const LineSplitter().convert(texto))
          if (l.trim().isNotEmpty) l.trim().split('/').last,
      ];
    } on ErrorFtp catch (e) {
      if (e.codigo == 550 || e.codigo == 450) return []; // carpeta vacía
      rethrow;
    }
  }

  Future<Uint8List> bajar(String ruta) => _recibir('RETR $ruta');

  /// Sube con nombre temporal, comprueba el tamaño y recién ahí renombra:
  /// nadie llega a ver un archivo a medias.
  Future<void> subir(String ruta, Uint8List contenido) async {
    final temporal = '$ruta.tmp';
    final datos = await _abrirDatos();
    try {
      final r = await _orden('STOR $temporal');
      _exigir(r, [125, 150]);
      datos.add(contenido);
      await datos.flush().timeout(const Duration(seconds: 60));
      await datos.close();
      _exigir(await _leer(), [226, 250]);
    } finally {
      datos.destroy();
    }
    final t = await _orden('SIZE $temporal');
    if (t.$1 == 213 &&
        int.tryParse(t.$2.substring(4).trim()) != contenido.length) {
      throw const ErrorFtp('El archivo llegó incompleto');
    }
    _exigir(await _orden('RNFR $temporal'), [350]);
    _exigir(await _orden('RNTO $ruta'), [250]);
  }

  Future<void> crearCarpeta(String ruta) async {
    if (await existeCarpeta(ruta)) return;
    final r = await _orden('MKD $ruta');
    // Otro celular pudo crearla justo antes.
    if (r.$1 != 257 && !await existeCarpeta(ruta)) throw ErrorFtp(r.$2, r.$1);
  }

  Future<void> borrar(String ruta) async =>
      _exigir(await _orden('DELE $ruta'), [250]);
  Future<void> borrarCarpeta(String ruta) async =>
      _exigir(await _orden('RMD $ruta'), [250]);

  Future<void> cerrar() async {
    try {
      await _orden('QUIT');
    } catch (_) {
      // Da igual: ya se terminó de trabajar.
    }
    cortar();
  }

  void cortar() => _control.destroy();
}
