import 'package:flutter_test/flutter_test.dart';
import 'package:rental_contract_app/core/utils/formatters.dart';

void main() {
  group('maskTcNo', () {
    test('son 4 hane hariç maskelenir', () {
      expect(Formatters.maskTcNo('12345678950'), '*******8950');
      expect(Formatters.maskTcNo('34567891238'), '*******1238');
    });

    test('boşluklar yok sayılır', () {
      expect(Formatters.maskTcNo(' 123 456 789 50 '), '*******8950');
    });

    test('boş veya null için "—" döner', () {
      expect(Formatters.maskTcNo(null), '—');
      expect(Formatters.maskTcNo(''), '—');
      expect(Formatters.maskTcNo('   '), '—');
    });

    test('4 haneden kısa değer tamamen maskelenir', () {
      expect(Formatters.maskTcNo('123'), '***');
    });
  });

  test('orMissing boş veya null değer için "—" döner', () {
    expect(Formatters.orMissing(null), '—');
    expect(Formatters.orMissing('  '), '—');
    expect(Formatters.orMissing(' Ahmet Yılmaz '), 'Ahmet Yılmaz');
  });
}
