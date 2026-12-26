import 'package:flutter/material.dart';

import '../dominio/estadisticas.dart';
import '../formato.dart';

/// Colores de los gráficos: un solo tono, porque se comparan magnitudes.
class ColoresGrafico {
  ColoresGrafico(BuildContext c)
    : _oscuro = Theme.of(c).brightness == Brightness.dark;
  final bool _oscuro;
  Color get barra => Color(_oscuro ? 0xFF338CED : 0xFF257DE0);
  Color get barraSuave => Color(_oscuro ? 0xFF1757AC : 0xFF9DC8F7);
  Color get linea => Color(_oscuro ? 0xFF303030 : 0xFFE7E7E7);
  Color get base => Color(_oscuro ? 0xFF474747 : 0xFFC2C2C2);
  Color get tinta => Color(_oscuro ? 0xFF9C9C9C : 0xFF666666);
}

class Dato {
  const Dato(this.nombre, this.valor, {this.alTocar});
  final String nombre;
  final int valor;
  final VoidCallback? alTocar;
}

/// Una fila por dato, con su nombre, barra y monto.
class BarrasHorizontales extends StatelessWidget {
  const BarrasHorizontales(this.datos, {super.key});
  final List<Dato> datos;

  @override
  Widget build(BuildContext context) {
    final c = ColoresGrafico(context);
    final maximo = datos.fold(0, (a, d) => d.valor > a ? d.valor : a);
    return Column(
      children: [
        for (final d in datos)
          InkWell(
            onTap: d.alTocar,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 170,
                    child: Text(
                      d.nombre,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: maximo == 0 ? 0 : d.valor / maximo,
                        child: Container(
                          height: 18,
                          decoration: BoxDecoration(
                            color: c.barra,
                            borderRadius: const BorderRadius.horizontal(
                              right: Radius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 104,
                    child: Text(
                      pesos(d.valor),
                      textAlign: TextAlign.end,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Totales en el tiempo; se destaca la columna elegida.
class Columnas extends StatelessWidget {
  const Columnas(this.datos, {required this.elegida, super.key});
  final List<Dato> datos;
  final int elegida;
  static const _alto = 180.0, _aire = 24.0, _eje = 76.0;

  @override
  Widget build(BuildContext context) {
    final c = ColoresGrafico(context);
    final maximo = datos.fold(1, (a, d) => d.valor > a ? d.valor : a);
    final paso = pasoEje(maximo);
    final tope = (maximo / paso).ceil() * paso;
    double altura(int v) => _alto * v / tope;
    final tenue = TextStyle(fontSize: 12, color: c.tinta);
    return Column(
      children: [
        SizedBox(
          height: _alto + _aire,
          child: Stack(
            children: [
              for (var v = 0; v <= tope; v += paso) ...[
                Positioned(
                  left: _eje,
                  right: 0,
                  bottom: altura(v),
                  child: Container(height: 1, color: v == 0 ? c.base : c.linea),
                ),
                Positioned(
                  left: 0,
                  width: _eje - 8,
                  bottom: (altura(v) - 8).clamp(0, double.infinity),
                  child: Text(
                    pesosCortos(v),
                    textAlign: TextAlign.end,
                    style: tenue,
                  ),
                ),
              ],
              Positioned.fill(
                left: _eje,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, d) in datos.indexed)
                      Expanded(
                        child: Tooltip(
                          message:
                              '${d.nombre.replaceAll('\n', ' ')}: '
                              '${pesos(d.valor)}',
                          child: InkWell(
                            onTap: d.alTocar,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                if (i == elegida)
                                  Text(
                                    pesosCortos(d.valor),
                                    maxLines: 1,
                                    softWrap: false,
                                    overflow: TextOverflow.visible,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                Container(
                                  width: 24,
                                  height: altura(d.valor),
                                  decoration: BoxDecoration(
                                    color: i == elegida
                                        ? c.barra
                                        : c.barraSuave,
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(4),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.only(left: _eje),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final d in datos)
                Expanded(
                  child: Text(
                    d.nombre,
                    textAlign: TextAlign.center,
                    style: tenue,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
