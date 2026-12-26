import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;

import 'datos/base_local.dart';
import 'datos/boletas.dart';
import 'estado.dart';
import 'pantallas/configuracion_inicial.dart';
import 'pantallas/principal.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final docs = Platform.isWindows
      ? await getApplicationSupportDirectory()
      : await getApplicationDocumentsDirectory();
  final estado = AppEstado(
    await BaseLocal.abrir(
      Platform.isWindows ? ffi.databaseFactoryFfi : databaseFactory,
      p.join(docs.path, 'gastos.db'),
    ),
    Boletas(p.join(docs.path, 'boletas')),
    const FlutterSecureStorage(),
  );
  await estado.cargar();
  runApp(GastosApp(estado));
}

ThemeData temaApp(Brightness brillo) {
  final colores = ColorScheme.fromSeed(
    seedColor: const Color(0xFF00695C),
    brightness: brillo,
  );
  final base = ThemeData(colorScheme: colores);
  return base.copyWith(
    // Letra un poco más grande que la normal en toda la app.
    textTheme: Typography.englishLike2021
        .merge(base.textTheme)
        .apply(fontSizeFactor: 1.12),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 60),
        textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 54),
        textStyle: const TextStyle(fontSize: 17),
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      contentTextStyle: TextStyle(fontSize: 17),
    ),
  );
}

class GastosApp extends StatefulWidget {
  const GastosApp(this.estado, {super.key});
  final AppEstado estado;
  @override
  State<GastosApp> createState() => _GastosAppState();
}

class _GastosAppState extends State<GastosApp> {
  late final AppLifecycleListener _ciclo;

  @override
  void initState() {
    super.initState();
    unawaited(widget.estado.sincronizar());
    _ciclo = AppLifecycleListener(
      onResume: () => unawaited(widget.estado.sincronizar()),
    );
  }

  @override
  void dispose() {
    _ciclo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Gastos Casa',
    theme: temaApp(Brightness.light),
    darkTheme: temaApp(Brightness.dark),
    locale: const Locale('es'),
    supportedLocales: const [Locale('es')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: ListenableBuilder(
      listenable: widget.estado,
      builder: (_, _) {
        final e = widget.estado;
        return e.ftp == null || e.config == null || e.yo == null
            ? ConfiguracionInicial(e)
            : Principal(e);
      },
    ),
  );
}
