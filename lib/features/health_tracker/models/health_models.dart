/// Semua model untuk modul kesehatan dikumpulkan di satu file
/// karena ukurannya kecil dan selalu dipakai bareng.
library;

class WeightLog {
  final String? id;
  final String catId;
  final double weightKg;
  final DateTime recordedAt;

  WeightLog({
    this.id,
    required this.catId,
    required this.weightKg,
    required this.recordedAt,
  });

  factory WeightLog.fromJson(Map<String, dynamic> json) => WeightLog(
        id: json['id'] as String?,
        catId: json['cat_id'] as String,
        weightKg: (json['weight_kg'] as num).toDouble(),
        recordedAt: DateTime.parse(json['recorded_at'] as String),
      );

  Map<String, dynamic> toJson() => {
        'cat_id': catId,
        'weight_kg': weightKg,
        'recorded_at': recordedAt.toIso8601String(),
      };
}

class VaccineRecord {
  final String? id;
  final String catId;
  final String vaccineName;
  final DateTime dateGiven;
  final DateTime? nextDueDate;
  final String? notes;

  VaccineRecord({
    this.id,
    required this.catId,
    required this.vaccineName,
    required this.dateGiven,
    this.nextDueDate,
    this.notes,
  });

  factory VaccineRecord.fromJson(Map<String, dynamic> json) => VaccineRecord(
        id: json['id'] as String?,
        catId: json['cat_id'] as String,
        vaccineName: json['vaccine_name'] as String,
        dateGiven: DateTime.parse(json['date_given'] as String),
        nextDueDate: json['next_due_date'] != null
            ? DateTime.parse(json['next_due_date'] as String)
            : null,
        notes: json['notes'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'cat_id': catId,
        'vaccine_name': vaccineName,
        'date_given': _d(dateGiven),
        'next_due_date': nextDueDate != null ? _d(nextDueDate!) : null,
        'notes': notes,
      };

  static String _d(DateTime d) => d.toIso8601String().split('T').first;

  /// Berapa hari lagi sampai jadwal berikutnya (negatif = sudah lewat)
  int? get daysUntilDue {
    if (nextDueDate == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return nextDueDate!.difference(today).inDays;
  }
}

class Reminder {
  final String? id;
  final String catId;
  final String reminderType; // feeding / bathing / weight_update
  final String scheduledTime; // format "HH:mm:ss"
  final String repeatInterval; // daily / weekly
  final bool isActive;

  Reminder({
    this.id,
    required this.catId,
    required this.reminderType,
    required this.scheduledTime,
    this.repeatInterval = 'daily',
    this.isActive = true,
  });

  factory Reminder.fromJson(Map<String, dynamic> json) => Reminder(
        id: json['id'] as String?,
        catId: json['cat_id'] as String,
        reminderType: json['reminder_type'] as String,
        scheduledTime: json['scheduled_time'] as String,
        repeatInterval: json['repeat_interval'] as String? ?? 'daily',
        isActive: json['is_active'] as bool? ?? true,
      );

  Map<String, dynamic> toJson() => {
        'cat_id': catId,
        'reminder_type': reminderType,
        'scheduled_time': scheduledTime,
        'repeat_interval': repeatInterval,
        'is_active': isActive,
      };

  String get typeLabel {
    switch (reminderType) {
      case 'feeding':
        return 'Jadwal Makan';
      case 'bathing':
        return 'Jadwal Mandi';
      case 'weight_update':
        return 'Update Berat Badan';
      default:
        return reminderType;
    }
  }

  /// "14:30:00" -> "14:30"
  String get timeLabel =>
      scheduledTime.length >= 5 ? scheduledTime.substring(0, 5) : scheduledTime;
}

class PregnancyRecord {
  final String? id;
  final String catId;
  final DateTime matingDate;
  final String? notes;

  PregnancyRecord({
    this.id,
    required this.catId,
    required this.matingDate,
    this.notes,
  });

  factory PregnancyRecord.fromJson(Map<String, dynamic> json) =>
      PregnancyRecord(
        id: json['id'] as String?,
        catId: json['cat_id'] as String,
        matingDate: DateTime.parse(json['mating_date'] as String),
        notes: json['notes'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'cat_id': catId,
        'mating_date': matingDate.toIso8601String().split('T').first,
        'notes': notes,
      };

  /// HPL dihitung on-the-fly (rata-rata masa kehamilan kucing 63 hari),
  /// sengaja TIDAK disimpan sebagai kolom -- hindari redundansi (3NF).
  static const int gestationDays = 63;

  DateTime get estimatedDueDate =>
      matingDate.add(const Duration(days: gestationDays));

  /// Rentang perkiraan lahir (kucing normalnya 61-67 hari)
  DateTime get dueDateEarliest => matingDate.add(const Duration(days: 61));
  DateTime get dueDateLatest => matingDate.add(const Duration(days: 67));

  int get daysPregnant => DateTime.now().difference(matingDate).inDays;

  int get daysRemaining {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return estimatedDueDate.difference(today).inDays;
  }

  double get progress => (daysPregnant / gestationDays).clamp(0.0, 1.0);
}

/// Hasil perhitungan status obesitas (FR-07)
enum ObesityStatus { underweight, normal, overweight, unknown }

class ObesityResult {
  final ObesityStatus status;
  final double? currentWeight;
  final double? minIdeal;
  final double? maxIdeal;
  final String message;

  ObesityResult({
    required this.status,
    this.currentWeight,
    this.minIdeal,
    this.maxIdeal,
    required this.message,
  });

  String get label {
    switch (status) {
      case ObesityStatus.underweight:
        return 'Kurus';
      case ObesityStatus.normal:
        return 'Normal';
      case ObesityStatus.overweight:
        return 'Kegemukan';
      case ObesityStatus.unknown:
        return 'Belum diketahui';
    }
  }
}