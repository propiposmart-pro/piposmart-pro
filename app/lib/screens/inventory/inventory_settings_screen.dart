import 'package:piposmart_pro/screens/inventory/widgets/inventory_page_header.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/screens/inventory/models/inventory_category.dart';
import 'package:piposmart_pro/screens/inventory/inventory_archived_items_screen.dart';
import 'package:piposmart_pro/screens/inventory/inventory_stock_opname_history_screen.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_category_editor_sheet.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_category_settings_card.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_settings_section_header.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_settings_tip_card.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_content_state.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_stock_reminder_card.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/providers/inventory_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

class InventorySettingsScreen extends StatefulWidget {
  const InventorySettingsScreen({super.key});

  @override
  State<InventorySettingsScreen> createState() =>
      _InventorySettingsScreenState();
}

class _InventorySettingsScreenState extends State<InventorySettingsScreen> {
  bool _reminderEnabled = false;
  String _frequency = 'Mingguan';
  String _schedule = 'Setiap Senin, 09.00';
  DateTime? _nextReminderAt;
  DateTime? _lastAdjustedAt;
  bool _settingLoaded = false;
  bool _settingDirty = false;
  bool _savingSetting = false;

  @override
  void initState() {
    super.initState();
    final inventory = context.read<InventoryProvider>();
    final cachedSetting = inventory.setting;
    if (cachedSetting != null) {
      _applySetting(cachedSetting);
      _settingLoaded = true;
    }
    Future.microtask(inventory.fetchOverview);
    Future.microtask(_loadSetting);
  }

  Future<void> _loadSetting() async {
    try {
      final data = await context.read<InventoryProvider>().fetchSetting();
      if (!mounted) return;
      setState(() {
        _applySetting(data);
        _settingLoaded = true;
      });
    } catch (_) {
      if (mounted && !_settingLoaded) setState(() => _settingLoaded = true);
    }
  }

  void _applySetting(Map<String, dynamic> data) {
    final frequency = data['reminder_frequency']?.toString() ?? 'mingguan';
    final day = data['reminder_day']?.toString() ?? 'Senin';
    final hour = (data['reminder_hour'] as num?)?.toInt() ?? 9;
    final minute = (data['reminder_minute'] as num?)?.toInt() ?? 0;
    _reminderEnabled = data['reminder_enabled'] == true;
    _frequency = '${frequency[0].toUpperCase()}${frequency.substring(1)}';
    final prefix = frequency == 'harian'
        ? 'Setiap Hari'
        : frequency == 'bulanan'
        ? 'Setiap tanggal $day'
        : 'Setiap $day';
    _schedule =
        '$prefix, ${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
    _nextReminderAt = DateTime.tryParse(
      data['next_reminder_at']?.toString() ?? '',
    )?.toLocal();
    _lastAdjustedAt = DateTime.tryParse(
      data['last_adjusted_at']?.toString() ?? '',
    )?.toLocal();
    _settingDirty = false;
  }

  Future<void> _saveReminder() async {
    if (!_settingDirty || _savingSetting) return;
    setState(() => _savingSetting = true);
    final match = RegExp(r', (\d{2}):(\d{2})').firstMatch(_schedule);
    final frequency = _frequency.toLowerCase();
    final day = frequency == 'bulanan'
        ? RegExp(r'tanggal (\d+)').firstMatch(_schedule)?.group(1) ?? '1'
        : frequency == 'mingguan'
        ? RegExp(r'Setiap ([^,]+)').firstMatch(_schedule)?.group(1) ?? 'Senin'
        : 'Senin';
    final saved = await context.read<InventoryProvider>().saveSetting({
      'reminder_enabled': _reminderEnabled,
      'reminder_frequency': frequency,
      'reminder_day': day,
      'reminder_hour': int.tryParse(match?.group(1) ?? '') ?? 9,
      'reminder_minute': int.tryParse(match?.group(2) ?? '') ?? 0,
    });
    if (saved && mounted) {
      await _loadSetting();
      if (mounted) {
        CustomToast.show(
          context,
          message: 'Pengaturan pengingat berhasil disimpan',
        );
      }
    } else if (mounted) {
      CustomToast.show(
        context,
        message: 'Pengaturan reminder gagal disimpan',
        isError: true,
      );
    }
    if (mounted) setState(() => _savingSetting = false);
  }

