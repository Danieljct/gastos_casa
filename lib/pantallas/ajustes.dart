import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../dominio/modelos.dart';
import '../estado.dart';
import 'conexion.dart';

class Ajustes extends StatelessWidget {
  const Ajustes(this.estado, {super.key});
  final AppEstado estado;

  Future<String?> _pedirTexto(
    BuildContext context,
    String titulo, [
    String inicial = '',
  ]) => showDialog<String>(
    context: context,
    builder: (_) => _DialogoTexto(titulo, inicial),
  );

  Future<void> _nuevoMedio(BuildContext context, Persona de) async {
    final tipo = await showDialog<TipoMedio>(
      context: context,
      builder: (d) => SimpleDialog(
        title: Text('Agregar a ${de.nombre}'),
        children: [
          for (final t in TipoMedio.values)
            SimpleDialogOption(
              padding: const EdgeInsets.all(18),
              onPressed: () => Navigator.pop(d, t),
              child: Text(t.etiqueta, style: const TextStyle(fontSize: 18)),
            ),
        ],
      ),
    );
    if (tipo == null || !context.mounted) return;
    final nombre = await _pedirTexto(context, 'Nombre', tipo.etiqueta);
    if (nombre == null) return;
    await estado.guardarConfig(
      medios: [
        ...estado.config!.medios,
        MedioPago(
          id: estado.nuevoId(),
          nombre: nombre,
          duenoId: de.id,
          tipo: tipo,
        ),
      ],
    );
  }

  Future<void> _cambiarMedio(MedioPago nuevo) => estado.guardarConfig(
    medios: [
      for (final m in estado.config!.medios) m.id == nuevo.id ? nuevo : m,
    ],
  );

  Future<void> _exportar(BuildContext context) async {
    final aviso = ScaffoldMessenger.of(context);
    try {
      final dir = (await getTemporaryDirectory()).path;
      final csv = File(p.join(dir, 'gastos.csv'));
      final json = File(p.join(dir, 'gastos.json'));
      await csv.writeAsString(estado.respaldoCsv());
      await json.writeAsString(estado.respaldoJson());
      await SharePlus.instance.share(
        ShareParams(files: [XFile(csv.path), XFile(json.path)]),
      );
    } catch (_) {
      aviso.showSnackBar(
        const SnackBar(content: Text('No se pudo crear el respaldo')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: estado,
    builder: (context, _) {
      final c = estado.config!;
      final t = Theme.of(context).textTheme;
      return Scaffold(
        appBar: AppBar(title: const Text('Ajustes')),
        body: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            for (final persona in c.personas)
              Card(
                child: Column(
                  children: [
                    ListTile(
                      title: Text(persona.nombre, style: t.titleLarge),
                      trailing: IconButton(
                        tooltip: 'Cambiar nombre',
                        icon: const Icon(Icons.edit),
                        onPressed: () async {
                          final n = await _pedirTexto(
                            context,
                            'Nombre',
                            persona.nombre,
                          );
                          if (n == null) return;
                          await estado.guardarConfig(
                            personas: [
                              for (final x in estado.config!.personas)
                                x.id == persona.id
                                    ? Persona(id: x.id, nombre: n)
                                    : x,
                            ],
                          );
                        },
                      ),
                    ),
                    for (final m in c.medios.where(
                      (m) => m.duenoId == persona.id,
                    ))
                      SwitchListTile(
                        title: Text(m.nombre),
                        subtitle: m.nombre == m.tipo.etiqueta
                            ? null
                            : Text(m.tipo.etiqueta),
                        secondary: IconButton(
                          tooltip: 'Cambiar nombre',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () async {
                            final n = await _pedirTexto(
                              context,
                              'Nombre',
                              m.nombre,
                            );
                            if (n != null) {
                              await _cambiarMedio(m.copia(nombre: n));
                            }
                          },
                        ),
                        value: m.activo,
                        onChanged: (v) => _cambiarMedio(m.copia(activo: v)),
                      ),
                    TextButton.icon(
                      onPressed: () => _nuevoMedio(context, persona),
                      icon: const Icon(Icons.add),
                      label: const Text('Agregar otra tarjeta o medio'),
                    ),
                  ],
                ),
              ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: DropdownButtonFormField<int>(
                  key: ValueKey(c.diaCierre),
                  initialValue: c.diaCierre,
                  decoration: const InputDecoration(
                    labelText: 'Día de cierre del mes',
                    helperText: 'Cambia también las cuentas de meses pasados',
                    helperMaxLines: 2,
                  ),
                  items: [
                    for (var d = 1; d <= 28; d++)
                      DropdownMenuItem(value: d, child: Text('$d')),
                  ],
                  onChanged: (d) => estado.guardarConfig(diaCierre: d),
                ),
              ),
            ),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.router),
                    title: const Text('Conexión al módem'),
                    subtitle: Text(estado.ftp!.host),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (ruta) => Scaffold(
                          appBar: AppBar(title: const Text('Conexión')),
                          body: SingleChildScrollView(
                            padding: const EdgeInsets.all(20),
                            child: FormularioConexion(
                              estado,
                              alConectar: () => Navigator.pop(ruta),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.save_alt),
                    title: const Text('Exportar respaldo'),
                    subtitle: const Text('Para Excel, sin las fotos'),
                    onTap: () => _exportar(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _DialogoTexto extends StatefulWidget {
  const _DialogoTexto(this.titulo, this.inicial);
  final String titulo;
  final String inicial;
  @override
  State<_DialogoTexto> createState() => _DialogoTextoState();
}

class _DialogoTextoState extends State<_DialogoTexto> {
  late final _c = TextEditingController(text: widget.inicial);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _listo() {
    final v = _c.text.trim();
    if (v.isNotEmpty) Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.titulo),
    content: TextField(
      controller: _c,
      autofocus: true,
      textCapitalization: TextCapitalization.sentences,
      onSubmitted: (_) => _listo(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      TextButton(onPressed: _listo, child: const Text('Guardar')),
    ],
  );
}
