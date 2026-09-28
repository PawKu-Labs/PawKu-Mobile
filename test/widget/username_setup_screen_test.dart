import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pawku/features/auth/username_setup_screen.dart';
import 'package:pawku/features/auth/pet_setup_screen.dart';

/// Widget test UsernameSetupScreen.
/// Tidak butuh Supabase.initialize: screen ini dan tujuan navigasinya
/// (PetSetupScreen) sama-sama tidak mengakses Supabase saat build()/initState().
void main() {
  setUpAll(() {
    // Cegah GoogleFonts mencoba fetch font via network saat test berjalan
    // (AppFeedback pakai GoogleFonts.montserrat untuk isi SnackBar-nya).
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  final nameField = find.byType(TextFormField);
  final nextButton = find.widgetWithText(ElevatedButton, 'Lanjut');

  Future<void> pumpUsernameSetup(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: UsernameSetupScreen()));
  }

  group('UsernameSetupScreen - validasi', () {
    testWidgets('UT-001: submit dengan nama kosong menampilkan peringatan', (
      tester,
    ) async {
      await pumpUsernameSetup(tester);

      await tester.tap(nextButton);
      await tester.pump(); // munculkan SnackBar
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Perhatian'), findsOneWidget);
      expect(
        find.text('Nama pengguna wajib diisi terlebih dahulu.'),
        findsOneWidget,
      );
    });

    testWidgets(
      'UT-002: submit dengan nama hanya spasi tetap dianggap kosong',
      (tester) async {
        await pumpUsernameSetup(tester);

        await tester.enterText(nameField, '   ');
        await tester.tap(nextButton);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(
          find.text('Nama pengguna wajib diisi terlebih dahulu.'),
          findsOneWidget,
        );
      },
    );
  });

  group('UsernameSetupScreen - navigasi', () {
    testWidgets(
      'UT-003: nama valid lalu tekan tombol Lanjut membuka PetSetupScreen',
      (tester) async {
        await pumpUsernameSetup(tester);

        await tester.enterText(nameField, 'Budi');
        await tester.tap(nextButton);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400)); // durasi transisi

        expect(find.byType(PetSetupScreen), findsOneWidget);
      },
    );

    testWidgets(
      'UT-004: menekan tombol done di keyboard dengan nama valid juga navigasi',
      (tester) async {
        await pumpUsernameSetup(tester);

        await tester.enterText(nameField, 'Siti');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(PetSetupScreen), findsOneWidget);
      },
    );
  });
}
