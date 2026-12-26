import 'package:flutter/material.dart';

import '../dominio/modelos.dart';
import '../dominio/periodo.dart';
import '../estado.dart';
import '../formato.dart';
import 'detalle_gasto.dart';

class FilaGasto extends StatelessWidget {
  const FilaGasto(this.estado, this.gasto, {this.parte, super.key});
  final AppEstado estado;
  final Gasto gasto;

  /// Si se indica, se muestra lo que le toca a una persona.
  final int? parte;

  @override
  Widget build(BuildContext context) {
    final c = estado.config!;
    final para = c.describirPara(gasto);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      title: Text(
        gasto.descripcion.isEmpty ? 'Gasto' : gasto.descripcion,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '${fechaAmable(gasto.fecha)} · $para\n${c.describirMedio(gasto.medioId)}',
        style: const TextStyle(fontSize: 15),
      ),
      isThreeLine: true,
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            pesos(parte ?? gasto.monto),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          if (parte != null && parte != gasto.monto)
            Text('de ${pesos(gasto.monto)}')
          else if (gasto.boleta != null)
            const Icon(
              Icons.receipt_long,
              size: 18,
              semanticLabel: 'Con boleta',
            ),
        ],
      ),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => DetalleGasto(estado, gasto.id)),
      ),
    );
  }
}

class SelectorPeriodo extends StatelessWidget {
  const SelectorPeriodo({
    required this.periodo,
    required this.cierre,
    required this.alCambiar,
    super.key,
  });
  final Periodo periodo;
  final int cierre;
  final ValueChanged<Periodo> alCambiar;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton(
        tooltip: 'Mes anterior',
        iconSize: 34,
        onPressed: () => alCambiar(periodo.mover(-1)),
        icon: const Icon(Icons.chevron_left),
      ),
      Expanded(
        child: Column(
          children: [
            Text(
              nombrePeriodo(periodo),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(rangoPeriodo(periodo, cierre), textAlign: TextAlign.center),
          ],
        ),
      ),
      IconButton(
        tooltip: 'Mes siguiente',
        iconSize: 34,
        onPressed: () => alCambiar(periodo.mover(1)),
        icon: const Icon(Icons.chevron_right),
      ),
    ],
  );
}

/// Evita que el contenido pensado para celular se estire en el PC.
class Angosto extends StatelessWidget {
  const Angosto({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: child,
    ),
  );
}

class Vacio extends StatelessWidget {
  const Vacio(this.texto, {super.key});
  final String texto;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(40),
    child: Text(
      texto,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodyLarge,
    ),
  );
}
