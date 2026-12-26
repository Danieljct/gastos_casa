import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

import 'datos/almacen_remoto.dart';
import 'datos/base_local.dart';
import 'datos/boletas.dart';
import 'datos/cliente_ftp.dart';
import 'datos/sincronizador.dart';
import 'dominio/modelos.dart';
import 'dominio/periodo.dart';
import 'dominio/reparto.dart';

/// Lo que se llena en el formulario.
class Borrador {
  const Borrador({
    required this.monto,
    required this.medioId,
    required this.comun,
    required this.participantes,
    required this.fecha,
    required this.descripcion,
    this.fotoNueva,
    this.conservarBoleta = true,
    this.extra,
  });
  final ParteExtra? extra;
  final int monto;
  final String medioId;
  final bool comun;
  final List<String> participantes;
  final DateTime fecha;
  final String descripcion;
  final Uint8List? fotoNueva;
  final bool conservarBoleta;
}

class AppEstado extends ChangeNotifier {
  AppEstado(this.base, this.boletas, this._seguro);
  final BaseLocal base;
  final Boletas boletas;
  final FlutterSecureStorage _seguro;
  static const _uuid = Uuid();

  DatosFtp? ftp;
  Config? config;
  String? yo;
  String? ultimoMedio;
  List<Gasto> gastos = [];
  int pendientes = 0;
  bool sincronizando = false;
  String? error;
  bool _otraVez = false;
  Timer? _reintento;

  Future<void> cargar() async {
    final host = await _seguro.read(key: 'host');
    final usuario = await _seguro.read(key: 'usuario');
    final clave = await _seguro.read(key: 'clave');
    if (host != null && usuario != null && clave != null) {
      ftp = DatosFtp(
        host: host,
        usuario: usuario,
        clave: clave,
        raiz: await _seguro.read(key: 'raiz'),
      );
    }
    await cargarLocal();
    _reintento = Timer.periodic(const Duration(minutes: 1), (_) {
      // En el PC la ventana puede quedar abierta mientras otros anotan.
      if (pendientes > 0 || Platform.isWindows) unawaited(sincronizar());
    });
  }

  Future<void> cargarLocal() async {
    yo = await base.ajuste('yo');
    ultimoMedio = await base.ajuste('ultimoMedio');
    await _releer();
  }

  @override
  void dispose() {
    _reintento?.cancel();
    super.dispose();
  }

  Future<void> _releer() async {
    config = await base.config();
    gastos = (await base.gastos()).where((g) => !g.borrado).toList()
      ..sort((a, b) {
        final f = b.fecha.compareTo(a.fecha);
        return f != 0 ? f : b.modificado.compareTo(a.modificado);
      });
    pendientes = (await base.pendientes()).length;
    notifyListeners();
  }

  int get diaCierre => config?.diaCierre ?? 25;
  Periodo get periodoActual => Periodo.de(DateTime.now(), diaCierre);
  List<Gasto> delPeriodo(Periodo p) => [
    for (final g in gastos)
      if (Periodo.de(g.fecha, diaCierre) == p) g,
  ];

  /// Comprueba los datos y los guarda solo si funcionan.
  Future<void> conectar(DatosFtp datos) async {
    final almacen = await AlmacenFtp.abrir(datos);
    final conRaiz = DatosFtp(
      host: datos.host,
      usuario: datos.usuario,
      clave: datos.clave,
      raiz: almacen.raiz,
    );
    try {
      // Si cambió la SD, este celular vuelve a subir lo que tiene.
      if (config != null) {
        await base.marcarTodoPendiente([
          for (final g in gastos)
            if (g.boleta != null && boletas.archivo(g.boleta!).existsSync())
              g.boleta!,
        ]);
      }
      await Sincronizador(base, boletas).sincronizar(almacen);
    } finally {
      await almacen.cerrar();
    }
    await _seguro.write(key: 'host', value: conRaiz.host);
    await _seguro.write(key: 'usuario', value: conRaiz.usuario);
    await _seguro.write(key: 'clave', value: conRaiz.clave);
    await _seguro.write(key: 'raiz', value: conRaiz.raiz);
    ftp = conRaiz;
    error = null;
    await _releer();
  }

  Future<void> sincronizar() async {
    final datos = ftp;
    if (datos == null) return;
    if (sincronizando) {
      _otraVez = true;
      return;
    }
    sincronizando = true;
    notifyListeners();
    try {
      do {
        _otraVez = false;
        final almacen = await AlmacenFtp.abrir(datos);
        try {
          await Sincronizador(base, boletas).sincronizar(almacen);
        } finally {
          await almacen.cerrar();
        }
      } while (_otraVez);
      error = null;
    } catch (e) {
      error = explicar(e);
    } finally {
      sincronizando = false;
      await _releer();
    }
  }

