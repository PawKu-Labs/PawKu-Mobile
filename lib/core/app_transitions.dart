import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Transisi halaman global: fade + geser halus (Android).
/// Dipasang sekali di ThemeData, berlaku untuk SEMUA MaterialPageRoute.
class SmoothPageTransitionsBuilder extends PageTransitionsBuilder {
  const SmoothPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    final behind = CurvedAnimation(
      parent: secondaryAnimation,
      curve: Curves.easeOutCubic,
    );

    // Halaman yang tertutup halaman baru: geser sedikit ke kiri.
    return SlideTransition(
      position: Tween<Offset>(
        begin: Offset.zero,
        end: const Offset(-0.04, 0),
      ).animate(behind),
      // Halaman baru: fade + geser dari kanan sedikit.
      child: FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.08, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      ),
    );
  }
}

/// Tema transisi: Android pakai versi halus di atas,
/// iOS tetap Cupertino supaya swipe-back bawaan masih jalan.
const appPageTransitionsTheme = PageTransitionsTheme(
  builders: {
    TargetPlatform.android: SmoothPageTransitionsBuilder(),
    TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
  },
);

/// Route fade + zoom halus untuk perpindahan "besar"
/// (Splash -> Onboarding, Onboarding -> Login, Login -> Home).
/// Pakai dengan pushReplacement / pushAndRemoveUntil.
Route<T> smoothRoute<T>(
  Widget page, {
  Duration duration = const Duration(milliseconds: 500),
}) {
  return PageRouteBuilder<T>(
    transitionDuration: duration,
    reverseTransitionDuration: duration,
    pageBuilder: (_, __, ___) => page,
    transitionsBuilder: (_, animation, __, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}