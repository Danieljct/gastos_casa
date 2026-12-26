import 'package:flutter/material.dart';

import '../estado.dart';
import '../formato.dart';
import 'comunes.dart';

class Historial extends StatefulWidget {
  const Historial(this.estado, {super.key});
  final AppEstado estado;
  @override
  State<Historial> createState() => _HistorialState();
}

class _HistorialState extends State<Historial> {
  late var _periodo = widget.estado.periodoActual;
  static const _extra = '@extra';
  String? _persona, _medio;

  Widget _filtro(
    String nombre,
    String? valor,
    Map<String?, String> opciones,
    ValueChanged<String?> alElegir,
  ) => DropdownButtonFormField<String?>(
    // La clave lo reconstruye si cambian las opciones desde otro celular.
    key: ValueKey((nombre, valor, opciones.length)),
    initialValue: valor,
    isExpanded: true,
    decoration: InputDecoration(labelText: nombre),
    items: [
      for (final o in opciones.entries)
        DropdownMenuItem(
          value: o.key,
          child: Text(o.value, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: alElegir,
  );

  @override
  Widget build(BuildContext context) {
    final e = widget.estado;
    final c = e.config!;
    final lista = [
      for (final g in e.delPeriodo(_periodo))
        if ((_persona == null ||
                (_persona == _extra
                    ? g.extra != null
                    : g.participantes.contains(_persona) &&
                          !(g.extra?.esTodo ?? false))) &&
            (_medio == null || g.medioId == _medio))
          g,
    ];
    return RefreshIndicator(
      onRefresh: e.sincronizar,
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          SelectorPeriodo(
            periodo: _periodo,
            cierre: e.diaCierre,
            alCambiar: (p) => setState(() => _periodo = p),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Column(
              children: [
                _filtro('Para quién', _persona, {
                  null: 'Cualquiera',
                  for (final p in c.personas) p.id: p.nombre,
                  if (c.extra != null) _extra: c.nombreExtra,
                }, (v) => setState(() => _persona = v)),
                const SizedBox(height: 12),
                _filtro('Pagado con', _medio, {
                  null: 'Cualquiera',
                  for (final m in c.medios) m.id: c.describirMedio(m.id),
                }, (v) => setState(() => _medio = v)),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Total: ${pesos(lista.fold(0, (a, g) => a + g.monto))}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ],
            ),
          ),
          if (lista.isEmpty) const Vacio('No hay gastos aquí.'),
          for (final g in lista) FilaGasto(e, g),
        ],
      ),
    );
  }
}