  static String explicar(Object e) => switch (e) {
    ErrorFtp() => e.mensaje,
    SocketException() || TimeoutException() =>
      'No se pudo conectar al módem. ¿Estás en el wifi de la casa?',
    _ => 'Algo falló al guardar en el módem',
  };

  Future<void> elegirYo(String id) async {
    await base.guardarAjuste('yo', id);
    yo = id;
    notifyListeners();
  }

  Future<void> crearConfig(List<String> nombres) => guardarConfig(
    personas: [
      for (final n in nombres) Persona(id: _uuid.v4(), nombre: n.trim()),
    ],
  );

  Future<void> guardarConfig({
    List<Persona>? personas,
    List<MedioPago>? medios,
    int? diaCierre,
    PersonaExtra? extra,
  }) async {
    final ps = personas ?? config!.personas;
    await base.guardarConfig(
      Config(
        rev: (config?.rev ?? 0) + 1,
        uid: _uuid.v4(),
        personas: ps,
        extra: extra ?? config?.extra,
        diaCierre: diaCierre ?? this.diaCierre,
        medios:
            medios ??
            config?.medios ??
            [
              for (final p in ps)
                for (final t in TipoMedio.values)
                  MedioPago(
                    id: _uuid.v4(),
                    nombre: t.etiqueta,
                    duenoId: p.id,
                    tipo: t,
                  ),
            ],
      ),
      pendiente: true,
    );
    await _releer();
    unawaited(sincronizar());
  }

  String nuevoId() => _uuid.v4();

  Future<Gasto> guardarGasto(Borrador b, {Gasto? anterior}) async {
    final id = anterior?.id ?? _uuid.v4();
    final carpeta = anterior?.carpeta ?? Periodo.de(b.fecha, diaCierre).carpeta;
    String? boleta = b.conservarBoleta ? anterior?.boleta : null;
    if (b.fotoNueva != null) {
      boleta = '$carpeta/${id}_${_uuid.v4()}.jpg';
      await boletas.guardar(boleta, b.fotoNueva!);
    }
    final g = Gasto(
      id: id,
      rev: (anterior?.rev ?? 0) + 1,
      uid: _uuid.v4(),
      monto: b.monto,
      medioId: b.medioId,
      comun: b.comun,
      participantes: b.participantes,
      extra: b.extra,
      fecha: b.fecha,
      carpeta: carpeta,
      autorId: anterior?.autorId ?? yo!,
      editorId: yo!,
      modificado: DateTime.now(),
      descripcion: b.descripcion,
      boleta: boleta,
    );
    await base.guardarGasto(
      g,
      pendiente: true,
      boletaNueva: b.fotoNueva != null,
    );
    if (anterior == null) {
      ultimoMedio = b.medioId;
      await base.guardarAjuste('ultimoMedio', b.medioId);
    }
    await _releer();
    unawaited(sincronizar());
    return g;
  }

  Future<void> borrarGasto(Gasto g) async {
    await base.guardarGasto(
      Gasto.desdeJson({
        ...g.aJson(),
        'rev': g.rev + 1,
        'uid': _uuid.v4(),
        'editorId': yo,
        'modificado': DateTime.now().toUtc().toIso8601String(),
        'borrado': true,
      }),
      pendiente: true,
    );
    await _releer();
    unawaited(sincronizar());
  }

  /// La foto desde el celular o, si no está, desde el módem.
  Future<File> abrirBoleta(String nombre) async {
    final f = boletas.archivo(nombre);
    if (!await f.exists()) {
      final almacen = await AlmacenFtp.abrir(ftp!);
      try {
        await boletas.guardar(nombre, await almacen.bajar('boletas/$nombre'));
      } finally {
        await almacen.cerrar();
      }
    }
    return f;
  }

  String respaldoJson() => const JsonEncoder.withIndent(' ').convert({
    'config': config!.aJson(),
    'gastos': [for (final g in gastos) g.aJson()],
  });

  String respaldoCsv() {
    String celda(Object? v) => '"${'$v'.replaceAll('"', '""')}"';
    final c = config!;
    return '\uFEFF${[
      ['Fecha', 'Monto', 'Pagado con', 'Para', 'Parte de ${c.nombreExtra}', 'Descripción', 'Anotó'],
      for (final g in gastos) [fechaIso(g.fecha), g.monto, c.describirMedio(g.medioId), c.describirPara(g), parteExtra(g), g.descripcion, c.nombreDe(g.autorId)],
    ].map((f) => f.map(celda).join(';')).join('\r\n')}';
  }
}
