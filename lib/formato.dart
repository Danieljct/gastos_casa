import 'package:flutter/services.dart';

import 'dominio/periodo.dart';

const _meses = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', //
  'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
];

String miles(int n) => n.abs().toString().replaceAllMapped(
  RegExp(r'(\d)(?=(\d{3})+$)'),
  (m) => '${m[1]}.',
);
String pesos(int n) => '${n < 0 ? '-' : ''}\$${miles(n)}';

/// Para ejes: `$500 mil`, `$1,2 M`.
String pesosCortos(int n) {
  if (n < 1000) return pesos(n);
  if (n < 1000000) return '\$${(n / 1000).round()} mil';
  final m = (n / 1000000).toStringAsFixed(1).replaceAll('.', ',');
  return '\$${m.endsWith(',0') ? m.substring(0, m.length - 2) : m} M';
}

String mesCorto(Periodo p, {bool conAnio = false}) =>
    _meses[p.mes - 1].substring(0, 3) + (conAnio ? '\n${p.anio}' : '');

String fechaCorta(DateTime f) =>
    '${f.day} ${_meses[f.month - 1].substring(0, 3)}';

String fechaAmable(DateTime f) {
  final h = DateTime.now();
  final dias = DateTime.utc(
    h.year,
    h.month,
    h.day,
  ).difference(DateTime.utc(f.year, f.month, f.day)).inDays;
  return switch (dias) {
    0 => 'Hoy',
    1 => 'Ayer',
    _ =>
      '${f.day} de ${_meses[f.month - 1]}${f.year == h.year ? '' : ' ${f.year}'}',
  };
}

String nombrePeriodo(Periodo p) {
  final m = _meses[p.mes - 1];
  return '${m[0].toUpperCase()}${m.substring(1)} ${p.anio}';
}

String rangoPeriodo(Periodo p, int cierre) =>
    'Del ${fechaCorta(p.desde(cierre))} al ${fechaCorta(p.hasta(cierre))}';

/// Pone los puntos de miles mientras se escribe.
class FormatoMonto extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue viejo,
    TextEditingValue nuevo,
  ) {
    final d = nuevo.text.replaceAll(RegExp(r'\D'), '');
    if (d.length > 9) return viejo;
    final t = d.isEmpty ? '' : miles(int.parse(d));
    return TextEditingValue(
      text: t,
      selection: TextSelection.collapsed(offset: t.length),
    );
  }
}
