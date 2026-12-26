import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Servidor FTP en memoria, con las respuestas de vsftpd.
class FtpFalso {
  final archivos = <String, Uint8List>{};
  final carpetas = <String>{'/', '/usb1'};

  /// Corta la conexión en la próxima orden que empiece así.
  String? cortarEn;
  late final ServerSocket _s;
  int get puerto => _s.port;

  Future<void> iniciar() async {
    _s = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    _s.listen(_atender);
  }

  Future<void> detener() => _s.close();

  Future<void> _atender(Socket c) async {
    unawaited(c.done.then((_) {}, onError: (_) {}));
    // Bienvenida en varias líneas y en trozos, a propósito.
    c.write('220-Hola\r\n22');
    await c.flush();
    c.write('0 Listo\r\n');
    var cwd = '/';
    String? origen;
    ServerSocket? pasivo;
    void r(String t) => c.write('$t\r\n');
    Future<Socket> datos() async {
      final s = await pasivo!.first;
      return s;
    }

    try {
      await for (final l
          in c
              .cast<List<int>>()
              .transform(utf8.decoder)
              .transform(const LineSplitter())) {
        if (cortarEn != null && l.startsWith(cortarEn!)) {
          cortarEn = null;
          c.destroy();
          return;
        }
        final i = l.indexOf(' ');
        final arg = i < 0 ? '' : l.substring(i + 1);
        switch (i < 0 ? l : l.substring(0, i)) {
          case 'USER':
            r('331 Clave');
          case 'PASS':
            r(arg == 'buena' ? '230 Dentro' : '530 Login incorrect.');
          case 'TYPE':
            r('200 ok');
          case 'CWD':
            if (carpetas.contains(arg)) {
              cwd = arg;
              r('250 ok');
            } else {
              r('550 no');
            }
          case 'MKD':
            r(carpetas.add(arg) ? '257 "$arg"' : '550 ya existe');
          case 'PASV':
            pasivo = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
            r(
              '227 Entering Passive Mode (10,0,0,9,${pasivo.port ~/ 256},${pasivo.port % 256}).',
            );
          case 'NLST':
            final d = await datos();
            r('150 va');
            final base = cwd == '/' ? '/' : '$cwd/';
            for (final n in {...archivos.keys, ...carpetas}) {
              if (n != cwd &&
                  n.startsWith(base) &&
                  !n.substring(base.length).contains('/')) {
                d.write('${n.substring(base.length)}\r\n');
              }
            }
            await d.flush();
            await d.close();
            r('226 listo');
          case 'RETR':
            final d = await datos();
            if (archivos[arg] == null) {
              d.destroy();
              r('550 no');
              break;
            }
            r('150 va');
            d.add(archivos[arg]!);
            await d.flush();
            await d.close();
            r('226 listo');
          case 'STOR':
            final d = await datos();
            r('150 va');
            final b = BytesBuilder();
            await d.forEach(b.add);
            await d.close();
            archivos[arg] = b.takeBytes();
            r('226 listo');
          case 'SIZE':
            r('213 ${archivos[arg]!.length}');
          case 'RNFR':
            origen = arg;
            r('350 ok');
          case 'RNTO':
            archivos[arg] = archivos.remove(origen)!;
            r('250 ok');
          case 'QUIT':
            r('221 chao');
            await c.flush();
            await c.close();
            return;
          default:
            r('502 no implementado');
        }
      }
    } on SocketException {
      // El cliente se fue.
    }
  }
}
