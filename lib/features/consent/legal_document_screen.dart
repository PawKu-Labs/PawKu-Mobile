import 'package:flutter/material.dart';

import 'legal_texts.dart';

/// Menampilkan satu dokumen hukum (Syarat & Ketentuan atau Kebijakan Privasi).
class LegalDocumentScreen extends StatelessWidget {
  final String title;
  final String version;
  final List<LegalSection> sections;

  const LegalDocumentScreen({
    super.key,
    required this.title,
    required this.version,
    required this.sections,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Text(
              'Versi $version  •  Diperbarui ${LegalTexts.lastUpdated}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            for (var i = 0; i < sections.length; i++) ...[
              Text(
                '${i + 1}. ${sections[i].heading}',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                sections[i].body,
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
              ),
              const SizedBox(height: 18),
            ],
          ],
        ),
      ),
    );
  }
}