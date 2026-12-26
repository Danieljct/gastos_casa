import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../dominio/modelos.dart';
import '../estado.dart';
import '../formato.dart';

/// Agregar o editar un gasto, en una sola pantalla.
class FormularioGasto extends StatefulWidget {
  const FormularioGasto({
    required this.config,
    required this.yo,
    required this.alGuardar,
    this.ultimoMedio,
    this.anterior,
    super.key,
  });
  final Config config;
  final String yo;
  final String? ultimoMedio;
  final Gasto? anterior;
  final Future<void> Function(Borrador) alGuardar;
  @override
  State<FormularioGasto> createState() => _FormularioGastoState();
}

class _FormularioGastoState extends State<FormularioGasto> {
  late final Gasto? _g = widget.anterior;
  late final _monto = TextEditingController(
    text: _g == null ? '' : miles(_g.monto),
  );
  late final _descripcion = TextEditingController(text: _g?.descripcion ?? '');
  late String _pagador;
  String? _medio;

  static const _soloExtra = '@extra';

  /// Nulo = para todos.
  late String? _para = _g?.extra?.esTodo ?? false
      ? _soloExtra
      : _g == null || _g.comun
      ? null
      : _g.participantes.first;
  late bool _almuerzo = _g?.extra != null && !_g!.extra!.esTodo;

  bool get _hayExtra =>
      (widget.config.extra?.activa ?? false) || _g?.extra != null;

  /// Al editar se respeta el porcentaje que ya tenía el gasto.
  int get _porcentaje {
    final previo = _g?.extra;
    return previo != null && !previo.esTodo
        ? previo.porcentaje
        : widget.config.extra?.porcentaje ?? 20;
  }

  ParteExtra? get _parteExtra {
    final todo = _para == _soloExtra;
    if (!_hayExtra || !(todo || (_para == null && _almuerzo))) return null;
    return ParteExtra(
      cobraId: _g?.extra?.cobraId ?? widget.config.extra!.cobraId,
      porcentaje: todo ? 100 : _porcentaje,
    );
  }

