import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos_casa/estado.dart';
import 'package:gastos_casa/main.dart';
import 'package:gastos_casa/pantallas/formulario_gasto.dart';

import 'ejemplos.dart';

void main() {
  Future<List<Borrador>> abrir(WidgetTester t, {double letra = 1}) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final guardados = <Borrador>[];
    await t.pumpWidget(
      MaterialApp(
        theme: temaApp(Brightness.light),
        locale: const Locale('es'),
        supportedLocales: const [Locale('es')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (c, w) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(letra)),
          child: w!,
        ),
        home: FormularioGasto(
          config: configEjemplo,
          yo: 'ana',
          alGuardar: (b) async => guardados.add(b),
        ),
      ),
    );
    return guardados;
  }

  testWidgets('basta con el monto para un gasto común', (t) async {
    final g = await abrir(t);
    await t.enterText(find.byKey(const Key('monto')), '12990');
    expect(find.text('12.990'), findsOneWidget);
    await t.tap(find.text('Guardar'));
    await t.pump();
    expect(g.single.monto, 12990);
    expect(g.single.comun, isTrue);
    expect(g.single.participantes, hasLength(3));
    expect(g.single.medioId, 'tc-ana');
  });

  testWidgets('tarjeta de Beto, solo para Ana', (t) async {
    final g = await abrir(t);
    await t.enterText(find.byKey(const Key('monto')), '9000');
    await t.tap(find.text('Beto'));
    await t.pump();
    await t.scrollUntilVisible(
      find.text('Solo Ana'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Solo Ana'));
    await t.tap(find.text('Guardar'));
    await t.pump();
    expect(g.single.medioId, 'tc-beto');
    expect(g.single.comun, isFalse);
    expect(g.single.participantes, ['ana']);
  });

  Future<void> tocar(WidgetTester t, String texto) async {
    await t.scrollUntilVisible(
      find.text(texto),
      150,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await t.pumpAndSettle();
    await t.tap(find.text(texto));
    await t.pumpAndSettle();
  }

  testWidgets('almuerzo reserva el 20% y sigue siendo de todos', (t) async {
    final g = await abrir(t);
    await t.enterText(find.byKey(const Key('monto')), '10000');
    await tocar(t, 'Almuerzo (20%)');
    await t.tap(find.text('Guardar'));
    await t.pump();
    expect(g.single.comun, isTrue);
    expect(g.single.participantes, hasLength(3));
    expect(g.single.extra!.texto, '20%');
  });

  testWidgets('pan: 4 de 12 unidades', (t) async {
    final g = await abrir(t);
    await t.enterText(find.byKey(const Key('monto')), '3000');
    await tocar(t, 'Por unidades');
    await t.tap(find.text('Guardar'));
    await t.pump();
    expect(g, isEmpty);
    await t.enterText(find.byKey(const Key('total')), '12');
    await t.enterText(find.byKey(const Key('suyas')), '4');
    await t.pump();
    await t.tap(find.text('Guardar'));
    await t.pump();
    expect(g.single.extra!.parte, 4);
    expect(g.single.extra!.de, 12);
    expect(g.single.comun, isTrue);
  });

  testWidgets('algo solo para la persona extra', (t) async {
    final g = await abrir(t);
    await t.enterText(find.byKey(const Key('monto')), '1500');
    await tocar(t, 'Solo Eva');
    expect(find.text('Almuerzo (20%)'), findsNothing);
    await t.tap(find.text('Guardar'));
    await t.pump();
    expect(g.single.comun, isFalse);
    expect(g.single.participantes, ['carla']);
    expect(g.single.extra!.esTodo, isTrue);
  });

  testWidgets('sin monto no guarda y explica qué falta', (t) async {
    final g = await abrir(t);
    await t.tap(find.text('Guardar'));
    await t.pump();
    expect(g, isEmpty);
    expect(find.text('Falta escribir cuánto costó'), findsOneWidget);
  });

  testWidgets('con letra al doble nada se desborda', (t) async {
    await abrir(t, letra: 2);
    for (var i = 0; i < 9; i++) {
      await t.drag(find.byType(ListView), const Offset(0, -300));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }
    expect(find.text('Elegir de la galería'), findsOneWidget);
  });
}