  @override
  Widget build(BuildContext context) => Builder(builder: _buildContent);

  Widget _buildContent(BuildContext context) => AppScaffold(
    backgroundColor: AppPalette.surface,
    body: SafeArea(
      child: Builder(
        builder: (context) {
          final categories = context
              .watch<InventoryProvider>()
              .categories
              .map(_fromApiCategory)
              .toList();
          return Column(
            children: [
              const InventoryPageHeader(title: 'Pengaturan Inventory'),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 32),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 4),
                          InventorySettingsSectionHeader(
                            title: 'Kategori Barang',
                            actionLabel: 'Tambah',
                            onAction: () => _addCategory(categories),
                          ),
                          const SizedBox(height: 10),
                          InventoryCategorySettingsCard(
                            categories: categories,
                            onEdit: _editCategory,
                            onDelete: _deleteCategory,
                          ),
                          const SizedBox(height: 12),
                          _ArchivedItemsEntry(
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    const InventoryArchivedItemsScreen(),
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          const InventorySettingsSectionHeader(
                            title: 'Sesuaikan Stok',
                          ),
                          const SizedBox(height: 10),
                          if (!_settingLoaded)
                            const SizedBox(
                              height: 210,
                              child: InventoryShimmer(
                                itemCount: 3,
                                compact: true,
                                padding: EdgeInsets.zero,
                              ),
                            )
                          else
                            InventoryStockReminderCard(
                              enabled: _reminderEnabled,
                              frequency: _frequency,
                              schedule: _schedule,
                              nextReminderLabel: _shortDate(
                                _nextReminderAt,
                                fallback: 'Sedang dijadwalkan',
                              ),
                              lastAdjustedLabel: _shortDate(
                                _lastAdjustedAt,
                                fallback: 'Belum pernah',
                              ),
                              hasChanges: _settingDirty,
                              isSaving: _savingSetting,
                              onSave: _saveReminder,
                              onEnabledChanged: (value) {
                                setState(() {
                                  _reminderEnabled = value;
                                  _settingDirty = true;
                                });
                              },
                              onFrequencyChanged: (value) {
                                setState(() {
                                  _frequency = value;
                                  _settingDirty = true;
                                });
                              },
                              onScheduleChanged: (value) {
                                setState(() {
                                  _schedule = value;
                                  _settingDirty = true;
                                });
                              },
                            ),
                          const SizedBox(height: 10),
                          _adjustmentHistoryLink(),
                          const SizedBox(height: 12),
                          const InventorySettingsTipCard(),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );

  Widget _adjustmentHistoryLink() => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: const BorderSide(color: Color(0xFFEDEFF3)),
    ),
    child: InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => const InventoryStockOpnameHistoryScreen(),
        ),
      ),
      borderRadius: BorderRadius.circular(12),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 13, vertical: 12),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: AppPalette.primarySoft,
              child: Icon(
                Icons.history_rounded,
                size: 19,
                color: AppPalette.primary,
              ),
            ),
            SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Riwayat Penyesuaian Stok',
                    style: TextStyle(fontSize: 13, fontWeight: AppFont.w700),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Lihat pemeriksaan stok yang pernah dilakukan',
                    style: TextStyle(fontSize: 10, color: AppPalette.muted),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 21,
              color: AppPalette.primary,
            ),
          ],
        ),
      ),
    ),
  );

  String _shortDate(DateTime? value, {required String fallback}) =>
      value == null
      ? fallback
      : DateFormat('d MMM • HH:mm', 'id_ID').format(value);

  InventoryCategory _fromApiCategory(Map<String, dynamic> category) {
    final name = category['name'] as String? ?? '-';
    if (name.toLowerCase().contains('packag')) {
      return InventoryCategory(
        id: category['id'] as String? ?? '',
        name: name,
        iconAsset: '03_icon_packaging_pink.webp',
        iconKey: category['icon_key'] as String? ?? '',
        backgroundColor: const Color(0xFFFFE4F1),
      );
    }
    if (name.toLowerCase().contains('pewangi') ||
        name.toLowerCase().contains('pelembut')) {
      return InventoryCategory(
        id: category['id'] as String? ?? '',
        name: name,
        iconAsset: '04_icon_pewangi_pelembut_kuning.webp',
        iconKey: category['icon_key'] as String? ?? '',
        backgroundColor: const Color(0xFFFFF3CC),
      );
    }
    if (name.toLowerCase().contains('perlengkapan')) {
      return InventoryCategory(
        id: category['id'] as String? ?? '',
        name: name,
        iconAsset: '05_icon_perlengkapan_hijau.webp',
        iconKey: category['icon_key'] as String? ?? '',
        backgroundColor: const Color(0xFFE2F9E9),
      );
    }
    return InventoryCategory(
      id: category['id'] as String? ?? '',
      name: name,
      iconAsset: '02_icon_bahan_pencucian_biru.webp',
      iconKey: category['icon_key'] as String? ?? '',
      backgroundColor: const Color(0xFFE0F6FF),
    );
  }

  void _addCategory(List<InventoryCategory> categories) =>
      InventoryCategoryEditorSheet.show(
        context,
        categories: categories,
        onSave: (name, iconKey) => _saveCategory(name: name, iconKey: iconKey),
      );

  void _editCategory(InventoryCategory category) =>
      InventoryCategoryEditorSheet.show(
        context,
        categories: context
            .read<InventoryProvider>()
            .categories
            .map(_fromApiCategory)
            .toList(),
        category: category,
        onSave: (name, iconKey) =>
            _saveCategory(id: category.id, name: name, iconKey: iconKey),
      );

  Future<bool> _saveCategory({
    String? id,
    required String name,
    required String iconKey,
  }) async {
    final provider = context.read<InventoryProvider>();
    final saved = await provider.saveCategory(
      id: id,
      name: name,
      iconKey: iconKey,
    );
    if (!saved && mounted) {
      CustomToast.show(
        context,
        message: provider.error ?? 'Kategori gagal disimpan',
        isError: true,
      );
    }
    return saved;
  }

  Future<void> _deleteCategory(InventoryCategory category) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus kategori?'),
        content: Text(
          'Kategori ${category.name} akan dihapus dari pengaturan inventory. '
          'Kategori hanya dapat dihapus jika tidak digunakan oleh barang aktif maupun barang arsip.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Hapus',
              style: TextStyle(color: AppPalette.danger),
            ),
          ),
        ],
      ),
    );
    if (shouldDelete == true && mounted) {
      final provider = context.read<InventoryProvider>();
      final deleted = await provider.deleteCategory(category.id);
      if (!deleted && mounted) {
        CustomToast.show(
          context,
          message: provider.error ?? 'Kategori gagal dihapus',
          isError: true,
        );
      }
    }
  }
}

class _ArchivedItemsEntry extends StatelessWidget {
  const _ArchivedItemsEntry({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: AppBorderSides.card,
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppPalette.primarySoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.inventory_2_outlined,
                color: AppPalette.primary,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Barang Diarsipkan',
                    style: TextStyle(
                      color: AppPalette.ink,
                      fontSize: 15,
                      fontWeight: AppFont.w700,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Lihat dan pulihkan barang yang pernah diarsipkan',
                    style: TextStyle(color: AppPalette.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppPalette.muted),
          ],
        ),
      ),
    ),
  );
}
