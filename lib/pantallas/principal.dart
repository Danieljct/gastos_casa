import 'package:flutter/material.dart';

import '../estado.dart';
import '../formato.dart';
import 'ajustes.dart';
import 'comunes.dart';
import 'cuentas.dart';
import 'formulario_gasto.dart';
import 'historial.dart';

class Principal extends StatefulWidget {
  const Principal(this.estado, {super.key});
  final AppEstado estado;
  @override
  State<Principal> createState() => _PrincipalState();
}

class _PrincipalState extends State<Principal> {
  int _i = 0;
  @override
  Widget build(BuildContext context) {
    final e = widget.estado;
    return Scaffold(
      body: SafeArea(
        child: switch (_i) {
          0 => Inicio(e),
          1 => Historial(e),
          _ => Cuentas(e),
        },
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _i,
        onDestinationSelected: (i) => setState(() => _i = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'Inicio'),
          NavigationDestination(icon: Icon(Icons.history), label: 'Historial'),
          NavigationDestination(icon: Icon(Icons.payments), label: 'Cuentas'),
        ],
      ),
    );
  }
}

class Inicio extends StatelessWidget {
  const Inicio(this.estado, {super.key});
  final AppEstado estado;

  void _agregar(BuildContext context) {
    final aviso = ScaffoldMessenger.of(context);
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (ruta) => FormularioGasto(
          config: estado.config!,
          yo: estado.yo!,
          ultimoMedio: estado.ultimoMedio,
          alGuardar: (b) async {
            final nav = Navigator.of(ruta);
            final g = await estado.guardarGasto(b);
            nav.pop();
            aviso.showSnackBar(
              SnackBar(
                duration: const Duration(seconds: 6),
                persist: false,
                content: Text('Listo, gasto de ${pesos(g.monto)} guardado'),
                action: SnackBarAction(
                  label: 'Deshacer',
                  onPressed: () => estado.borrarGasto(g),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = estado.periodoActual;
    final delMes = estado.delPeriodo(p);
    final total = delMes.fold(0, (a, g) => a + g.monto);
    return RefreshIndicator(
      onRefresh: estado.sincronizar,
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Hola, ${estado.config!.nombreDe(estado.yo!)}',
                        style: t.headlineSmall,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Ajustes',
                      iconSize: 30,
                      icon: const Icon(Icons.settings),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => Ajustes(estado),
                        ),
                      ),
                    ),
                  ],
                ),
                EstadoSync(estado),
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(92),
                    textStyle: const TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onPressed: () => _agregar(context),
                  icon: const Icon(Icons.add, size: 36),
                  label: const Text('Agregar gasto'),
                ),
                const SizedBox(height: 22),
                Text('Gastos de ${nombrePeriodo(p)}', style: t.titleMedium),
                Text(
                  pesos(total),
                  style: t.displaySmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                Text(rangoPeriodo(p, estado.diaCierre)),
                const Divider(height: 36),
                Text('Últimos gastos', style: t.titleLarge),
              ],
            ),
          ),
          if (estado.gastos.isEmpty)
            const Vacio(
              'Aún no hay gastos. Toca "Agregar gasto" para empezar.',
            ),
          for (final g in estado.gastos.take(8)) FilaGasto(estado, g),
        ],
      ),
    );
  }
}

class EstadoSync extends StatelessWidget {
  const EstadoSync(this.estado, {super.key});
  final AppEstado estado;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final n = estado.pendientes;
    final espera = n == 1 ? '1 cambio por enviar' : '$n cambios por enviar';
    final (icono, texto, color) = estado.sincronizando
        ? (Icons.sync, 'Actualizando…', c.onSurfaceVariant)
        : estado.error != null
        ? (
            Icons.cloud_off,
            '${estado.error}${n > 0 ? '\n$espera. Se guardaron en este celular.' : ''}',
            c.error,
          )
        : n > 0
        ? (Icons.schedule, espera, c.onSurfaceVariant)
        : (Icons.check_circle, 'Todo guardado', c.primary);
    return Row(
      children: [
        Icon(icono, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(texto, style: TextStyle(color: color, fontSize: 16)),
        ),
      ],
    );
  }
}
