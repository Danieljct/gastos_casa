import 'package:gastos_casa/dominio/modelos.dart';

const configEjemplo = Config(
  rev: 1,
  uid: 'c1',
  extra: PersonaExtra(nombre: 'Eva', cobraId: 'carla'),
  personas: [
    Persona(id: 'ana', nombre: 'Ana'),
    Persona(id: 'beto', nombre: 'Beto'),
    Persona(id: 'carla', nombre: 'Carla'),
  ],
  medios: [
    MedioPago(
      id: 'tc-ana',
      nombre: 'Tarjeta de crédito',
      duenoId: 'ana',
      tipo: TipoMedio.credito,
    ),
    MedioPago(
      id: 'ef-ana',
      nombre: 'Efectivo',
      duenoId: 'ana',
      tipo: TipoMedio.efectivo,
    ),
    MedioPago(
      id: 'tc-beto',
      nombre: 'Tarjeta de crédito',
      duenoId: 'beto',
      tipo: TipoMedio.credito,
    ),
    MedioPago(
      id: 'db-beto',
      nombre: 'Débito',
      duenoId: 'beto',
      tipo: TipoMedio.debito,
    ),
    MedioPago(
      id: 'ef-carla',
      nombre: 'Efectivo',
      duenoId: 'carla',
      tipo: TipoMedio.efectivo,
    ),
  ],
);

Gasto gasto(
  String id,
  int monto,
  String medio, {
  String? para,
  int rev = 1,
  String uid = 'u1',
  bool borrado = false,
  String? boleta,
  DateTime? fecha,
  int extra = 0,
}) => Gasto(
  id: id,
  rev: rev,
  uid: uid,
  monto: monto,
  medioId: medio,
  comun: para == null,
  participantes: para == null ? ['ana', 'beto', 'carla'] : [para],
  fecha: fecha ?? DateTime(2026, 12, 10),
  carpeta: '2026-12',
  autorId: 'ana',
  editorId: 'ana',
  modificado: DateTime.utc(2026, 12, 10),
  borrado: borrado,
  boleta: boleta,
  extra: extra == 0
      ? null
      : ParteExtra.porcentaje(cobraId: 'carla', porcentaje: extra),
);
