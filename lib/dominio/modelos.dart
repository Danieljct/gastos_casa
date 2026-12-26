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

/// Alguien que no divide los gastos, pero a quien se le compra o da comida.
/// Su parte la adelanta [cobraId], que después la cobra por fuera.
class PersonaExtra {
  const PersonaExtra({
    required this.nombre,
    required this.cobraId,
    this.porcentaje = 20,
    this.activa = true,
  });
  final String nombre;
  final String cobraId;

  /// Su parte de la comida para el almuerzo.
  final int porcentaje;
  final bool activa;

  factory PersonaExtra.desdeJson(Map<String, dynamic> j) => PersonaExtra(
    nombre: j['nombre'] as String,
    cobraId: j['cobraId'] as String,
    porcentaje: j['porcentaje'] as int,
    activa: j['activa'] as bool? ?? true,
  );
  Map<String, dynamic> aJson() => {
    'nombre': nombre,
    'cobraId': cobraId,
    'porcentaje': porcentaje,
    'activa': activa,
  };
}

/// Lo que va a la persona extra en un gasto: un porcentaje, o unidades
/// (4 de 12 panes). Se copia en el gasto para que cambiar la configuración
/// no altere cuentas pasadas.
class ParteExtra {
  const ParteExtra.porcentaje({required this.cobraId, required int porcentaje})
    : parte = porcentaje,
      de = 100,
      porUnidades = false;
  const ParteExtra.unidades({
    required this.cobraId,
    required this.parte,
    required this.de,
  }) : porUnidades = true;

  final String cobraId;
  final int parte;
  final int de;
  final bool porUnidades;
  bool get esTodo => parte == de;

  /// Redondeado al peso más cercano.
  int montoDe(int monto) => (2 * monto * parte + de) ~/ (2 * de);

  String get texto => porUnidades ? '$parte de $de' : '$parte%';

  factory ParteExtra.desdeJson(Map<String, dynamic> j) {
    final cobra = j['cobraId'] as String;
    final p = j['unidades'] == null
        ? ParteExtra.porcentaje(
            cobraId: cobra,
            porcentaje: j['porcentaje'] as int,
          )
        : ParteExtra.unidades(
            cobraId: cobra,
            parte: j['unidades'] as int,
            de: j['deUnidades'] as int,
          );
    if (p.parte < 1 || p.parte > p.de) {
      throw const FormatException('Parte inválida');
    }
    return p;
  }
  Map<String, dynamic> aJson() => {
    'cobraId': cobraId,
    if (porUnidades) ...{
      'unidades': parte,
      'deUnidades': de,
    } else
      'porcentaje': parte,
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
    this.extra,
  });
  @override
  final int rev;
  @override
  final String uid;
  final List<Persona> personas;
  final List<MedioPago> medios;
  final int diaCierre;
  final PersonaExtra? extra;
  String get nombreExtra => extra?.nombre ?? 'Persona extra';

  String get archivo => '${rev.toString().padLeft(6, '0')}_$uid.json';

  String nombreDe(String id) =>
      personas.where((p) => p.id == id).firstOrNull?.nombre ?? '¿?';
  MedioPago? medio(String id) => medios.where((m) => m.id == id).firstOrNull;

  String describirPara(Gasto g) => switch (g.extra) {
    ParteExtra(esTodo: true) => 'Solo $nombreExtra',
    ParteExtra(:final texto) => 'Para todos, $texto para $nombreExtra',
    null when g.comun => 'Para todos',
    null => 'Solo ${g.participantes.map(nombreDe).join(', ')}',
  };

  String describirMedio(String id) {
    final m = medio(id);
    return m == null ? '¿?' : '${m.nombre} de ${nombreDe(m.duenoId)}';
  }

  factory Config.desdeJson(Map<String, dynamic> j) => Config(
    rev: j['rev'] as int,
    uid: j['uid'] as String,
    diaCierre: j['diaCierre'] as int,
    extra: j['extra'] == null
        ? null
        : PersonaExtra.desdeJson(j['extra'] as Map<String, dynamic>),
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
    'extra': extra?.aJson(),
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
    this.extra,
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
  final ParteExtra? extra;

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
      extra: j['extra'] == null
          ? null
          : ParteExtra.desdeJson(j['extra'] as Map<String, dynamic>),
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
    'extra': extra?.aJson(),
  };
}

String fechaIso(DateTime f) =>
    '${f.year.toString().padLeft(4, '0')}-'
    '${f.month.toString().padLeft(2, '0')}-${f.day.toString().padLeft(2, '0')}';
