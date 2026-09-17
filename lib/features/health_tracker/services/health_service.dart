import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/features/health_tracker/models/health_models.dart';
import 'package:pawku/features/cat_profile/models/cat_model.dart';

class HealthService {
  // ---------- BERAT BADAN (FR-08, FR-09) ----------
  Future<List<WeightLog>> getWeightLogs(String catId) async {
    final res = await supabase
        .from('weight_logs')
        .select()
        .eq('cat_id', catId)
        .order('recorded_at', ascending: true);
    return (res as List)
        .map((e) => WeightLog.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> addWeightLog(WeightLog log) async {
    await supabase.from('weight_logs').insert(log.toJson());
  }

  Future<void> deleteWeightLog(String id) async {
    await supabase.from('weight_logs').delete().eq('id', id);
  }

  /// Berat terakhir yang tercatat, null kalau belum ada
  Future<WeightLog?> getLatestWeight(String catId) async {
    final res = await supabase
        .from('weight_logs')
        .select()
        .eq('cat_id', catId)
        .order('recorded_at', ascending: false)
        .limit(1)
        .maybeSingle();
    return res == null ? null : WeightLog.fromJson(res);
  }

  // ---------- STATUS OBESITAS (FR-07) ----------
  /// Bandingkan berat terakhir dengan standar ideal rasnya.
  /// Kalau ras tidak diisi atau belum ada di tabel standar,
  /// dipakai rentang umum kucing domestik dewasa (3.0 - 5.5 kg).
  Future<ObesityResult> calculateObesity(Cat cat) async {
    final latest = await getLatestWeight(cat.id!);
    if (latest == null) {
      return ObesityResult(
        status: ObesityStatus.unknown,
        message: 'Belum ada catatan berat badan',
      );
    }

    double minIdeal = 3.0;
    double maxIdeal = 5.5;
    bool usedBreedStandard = false;

    if (cat.breed != null && cat.breed!.trim().isNotEmpty) {
      final std = await supabase
          .from('breed_weight_standards')
          .select()
          .ilike('breed', cat.breed!.trim())
          .maybeSingle();
      if (std != null) {
        minIdeal = (std['min_ideal_weight_kg'] as num).toDouble();
        maxIdeal = (std['max_ideal_weight_kg'] as num).toDouble();
        usedBreedStandard = true;
      }
    }

    // Anak kucing (< 12 bulan) belum relevan dinilai obesitasnya
    if (cat.birthDate != null) {
      final months = DateTime.now().difference(cat.birthDate!).inDays / 30;
      if (months < 12) {
        return ObesityResult(
          status: ObesityStatus.unknown,
          currentWeight: latest.weightKg,
          message: 'Masih anak kucing, berat ideal belum bisa dinilai',
        );
      }
    }

    final w = latest.weightKg;
    ObesityStatus status;
    String msg;
    if (w < minIdeal) {
      status = ObesityStatus.underweight;
      msg = 'Berat di bawah ideal, coba konsultasi ke dokter hewan';
    } else if (w > maxIdeal) {
      status = ObesityStatus.overweight;
      msg = 'Berat di atas ideal, perhatikan porsi makan & aktivitas';
    } else {
      status = ObesityStatus.normal;
      msg = 'Berat badan dalam rentang ideal';
    }
    if (!usedBreedStandard) {
      msg += ' (pakai standar umum, ras belum terdaftar)';
    }

    return ObesityResult(
      status: status,
      currentWeight: w,
      minIdeal: minIdeal,
      maxIdeal: maxIdeal,
      message: msg,
    );
  }

  // ---------- VAKSIN (FR-10, FR-11) ----------
  Future<List<VaccineRecord>> getVaccines(String catId) async {
    final res = await supabase
        .from('vaccine_records')
        .select()
        .eq('cat_id', catId)
        .order('date_given', ascending: false);
    return (res as List)
        .map((e) => VaccineRecord.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> addVaccine(VaccineRecord v) async {
    await supabase.from('vaccine_records').insert(v.toJson());
  }

  Future<void> deleteVaccine(String id) async {
    await supabase.from('vaccine_records').delete().eq('id', id);
  }

  /// Vaksin terdekat yang belum lewat, buat ditampilkan di dashboard
  Future<VaccineRecord?> getUpcomingVaccine(String catId) async {
    final today = DateTime.now().toIso8601String().split('T').first;
    final res = await supabase
        .from('vaccine_records')
        .select()
        .eq('cat_id', catId)
        .gte('next_due_date', today)
        .order('next_due_date', ascending: true)
        .limit(1)
        .maybeSingle();
    return res == null ? null : VaccineRecord.fromJson(res);
  }

  // ---------- PENGINGAT (FR-12, FR-14, FR-15) ----------
  Future<List<Reminder>> getReminders(String catId) async {
    final res = await supabase
        .from('reminders')
        .select()
        .eq('cat_id', catId)
        .order('scheduled_time', ascending: true);
    return (res as List)
        .map((e) => Reminder.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Semua pengingat aktif milik user, buat ditampilkan di tab Jadwal
  Future<List<Map<String, dynamic>>> getAllActiveReminders() async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return [];
    final res = await supabase
        .from('reminders')
        .select('*, cats!inner(id, name, photo_url, owner_id)')
        .eq('cats.owner_id', userId)
        .eq('is_active', true)
        .order('scheduled_time', ascending: true);
    return (res as List).cast<Map<String, dynamic>>();
  }

  Future<void> addReminder(Reminder r) async {
    await supabase.from('reminders').insert(r.toJson());
  }

  Future<void> toggleReminder(String id, bool isActive) async {
    await supabase.from('reminders').update({'is_active': isActive}).eq('id', id);
  }

  Future<void> deleteReminder(String id) async {
    await supabase.from('reminders').delete().eq('id', id);
  }

  // ---------- KEHAMILAN (FR-13) ----------
  Future<List<PregnancyRecord>> getPregnancies(String catId) async {
    final res = await supabase
        .from('pregnancy_records')
        .select()
        .eq('cat_id', catId)
        .order('mating_date', ascending: false);
    return (res as List)
        .map((e) => PregnancyRecord.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> addPregnancy(PregnancyRecord p) async {
    await supabase.from('pregnancy_records').insert(p.toJson());
  }

  Future<void> deletePregnancy(String id) async {
    await supabase.from('pregnancy_records').delete().eq('id', id);
  }
}