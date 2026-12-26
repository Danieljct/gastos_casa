import 'package:flutter/material.dart';

import '../dominio/modelos.dart';
import '../dominio/reparto.dart';
import '../estado.dart';
import '../formato.dart';
import 'comunes.dart';

class Cuentas extends StatefulWidget {
  const Cuentas(this.estado, {super.key});
  final AppEstado estado;
  @override
  State<Cuentas> createState() => _CuentasState();
}

class _CuentasState extends State<Cuentas> {
  late var _periodo = widget.estado.periodoActual;

  void _verGastos(
    String titulo,
    List<Gasto> gastos,
    int Function(Gasto) parte,
  ) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text(titulo)),
        body: ListView(
          children: [
            for (final g in gastos)
              if (parte(g) != 0) FilaGasto(widget.estado, g, parte: parte(g)),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final e = widget.estado;
    final c = e.config!;
    final t = Theme.of(context).textTheme;
    final r = resumir(e.delPeriodo(_periodo), c);
    Widget linea(String nombre, int monto, VoidCallback alTocar) => ListTile(
      title: Text(nombre, style: const TextStyle(fontSize: 19)),
      trailing: Text(
        pesos(monto),
        style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
      ),
      onTap: alTocar,
    );
    return RefreshIndicator(
      onRefresh: e.sincronizar,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          SelectorPeriodo(
            periodo: _periodo,
            cierre: e.diaCierre,
            alCambiar: (p) => setState(() => _periodo = p),
          ),
          const SizedBox(height: 12),
          if (r.tarjetas.isEmpty && r.deudas.isEmpty)
            const Vacio('No hay nada que pagar en este mes.'),
          for (final x in r.tarjetas)
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        '${c.describirMedio(x.medio.id)}\nTotal ${pesos(x.total)}',
                        style: t.titleLarge,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final p in c.personas)
                      linea(
                        '${p.nombre} pone',
                        x.partes[p.id] ?? 0,
                        () => _verGastos(
                          'Lo de ${p.nombre}',
                          x.gastos,
                          (g) => repartir(g)[p.id] ?? 0,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          for (final x in r.cobros)
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        'Gastos de ${c.nombreExtra}',
                        style: t.titleLarge,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
                      child: Text(
                        'Ya está incluido en lo que pone '
                        '${c.nombreDe(x.cobraId)}',
                      ),
                    ),
                    linea(
                      'Pagarle a ${c.nombreDe(x.cobraId)}',
                      x.total,
                      () => _verGastos(
                        'Gastos de ${c.nombreExtra}',
                        x.gastos,
                        parteExtra,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (r.deudas.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text('Entre nosotros', style: t.titleLarge),
                    ),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 2, 16, 6),
                      child: Text('Por lo pagado con débito o efectivo'),
                    ),
                    for (final d in r.deudas)
                      linea(
                        '${c.nombreDe(d.deudorId)} le paga a ${c.nombreDe(d.acreedorId)}',
                        d.monto,
                        // Lo que pagó el deudor descuenta: va en negativo.
                        () => _verGastos(
                          '${c.nombreDe(d.deudorId)} y ${c.nombreDe(d.acreedorId)}',
                          d.gastos,
                          (g) => c.medio(g.medioId)!.duenoId == d.acreedorId
                              ? repartir(g)[d.deudorId] ?? 0
                              : -(repartir(g)[d.acreedorId] ?? 0),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
