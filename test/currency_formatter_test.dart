import 'package:crytoapp/utils/currency_formatter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CurrencyFormatter.usd', () {
    test('formats large and standard USD values', () {
      expect(CurrencyFormatter.usd(95420.5), r'$95,420.50');
      expect(CurrencyFormatter.usd(2450.25), r'$2,450.25');
      expect(CurrencyFormatter.usd(0), r'$0.00');
      expect(CurrencyFormatter.usd(-1234.5), r'-$1,234.50');
      expect(CurrencyFormatter.usd(42.5, showSign: true), r'+$42.50');
    });

    test('formats sub-dollar USD values with precision', () {
      expect(CurrencyFormatter.usd(0.000125), r'$0.000125');
      expect(CurrencyFormatter.usd(0.5), r'$0.5000');
    });

    test('handles null, NaN, and Infinity safely', () {
      expect(CurrencyFormatter.usd(null), CurrencyFormatter.placeholder);
      expect(CurrencyFormatter.usd(double.nan), CurrencyFormatter.placeholder);
      expect(CurrencyFormatter.usd(double.infinity),
          CurrencyFormatter.placeholder);
    });
  });

  group('CurrencyFormatter.compactUsd', () {
    test('formats trillions, billions, millions, thousands', () {
      expect(CurrencyFormatter.compactUsd(1.3e12), r'$1.30T');
      expect(CurrencyFormatter.compactUsd(32.48e9), r'$32.48B');
      expect(CurrencyFormatter.compactUsd(1.2e6), r'$1.20M');
      expect(CurrencyFormatter.compactUsd(1500), r'$1,500');
      expect(CurrencyFormatter.compactUsd(-2.5e9), r'-$2.50B');
    });
  });

  group('CurrencyFormatter.percent', () {
    test('formats signed and zero percentages', () {
      expect(CurrencyFormatter.percent(3.25), '+3.25%');
      expect(CurrencyFormatter.percent(-1.45), '-1.45%');
      expect(CurrencyFormatter.percent(0), '0.00%');
      expect(CurrencyFormatter.percent(-0.001), '0.00%');
      expect(CurrencyFormatter.percent(null), CurrencyFormatter.placeholder);
    });
  });

  group('CurrencyFormatter.parseInput', () {
    test('parses US and comma inputs cleanly', () {
      expect(CurrencyFormatter.parseInput('1,234.50'), 1234.5);
      expect(CurrencyFormatter.parseInput(r'$95,420.50'), 95420.5);
      expect(CurrencyFormatter.parseInput('0,25'), 0.25);
      expect(CurrencyFormatter.parseInput('abc'), isNull);
      expect(CurrencyFormatter.parseInput(''), isNull);
    });
  });
}
