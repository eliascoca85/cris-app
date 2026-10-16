import 'package:flutter_test/flutter_test.dart';

import 'package:cris_app/util/formato.dart';

void main() {
  test('números de la API', () {
    expect(aNum('12.5'), 12.5);
    expect(aNum(null), 0);
    expect(aInt(3.9), 3);
    expect(aInt('7'), 7);
  });

  test('formato boliviano', () {
    expect(bs(1234.5), 'Bs 1.234,50');
    expect(litros(200), '200 L');
    expect(litros('12.5'), '12,50 L');
  });

  test('días @db.Date sin zona horaria', () {
    expect(dia('2026-10-13T00:00:00.000Z'), '13/10/2026');
    expect(dia(null), '—');
    expect(diaApi(DateTime(2026, 1, 5)), '2026-01-05');
  });
}
