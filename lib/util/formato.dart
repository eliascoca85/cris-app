import 'package:intl/intl.dart';

final _bs = NumberFormat('#,##0.00', 'en_US');

/// Número de la API: los Decimal llegan como número; por si acaso, también acepta texto.
double aNum(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
int aInt(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;

/// "Bs 1.234,50" (separadores bolivianos).
String bs(dynamic v) {
  final t = _bs.format(aNum(v)).replaceAll(',', '_').replaceAll('.', ',').replaceAll('_', '.');
  return 'Bs $t';
}

String litros(dynamic v) {
  final n = aNum(v);
  return '${n == n.roundToDouble() ? n.toStringAsFixed(0) : n.toStringAsFixed(2).replaceAll('.', ',')} L';
}

/// Campo `@db.Date` ("2026-10-13T00:00:00.000Z"): se muestra el día tal cual, sin zona horaria.
String dia(dynamic iso) {
  final t = '${iso ?? ''}';
  if (t.length < 10) return '—';
  final p = t.substring(0, 10).split('-');
  return '${p[2]}/${p[1]}/${p[0]}';
}

/// Fecha y hora (timestamp) en la hora local del teléfono.
String fechaHora(dynamic iso) {
  final d = DateTime.tryParse('${iso ?? ''}');
  return d == null ? '—' : DateFormat('dd/MM/yyyy HH:mm').format(d.toLocal());
}

String hora(dynamic iso) {
  final d = DateTime.tryParse('${iso ?? ''}');
  return d == null ? '' : DateFormat('HH:mm').format(d.toLocal());
}

/// "YYYY-MM-DD" para los campos `zDia` de la API.
String diaApi(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

const estadosVenta = {
  'PENDIENTE': 'Pendiente',
  'PARCIAL': 'Parcial',
  'COBRADA': 'Cobrada',
  'RETIRADA': 'Retirada',
  'ANULADA': 'Anulada',
};

const estadosCobro = {
  'VALIDO': 'Válido',
  'PENDIENTE_VERIFICACION': 'QR por verificar',
  'VERIFICADO': 'Verificado',
  'RECHAZADO': 'Rechazado',
  'ANULADO': 'Anulado',
};
