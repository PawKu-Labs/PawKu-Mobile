import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawku/features/auth/register_screen.dart';

/// Widget test RegisterScreen.
/// Sama seperti login: tidak ada test yang sampai memanggil Supabase.
void main() {
  // Urutan TextFormField di RegisterScreen:
  // 0 = Username, 1 = Email, 2 = Password, 3 = Konfirmasi Password
  final usernameField = find.byType(TextFormField).at(0);
  final emailField = find.byType(TextFormField).at(1);
  final passwordField = find.byType(TextFormField).at(2);
  final confirmField = find.byType(TextFormField).at(3);
  final registerButton = find.widgetWithText(ElevatedButton, 'Daftar');
  final backToLoginButton = find.widgetWithText(OutlinedButton, 'Masuk');

  Future<void> pumpRegister(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: const RegisterScreen(),
        routes: {'/login': (_) => const Scaffold(body: Text('Login Stub'))},
      ),
    );
  }

  bool isObscured(WidgetTester tester, Finder field) {
    final editable = find.descendant(
      of: field,
      matching: find.byType(EditableText),
    );
    return tester.widget<EditableText>(editable).obscureText;
  }

  bool isChipSelected(WidgetTester tester, String label) {
    return tester
        .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label))
        .selected;
  }

  group('RegisterScreen - validasi form', () {
    testWidgets(
      'WT-008: submit dengan input kosong menampilkan 4 pesan error',
      (tester) async {
        await pumpRegister(tester);

        await tester.tap(registerButton);
        await tester.pump();

        expect(find.text('Username wajib diisi'), findsOneWidget);
        expect(find.text('Email wajib diisi'), findsOneWidget);
        expect(find.text('Password wajib diisi'), findsOneWidget);
        expect(find.text('Konfirmasi password wajib diisi'), findsOneWidget);
      },
    );

    testWidgets('WT-009: username kurang dari 3 karakter ditolak', (
      tester,
    ) async {
      await pumpRegister(tester);

      await tester.enterText(usernameField, 'ab');
      await tester.enterText(emailField, 'budi@gmail.com');
      await tester.enterText(passwordField, 'rahasia123');
      await tester.enterText(confirmField, 'rahasia123');
      await tester.tap(registerButton);
      await tester.pump();

      expect(find.text('Username minimal 3 karakter'), findsOneWidget);
    });

    testWidgets('WT-010: format email salah ditolak', (tester) async {
      await pumpRegister(tester);

      await tester.enterText(usernameField, 'budi');
      await tester.enterText(emailField, 'budi.gmail.com');
      await tester.enterText(passwordField, 'rahasia123');
      await tester.enterText(confirmField, 'rahasia123');
      await tester.tap(registerButton);
      await tester.pump();

      expect(find.text('Format email tidak valid'), findsOneWidget);
    });

    testWidgets('WT-011: password kurang dari 6 karakter ditolak', (
      tester,
    ) async {
      await pumpRegister(tester);

      await tester.enterText(usernameField, 'budi');
      await tester.enterText(emailField, 'budi@gmail.com');
      await tester.enterText(passwordField, '12345');
      await tester.enterText(confirmField, '12345');
      await tester.tap(registerButton);
      await tester.pump();

      expect(find.text('Password minimal 6 karakter'), findsOneWidget);
    });

    testWidgets('WT-012: konfirmasi password berbeda ditolak', (tester) async {
      await pumpRegister(tester);

      await tester.enterText(passwordField, 'rahasia123');
      await tester.enterText(confirmField, 'rahasia999');
      await tester.pump();

      expect(find.text('Password tidak sama'), findsOneWidget);
    });

    testWidgets('WT-013: konfirmasi password sama tidak menampilkan error', (
      tester,
    ) async {
      await pumpRegister(tester);

      await tester.enterText(passwordField, 'rahasia123');
      await tester.enterText(confirmField, 'rahasia123');
      await tester.pump();

      expect(find.text('Password tidak sama'), findsNothing);
      expect(find.text('Konfirmasi password wajib diisi'), findsNothing);
    });
  });

  group('RegisterScreen - interaksi UI', () {
    testWidgets(
      'WT-014: role default Pemilik Kucing, bisa diganti ke Petshop',
      (tester) async {
        await pumpRegister(tester);

        expect(isChipSelected(tester, 'Pemilik Kucing'), isTrue);
        expect(isChipSelected(tester, 'Petshop'), isFalse);

        await tester.tap(find.widgetWithText(ChoiceChip, 'Petshop'));
        await tester.pump();

        expect(isChipSelected(tester, 'Pemilik Kucing'), isFalse);
        expect(isChipSelected(tester, 'Petshop'), isTrue);
      },
    );

    testWidgets(
      'WT-015: toggle mata password dan konfirmasi bekerja terpisah',
      (tester) async {
        await pumpRegister(tester);

        expect(isObscured(tester, passwordField), isTrue);
        expect(isObscured(tester, confirmField), isTrue);

        // Ikon pertama = milik Password, ikon terakhir = milik Konfirmasi
        await tester.tap(find.byIcon(Icons.visibility_off).first);
        await tester.pump();

        expect(isObscured(tester, passwordField), isFalse);
        expect(isObscured(tester, confirmField), isTrue);
      },
    );

    testWidgets('WT-016: tombol Masuk mengarah ke route /login', (
      tester,
    ) async {
      await pumpRegister(tester);

      // RegisterScreen adalah route pertama (tidak bisa di-pop),
      // jadi kode memakai pushReplacementNamed('/login').
      await tester.tap(backToLoginButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Login Stub'), findsOneWidget);
    });
  });
}
