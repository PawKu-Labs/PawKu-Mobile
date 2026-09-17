class Cat {
  final String? id;
  final String name;
  final String? photoUrl;
  final String? breed;
  final DateTime? birthDate;
  final String? gender; // 'jantan' / 'betina'
  final bool isNeutered;

  Cat({
    this.id,
    required this.name,
    this.photoUrl,
    this.breed,
    this.birthDate,
    this.gender,
    this.isNeutered = false,
  });

  factory Cat.fromJson(Map<String, dynamic> json) {
    return Cat(
      id: json['id'] as String?,
      name: json['name'] as String,
      photoUrl: json['photo_url'] as String?,
      breed: json['breed'] as String?,
      birthDate: json['birth_date'] != null
          ? DateTime.parse(json['birth_date'] as String)
          : null,
      gender: json['gender'] as String?,
      isNeutered: json['is_neutered'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'photo_url': photoUrl,
      'breed': breed,
      'birth_date': birthDate?.toIso8601String().split('T').first,
      'gender': gender,
      'is_neutered': isNeutered,
    };
  }

  /// Umur dihitung on-the-fly dari birth_date, sengaja TIDAK disimpan
  /// sebagai kolom terpisah di database (hindari redundansi/data basi).
  String get ageLabel {
    if (birthDate == null) return 'Umur tidak diketahui';
    final now = DateTime.now();
    int years = now.year - birthDate!.year;
    int months = now.month - birthDate!.month;
    if (now.day < birthDate!.day) months--;
    if (months < 0) {
      years--;
      months += 12;
    }
    if (years > 0) {
      return months > 0 ? '$years thn $months bln' : '$years tahun';
    }
    return '$months bulan';
  }
}