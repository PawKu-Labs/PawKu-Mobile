import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pawku/core/supabase_client.dart';

/// Paket langganan Premium Pemilik Kucing (tabel owner_premium_plans).
class OwnerPremiumPlan {
  final String id;
  final String code;
  final String name;
  final String? description;
  final int price;
  final int durationDays;

  const OwnerPremiumPlan({
    required this.id,
    required this.code,
    required this.name,
    required this.description,
    required this.price,
    required this.durationDays,
  });

  factory OwnerPremiumPlan.fromJson(Map<String, dynamic> j) {
    return OwnerPremiumPlan(
      id: j['id'] as String,
      code: j['code'] as String,
      name: j['name'] as String,
      description: j['description'] as String?,
      price: (j['price'] as num).toInt(),
      durationDays: (j['duration_days'] as num).toInt(),
    );
  }

  String get durationLabel {
    if (durationDays < 30) return '$durationDays hari';
    final months = (durationDays / 30).round();
    return durationDays >= 360 ? '12 bulan' : '$months bulan';
  }
}

/// Status langganan Premium Pemilik Kucing milik user yang login.
class OwnerPremiumStatus {
  final String tier; // free | trial | premium
  final DateTime? expiresAt;
  final bool active;
  final bool trialAvailable;

  const OwnerPremiumStatus({
    required this.tier,
    required this.expiresAt,
    required this.active,
    required this.trialAvailable,
  });

  const OwnerPremiumStatus.free()
      : tier = 'free',
        expiresAt = null,
        active = false,
        trialAvailable = true;

  factory OwnerPremiumStatus.fromJson(Map<String, dynamic> j) {
    final raw = j['expires_at'] as String?;
    return OwnerPremiumStatus(
      tier: j['tier'] as String? ?? 'free',
      expiresAt: raw != null ? DateTime.tryParse(raw)?.toLocal() : null,
      active: j['premium_active'] as bool? ?? false,
      trialAvailable: j['trial_available'] as bool? ?? false,
    );
  }

  bool get isTrial => active && tier == 'trial';

  /// Pernah berlangganan tetapi sudah berakhir.
  bool get expired => !active && expiresAt != null;

  int? get daysLeft {
    if (!active || expiresAt == null) return null;
    final hours = expiresAt!.difference(DateTime.now()).inHours;
    return hours <= 0 ? 0 : (hours / 24).ceil();
  }
}

/// Pesanan pembayaran QRIS yang dibuat oleh Edge Function create-qris-order.
class OwnerPremiumOrder {
  final String orderId;
  final String planName;
  final int amount;
  final String? qrString;
  final String? qrUrl;
  final DateTime expiresAt;

  const OwnerPremiumOrder({
    required this.orderId,
    required this.planName,
    required this.amount,
    required this.qrString,
    required this.qrUrl,
    required this.expiresAt,
  });

  factory OwnerPremiumOrder.fromJson(Map<String, dynamic> j) {
    return OwnerPremiumOrder(
      orderId: j['order_id'] as String,
      planName: j['plan_name'] as String? ?? '',
      amount: (j['amount'] as num).toInt(),
      qrString: j['qr_string'] as String?,
      qrUrl: j['qr_url'] as String?,
      expiresAt: DateTime.parse(j['expires_at'] as String).toLocal(),
    );
  }
}

class OwnerPremiumService {
  Future<OwnerPremiumStatus> getMyStatus() async {
    final res = await supabase.rpc('my_owner_premium');
    final row = res is List ? (res.isEmpty ? null : res.first) : res;
    if (row == null) return const OwnerPremiumStatus.free();
    return OwnerPremiumStatus.fromJson(Map<String, dynamic>.from(row as Map));
  }

  Future<List<OwnerPremiumPlan>> getPlans() async {
    final res = await supabase
        .from('owner_premium_plans')
        .select()
        .eq('is_active', true)
        .order('sort_order');
    return (res as List)
        .map((e) => OwnerPremiumPlan.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// Mulai percobaan gratis 7 hari (sekali per akun). Melempar
  /// PostgrestException dengan pesan dari database kalau ditolak.
  Future<OwnerPremiumStatus> startTrial() async {
    await supabase.rpc('start_owner_premium_trial');
    return getMyStatus();
  }

  /// Buat (atau ambil ulang yang masih berlaku) pesanan QRIS untuk paket ini.
  /// Harga dibaca server dari database; app hanya mengirim kode paket.
  ///
  /// [product]: 'owner' (Premium Pemilik Kucing, tabel owner_premium_plans)
  /// atau 'mitra' (Premium Mitra, tabel premium_plans). Pembuatan pesanan
  /// dan pengecekan status dipakai bersama oleh kedua produk.
  Future<OwnerPremiumOrder> createQrisOrder(
    String planCode, {
    String product = 'owner',
  }) async {
    try {
      final res = await supabase.functions.invoke(
        'create-qris-order',
        body: {'product': product, 'plan_code': planCode},
      );
      final data = res.data;
      if (data is! Map) throw Exception('Respons server tidak valid');
      return OwnerPremiumOrder.fromJson(Map<String, dynamic>.from(data));
    } on FunctionException catch (e) {
      final d = e.details;
      final msg = d is Map ? d['error'] as String? : (d is String ? d : null);
      throw Exception(msg ?? 'Gagal membuat pembayaran (kode ${e.status})');
    }
  }

  /// Status pesanan: pending | paid | expired | failed (null kalau tidak ada).
  Future<String?> getOrderStatus(String orderId) async {
    final row = await supabase
        .from('premium_orders')
        .select('status')
        .eq('order_id', orderId)
        .maybeSingle();
    return row?['status'] as String?;
  }
}