  late DateTime _fecha = _g?.fecha ?? DateUtils.dateOnly(DateTime.now());
  Uint8List? _foto;
  late bool _boletaAnterior = _g?.boleta != null;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    final m = widget.config.medio(_g?.medioId ?? widget.ultimoMedio ?? '');
    if (m != null && (m.activo || _g != null)) {
      _pagador = m.duenoId;
      _medio = m.id;
    } else {
      _pagador = widget.yo;
      _medio = _mediosDe(_pagador).firstOrNull?.id;
    }
  }

  @override
  void dispose() {
    _monto.dispose();
    _descripcion.dispose();
    super.dispose();
  }

  List<MedioPago> _mediosDe(String persona) => [
    for (final m in widget.config.medios)
      if (m.duenoId == persona && (m.activo || m.id == _g?.medioId)) m,
  ];

  int get _valor => int.tryParse(_monto.text.replaceAll('.', '')) ?? 0;

  void _elegirPagador(String id) => setState(() {
    final tipo = widget.config.medio(_medio ?? '')?.tipo;
    _pagador = id;
    final suyos = _mediosDe(id);
    _medio =
        (suyos.where((m) => m.tipo == tipo).firstOrNull ?? suyos.firstOrNull)
            ?.id;
  });

  Future<void> _elegirFecha() async {
    final hoy = DateTime.now();
    final f = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: DateTime(hoy.year - 3),
      lastDate: _fecha.isAfter(hoy) ? _fecha : hoy,
    );
    if (f != null) setState(() => _fecha = f);
  }

  Future<void> _tomarFoto(ImageSource origen) async {
    try {
      final x = await ImagePicker().pickImage(
        source: origen,
        maxWidth: 1600,
        maxHeight: 2400,
        imageQuality: 75,
        requestFullMetadata: false,
      );
      if (x == null) return;
      final datos = await x.readAsBytes();
      if (mounted) setState(() => _foto = datos);
    } on PlatformException {
      if (mounted) _avisar('No se pudo abrir la cámara o la galería');
    }
  }

  void _avisar(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _guardar() async {
    if (_valor <= 0) return _avisar('Falta escribir cuánto costó');
    if (_medio == null) return _avisar('Falta elegir con qué se pagó');
    setState(() => _guardando = true);
    final extra = _parteExtra;
    try {
      await widget.alGuardar(
        Borrador(
          monto: _valor,
          medioId: _medio!,
          comun: _para == null,
          extra: extra,
          participantes: _para == _soloExtra
              ? [extra!.cobraId]
              : _para != null
              ? [_para!]
              : _g != null && _g.comun
              ? _g.participantes
              : [for (final p in widget.config.personas) p.id],
          fecha: _fecha,
          descripcion: _descripcion.text.trim(),
          fotoNueva: _foto,
          conservarBoleta: _boletaAnterior,
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() => _guardando = false);
        _avisar('No se pudo guardar. Intenta de nuevo.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.config;
    final conBoleta = _foto != null || _boletaAnterior;
    return Scaffold(
      appBar: AppBar(
        title: Text(_g == null ? 'Agregar gasto' : 'Editar gasto'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          const _Titulo('¿Cuánto costó?'),
          TextField(
            key: const Key('monto'),
            controller: _monto,
            autofocus: _g == null,
            keyboardType: TextInputType.number,
            inputFormatters: [FormatoMonto()],
            style: const TextStyle(fontSize: 38, fontWeight: FontWeight.bold),
            decoration: const InputDecoration(prefixText: r'$ ', hintText: '0'),
          ),
          const _Titulo('¿Quién pagó?'),
          _Opciones(
            valor: _pagador,
            opciones: {for (final p in c.personas) p.id: p.nombre},
            alElegir: _elegirPagador,
          ),
          const _Titulo('¿Con qué?'),
          _Opciones(
            valor: _medio,
            opciones: {for (final m in _mediosDe(_pagador)) m.id: m.nombre},
            alElegir: (m) => setState(() => _medio = m),
          ),
          const _Titulo('¿Para quién es?'),
          _Opciones(
            valor: _para,
            opciones: {
              null: 'Para todos',
              for (final p in c.personas) p.id: 'Solo ${p.nombre}',
              if (_hayExtra) _soloExtra: 'Solo ${c.nombreExtra}',
            },
            alElegir: (p) => setState(() => _para = p),
          ),
          if (_hayExtra && _para == null)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Es comida para el almuerzo',
                style: TextStyle(fontSize: 18),
              ),
              subtitle: Text('$_porcentaje% es de ${c.nombreExtra}'),
              value: _almuerzo,
              onChanged: (v) => setState(() => _almuerzo = v),
            ),
          const _Titulo('Si quieres, agrega'),
          TextField(
            controller: _descripcion,
            textCapitalization: TextCapitalization.sentences,
            maxLength: 80,
            decoration: const InputDecoration(
              labelText: '¿Qué se compró?',
              counterText: '',
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _elegirFecha,
            icon: const Icon(Icons.calendar_today),
            label: Text('Fecha: ${fechaAmable(_fecha)}'),
          ),
          const SizedBox(height: 12),
          if (conBoleta)
            Row(
              children: [
                if (_foto != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(
                      _foto!,
                      height: 90,
                      width: 70,
                      fit: BoxFit.cover,
                    ),
                  )
                else
                  const Icon(Icons.receipt_long, size: 40),
                const SizedBox(width: 14),
                const Expanded(
                  child: Text(
                    'Boleta agregada',
                    style: TextStyle(fontSize: 17),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _foto = null;
                    _boletaAnterior = false;
                  }),
                  child: const Text('Quitar'),
                ),
              ],
            )
          else ...[
            OutlinedButton.icon(
              onPressed: () => _tomarFoto(ImageSource.camera),
              icon: const Icon(Icons.photo_camera),
              label: const Text('Foto de la boleta'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => _tomarFoto(ImageSource.gallery),
              icon: const Icon(Icons.photo_library),
              label: const Text('Elegir de la galería'),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: Padding(
          // Se mantiene visible sobre el teclado.
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: FilledButton(
            onPressed: _guardando ? null : _guardar,
            child: Text(_guardando ? 'Guardando…' : 'Guardar'),
          ),
        ),
      ),
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto);
  final String texto;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 8),
    child: Text(
      texto,
      style: Theme.of(
        context,
      ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
    ),
  );
}

class _Opciones<T> extends StatelessWidget {
  const _Opciones({
    required this.valor,
    required this.opciones,
    required this.alElegir,
  });
  final T valor;
  final Map<T, String> opciones;
  final ValueChanged<T> alElegir;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 10,
    runSpacing: 4,
    children: [
      for (final o in opciones.entries)
        ChoiceChip(
          label: Text(o.value),
          labelStyle: const TextStyle(fontSize: 18),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          selected: o.key == valor,
          onSelected: (_) => alElegir(o.key),
        ),
    ],
  );
}
