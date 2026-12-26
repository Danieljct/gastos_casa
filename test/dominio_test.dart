import 'package:flutter_test/flutter_test.dart';
import 'package:gastos_casa/dominio/modelos.dart';
import 'package:gastos_casa/dominio/periodo.dart';
import 'package:gastos_casa/dominio/reparto.dart';

import 'ejemplos.dart';

void main() {
  group('período', () {
    test('el 25 cierra y el 26 abre el siguiente', () {
      expect(Periodo.de(DateTime(2026, 11, 25), 25), const Periodo(2026, 11));
      expect(Periodo.de(DateTime(2026, 11, 26), 25), const Periodo(2026, 12));
    });
    test('cambio de año', () {
      const p = Periodo(2027, 1);
      expect(Periodo.de(DateTime(2026, 12, 26), 25), p);
      expect(p.desde(25), DateTime(2026, 12, 26));
      expect(p.hasta(25), DateTime(2027, 1, 25));
      expect(p.mover(-1), const Periodo(2026, 12));
    });
    test('cada día cae dentro de su propio período', () {
      for (var i = 0; i < 800; i++) {
        final d = DateTime(2026, 1, 1 + i);
        final p = Periodo.de(d, 25);
        expect(d.isBefore(p.desde(25)) || d.isAfter(p.hasta(25)), isFalse);
      }
    });
  });

  group('reparto', () {
    test('siempre suma el monto y difiere a lo más en un peso', () {
      for (var m = 1; m < 400; m++) {
        final v = repartir(gasto('id$m', m, 'tc-ana')).values;
        expect(v.reduce((a, b) => a + b), m);
        expect(
          v.reduce((a, b) => a > b ? a : b) - v.reduce((a, b) => a < b ? a : b),
          lessThan(2),
        );
      }
    });
    test('no depende del orden de los participantes', () {
      final j = gasto('x', 100, 'tc-ana').aJson();
      final otro = Gasto.desdeJson({
        ...j,
        'participantes': ['carla', 'ana', 'beto'],
      });
      expect(repartir(otro), repartir(Gasto.desdeJson(j)));
    });
  });

  test('tarjeta de Beto: común 30.000 + 9.000 para Ana', () {
    final r = resumir([
      gasto('a', 30000, 'tc-beto'),
      gasto('b', 9000, 'tc-beto', para: 'ana'),
      gasto('c', 5000, 'tc-beto', borrado: true),
    ], configEjemplo);
    expect(r.tarjetas.single.total, 39000);
    expect(r.tarjetas.single.partes, {
      'ana': 19000,
      'beto': 10000,
      'carla': 10000,
    });
    expect(r.deudas, isEmpty);
  });

  group('persona extra', () {
    test('20% del almuerzo lo adelanta quien cobra', () {
      final r = resumir([
        gasto('a', 30000, 'tc-beto', extra: 20),
      ], configEjemplo);
      expect(r.tarjetas.single.partes, {
        'ana': 8000,
        'beto': 8000,
        'carla': 14000,
      });
      expect(r.cobros.single.cobraId, 'carla');
      expect(r.cobros.single.total, 6000);
    });
    test('compra solo para ella, pagada en efectivo por Ana', () {
      final r = resumir([
        gasto('a', 1500, 'ef-ana', para: 'carla', extra: 100),
      ], configEjemplo);
      expect(r.cobros.single.total, 1500);
      expect(r.deudas.single.deudorId, 'carla');
      expect(r.deudas.single.acreedorId, 'ana');
      expect(r.deudas.single.monto, 1500);
    });
    test('4 de 12 panes', () {
      const x = ParteExtra.unidades(cobraId: 'carla', parte: 4, de: 12);
      expect(x.montoDe(3000), 1000);
      expect(x.montoDe(2990), 997);
      final g = Gasto.desdeJson({
        ...gasto('pan', 3000, 'tc-ana').aJson(),
        'extra': x.aJson(),
      });
      expect(g.extra!.texto, '4 de 12');
      final p = repartir(g);
      expect(p['carla'], 1000 + (p['ana']! + p['beto']! == 1333 ? 667 : 666));
      expect(p.values.reduce((a, b) => a + b), 3000);
    });
    test('siempre suma el monto', () {
      for (var m = 1; m < 400; m++) {
        final v = repartir(gasto('id$m', m, 'tc-ana', extra: 20)).values;
        expect(v.reduce((a, b) => a + b), m);
      }
    });
    test('se guarda, y los datos antiguos siguen sirviendo', () {
      final j = gasto('a', 100, 'tc-ana', extra: 20).aJson();
      expect(Gasto.desdeJson(j).extra!.texto, '20%');
      expect(Gasto.desdeJson({...j}..remove('extra')).extra, isNull);
      final c = configEjemplo.aJson();
      expect(Config.desdeJson(c).extra!.nombre, 'Eva');
      expect(Config.desdeJson({...c}..remove('extra')).extra, isNull);
    });
  });

  test('débito y efectivo se compensan entre cada par', () {
    final r = resumir([
      gasto('a', 30000, 'db-beto'), // Ana y Carla le deben 10.000 a Beto
      gasto('b', 12000, 'ef-ana'), // Beto y Carla le deben 4.000 a Ana
      gasto('c', 7000, 'ef-ana', para: 'ana'), // no genera deuda
    ], configEjemplo);
    expect(r.tarjetas, isEmpty);
    expect(
      {for (final d in r.deudas) '${d.deudorId}>${d.acreedorId}': d.monto},
      {'ana>beto': 6000, 'carla>beto': 10000, 'carla>ana': 4000},
    );
  });

  test('gana la revisión mayor y luego el uid mayor', () {
    final a = gasto('a', 1, 'tc-ana', rev: 2, uid: 'a');
    expect(ganaA(a, gasto('a', 1, 'tc-ana', rev: 1, uid: 'z')), isTrue);
    expect(ganaA(a, gasto('a', 1, 'tc-ana', rev: 2, uid: 'b')), isFalse);
  });
}
