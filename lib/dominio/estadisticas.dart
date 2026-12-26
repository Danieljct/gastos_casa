import 'modelos.dart';
import 'reparto.dart';

/// Clave de la persona extra en [consumoPorPersona].
const claveExtra = '@extra';

/// Lo que corresponde a cada uno. A diferencia de las cuentas por tarjeta, la
/// parte de la persona extra va aparte y no a quien la adelanta.
Map<String, int> consumoPorPersona(Iterable<Gasto> gastos) {
  final r = <String, int>{};
  void sumar(String id, int v) {
    if (v != 0) r[id] = (r[id] ?? 0) + v;
  }

  for (final g in gastos) {
    repartir(g).forEach(sumar);
    final x = parteExtra(g);
    if (x > 0) {
      sumar(g.extra!.cobraId, -x);
      sumar(claveExtra, x);
    }
  }
  return r..removeWhere((_, v) => v == 0);
}

Map<String, int> totalPorMedio(Iterable<Gasto> gastos) {
  final r = <String, int>{};
  for (final g in gastos) {
    r[g.medioId] = (r[g.medioId] ?? 0) + g.monto;
  }
  return r;
}

int total(Iterable<Gasto> gastos) => gastos.fold(0, (a, g) => a + g.monto);

/// Separación "redonda" del eje para tener a lo más cuatro líneas.
int pasoEje(int maximo) {
  for (var base = 1; ; base *= 10) {
    for (final m in const [1, 2, 5]) {
      if (maximo <= m * base * 4) return m * base;
    }
  }
}
