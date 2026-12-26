import 'package:flutter/material.dart';

import '../dominio/estadisticas.dart';
import '../dominio/periodo.dart';
import '../estado.dart';
import '../formato.dart';
import 'comunes.dart';
import 'graficos.dart';

/// Resumen con gráficos para pantallas anchas.
class Panel extends StatefulWidget {
  const Panel(this.estado, {super.key});
  final AppEstado estado;
  @override
  State<Panel> createState() => _PanelState();
}

class _PanelState extends State<Panel> {
  static const _meses = 12;
  late var _periodo = widget.estado.periodoActual;

  @override
  Widget build(BuildContext context) {
    final e = widget.estado;
    final c = e.config!;
    final gastos = e.delPeriodo(_periodo);
    final suma = total(gastos);
    final previo = total(e.delPeriodo(_periodo.mover(-1)));
    final consumo = consumoPorPersona(gastos);
    final medios = totalPorMedio(gastos).entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final grandes = [...gastos]..sort((a, b) => b.monto.compareTo(a.monto));

    // La ventana termina en el mes actual, salvo que se mire uno más lejano.
    final actual = e.periodoActual;
    var fin = _periodo.compareTo(actual) > 0 ? _periodo : actual;
    if (_periodo.compareTo(fin.mover(1 - _meses)) < 0) {
      fin = _periodo.mover(_meses - 1);
    }
    final periodos = [for (var i = _meses - 1; i >= 0; i--) fin.mover(-i)];

    final tendencia = _Tarjeta(
      'Gasto por mes',
      Columnas([
        for (final p in periodos)
          Dato(
            mesCorto(p, conAnio: p.mes == 1 || p == periodos.first),
            total(e.delPeriodo(p)),
            alTocar: () => setState(() => _periodo = p),
          ),
      ], elegida: periodos.indexOf(_periodo)),
      ayuda: 'Haz clic en un mes para verlo',
    );
    final personas = _Tarjeta(
      'Cuánto le corresponde a cada uno',
      gastos.isEmpty
          ? const Vacio('Sin gastos este mes.')
          : BarrasHorizontales([
              for (final p in c.personas) Dato(p.nombre, consumo[p.id] ?? 0),
              if (consumo[claveExtra] case final x?) Dato(c.nombreExtra, x),
            ]),
    );
    final pagos = _Tarjeta(
      'Con qué se pagó',
      medios.isEmpty
          ? const Vacio('Sin gastos este mes.')
          : BarrasHorizontales([
              for (final m in medios) Dato(c.describirMedio(m.key), m.value),
            ]),
    );
    final mayores = _Tarjeta(
      'Gastos más grandes',
      grandes.isEmpty
          ? const Vacio('Sin gastos este mes.')
          : Column(
              children: [for (final g in grandes.take(5)) FilaGasto(e, g)],
            ),
    );

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        SelectorPeriodo(
          periodo: _periodo,
          cierre: e.diaCierre,
          alCambiar: (Periodo p) => setState(() => _periodo = p),
        ),
        const SizedBox(height: 16),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Cifra('Total del mes', pesos(suma), _comparar(suma, previo)),
              const SizedBox(width: 16),
              _Cifra(
                'Te corresponde a ti',
                pesos(consumo[e.yo] ?? 0),
                suma == 0
                    ? ''
                    : '${((consumo[e.yo] ?? 0) * 100 / suma).round()}% del total',
              ),
              const SizedBox(width: 16),
              _Cifra(
                'Gastos anotados',
                '${gastos.length}',
                gastos.isEmpty
                    ? ''
                    : 'Promedio ${pesos((suma / gastos.length).round())}',
              ),
              if (c.extra != null) ...[
                const SizedBox(width: 16),
                _Cifra(
                  'Por cobrar de ${c.nombreExtra}',
                  pesos(consumo[claveExtra] ?? 0),
                  'Le pagan a ${c.nombreDe(c.extra!.cobraId)}',
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        tendencia,
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                children: [personas, const SizedBox(height: 16), pagos],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(child: mayores),
          ],
        ),
      ],
    );
  }

  static String _comparar(int hoy, int antes) {
    if (antes == 0) return '';
    final d = hoy - antes;
    if (d == 0) return 'Igual que el mes anterior';
    return '${pesos(d.abs())} ${d > 0 ? 'más' : 'menos'} que el mes anterior';
  }
}

class _Cifra extends StatelessWidget {
  const _Cifra(this.titulo, this.valor, this.nota);
  final String titulo, valor, nota;
  @override
  Widget build(BuildContext context) => Expanded(
    child: Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titulo, style: const TextStyle(fontSize: 14)),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                valor,
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              nota,
              style: TextStyle(
                fontSize: 13,
                color: ColoresGrafico(context).tinta,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta(this.titulo, this.contenido, {this.ayuda});
  final String titulo;
  final Widget contenido;
  final String? ayuda;
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(titulo, style: Theme.of(context).textTheme.titleMedium),
          if (ayuda != null)
            Text(
              ayuda!,
              style: TextStyle(
                fontSize: 13,
                color: ColoresGrafico(context).tinta,
              ),
            ),
          const SizedBox(height: 14),
          contenido,
        ],
      ),
    ),
  );
}
