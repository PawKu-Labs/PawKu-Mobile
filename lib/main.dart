import 'package:flutter/material.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/auth_gate.dart';
import 'package:pawku/features/auth/login_screen.dart';
import 'package:pawku/features/auth/register_screen.dart';
import 'package:pawku/features/home/home_screen.dart';
import 'package:pawku/features/cat_profile/cat_list_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseConfig.initialize();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PawKu',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      // AuthGate yang nentuin halaman pertama:
      // belum login -> Onboarding, udah login -> dashboard sesuai role
      home: const AuthGate(),
      routes: {
        '/login': (context) => const LoginScreen(),
        '/register': (context) => const RegisterScreen(),
        '/home': (context) => const HomeScreen(),
        '/cats': (context) => const CatListScreen(),
      },
    );
  }
}