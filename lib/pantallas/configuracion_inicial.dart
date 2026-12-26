import 'package:flutter/material.dart';

import '../estado.dart';
import 'conexion.dart';
import 'comunes.dart';

/// Primera vez: conectar, nombrar a las personas (solo el primer celular)
/// y elegir quién usa este teléfono.
class ConfiguracionInicial extends StatefulWidget {
  const ConfiguracionInicial(this.estado, {super.key});
  final AppEstado estado;
  @override
  State<ConfiguracionInicial> createState() => _ConfiguracionInicialState();
}

class _ConfiguracionInicialState extends State<ConfiguracionInicial> {
  final _nombres = List.generate(3, (_) => TextEditingController());

  @override
  void dispose() {
    for (final c in _nombres) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.estado;
    final (titulo, ayuda, cuerpo) = switch (e) {
      _ when e.ftp == null => (
        'Conectar al módem',
        'Conéctate al wifi de la casa y escribe la clave del FTP. '
            'Solo se hace una vez en cada celular.',
        <Widget>[FormularioConexion(e)],
      ),
      _ when e.config == null => (
        '¿Quiénes comparten los gastos?',
        'Escribe los tres nombres. Los otros celulares los verán solos.',
        <Widget>[
          for (final (i, c) in _nombres.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: TextField(
                controller: c,
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(labelText: 'Persona ${i + 1}'),
              ),
            ),
          FilledButton(
            onPressed: _nombres.every((c) => c.text.trim().isNotEmpty)
                ? () => e.crearConfig([for (final c in _nombres) c.text])
                : null,
            child: const Text('Continuar'),
          ),
        ],
      ),
      _ => (
        '¿Quién usa este celular?',
        'Así la app sabe quién anotó cada gasto.',
        <Widget>[
          for (final p in e.config!.personas)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: FilledButton.tonal(
                onPressed: () => e.elegirYo(p.id),
                child: Text(p.nombre),
              ),
            ),
        ],
      ),
    };
    return Scaffold(
      body: SafeArea(
        child: Angosto(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const SizedBox(height: 24),
              Text(titulo, style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 10),
              Text(ayuda, style: Theme.of(context).textTheme.bodyLarge),
              const SizedBox(height: 28),
              ...cuerpo,
            ],
          ),
        ),
      ),
    );
  }
}
