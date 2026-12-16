import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'dart:convert';
import 'package:flutter/services.dart';

import '../widgets/auth_theme.dart';

import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/data/models/legal_document_model.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:flutter/material.dart';

enum LegalDocumentType { terms, privacy }

class LegalDocumentPage extends StatefulWidget {
  final LegalDocumentType type;

  const LegalDocumentPage({super.key, required this.type});

  @override
  State<LegalDocumentPage> createState() => _LegalDocumentPageState();
}

class _LegalDocumentPageState extends State<LegalDocumentPage> {
  late Future<LegalDocumentModel> _document = _fetchDocument();

  @override
  void didUpdateWidget(covariant LegalDocumentPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.type != widget.type) _document = _fetchDocument();
  }

  String get _typeKey {
    switch (widget.type) {
      case LegalDocumentType.terms:
        return 'terms';
      case LegalDocumentType.privacy:
        return 'privacy';
    }
  }

  String get _fallbackTitle {
    switch (widget.type) {
      case LegalDocumentType.terms:
        return 'Syarat & Ketentuan';
      case LegalDocumentType.privacy:
        return 'Kebijakan Privasi';
    }
  }

  Future<LegalDocumentModel> _fetchDocument() async {
    final response = await ApiClient.get('/legal-documents/$_typeKey');
    final decoded = jsonDecode(response.body);

    if (response.statusCode != 200 || decoded['status'] != true) {
      throw Exception(decoded['message'] ?? 'Gagal memuat dokumen legal');
    }

    return LegalDocumentModel.fromJson(decoded['data'] ?? {});
  }

  List<_LegalSection> _parseSections(String body) {
    final normalized = body.replaceAll('\r\n', '\n').trim();
    if (normalized.isEmpty) return const [];

    final lines = normalized.split('\n');
    final sections = <_LegalSection>[];
    String? currentTitle;
    final buffer = <String>[];

    void flush() {
      final content = buffer.join('\n').trim();
      if (content.isEmpty && currentTitle == null) return;
      sections.add(
        _LegalSection(title: currentTitle ?? 'Informasi', content: content),
      );
      buffer.clear();
    }

    for (final rawLine in lines) {
      final line = rawLine.trimRight();
      if (line.startsWith('## ')) {
        flush();
        currentTitle = line.substring(3).trim();
        continue;
      }
      buffer.add(line);
    }
    flush();

    if (sections.isEmpty) {
      return [_LegalSection(title: 'Informasi', content: normalized)];
    }
    return sections;
  }

  @override
  Widget build(BuildContext context) {
    return withAuthTheme(
      context,
      AppScaffold(
        backgroundColor: const Color(0xFFF4F6FA),
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: AppPalette.primary,
          surfaceTintColor: Colors.transparent,
          systemOverlayStyle: SystemUiOverlayStyle.dark,
          leadingWidth: 112,
          leading: TextButton.icon(
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(Icons.chevron_left, size: 20),
            label: const Text('Kembali'),
          ),
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(1),
            child: Divider(height: 1, color: Color(0xFFE5EAF0)),
          ),
        ),
        body: SafeArea(
          top: false,
          child: FutureBuilder<LegalDocumentModel>(
            future: _document,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: AppCircularLoader(color: AppPalette.primary),
                );
              }

              final doc = snapshot.data;
              final sections = doc == null
                  ? const <_LegalSection>[]
                  : _parseSections(doc.body);
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                itemCount: 1 + (doc == null ? 1 : sections.length),
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  if (index == 0) return _buildHeader(doc);
                  if (doc == null) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Dokumen belum berhasil dimuat.'),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: () => setState(() {
                            _document = _fetchDocument();
                          }),
                          child: const Text('Coba lagi'),
                        ),
                      ],
                    );
                  }
                  return _LegalSectionView(section: sections[index - 1]);
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(LegalDocumentModel? doc) {
    final effectiveLabel = doc?.effectiveLabel.trim() ?? '';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppPalette.primaryDeep,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                widget.type == LegalDocumentType.terms
                    ? Icons.description_outlined
                    : Icons.shield_outlined,
                color: Colors.white,
                size: 24,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      doc?.title ?? _fallbackTitle,
                      style: const TextStyle(
                        fontSize: 27,
                        height: 1.15,
                        fontWeight: AppFont.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  if (effectiveLabel.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        effectiveLabel,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegalSection {
  final String title;
  final String content;

  const _LegalSection({required this.title, required this.content});
}

class _LegalSectionView extends StatelessWidget {
  final _LegalSection section;

  const _LegalSectionView({required this.section});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE1E6EF)),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                section.title,
                style: const TextStyle(
                  fontSize: 18,
                  height: 1.3,
                  fontWeight: AppFont.w700,
                  color: AppPalette.primaryDeep,
                ),
              ),
            ),
            if (section.content.isNotEmpty) ...[
              const SizedBox(height: 8),
              SelectableText(
                section.content,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.65,
                  color: Color(0xFF46546A),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
