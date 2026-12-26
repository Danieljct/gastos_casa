import 'dart:io';

import 'package:flutter/material.dart';

import '../dominio/reparto.dart';
import '../estado.dart';
import '../formato.dart';
import 'formulario_gasto.dart';
import 'comunes.dart';

class DetalleGasto extends StatelessWidget {
  const DetalleGasto(this.estado, this.id, {super.key});
  final AppEstado estado;
  final String id;

  Future<void> _borrar(BuildContext context) async {
    final nav = Navigator.of(context);
    final si = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('¿Borrar este gasto?'),
        content: const Text('Se borrará en los celulares de todos.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Sí, borrar'),
          ),
        ],
      ),
    );
    final g = estado.gastos.where((g) => g.id == id).firstOrNull;
    if (si != true || g == null) return;
    nav.pop();
    await estado.borrarGasto(g);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: estado,
    builder: (context, _) {
      final g = estado.gastos.where((g) => g.id == id).firstOrNull;
      if (g == null) {
        return Scaffold(
          appBar: AppBar(),
          body: const Center(child: Text('Este gasto fue borrado')),
        );
      }
      final c = estado.config!;
      final t = Theme.of(context).textTheme;
      Widget dato(String a, String b) => ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(a),
        subtitle: Text(b, style: t.titleMedium),
      );
      return Scaffold(
        appBar: AppBar(title: const Text('Gasto')),
        body: Angosto(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                pesos(g.monto),
                style: t.displaySmall?.copyWith(fontWeight: FontWeight.bold),
              ),
              if (g.descripcion.isNotEmpty)
                Text(g.descripcion, style: t.titleLarge),
              dato('Fecha', fechaAmable(g.fecha)),
              dato('Se pagó con', c.describirMedio(g.medioId)),
              dato(
                'Le toca a',
                [
                  for (final p in repartir(g).entries)
                    '${c.nombreDe(p.key)}: ${pesos(p.value)}',
                ].join('\n'),
              ),
              if (g.extra != null)
                dato(
                  'Parte de ${c.nombreExtra}',
                  '${pesos(parteExtra(g))}, la cobra ${c.nombreDe(g.extra!.cobraId)}',
                ),
              dato(
                'Lo anotó',
                g.editorId == g.autorId
                    ? c.nombreDe(g.autorId)
                    : '${c.nombreDe(g.autorId)} (editado por ${c.nombreDe(g.editorId)})',
              ),
              if (g.boleta != null) ...[
                const SizedBox(height: 8),
                FotoBoleta(estado, g.boleta!, key: ValueKey(g.boleta)),
              ],
              const SizedBox(height: 24),
              FilledButton.tonalIcon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (ruta) => FormularioGasto(
                      config: c,
                      yo: estado.yo!,
                      anterior: g,
                      alGuardar: (b) async {
                        final nav = Navigator.of(ruta);
                        await estado.guardarGasto(b, anterior: g);
                        nav.pop();
                      },
                    ),
                  ),
                ),
                icon: const Icon(Icons.edit),
                label: const Text('Editar'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => _borrar(context),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Borrar'),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class FotoBoleta extends StatefulWidget {
  const FotoBoleta(this.estado, this.nombre, {super.key});
  final AppEstado estado;
  final String nombre;
  @override
  State<FotoBoleta> createState() => _FotoBoletaState();
}

class _FotoBoletaState extends State<FotoBoleta> {
  late Future<File> _foto = widget.estado.abrirBoleta(widget.nombre);

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _foto,
    builder: (context, r) {
      if (r.hasError) {
        return OutlinedButton.icon(
          onPressed: () => setState(() {
            _foto = widget.estado.abrirBoleta(widget.nombre);
          }),
          icon: const Icon(Icons.refresh),
          label: const Text('No se pudo abrir la boleta. Reintentar'),
        );
      }
      if (!r.hasData) return const Center(child: CircularProgressIndicator());
      return Semantics(
        button: true,
        label: 'Ver boleta en grande',
        child: GestureDetector(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                appBar: AppBar(title: const Text('Boleta')),
                body: InteractiveViewer(
                  maxScale: 6,
                  child: Center(child: Image.file(r.data!)),
                ),
              ),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(r.data!, height: 260, fit: BoxFit.cover),
          ),
        ),
      );
    },
  );
}
