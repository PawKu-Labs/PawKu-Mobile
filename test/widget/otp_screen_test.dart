import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawku/features/auth/otp_screen.dart';

/// Widget test OtpScreen.
/// Tidak ada satupun test di sini yang benar-benar memicu panggilan Supabase:
/// _handleVerify berhenti lebih dulu kalau OTP < 6 digit, _handleResend
/// berhenti lebih dulu kalau cooldown belum habis. Karena semua test di bawah
/// sengaja tidak memenuhi kondisi itu, Supabase.initialize() tidak diperlukan.
void main() {
  final otpField = find.byType(TextFormField);
  final nextButton = find.widgetWithText(ElevatedButton, 'Lanjut');
  final resendButtonFinder = find.byType(TextButton);

  Future<void> pumpOtp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // OtpScreen punya Timer.periodic (cooldown 60 detik) yang aktif sejak
    // initState. Kalau widget tidak di-unmount sebelum test selesai, timer
    // itu masih "pending" dan flutter_test akan melempar error di akhir
    // test. Meng-unmount widget (ganti dengan widget kosong) memicu
    // dispose(), yang membatalkan timer tersebut.
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
    });

    await tester.pumpWidget(
      const MaterialApp(home: OtpScreen(email: 'budi@gmail.com')),
    );
  }

  group('OtpScreen - kondisi awal', () {
    testWidgets('OT-001: email yang dikirim ditampilkan di layar', (
      tester,
    ) async {
      await pumpOtp(tester);

      expect(find.text('budi@gmail.com'), findsOneWidget);
    });

    testWidgets(
      'OT-002: saat pertama dibuka, cooldown 60 detik aktif dan tombol kirim ulang nonaktif',
      (tester) async {
        await pumpOtp(tester);

        expect(find.text('kirim ulang kode (60 s)'), findsOneWidget);

        final resendButton = tester.widget<TextButton>(resendButtonFinder);
        expect(resendButton.onPressed, isNull);
      },
    );
  });

  group('OtpScreen - validasi input', () {
    testWidgets(
      'OT-003: submit dengan kurang dari 6 digit menampilkan peringatan',
      (tester) async {
        await pumpOtp(tester);

        await tester.enterText(otpField, '123');
        await tester.tap(nextButton);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(
          find.text('Masukkan 6 digit kode verifikasi terlebih dahulu.'),
          findsOneWidget,
        );
      },
    );

    testWidgets('OT-004: field OTP hanya menerima angka dan maksimal 6 digit', (
      tester,
    ) async {
      await pumpOtp(tester);

      await tester.enterText(otpField, '12a3b4c5d6e7');
      await tester.pump();

      final controller = tester.widget<TextFormField>(otpField).controller!;
      expect(controller.text, '123456');
    });
  });

  group('OtpScreen - cooldown', () {
    testWidgets(
      'OT-005: setelah 60 detik, tombol kirim ulang aktif dan teks berubah',
      (tester) async {
        await pumpOtp(tester);

        await tester.pump(const Duration(seconds: 60));

        expect(find.text('kirim ulang kode'), findsOneWidget);
        expect(find.text('kirim ulang kode (60 s)'), findsNothing);

        final resendButton = tester.widget<TextButton>(resendButtonFinder);
        expect(resendButton.onPressed, isNotNull);
      },
    );
  });
}
