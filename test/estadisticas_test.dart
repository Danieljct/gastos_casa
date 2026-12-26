import 'package:flutter_test/flutter_test.dart';
import 'package:gastos_casa/dominio/estadisticas.dart';

import 'ejemplos.dart';

void main() {
  test('la parte extra va aparte y todo suma el total', () {
    final g = [
      gasto('a', 30000, 'tc-beto', extra: 20),
      gasto('b', 1500, 'ef-ana', para: 'carla', extra: 100),
      gasto('c', 9000, 'tc-beto', para: 'ana'),
    ];
    final r = consumoPorPersona(g);
    expect(r, {'ana': 17000, 'beto': 8000, 'carla': 8000, claveExtra: 7500});
    expect(r.values.reduce((a, b) => a + b), total(g));
    expect(totalPorMedio(g), {'tc-beto': 39000, 'ef-ana': 1500});
  });
  test('el eje usa a lo más cuatro pasos redondos', () {
    expect(pasoEje(4), 1);
    expect(pasoEje(430000), 200000);
    expect(pasoEje(400000), 100000);
  });
}
