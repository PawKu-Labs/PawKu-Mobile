import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pawku/features/auth/splash_screen.dart';
import 'package:pawku/features/auth/login_screen.dart';

/// Widget test SplashScreen.
/// Karena _navigate() membaca supabase.auth.currentSession langsung tanpa
/// listener, Supabase.initialize() wajib dipanggil dulu. Dengan kredensial
/// dummy dan tanpa sesi aktif, currentSession akan null, sehingga satu-satunya
/// skenario yang bisa diuji tanpa login sungguhan adalah: sesi kosong ->
/// diarahkan ke LoginScreen. Skenario "sudah login -> AuthGate" tidak diuji
/// di sini karena itu memerlukan sesi Supabase yang valid/network sungguhan.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});

    await Supabase.initialize(
      url: 'https://dummy.supabase.co',
      publishableKey: 'dummy-anon-key',
    );
  });

  Future<void> pumpSplash(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));
  }

  group('SplashScreen', () {
    testWidgets('SP-001: logo Pawku tampil saat pertama dibuka', (
      tester,
    ) async {
      await pumpSplash(tester);
      // Belum menunggu delay navigasi -- cek kondisi awal saja
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets(
      'SP-002: tanpa sesi aktif, setelah delay diarahkan ke LoginScreen',
      (tester) async {
        await pumpSplash(tester);

        // Tunggu animasi (900ms) + delay navigasi (2000ms) + durasi transisi (400ms)
        await tester.pump(const Duration(milliseconds: 900));
        await tester.pump(const Duration(milliseconds: 2000));
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.byType(SplashScreen), findsNothing);
      },
    );
  });
}
