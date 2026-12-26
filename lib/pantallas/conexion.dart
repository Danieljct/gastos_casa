import 'package:flutter/material.dart';

import '../datos/almacen_remoto.dart';
import '../estado.dart';

/// Datos del FTP; se guardan solo si la conexión funciona.
class FormularioConexion extends StatefulWidget {
  const FormularioConexion(this.estado, {this.alConectar, super.key});
  final AppEstado estado;
  final VoidCallback? alConectar;
  @override
  State<FormularioConexion> createState() => _FormularioConexionState();
}

class _FormularioConexionState extends State<FormularioConexion> {
  late final _host = TextEditingController(
    text: widget.estado.ftp?.host ?? '192.168.1.1',
  );
  late final _usuario = TextEditingController(
    text: widget.estado.ftp?.usuario ?? 'admin',
  );
  final _clave = TextEditingController();
  bool _ocupado = false, _ver = false;
  String? _error;

  @override
  void dispose() {
    _host.dispose();
    _usuario.dispose();
    _clave.dispose();
    super.dispose();
  }

  Future<void> _conectar() async {
    setState(() {
      _ocupado = true;
      _error = null;
    });
    try {
      await widget.estado.conectar(
        DatosFtp(
          host: _host.text.trim(),
          usuario: _usuario.text.trim(),
          clave: _clave.text,
        ),
      );
      widget.alConectar?.call();
    } catch (e) {
      _error = AppEstado.explicar(e);
    }
    if (mounted) setState(() => _ocupado = false);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: _host,
        keyboardType: TextInputType.url,
        decoration: const InputDecoration(labelText: 'Dirección del módem'),
      ),
      const SizedBox(height: 14),
      TextField(
        controller: _usuario,
        autocorrect: false,
        decoration: const InputDecoration(labelText: 'Usuario FTP'),
      ),
      const SizedBox(height: 14),
      TextField(
        controller: _clave,
        obscureText: !_ver,
        autocorrect: false,
        enableSuggestions: false,
        decoration: InputDecoration(
          labelText: 'Clave FTP',
          suffixIcon: IconButton(
            tooltip: _ver ? 'Ocultar clave' : 'Ver clave',
            icon: Icon(_ver ? Icons.visibility_off : Icons.visibility),
            onPressed: () => setState(() => _ver = !_ver),
          ),
        ),
      ),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Text(
            _error!,
            style: TextStyle(
              color: Theme.of(context).colorScheme.error,
              fontSize: 17,
            ),
          ),
        ),
      const SizedBox(height: 20),
      FilledButton(
        onPressed: _ocupado ? null : _conectar,
        child: Text(_ocupado ? 'Conectando…' : 'Conectar'),
      ),
    ],
  );
}
