import 'package:endna/core/utils/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Money', () {
    test('formats whole pounds without decimals', () {
      expect(Money.format(22000), '220 ج');
    });

    test('formats piasters with two decimals', () {
      expect(Money.format(1075), '10.75 ج');
    });

    test('calculates commission from food subtotal only', () {
      expect(Money.commission(foodSubtotalPiasters: 21500, rateBps: 500), 1075);
    });
  });
}
