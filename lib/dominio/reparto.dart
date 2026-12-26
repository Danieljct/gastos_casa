import 'modelos.dart';

/// Parte de cada persona. La suma siempre es exactamente el monto: los pesos
/// que sobran se asignan según el id, igual en todos los celulares.
Map<String, int> repartir(Gasto g) {
  final ids = g.participantes.toSet().toList()..sort();
  final n = ids.length;
  final base = g.monto ~/ n;
  final sobra = g.monto % n;
  final inicio = g.id.codeUnits.fold(0, (a, b) => a + b) % n;
  return {
    for (var i = 0; i < n; i++)
      ids[i]: base + ((i - inicio) % n < sobra ? 1 : 0),
  };
}

class ResumenTarjeta {
  ResumenTarjeta(this.medio);
  final MedioPago medio;
  int total = 0;
  final Map<String, int> partes = {};
  final List<Gasto> gastos = [];
}

class Deuda {
  const Deuda(this.deudorId, this.acreedorId, this.monto, this.gastos);
  final String deudorId;
  final String acreedorId;
  final int monto;
  final List<Gasto> gastos;
}

class Resumen {
  const Resumen(this.tarjetas, this.deudas);
  final List<ResumenTarjeta> tarjetas;

  /// Lo pagado con débito o efectivo, ya compensado entre cada par.
  final List<Deuda> deudas;
}

Resumen resumir(Iterable<Gasto> gastos, Config config) {
  final tarjetas = <String, ResumenTarjeta>{};
  final saldos = <(String, String), int>{};
  final origen = <(String, String), List<Gasto>>{};

  for (final g in gastos) {
    if (g.borrado) continue;
    final medio = config.medio(g.medioId);
    if (medio == null) continue;
    final partes = repartir(g);
    if (medio.tipo == TipoMedio.credito) {
      final t = tarjetas.putIfAbsent(medio.id, () => ResumenTarjeta(medio));
      t.total += g.monto;
      t.gastos.add(g);
      partes.forEach((p, v) => t.partes[p] = (t.partes[p] ?? 0) + v);
    } else {
      final pago = medio.duenoId;
      partes.forEach((p, v) {
        if (p == pago || v == 0) return;
        // Clave ordenada: positivo = el primero le debe al segundo.
        final directo = p.compareTo(pago) < 0;
        final clave = directo ? (p, pago) : (pago, p);
        saldos[clave] = (saldos[clave] ?? 0) + (directo ? v : -v);
        origen.putIfAbsent(clave, () => []).add(g);
      });
    }
  }

  return Resumen(
    tarjetas.values.toList()
      ..sort((a, b) => a.medio.nombre.compareTo(b.medio.nombre)),
    [
      for (final MapEntry(key: (a, b), value: v) in saldos.entries)
        if (v > 0)
          Deuda(a, b, v, origen[(a, b)]!)
        else if (v < 0)
          Deuda(b, a, -v, origen[(a, b)]!),
    ],
  );
}
