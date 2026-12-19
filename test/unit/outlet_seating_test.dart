import 'package:billkaro/utils/outlet_seating.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('normalizeSeatingCapacityValue', () {
    test('empty / null -> 0', () {
      expect(normalizeSeatingCapacityValue(null), '0');
      expect(normalizeSeatingCapacityValue('  '), '0');
    });
    test('canonical keys pass through', () {
      for (final k in seatingCapacityValueKeys) {
        expect(normalizeSeatingCapacityValue(k), k);
      }
    });
    test('UI labels map to keys', () {
      expect(normalizeSeatingCapacityValue('No Seating'), '0');
      expect(normalizeSeatingCapacityValue('Less than 10'), '0-10');
      expect(normalizeSeatingCapacityValue('More than 100'), '100+');
    });
    test('plain numbers bucket correctly', () {
      expect(normalizeSeatingCapacityValue('8'), '0-10');
      expect(normalizeSeatingCapacityValue('15'), '10-20');
      expect(normalizeSeatingCapacityValue('40'), '20-50');
      expect(normalizeSeatingCapacityValue('90'), '50-100');
      expect(normalizeSeatingCapacityValue('250'), '100+');
    });
  });

  test('parseSeatingCapacityLimit', () {
    expect(parseSeatingCapacityLimit('0'), 0);
    expect(parseSeatingCapacityLimit('0-10'), 9);
    expect(parseSeatingCapacityLimit('20-50'), 50);
    expect(parseSeatingCapacityLimit('100+'), 999);
  });

  test('sumTableSeats ignores non-positive', () {
    expect(sumTableSeats([4, 0, -2, 6]), 10);
  });

  test('remainingOutletSeats clamps', () {
    expect(remainingOutletSeats(5, 20), 15);
    expect(remainingOutletSeats(30, 20), 0);
    expect(remainingOutletSeats(0, 0), 0);
  });

  test('canFitTableSeats', () {
    expect(canFitTableSeats(usedSeats: 10, outletMaxSeats: 20, newTableSeats: 4), isTrue);
    expect(canFitTableSeats(usedSeats: 18, outletMaxSeats: 20, newTableSeats: 4), isFalse);
    expect(canFitTableSeats(usedSeats: 0, outletMaxSeats: 20, newTableSeats: 0), isFalse);
    expect(canFitTableSeats(usedSeats: 0, outletMaxSeats: 0, newTableSeats: 2), isFalse);
  });

  test('seatingCapacityDisplayLabel / outletHasTableSeating', () {
    expect(seatingCapacityDisplayLabel('0-10'), 'Less than 10');
    expect(seatingCapacityDisplayLabel(null), 'No Seating');
    expect(outletHasTableSeating('No Seating'), isFalse);
    expect(outletHasTableSeating('10-20'), isTrue);
  });

  test('parseTableSeatingCapacity', () {
    expect(parseTableSeatingCapacity(null), 4);
    expect(parseTableSeatingCapacity(6), 6);
    expect(parseTableSeatingCapacity(0), 4);
    expect(parseTableSeatingCapacity(3.7), 3);
    expect(parseTableSeatingCapacity(' 8 '), 8);
    expect(parseTableSeatingCapacity('abc', defaultValue: 2), 2);
  });
}
