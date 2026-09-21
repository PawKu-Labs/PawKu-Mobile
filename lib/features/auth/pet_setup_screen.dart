import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/utils/app_feedback.dart';
import 'package:pawku/features/auth/widgets/auth_progress_bar.dart';
import 'package:pawku/core/auth_gate.dart';

class PetSetupScreen extends StatefulWidget {
  final String ownerName;

  const PetSetupScreen({super.key, required this.ownerName});

  @override
  State<PetSetupScreen> createState() => _PetSetupScreenState();
}

class _PetSetupScreenState extends State<PetSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _weightController = TextEditingController();

  String? _selectedRas;
  String _jenisKelamin = 'jantan';
  DateTime? _tanggalLahir;
  bool _isLoading = false;

  final List<String> _rasList = [
    'Domestik / Kampung',
    'Persia',
    'Maine Coon',
    'Ragdoll',
    'British Shorthair',
    'Scottish Fold',
    'Siamese',
    'Bengal',
    'Sphynx',
    'Anggora',
    'Russian Blue',
    'Birman',
    'Norwegian Forest',
    'Abyssinian',
    'Lainnya',
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _tanggalLahir ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.primary,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _tanggalLahir = picked;
      });
    }
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) {
      AppFeedback.showWarning(
        context,
        message: 'Harap periksa dan lengkapi data kucing Anda.',
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final userId = supabase.auth.currentUser?.id;

      if (userId == null) {
        throw Exception(
          'Sesi pengguna tidak ditemukan. Silakan masuk kembali.',
        );
      }

      final weight = _weightController.text.trim().isNotEmpty
          ? double.tryParse(_weightController.text.replaceAll(',', '.'))
          : null;

      // Simpan data profil terlebih dahulu.
      // onboarding_completed masih false sampai data kucing berhasil disimpan.
      await supabase.from('profiles').upsert({
        'id': userId,
        'full_name': widget.ownerName,
        'onboarding_completed': false,
      });

      // Simpan data kucing.
      await supabase.from('cats').insert({
        'owner_id': userId,
        'name': _nameController.text.trim(),
        'breed': _selectedRas,
        'gender': _jenisKelamin,
        'birth_date': _tanggalLahir != null
            ? _tanggalLahir!.toIso8601String().split('T').first
            : null,
        'weight': weight,
      });

      // Semua data berhasil disimpan.
      // Tandai onboarding sudah selesai.
      await supabase
          .from('profiles')
          .update({'onboarding_completed': true})
          .eq('id', userId);

      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const AuthGate(),
          transitionsBuilder: (_, animation, __, child) {
            return FadeTransition(opacity: animation, child: child);
          },
          transitionDuration: const Duration(milliseconds: 400),
        ),
        (route) => false,
      );
    } catch (e) {
      if (mounted) {
        AppFeedback.showError(
          context,
          title: 'Gagal Menyimpan',
          message: AppFeedback.getErrorMessage(e),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
      ),
    );

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // App bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 20,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),

            // Progress
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: const AuthProgressBar(totalSteps: 4, currentStep: 4),
            ),

            const SizedBox(height: 24),

            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Data peliharaanmu',
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Isi informasi dasar kucingmu',
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Form
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Nama
                      _buildSectionLabel('Nama'),
                      const SizedBox(height: 8),

                      TextFormField(
                        controller: _nameController,
                        style: _fieldTextStyle,
                        decoration: _inputDecoration('Nama kucingmu'),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Nama peliharaan wajib diisi';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 20),

                      // Ras
                      _buildSectionLabel('Ras'),
                      const SizedBox(height: 8),

                      DropdownButtonFormField<String>(
                        value: _selectedRas,
                        style: _fieldTextStyle,
                        icon: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: AppColors.textSecondary,
                        ),
                        decoration: _inputDecoration('Pilih ras'),
                        dropdownColor: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        items: _rasList
                            .map(
                              (r) => DropdownMenuItem(
                                value: r,
                                child: Text(r, style: _fieldTextStyle),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          setState(() {
                            _selectedRas = val;
                          });
                        },
                      ),

                      const SizedBox(height: 20),

                      // Jenis Kelamin
                      _buildSectionLabel('Jenis kelamin'),
                      const SizedBox(height: 10),

                      Row(
                        children: [
                          Expanded(
                            child: _GenderOption(
                              label: 'Jantan',
                              icon: Icons.male_rounded,
                              selected: _jenisKelamin == 'jantan',
                              onTap: () {
                                setState(() {
                                  _jenisKelamin = 'jantan';
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _GenderOption(
                              label: 'Betina',
                              icon: Icons.female_rounded,
                              selected: _jenisKelamin == 'betina',
                              onTap: () {
                                setState(() {
                                  _jenisKelamin = 'betina';
                                });
                              },
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 20),

                      // Tanggal Lahir
                      _buildSectionLabel('Tanggal lahir'),
                      const SizedBox(height: 8),

                      GestureDetector(
                        onTap: _pickDate,
                        child: Container(
                          height: 50,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF7F7FA),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE0E0E0)),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _tanggalLahir != null
                                      ? _formatDate(_tanggalLahir!)
                                      : 'Pilih tanggal lahir',
                                  style: TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: _tanggalLahir != null
                                        ? AppColors.textPrimary
                                        : AppColors.textSecondary.withValues(
                                            alpha: 0.6,
                                          ),
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.calendar_today_outlined,
                                size: 18,
                                color: AppColors.textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Berat Badan
                      _buildSectionLabel('Berat badan'),
                      const SizedBox(height: 8),

                      TextFormField(
                        controller: _weightController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        style: _fieldTextStyle,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d+[,.]?\d{0,2}'),
                          ),
                        ],
                        decoration: _inputDecoration('0').copyWith(
                          suffixIcon: Container(
                            margin: const EdgeInsets.only(right: 12),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'kg',
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          suffixIconConstraints: const BoxConstraints(),
                        ),
                      ),

                      const SizedBox(height: 32),

                      // Tombol
                      SizedBox(
                        height: 52,
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : _handleSave,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30),
                            ),
                            textStyle: const TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          child: _isLoading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Lanjut'),
                        ),
                      ),

                      const SizedBox(height: 36),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontFamily: 'Montserrat',
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.primary,
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        fontFamily: 'Montserrat',
        fontSize: 14,
        color: AppColors.textSecondary.withValues(alpha: 0.6),
      ),
      filled: true,
      fillColor: const Color(0xFFF7F7FA),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.danger),
      ),
    );
  }

  TextStyle get _fieldTextStyle => const TextStyle(
    fontFamily: 'Montserrat',
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
  );
}

class _GenderOption extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _GenderOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 50,
        decoration: BoxDecoration(
          color: selected ? AppColors.primarySoft : const Color(0xFFF7F7FA),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.primary : const Color(0xFFE0E0E0),
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 20,
              color: selected ? AppColors.primary : AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: selected ? AppColors.primary : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
