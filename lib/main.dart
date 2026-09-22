import 'package:flutter/material.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/routes/app_routes.dart';
import 'package:pawku/features/auth/splash_screen.dart';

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

      // Halaman awal: SplashScreen yang menampilkan logo PawKu
      home: const SplashScreen(),

      // Routing terpusat di AppRoutes
      routes: AppRoutes.routes,
    );
  }
}
