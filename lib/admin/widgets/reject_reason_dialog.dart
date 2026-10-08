import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';

const _quickReasons = [
  'Foto usaha kurang jelas atau tidak sesuai',
  'Alamat atau titik peta tidak sesuai',
  'Data usaha belum lengkap',
  'Jenis usaha tidak sesuai dengan layanannya',
  'Deskripsi atau aturan belum diisi',
];

/// Dialog admin untuk menolak pendaftaran Mitra: alasan wajib diisi dan akan
/// dilihat pemilik di aplikasinya. Mengembalikan teks alasan, atau null kalau
/// dibatalkan.
Future<String?> showRejectReasonDialog(
  BuildContext context, {
  required String mitraName,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _RejectReasonDialog(mitraName: mitraName),
  );
}

class _RejectReasonDialog extends StatefulWidget {
  final String mitraName;
  const _RejectReasonDialog({required this.mitraName});

  @override
  State<_RejectReasonDialog> createState() => _RejectReasonDialogState();
}

class _RejectReasonDialogState extends State<_RejectReasonDialog> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _addQuick(String reason) {
    final current = _controller.text.trim();
    if (current.contains(reason)) return;
    setState(() {
      _controller.text = current.isEmpty ? reason : '$current. $reason';
      _controller.selection =
          TextSelection.collapsed(offset: _controller.text.length);
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, _controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tolak Pendaftaran'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tulis alasan penolakan "${widget.mitraName}". Pemilik akan '
                'membacanya di aplikasi.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 0,
                children: [
                  for (final r in _quickReasons)
                    ActionChip(
                      label: Text(r, style: const TextStyle(fontSize: 11.5)),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _addQuick(r),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _controller,
                maxLines: 4,
                maxLength: 300,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Mis. foto usaha belum jelas, mohon unggah ulang',
                ),
                validator: (v) {
                  final s = (v ?? '').trim();
                  if (s.isEmpty) return 'Alasan wajib diisi';
                  if (s.length < 5) return 'Tulis alasan yang lebih jelas';
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        TextButton(
          onPressed: _submit,
          child: const Text('Tolak',
              style: TextStyle(
                  color: AppColors.danger, fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }
}