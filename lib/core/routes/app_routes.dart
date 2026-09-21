import 'package:flutter/material.dart';

import 'package:pawku/features/auth/splash_screen.dart';
import 'package:pawku/features/auth/login_screen.dart';
import 'package:pawku/features/auth/register_screen.dart';
import 'package:pawku/features/auth/otp_screen.dart';
import 'package:pawku/features/auth/username_setup_screen.dart';
import 'package:pawku/features/auth/pet_setup_screen.dart';
import 'package:pawku/features/home/home_screen.dart';
import 'package:pawku/features/cat_profile/cat_list_screen.dart';

class AppRoutes {
  static const String splash = '/splash';
  static const String login = '/login';
  static const String register = '/register';
  static const String otp = '/otp';
  static const String usernameSetup = '/username-setup';
  static const String petSetup = '/pet-setup';
  static const String home = '/home';
  static const String cats = '/cats';

  static Map<String, WidgetBuilder> get routes => {
        splash: (context) => const SplashScreen(),
        login: (context) => const LoginScreen(),
        register: (context) => const RegisterScreen(),
        otp: (context) => OtpScreen(
              email: ModalRoute.of(context)!.settings.arguments as String? ??
                  '',
            ),
        usernameSetup: (context) => const UsernameSetupScreen(),
        petSetup: (context) => PetSetupScreen(
              ownerName:
                  ModalRoute.of(context)!.settings.arguments as String? ?? '',
            ),
        home: (context) => const HomeScreen(),
        cats: (context) => const CatListScreen(),
      };
}
