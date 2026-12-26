import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../dominio/modelos.dart';
import '../estado.dart';
import 'conexion.dart';
import 'comunes.dart';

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

  Future<void> _editarExtra(BuildContext context) async {
    final x = await showDialog<PersonaExtra>(
      context: context,
      builder: (_) => _DialogoExtra(estado.config!),
    );
    if (x != null) await estado.guardarConfig(extra: x);
  }

  Future<void> _exportar(BuildContext context) async {
    final aviso = ScaffoldMessenger.of(context);
    try {
      final descargas = Platform.isWindows
          ? await getDownloadsDirectory()
          : null;
      final dir = (descargas ?? await getTemporaryDirectory()).path;
      final csv = File(p.join(dir, 'gastos.csv'));
      final json = File(p.join(dir, 'gastos.json'));
      await csv.writeAsString(estado.respaldoCsv());
      await json.writeAsString(estado.respaldoJson());
      if (descargas != null) {
        aviso.showSnackBar(
          SnackBar(content: Text('Respaldo guardado en $dir')),
        );
        return;
      }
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
        body: Angosto(
          child: ListView(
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
                child: ListTile(
                  leading: const Icon(Icons.restaurant),
                  title: Text(c.extra?.nombre ?? 'Agregar persona extra'),
                  subtitle: Text(
                    c.extra == null
                        ? 'Alguien que almuerza aquí, pero no divide los gastos'
                        : c.extra!.activa
                        ? '${c.extra!.porcentaje}% del almuerzo. '
                              'Cobra ${c.nombreDe(c.extra!.cobraId)}'
                        : 'Desactivada',
                  ),
                  trailing: const Icon(Icons.edit),
                  onTap: () => _editarExtra(context),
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
        ),
      );
    },
  );
}

class _DialogoExtra extends StatefulWidget {
  const _DialogoExtra(this.config);
  final Config config;
  @override
  State<_DialogoExtra> createState() => _DialogoExtraState();
}

class _DialogoExtraState extends State<_DialogoExtra> {
  late final _x = widget.config.extra;
  late final _nombre = TextEditingController(text: _x?.nombre ?? '');
  late final _porcentaje = TextEditingController(
    text: '${_x?.porcentaje ?? 20}',
  );
  late String? _cobra = _x?.cobraId;
  late bool _activa = _x?.activa ?? true;
  String? _falta;

  @override
  void dispose() {
    _nombre.dispose();
    _porcentaje.dispose();
    super.dispose();
  }

  void _listo() {
    final n = _nombre.text.trim();
    final p = int.tryParse(_porcentaje.text) ?? 0;
    final falta = n.isEmpty
        ? 'Falta el nombre'
        : _cobra == null
        ? 'Falta elegir quién cobra'
        : p < 1 || p > 99
        ? 'El porcentaje va de 1 a 99'
        : null;
    if (falta != null) return setState(() => _falta = falta);
    Navigator.pop(
      context,
      PersonaExtra(nombre: n, cobraId: _cobra!, porcentaje: p, activa: _activa),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Persona extra'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _nombre,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Nombre'),
        ),
        const SizedBox(height: 14),
        DropdownButtonFormField<String>(
          initialValue: _cobra,
          isExpanded: true,
          decoration: const InputDecoration(labelText: '¿A quién le pagan?'),
          items: [
            for (final p in widget.config.personas)
              DropdownMenuItem(value: p.id, child: Text(p.nombre)),
          ],
          onChanged: (v) => _cobra = v,
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _porcentaje,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Su parte del almuerzo',
            suffixText: '%',
          ),
        ),
        if (_x != null)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Mostrar al agregar gastos'),
            value: _activa,
            onChanged: (v) => setState(() => _activa = v),
          ),
        if (_falta != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              _falta!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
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
