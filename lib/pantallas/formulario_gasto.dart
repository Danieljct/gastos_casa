import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../dominio/modelos.dart';
import '../estado.dart';
import '../formato.dart';
import 'comunes.dart';

enum _Extra { nada, almuerzo, unidades }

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
  late _Extra _modo = switch (_g?.extra) {
    null || ParteExtra(esTodo: true) => _Extra.nada,
    ParteExtra(porUnidades: true) => _Extra.unidades,
    _ => _Extra.almuerzo,
  };
  late final _total = TextEditingController(
    text: _g?.extra?.porUnidades ?? false ? '${_g!.extra!.de}' : '',
  );
  late final _suyas = TextEditingController(
    text: _g?.extra?.porUnidades ?? false ? '${_g!.extra!.parte}' : '',
  );

  bool get _hayExtra =>
      (widget.config.extra?.activa ?? false) || _g?.extra != null;

  /// Al editar se respeta el porcentaje que ya tenía el gasto.
  int get _porcentaje {
    final previo = _g?.extra;
    return previo != null && !previo.esTodo && !previo.porUnidades
        ? previo.parte
        : widget.config.extra?.porcentaje ?? 20;
  }

  bool get _faltanUnidades {
    if (_para != null || _modo != _Extra.unidades) return false;
    final de = int.tryParse(_total.text) ?? 0;
    final parte = int.tryParse(_suyas.text) ?? 0;
    return parte < 1 || parte >= de;
  }

  ParteExtra? get _parteExtra {
    if (!_hayExtra || _faltanUnidades) return null;
    final cobra = _g?.extra?.cobraId ?? widget.config.extra!.cobraId;
    if (_para == _soloExtra) {
      return ParteExtra.porcentaje(cobraId: cobra, porcentaje: 100);
    }
    if (_para != null) return null;
    return switch (_modo) {
      _Extra.nada => null,
      _Extra.almuerzo => ParteExtra.porcentaje(
        cobraId: cobra,
        porcentaje: _porcentaje,
      ),
      _Extra.unidades => ParteExtra.unidades(
        cobraId: cobra,
        parte: int.parse(_suyas.text),
        de: int.parse(_total.text),
      ),
    };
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
    _total.dispose();
    _suyas.dispose();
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
    if (_hayExtra && _faltanUnidades) {
      return _avisar(
        'Revisa las unidades: las de ${widget.config.nombreExtra} '
        'deben ser menos que el total',
      );
    }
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

  Widget _campoUnidades(String id, TextEditingController c, String texto) =>
      TextField(
        key: Key(id),
        controller: c,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(4),
        ],
        onChanged: (_) => setState(() {}),
        style: const TextStyle(fontSize: 22),
        decoration: InputDecoration(labelText: texto),
      );

  @override
  Widget build(BuildContext context) {
    final c = widget.config;
    final conBoleta = _foto != null || _boletaAnterior;
    return Scaffold(
      appBar: AppBar(
        title: Text(_g == null ? 'Agregar gasto' : 'Editar gasto'),
      ),
      body: Angosto(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            const _Titulo('¿Cuánto costó?'),
            TextField(
              key: const Key('monto'),
              controller: _monto,
              autofocus: _g == null,
              onChanged: (_) => setState(() {}),
              keyboardType: TextInputType.number,
              inputFormatters: [FormatoMonto()],
              style: const TextStyle(fontSize: 38, fontWeight: FontWeight.bold),
              decoration: const InputDecoration(
                prefixText: r'$ ',
                hintText: '0',
              ),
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
            if (_hayExtra && _para == null) ...[
              _Titulo('¿Una parte es de ${c.nombreExtra}?'),
              _Opciones(
                valor: _modo,
                opciones: {
                  _Extra.nada: 'No',
                  _Extra.almuerzo: 'Almuerzo ($_porcentaje%)',
                  _Extra.unidades: 'Por unidades',
                },
                alElegir: (m) => setState(() => _modo = m),
              ),
              if (_modo == _Extra.unidades) ...[
                const SizedBox(height: 12),
                _campoUnidades('total', _total, '¿Cuántas se compraron?'),
                const SizedBox(height: 12),
                _campoUnidades(
                  'suyas',
                  _suyas,
                  '¿Cuántas son para ${c.nombreExtra}?',
                ),
              ],
              if (_parteExtra case final x? when _valor > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    '${c.nombreExtra}: ${pesos(x.montoDe(_valor))}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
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
              if (!Platform.isWindows) ...[
                OutlinedButton.icon(
                  onPressed: () => _tomarFoto(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera),
                  label: const Text('Foto de la boleta'),
                ),
                const SizedBox(height: 12),
              ],
              OutlinedButton.icon(
                onPressed: () => _tomarFoto(ImageSource.gallery),
                icon: const Icon(Icons.photo_library),
                label: Text(
                  Platform.isWindows
                      ? 'Agregar foto de la boleta'
                      : 'Elegir de la galería',
                ),
              ),
            ],
          ],
        ),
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
