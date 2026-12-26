/// Período de cobro: con cierre 25, "diciembre" va del 26/11 al 25/12.
class Periodo implements Comparable<Periodo> {
  const Periodo(this.anio, this.mes);
  final int anio;
  final int mes;

  factory Periodo.de(DateTime fecha, int diaCierre) {
    final f = fecha.day > diaCierre
        ? DateTime(fecha.year, fecha.month + 1)
        : DateTime(fecha.year, fecha.month);
    return Periodo(f.year, f.month);
  }

  DateTime desde(int diaCierre) => DateTime(anio, mes - 1, diaCierre + 1);
  DateTime hasta(int diaCierre) => DateTime(anio, mes, diaCierre);

  Periodo mover(int meses) {
    final f = DateTime(anio, mes + meses);
    return Periodo(f.year, f.month);
  }

  String get carpeta => '$anio-${mes.toString().padLeft(2, '0')}';

  @override
  int compareTo(Periodo other) =>
      (anio * 12 + mes).compareTo(other.anio * 12 + other.mes);
  @override
  bool operator ==(Object other) =>
      other is Periodo && other.anio == anio && other.mes == mes;
  @override
  int get hashCode => Object.hash(anio, mes);
}
