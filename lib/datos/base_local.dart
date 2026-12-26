import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../dominio/modelos.dart';

/// Copia local de todo y cola de lo que falta subir.
class BaseLocal {
  BaseLocal._(this._db);
  final Database _db;

  static Future<BaseLocal> abrir(
    DatabaseFactory fabrica,
    String ruta,
  ) async => BaseLocal._(
    await fabrica.openDatabase(
      ruta,
      options: OpenDatabaseOptions(
        version: 1,
        singleInstance: ruta != inMemoryDatabasePath,
        onCreate: (db, _) async {
          // ruta: la misma que en el FTP.
          await db.execute(
            'CREATE TABLE archivos(ruta TEXT PRIMARY KEY, clase TEXT NOT NULL,'
            ' json TEXT NOT NULL, pendiente INTEGER NOT NULL)',
          );
          await db.execute('CREATE TABLE boletas(nombre TEXT PRIMARY KEY)');
          await db.execute(
            'CREATE TABLE ajustes(clave TEXT PRIMARY KEY, valor TEXT)',
          );
        },
      ),
    ),
  );

  static String rutaGasto(Gasto g) => 'gastos/${g.carpeta}/${g.archivo}';
  static String rutaConfig(Config c) => 'config/${c.archivo}';

  Future<void> guardarGasto(
    Gasto g, {
    required bool pendiente,
    bool boletaNueva = false,
  }) => _db.transaction((t) async {
    if (boletaNueva) {
      await t.insert('boletas', {
        'nombre': g.boleta,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
    await _insertar(t, rutaGasto(g), 'gasto', g.aJson(), pendiente);
  });

  Future<void> guardarConfig(Config c, {required bool pendiente}) =>
      _insertar(_db, rutaConfig(c), 'config', c.aJson(), pendiente);

  Future<void> _insertar(
    DatabaseExecutor db,
    String ruta,
    String clase,
    Map<String, dynamic> json,
    bool pendiente,
  ) => db.insert('archivos', {
    'ruta': ruta,
    'clase': clase,
    'json': jsonEncode(json),
    'pendiente': pendiente ? 1 : 0,
  }, conflictAlgorithm: ConflictAlgorithm.ignore);

  /// Última revisión de cada gasto, incluidos los borrados.
  Future<List<Gasto>> gastos() async {
    final ultimos = <String, Gasto>{};
    for (final f in await _db.query('archivos', where: "clase = 'gasto'")) {
      final g = Gasto.desdeJson(
        jsonDecode(f['json'] as String) as Map<String, dynamic>,
      );
      final otro = ultimos[g.id];
      if (otro == null || ganaA(g, otro)) ultimos[g.id] = g;
    }
    return ultimos.values.toList();
  }

  Future<Config?> config() async {
    Config? mejor;
    for (final f in await _db.query('archivos', where: "clase = 'config'")) {
      final c = Config.desdeJson(
        jsonDecode(f['json'] as String) as Map<String, dynamic>,
      );
      if (mejor == null || ganaA(c, mejor)) mejor = c;
    }
    return mejor;
  }

  Future<Set<String>> rutas() async => {
    for (final f in await _db.query('archivos', columns: ['ruta']))
      f['ruta'] as String,
  };

  Future<List<({String ruta, String json})>> pendientes() async => [
    for (final f in await _db.query(
      'archivos',
      where: 'pendiente = 1',
      orderBy: 'clase, rowid',
    ))
      (ruta: f['ruta'] as String, json: f['json'] as String),
  ];

  Future<void> marcarSubido(String ruta) => _db.update(
    'archivos',
    {'pendiente': 0},
    where: 'ruta = ?',
    whereArgs: [ruta],
  );

  Future<void> marcarTodoPendiente(List<String> fotos) =>
      _db.transaction((t) async {
        await t.update('archivos', {'pendiente': 1});
        for (final f in fotos) {
          await t.insert('boletas', {
            'nombre': f,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
        }
      });

  Future<List<String>> boletasPendientes() async => [
    for (final f in await _db.query('boletas')) f['nombre'] as String,
  ];
  Future<void> boletaSubida(String nombre) =>
      _db.delete('boletas', where: 'nombre = ?', whereArgs: [nombre]);

  Future<String?> ajuste(String clave) async =>
      (await _db.query(
            'ajustes',
            where: 'clave = ?',
            whereArgs: [clave],
          )).firstOrNull?['valor']
          as String?;
  Future<void> guardarAjuste(String clave, String valor) => _db.insert(
    'ajustes',
    {'clave': clave, 'valor': valor},
    conflictAlgorithm: ConflictAlgorithm.replace,
  );

  Future<void> cerrar() => _db.close();
}
