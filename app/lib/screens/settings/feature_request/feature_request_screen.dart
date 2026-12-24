import 'package:piposmart_pro/core/constants/mascot_assets.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'dart:convert';
import 'dart:io';

import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/core/utils/auth_storage.dart';
import 'package:piposmart_pro/core/utils/image_picker_helper.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

part 'widgets/feature_request_widgets.dart';

class FeatureRequestScreen extends StatefulWidget {
  const FeatureRequestScreen({super.key});

  @override
  State<FeatureRequestScreen> createState() => _FeatureRequestScreenState();
}

class _FeatureRequestScreenState extends State<FeatureRequestScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;
  String _status = 'ALL';
  String _sort = 'popular';
  String _scope = 'public';

  static const _statusLabels = <String, String>{
    'ALL': 'Semua',
    'SUBMITTED': 'Diajukan',
    'UNDER_REVIEW': 'Dipertimbangkan',
    'IN_PROGRESS': 'Dikerjakan',
    'COMPLETED': 'Selesai',
    'NOT_PLANNED': 'Belum Bisa',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await ApiClient.get(
        '/feature-requests?status=$_status&sort=$_sort&scope=$_scope&page=1&limit=100',
        token: AuthStorage.token,
      );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200 || body['status'] != true) {
        throw Exception(body['message'] ?? 'Usulan belum bisa dimuat');
      }
      if (!mounted) return;
      final rawData = body['data'];
      final rawItems = rawData is Map ? rawData['items'] : rawData;
      setState(() {
        _items = (rawItems as List? ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Usulan fitur belum bisa dimuat. Coba lagi ya.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleVote(Map<String, dynamic> item) async {
    final oldVoted = item['has_voted'] == true;
    final oldCount = (item['vote_count'] as num?)?.toInt() ?? 0;
    setState(() {
      item['has_voted'] = !oldVoted;
      item['vote_count'] = oldCount + (oldVoted ? -1 : 1);
    });
    try {
      final response = await ApiClient.post(
        '/feature-requests/${item['id']}/vote',
        token: AuthStorage.token,
      );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200 || body['status'] != true) {
        throw Exception();
      }
      final data = Map<String, dynamic>.from(body['data'] as Map);
      if (!mounted) return;
      setState(() {
        item['has_voted'] = data['has_voted'] == true;
        item['vote_count'] = (data['vote_count'] as num?)?.toInt() ?? 0;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        item['has_voted'] = oldVoted;
        item['vote_count'] = oldCount;
      });
      CustomToast.show(
        context,
        message: 'Vote belum tersimpan. Coba lagi ya.',
        isError: true,
      );
    }
  }

  Future<void> _openCreateSheet() async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _CreateFeatureRequestSheet(),
    );
    if (created == true) {
      _status = 'ALL';
      _sort = 'newest';
      _scope = 'mine';
      await _load();
    }
  }

  Future<void> _openDetail(Map<String, dynamic> item) async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _FeatureDetailSheet(item: item),
    );
    if (changed == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.chevron_left, color: Colors.black, size: 30),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: const Text(
          'Request Fitur',
          style: TextStyle(fontSize: 17, fontWeight: AppFont.w700),
        ),
        centerTitle: true,
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: SizedBox(
            height: 48,
            child: FilledButton.icon(
              onPressed: _openCreateSheet,
              style: FilledButton.styleFrom(
                backgroundColor: AppPalette.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text(
                'Usulkan Fitur',
                style: TextStyle(fontWeight: AppFont.w700),
              ),
            ),
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        color: AppPalette.primary,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Bantu tentukan fitur berikutnya',
                      style: TextStyle(fontSize: 20, fontWeight: AppFont.w700),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Lihat ide pengguna lain, beri vote, atau kirim kebutuhan usahamu.',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _SlidingScopeSelector(
                      selectedIndex: _scope == 'public' ? 0 : 1,
                      onChanged: (index) {
                        final next = index == 0 ? 'public' : 'mine';
                        if (_scope == next) return;
                        setState(() => _scope = next);
                        _load();
                      },
                    ),
                    const SizedBox(height: 14),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _statusLabels.entries.map((entry) {
                          final selected = _status == entry.key;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(entry.value),
                              selected: selected,
                              onSelected: (_) {
                                setState(() => _status = entry.key);
                                _load();
                              },
                              selectedColor: AppPalette.primary,
                              labelStyle: TextStyle(
                                color: selected
                                    ? Colors.white
                                    : Colors.blueGrey.shade700,
                                fontSize: 12,
                                fontWeight: AppFont.w600,
                              ),
                              side: BorderSide(
                                color: selected
                                    ? AppPalette.primary
                                    : Colors.grey.shade200,
                              ),
                              backgroundColor: Colors.white,
                              showCheckmark: false,
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Text(
                          'Urutkan:',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                        const SizedBox(width: 8),
                        _SortButton(
                          label: 'Terpopuler',
                          selected: _sort == 'popular',
                          onTap: () {
                            setState(() => _sort = 'popular');
                            _load();
                          },
                        ),
                        _SortButton(
                          label: 'Terbaru',
                          selected: _sort == 'newest',
                          onTap: () {
                            setState(() => _sort = 'newest');
                            _load();
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (_loading)
              const SliverFillRemaining(
                child: Center(
                  child: CircularProgressIndicator(color: AppPalette.primary),
                ),
              )
            else if (_error != null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: _error!,
                  action: _load,
                ),
              )
            else if (_items.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptyState(
                  icon: Icons.lightbulb_outline_rounded,
                  title: 'Belum ada usulan pada status ini.',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                sliver: SliverList.separated(
                  itemCount: _items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, index) => _FeatureCard(
                    item: _items[index],
                    onVote: () => _toggleVote(_items[index]),
                    onOpen: () => _openDetail(_items[index]),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
