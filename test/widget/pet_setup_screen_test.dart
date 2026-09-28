import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pawku/features/auth/pet_setup_screen.dart';

/// Widget test PetSetupScreen.
/// Tidak ada test yang berhasil menekan tombol Lanjut dengan Nama terisi,
/// karena itu akan memicu supabase.from('profiles')/('cats') sungguhan.
/// _handleSave memanggil _formKey.currentState!.validate() lebih dulu --
/// karena hanya field Nama yang wajib (punya validator), kita bisa menguji
/// jalur validasi gagal (Nama kosong) tanpa pernah menyentuh Supabase.
void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  const unselectedColor = Color(0xFFF7F7FA);

  final breedDropdown = find.byType(DropdownButtonFormField<String>);
  final saveButton = find.widgetWithText(ElevatedButton, 'Lanjut');

  Future<void> pumpPetSetup(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(home: PetSetupScreen(ownerName: 'Budi')),
    );
  }

  /// Warna latar opsi jenis kelamin (Jantan/Betina).
  /// Saat terpilih warnanya AppColors.primarySoft, saat tidak 0xFFF7F7FA.
  Color? genderColor(WidgetTester tester, String label) {
    final container = tester.widget<AnimatedContainer>(
      find.ancestor(
        of: find.text(label),
        matching: find.byType(AnimatedContainer),
      ),
    );
    return (container.decoration as BoxDecoration).color;
  }

  group('PetSetupScreen - kondisi awal', () {
    testWidgets('PS-001: jenis kelamin default adalah Jantan', (tester) async {
      await pumpPetSetup(tester);

      expect(genderColor(tester, 'Jantan'), isNot(equals(unselectedColor)));
      expect(genderColor(tester, 'Betina'), equals(unselectedColor));
      expect(find.text('Pilih tanggal lahir'), findsOneWidget);
    });
  });

  group('PetSetupScreen - validasi form', () {
    testWidgets(
      'PS-002: submit dengan nama kosong menampilkan peringatan, tidak memanggil Supabase',
      (tester) async {
        await pumpPetSetup(tester);

        await tester.tap(saveButton);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('Perhatian'), findsOneWidget);
        expect(
          find.text('Harap periksa dan lengkapi data kucing Anda.'),
          findsOneWidget,
        );
        expect(find.text('Nama peliharaan wajib diisi'), findsOneWidget);
      },
    );
  });

  group('PetSetupScreen - interaksi UI', () {
    testWidgets('PS-003: memilih ras dari dropdown mengubah nilai terpilih', (
      tester,
    ) async {
      await pumpPetSetup(tester);

      await tester.tap(breedDropdown);
      await tester.pumpAndSettle();

      // Opsi 'Persia' di menu dropdown yang sedang terbuka
      await tester.tap(find.text('Persia').last);
      await tester.pumpAndSettle();

      expect(
        find.descendant(of: breedDropdown, matching: find.text('Persia')),
        findsWidgets,
      );
      expect(find.text('Pilih ras'), findsNothing);
    });

    testWidgets('PS-004: tap opsi Betina memindahkan seleksi dari Jantan', (
      tester,
    ) async {
      await pumpPetSetup(tester);

      await tester.tap(find.text('Betina'));
      await tester.pumpAndSettle(); // tunggu AnimatedContainer 200ms

      expect(genderColor(tester, 'Betina'), isNot(equals(unselectedColor)));
      expect(genderColor(tester, 'Jantan'), equals(unselectedColor));
    });

    testWidgets(
      'PS-005: field berat badan hanya menerima format angka desimal',
      (tester) async {
        await pumpPetSetup(tester);

        final weightField = find.byType(TextFormField).at(1);
        await tester.enterText(weightField, '3,5abc');
        await tester.pump();

        final controller = tester
            .widget<TextFormField>(weightField)
            .controller!;
        expect(controller.text, '3,5');
      },
    );

    testWidgets('PS-006: tap tanggal lahir membuka date picker dialog', (
      tester,
    ) async {
      await pumpPetSetup(tester);

      await tester.tap(find.text('Pilih tanggal lahir'));
      await tester.pumpAndSettle();

      expect(find.byType(DatePickerDialog), findsOneWidget);

      // Tutup dialog supaya tidak mengganggu tearDown
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
    });
  });
}
