import 'package:flutter/material.dart';

import 'package:pawku/features/auth/login_screen.dart';
import 'package:pawku/features/auth/register_screen.dart';
import 'package:pawku/features/home/home_screen.dart';
import 'package:pawku/features/cat_profile/cat_list_screen.dart';

class AppRoutes {
  static const String login = '/login';
  static const String register = '/register';
  static const String home = '/home';
  static const String cats = '/cats';

  static Map<String, WidgetBuilder> get routes => {
        login: (context) => const LoginScreen(),
        register: (context) => const RegisterScreen(),
        home: (context) => const HomeScreen(),
        cats: (context) => const CatListScreen(),
      };
}