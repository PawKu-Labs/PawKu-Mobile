import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseConfig {
  static const String url = 'https://qvaflmgyezrjotbkcild.supabase.co';
  static const String anonKey = 'sb_publishable_eRBjvQXnmDt3rhxeiQYi5g_ajVrKEDc';

  static Future<void> initialize() async {
    await Supabase.initialize(
      url: url,
      publishableKey: anonKey,
    );
  }
}

final supabase = Supabase.instance.client;