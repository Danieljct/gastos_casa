/// Modelos puros: sin interfaz, red ni base de datos.
library;

enum TipoMedio {
  credito('Tarjeta de crédito'),
  debito('Débito'),
  efectivo('Efectivo');

  const TipoMedio(this.etiqueta);
  final String etiqueta;
}

class Persona {
  const Persona({required this.id, required this.nombre});
  final String id;
  final String nombre;

  factory Persona.desdeJson(Map<String, dynamic> j) =>
      Persona(id: j['id'] as String, nombre: j['nombre'] as String);
  Map<String, dynamic> aJson() => {'id': id, 'nombre': nombre};
}

class MedioPago {
  const MedioPago({
    required this.id,
    required this.nombre,
    required this.duenoId,
    required this.tipo,
    this.activo = true,
  });
  final String id;
  final String nombre;
  final String duenoId;
  final TipoMedio tipo;

  /// Un medio con gastos no se borra: se oculta del formulario.
  final bool activo;

  MedioPago copia({String? nombre, bool? activo}) => MedioPago(
    id: id,
    nombre: nombre ?? this.nombre,
    duenoId: duenoId,
    tipo: tipo,
    activo: activo ?? this.activo,
  );

  factory MedioPago.desdeJson(Map<String, dynamic> j) => MedioPago(
    id: j['id'] as String,
    nombre: j['nombre'] as String,
    duenoId: j['duenoId'] as String,
    tipo: TipoMedio.values.byName(j['tipo'] as String),
    activo: j['activo'] as bool? ?? true,
  );
  Map<String, dynamic> aJson() => {
    'id': id,
    'nombre': nombre,
    'duenoId': duenoId,
    'tipo': tipo.name,
    'activo': activo,
  };
}

/// Algo que existe en varias revisiones; todos los celulares eligen la misma.
abstract interface class Revisionado {
  int get rev;
  String get uid;
}

bool ganaA(Revisionado a, Revisionado b) =>
    a.rev != b.rev ? a.rev > b.rev : a.uid.compareTo(b.uid) > 0;

class Config implements Revisionado {
  const Config({
    required this.rev,
    required this.uid,
    required this.personas,
    required this.medios,
    this.diaCierre = 25,
  });
  @override
  final int rev;
  @override
  final String uid;
  final List<Persona> personas;
  final List<MedioPago> medios;
  final int diaCierre;

  String get archivo => '${rev.toString().padLeft(6, '0')}_$uid.json';

  String nombreDe(String id) =>
      personas.where((p) => p.id == id).firstOrNull?.nombre ?? '¿?';
  MedioPago? medio(String id) => medios.where((m) => m.id == id).firstOrNull;

  String describirMedio(String id) {
    final m = medio(id);
    return m == null ? '¿?' : '${m.nombre} de ${nombreDe(m.duenoId)}';
  }

  factory Config.desdeJson(Map<String, dynamic> j) => Config(
    rev: j['rev'] as int,
    uid: j['uid'] as String,
    diaCierre: j['diaCierre'] as int,
    personas: [
      for (final p in j['personas'] as List)
        Persona.desdeJson(p as Map<String, dynamic>),
    ],
    medios: [
      for (final m in j['medios'] as List)
        MedioPago.desdeJson(m as Map<String, dynamic>),
    ],
  );
  Map<String, dynamic> aJson() => {
    'rev': rev,
    'uid': uid,
    'diaCierre': diaCierre,
    'personas': [for (final p in personas) p.aJson()],
    'medios': [for (final m in medios) m.aJson()],
  };
}

class Gasto implements Revisionado {
  const Gasto({
    required this.id,
    required this.rev,
    required this.uid,
    required this.monto,
    required this.medioId,
    required this.comun,
    required this.participantes,
    required this.fecha,
    required this.carpeta,
    required this.autorId,
    required this.editorId,
    required this.modificado,
    this.descripcion = '',
    this.boleta,
    this.borrado = false,
  });
  final String id;
  @override
  final int rev;
  @override
  final String uid;

  /// Pesos chilenos, sin decimales.
  final int monto;
  final String medioId;
  final bool comun;

  /// Entre quiénes se divide. Se guarda en el gasto para que cambios
  /// posteriores en la configuración no alteren cuentas pasadas.
  final List<String> participantes;

  /// Fecha local sin hora.
  final DateTime fecha;

  /// Mes del período original (aaaa-mm); no cambia al editar la fecha.
  final String carpeta;
  final String autorId;
  final String editorId;
  final DateTime modificado;
  final String descripcion;

  /// Ruta relativa a `boletas/`.
  final String? boleta;
  final bool borrado;

  String get archivo => '${id}_${rev}_$uid.json';

  factory Gasto.desdeJson(Map<String, dynamic> j) {
    final g = Gasto(
      id: j['id'] as String,
      rev: j['rev'] as int,
      uid: j['uid'] as String,
      monto: j['monto'] as int,
      medioId: j['medioId'] as String,
      comun: j['comun'] as bool,
      participantes: (j['participantes'] as List).cast<String>().toList(),
      fecha: DateTime.parse(j['fecha'] as String),
      carpeta: j['carpeta'] as String,
      autorId: j['autorId'] as String,
      editorId: j['editorId'] as String,
      modificado: DateTime.parse(j['modificado'] as String),
      descripcion: j['descripcion'] as String? ?? '',
      boleta: j['boleta'] as String?,
      borrado: j['borrado'] as bool? ?? false,
    );
    if (g.participantes.isEmpty || g.monto <= 0) {
      throw const FormatException('Gasto inválido');
    }
    return g;
  }
  Map<String, dynamic> aJson() => {
    'id': id,
    'rev': rev,
    'uid': uid,
    'monto': monto,
    'medioId': medioId,
    'comun': comun,
    'participantes': participantes,
    'fecha': fechaIso(fecha),
    'carpeta': carpeta,
    'autorId': autorId,
    'editorId': editorId,
    'modificado': modificado.toUtc().toIso8601String(),
    'descripcion': descripcion,
    'boleta': boleta,
    'borrado': borrado,
  };
}

String fechaIso(DateTime f) =>
    '${f.year.toString().padLeft(4, '0')}-'
    '${f.month.toString().padLeft(2, '0')}-${f.day.toString().padLeft(2, '0')}';
