import 'package:billkaro/app/modules/Login/login_controller.dart';
import 'package:billkaro/utils/extensions.dart';
import 'package:billkaro/utils/kot_print_tracker.dart';
import 'package:billkaro/utils/po_print_orientation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('String.capitalize', () {
    expect('hELLO'.capitalize(), 'Hello');
    expect('a'.capitalize(), 'A');
  });

  test('PoPrintOrientation storage round-trip', () {
    for (final o in PoPrintOrientation.values) {
      expect(PoPrintOrientation.fromStorage(o.storageValue), o);
    }
    expect(PoPrintOrientation.fromStorage(null), PoPrintOrientation.landscape);
  });

  group('KotPrintTracker', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('KOT labels increment per bill', () async {
      expect(await KotPrintTracker.nextKotLabel('o1', '42'), '42-1');
      expect(await KotPrintTracker.nextKotLabel('o1', '42'), '42-2');
      expect(await KotPrintTracker.nextKotLabel('o1', '43'), '43-1');
      expect(await KotPrintTracker.nextKotLabel('', '7'), '7-1');
      expect(await KotPrintTracker.nextKotLabel('o1', '  '), '0-1');
    });

    test('printed quantities persist', () async {
      expect(await KotPrintTracker.loadPrintedQuantities('o1', 'ord'), isEmpty);
      await KotPrintTracker.savePrintedQuantities('o1', 'ord', {'item1': 2});
      expect(await KotPrintTracker.loadPrintedQuantities('o1', 'ord'), {'item1': 2});
      expect(await KotPrintTracker.loadPrintedQuantities('', 'ord'), isEmpty);
    });
  });

  group('LoginController validators', () {
    final c = LoginController();

    test('email', () {
      expect(c.validateRegistrationKey(''), isNotNull);
      expect(c.validateRegistrationKey('bad'), isNotNull);
      expect(c.validateRegistrationKey('a@b.com'), isNull);
    });
    test('password', () {
      expect(c.validateDeviceLabel(''), isNotNull);
      expect(c.validateDeviceLabel('x'), isNull);
    });
    test('phone', () {
      expect(c.validatePhoneNumber('12345'), isNotNull);
      expect(c.validatePhoneNumber('98765 43210'), isNull);
    });
    test('otp', () {
      expect(c.validateOtp('12345'), isNotNull);
      expect(c.validateOtp('12a456'), isNotNull);
      expect(c.validateOtp('123456'), isNull);
    });
    test('fullPhoneNumber normalises to +91', () {
      c.phoneNumberController.text = '+91 98765-43210';
      expect(c.fullPhoneNumber, '+919876543210');
    });
    test('email or phone', () {
      expect(c.validateEmailOrPhone('x@y.in'), isNull);
      expect(c.validateEmailOrPhone('9876543210'), isNull);
      expect(c.validateEmailOrPhone('hello'), isNotNull);
    });
  });
}
