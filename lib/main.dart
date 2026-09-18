import 'package:flutter/material.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/auth_gate.dart';
import 'package:pawku/core/routes/app_routes.dart';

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

      // AuthGate menentukan halaman pertama
      // berdasarkan status login dan role user
      home: const AuthGate(),

      // Routing dipusatkan di AppRoutes
      routes: AppRoutes.routes,
    );
  }
}