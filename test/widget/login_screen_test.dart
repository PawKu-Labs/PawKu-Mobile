import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pawku/features/auth/login_screen.dart';
import 'package:pawku/features/auth/register_screen.dart';

/// Widget test LoginScreen.
/// Hanya menguji sisi UI/validasi. Tidak ada satu pun test yang memanggil
/// Supabase secara aktif (tidak ada test yang menekan tombol submit dengan
/// input valid) -- tapi LoginScreen sekarang punya initState() yang pasang
/// listener ke Supabase Auth (buat login Google), jadi Supabase SDK tetap
/// harus di-initialize dulu (pakai kredensial dummy) supaya widget-nya bisa
/// di-build di lingkungan test sama sekali.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});

    await Supabase.initialize(
      url: 'https://dummy.supabase.co',
      publishableKey: 'dummy-anon-key',
    );
  });

  // Urutan TextFormField di LoginScreen: 0 = Email, 1 = Password
  final emailField = find.byType(TextFormField).at(0);
  final passwordField = find.byType(TextFormField).at(1);
  final loginButton = find.widgetWithText(ElevatedButton, 'Masuk');
  final registerButton = find.widgetWithText(OutlinedButton, 'Daftar');

  Future<void> pumpLogin(WidgetTester tester) async {
    // Layar tinggi supaya semua tombol terlihat tanpa perlu scroll
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: const LoginScreen(),
        routes: {
          '/register': (_) => const Scaffold(body: Text('Register Stub')),
        },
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

  group('LoginScreen - validasi form', () {
    testWidgets(
      'WT-001: submit dengan input kosong menampilkan 2 pesan error',
      (tester) async {
        await pumpLogin(tester);

        await tester.tap(loginButton);
        await tester.pump();

        expect(find.text('Email wajib diisi'), findsOneWidget);
        expect(find.text('Password wajib diisi'), findsOneWidget);
      },
    );

    testWidgets('WT-002: format email salah ditolak', (tester) async {
      await pumpLogin(tester);

      await tester.enterText(emailField, 'budi.gmail.com');
      await tester.enterText(passwordField, 'rahasia123');
      await tester.tap(loginButton);
      await tester.pump();

      expect(find.text('Format email tidak valid'), findsOneWidget);
      expect(find.text('Password wajib diisi'), findsNothing);
    });

    testWidgets('WT-003: password kurang dari 6 karakter ditolak', (
      tester,
    ) async {
      await pumpLogin(tester);

      await tester.enterText(emailField, 'budi@gmail.com');
      await tester.enterText(passwordField, '12345');
      await tester.tap(loginButton);
      await tester.pump();

      expect(find.text('Password minimal 8 karakter'), findsOneWidget);
      expect(find.text('Email wajib diisi'), findsNothing);
    });

    testWidgets('WT-004: input valid tidak menampilkan pesan error', (
      tester,
    ) async {
      await pumpLogin(tester);

      // Sengaja tidak menekan tombol Masuk (itu akan memanggil Supabase).
      // Autovalidate onUserInteraction sudah cukup untuk memvalidasi.
      await tester.enterText(emailField, 'budi@gmail.com');
      await tester.enterText(passwordField, 'rahasia123');
      await tester.pump();

      expect(find.text('Email wajib diisi'), findsNothing);
      expect(find.text('Format email tidak valid'), findsNothing);
      expect(find.text('Password wajib diisi'), findsNothing);
      expect(find.text('Password minimal 6 karakter'), findsNothing);
    });
  });

  group('LoginScreen - interaksi UI', () {
    testWidgets('WT-005: ikon mata mengubah password tampil/sembunyi', (
      tester,
    ) async {
      await pumpLogin(tester);

      expect(isObscured(tester, passwordField), isTrue);
      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);

      await tester.tap(find.byIcon(Icons.visibility_off_outlined));
      await tester.pump();

      expect(isObscured(tester, passwordField), isFalse);
      expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);

      await tester.tap(find.byIcon(Icons.visibility_outlined));
      await tester.pump();

      expect(isObscured(tester, passwordField), isTrue);
    });

    testWidgets('WT-006: tombol Daftar membuka route /register', (
      tester,
    ) async {
      await pumpLogin(tester);

      await tester.tap(registerButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(RegisterScreen), findsOneWidget);
    });
  });

  group('LoginScreen - kandidat bug (diperkirakan GAGAL di kode saat ini)', () {
    // Regex email di login_screen.dart: ^[\w\.\-]+@([\w\-]+\.)+[\w\-]{2,4}$
    // Karakter '+' tidak ada di bagian sebelum '@', jadi email valid seperti
    // nama+tag@gmail.com ditolak. Kalau test ini FAIL, itu temuan, bukan error test.
    testWidgets('WT-007: email dengan tanda + seharusnya dianggap valid', (
      tester,
    ) async {
      await pumpLogin(tester);

      await tester.enterText(emailField, 'nama+tag@gmail.com');
      await tester.enterText(passwordField, 'rahasia123');
      await tester.pump();

      expect(find.text('Format email tidak valid'), findsNothing);
    });
  });
}
