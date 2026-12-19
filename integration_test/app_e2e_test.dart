// End-to-end test: launches the real BillKaro Windows app, logs in with a
// test account, then opens every shell screen and records any error thrown.
//
// Run via:  .\run_all_tests.ps1   (or)
//   flutter test integration_test/app_e2e_test.dart -d windows `
//     --dart-define=TEST_EMAIL=you@x.com --dart-define=TEST_PASSWORD=secret
import 'dart:io';

import 'package:billkaro/app/modules/HomeMain/home_main_routes.dart';
import 'package:billkaro/app/modules/HomeMain/home_main_screen.dart';
import 'package:billkaro/app/modules/Login/login_screen.dart';
import 'package:billkaro/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const _email = String.fromEnvironment('TEST_EMAIL');
const _password = String.fromEnvironment('TEST_PASSWORD');

/// Shell screens that open without route arguments.
/// Routes needing arguments (order details, invoice, KOT receipt, customer /
/// staff details, offer form, subscription review) are left out on purpose.
const _screens = <String>[
  HomeMainRoutes.home,
  HomeMainRoutes.createOrder,
  HomeMainRoutes.tables,
  HomeMainRoutes.items,
  HomeMainRoutes.addItem,
  HomeMainRoutes.category,
  HomeMainRoutes.inventory,
  HomeMainRoutes.purchaseOrders,
  HomeMainRoutes.closedOrders,
  HomeMainRoutes.holdOrders,
  HomeMainRoutes.deletedOrders,
  HomeMainRoutes.stockSummary,
  HomeMainRoutes.reports,
  HomeMainRoutes.orderReport,
  HomeMainRoutes.itemsReport,
  HomeMainRoutes.expenseReport,
  HomeMainRoutes.dayEndReport,
  HomeMainRoutes.storeSessionHistory,
  HomeMainRoutes.businessOverview,
  HomeMainRoutes.kotHistory,
  HomeMainRoutes.customers,
  HomeMainRoutes.addRegularCustomer,
  HomeMainRoutes.staff,
  HomeMainRoutes.addStaffScreen,
  HomeMainRoutes.menu,
  HomeMainRoutes.profile,
  HomeMainRoutes.orderSettings,
  HomeMainRoutes.whatsaapMarketing,
  HomeMainRoutes.printer,
  HomeMainRoutes.settings,
  HomeMainRoutes.localStoreHost,
  HomeMainRoutes.promotions,
  HomeMainRoutes.offerType,
  HomeMainRoutes.notifications,
  HomeMainRoutes.changeLanguage,
  HomeMainRoutes.subscriptions,
  HomeMainRoutes.wallet,
  HomeMainRoutes.helpSetup,
];

/// Pumps frames for [d] without waiting for animations to settle
/// (the app has looping Lottie/shimmer, so pumpAndSettle would time out).
Future<void> _pumpFor(WidgetTester t, Duration d) async {
  final end = DateTime.now().add(d);
  while (DateTime.now().isBefore(end)) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<bool> _waitFor(WidgetTester t, Finder f,
    {Duration timeout = const Duration(seconds: 30)}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await t.pump(const Duration(milliseconds: 200));
    if (f.evaluate().isNotEmpty) return true;
  }
  return false;
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  final errors = <String, List<String>>{};
  var currentStep = 'startup';

  void record(Object e) {
    final msg = e.toString().split('\n').take(6).join('\n');
    errors.putIfAbsent(currentStep, () => []).add(msg);
  }

  testWidgets('BillKaro full app walkthrough', (tester) async {
    // ---- Launch -----------------------------------------------------------
    app.main(const []);
    await _pumpFor(tester, const Duration(seconds: 2));
    // main() installs its own swallowing error handlers; replace them so
    // every framework/async error is recorded against the current step.
    final origOnError = FlutterError.onError;
    FlutterError.onError = (d) {
      record(d.exceptionAsString());
      origOnError?.call(d);
    };

    final reachedStart = await _waitFor(
      tester,
      find.byWidgetPredicate((w) => w is LoginScreen || w is HomeMainScreen),
      timeout: const Duration(seconds: 60),
    );
    expect(reachedStart, isTrue, reason: 'App never reached Login or Home');

    // ---- Login ------------------------------------------------------------
    if (find.byType(LoginScreen).evaluate().isNotEmpty) {
      currentStep = 'login';
      if (_email.isEmpty || _password.isEmpty) {
        fail('Not logged in and TEST_EMAIL / TEST_PASSWORD not provided.');
      }

      // Negative check: empty submit must show validation, not navigate.
      await tester.tap(find.text('Sign in').last);
      await _pumpFor(tester, const Duration(seconds: 1));
      expect(find.text('Please enter your email'), findsWidgets,
          reason: 'Empty login should show validation error');

      await tester.enterText(
          find.widgetWithText(TextFormField, 'you@example.com'), _email);
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Enter your password'), _password);
      await tester.tap(find.text('Sign in').last);

      final loggedIn = await _waitFor(tester, find.byType(HomeMainScreen),
          timeout: const Duration(seconds: 45));
      expect(loggedIn, isTrue,
          reason: 'Login did not reach HomeMain (bad credentials / no outlet?)');
    }

    await _pumpFor(tester, const Duration(seconds: 3));

    // ---- Visit every screen ----------------------------------------------
    final results = <String, String>{};
    for (final route in _screens) {
      currentStep = route;
      try {
        Modular.to.navigate(route);
        await _pumpFor(tester, const Duration(seconds: 3));
        final ex = tester.takeException();
        if (ex != null) record(ex);
        results[route] = errors.containsKey(route) ? 'FAIL' : 'PASS';
      } catch (e) {
        record(e);
        results[route] = 'FAIL';
      }
      // ignore: avoid_print
      print('[E2E] ${results[route]}  $route');
    }

    // ---- Report -----------------------------------------------------------
    final buf = StringBuffer()
      ..writeln('BillKaro E2E report  ${DateTime.now()}')
      ..writeln('=' * 60);
    results.forEach((r, s) => buf.writeln('$s  $r'));
    if (errors.isNotEmpty) {
      buf.writeln('\nERRORS');
      errors.forEach((step, list) {
        buf.writeln('--- $step');
        for (final e in list) {
          buf.writeln(e);
        }
      });
    }
    final out = File('test_reports/e2e_report.txt');
    out.parent.createSync(recursive: true);
    out.writeAsStringSync(buf.toString());
    // ignore: avoid_print
    print(buf);

    FlutterError.onError = origOnError;
    final failed = results.entries.where((e) => e.value == 'FAIL').map((e) => e.key);
    expect(failed, isEmpty, reason: 'Screens with errors: ${failed.join(', ')}');
  }, timeout: const Timeout(Duration(minutes: 20)));
}
