import 'package:piposmart_pro/shared/widgets/management_ui.dart';
// ignore_for_file: use_build_context_synchronously
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/providers/app_provider.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../../providers/diskon_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../data/models/diskon_model.dart';
import '../../../shared/widgets/custom_toast.dart';
import '../../../shared/widgets/currency_formatter.dart';
import './diskon_form_screen.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

class DiskonListScreen extends StatefulWidget {
  const DiskonListScreen({super.key});

  @override
  State<DiskonListScreen> createState() => _DiskonListScreenState();
}

class _DiskonListScreenState extends State<DiskonListScreen> {
  bool _isGlobalFeatureLoading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<DiskonProvider>().fetchDiscounts();
      }
    });
  }

  Future<void> _toggleGlobalFeature(bool value) async {
    setState(() => _isGlobalFeatureLoading = true);

    final res = await context.read<AppProvider>().updateOutletProfile(
      isFiturDiskon: value ? 1 : 0,
    );

    if (mounted) {
      setState(() => _isGlobalFeatureLoading = false);
      if (res['success']) {
        CustomToast.show(
          context,
          message: "Fitur diskon ${value ? 'diaktifkan' : 'dinonaktifkan'}",
        );
      } else {
        CustomToast.show(context, message: res['message'], isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DiskonProvider>();
    final appProv = context.watch<AppProvider>();
    final auth = context.watch<AuthProvider>();
    final canCreate = auth.canAccess('diskon', 'create');
    final canUpdate = auth.canAccess('diskon', 'update');
    final canDelete = auth.canAccess('diskon', 'delete');

    // MENGGUNAKAN MODEL OUTLET BARU: Ambil dari getter outlet
    final bool isFeatureActive = appProv.outlet?.isFiturDiskon == 1;
    final items = provider.discounts;
    final activeCount = items.where((e) => e.isActive).length;

    return ManagementScaffold(
      title: 'Diskon',
      light: true,
      subtitle: '${items.length} promo  •  $activeCount aktif',
      actionLabel: canCreate ? 'Tambah Diskon' : null,
      onAction: canCreate ? () => _showModalForm() : null,
      body: RefreshIndicator(
        onRefresh: () => provider.fetchDiscounts(),
        color: AppPalette.primary,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
          children: [
            _buildGlobalToggle(isFeatureActive, canUpdate),
            if (provider.isLoading && items.isEmpty)
              const ManagementListSkeleton(showSearch: false, itemCount: 4)
            else if (items.isEmpty)
              const ManagementEmpty(
                icon: Icons.local_offer_outlined,
                message: 'Belum ada data diskon',
              )
            else
              for (final item in items)
                _buildDiskonCard(
                  item,
                  canUpdate: canUpdate,
                  canDelete: canDelete,
                ),
          ],
        ),
      ),
    );
  }

  Widget _buildGlobalToggle(bool isActive, bool canUpdate) {
    return ManagementCard(
      child: Row(
        children: [
          ManagementIconTile(icon: Icons.percent_rounded, active: isActive),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Fitur Diskon',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: AppFont.w800,
                    color: AppPalette.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  isActive ? 'Muncul di menu transaksi' : 'Sedang dimatikan',
                  style: const TextStyle(fontSize: 12, color: AppPalette.muted),
                ),
              ],
            ),
          ),
          _isGlobalFeatureLoading
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: AppCircularLoader(
                    strokeWidth: 2.5,
                    color: AppPalette.primary,
                  ),
                )
              : Switch(
                  value: isActive,
                  onChanged: canUpdate ? _toggleGlobalFeature : null,
                  activeThumbColor: Colors.white,
                  activeTrackColor: AppPalette.primary,
                ),
        ],
      ),
    );
  }

  Widget _buildDiskonCard(
    Diskon item, {
    required bool canUpdate,
    required bool canDelete,
  }) {
    final DateFormat formatter = DateFormat('dd MMM yyyy');
    final String jadwalUtama = item.isRecurring
        ? 'Setiap: ${item.hariText}'
        : formatter.format(item.tanggalMulai);
    final String? jadwalLanjutan = item.isRecurring
        ? 'Sampai: ${formatter.format(item.tanggalAkhir)}'
        : item.tanggalMulai == item.tanggalAkhir
        ? null
        : 'Sampai: ${formatter.format(item.tanggalAkhir)}';

    String displayNilai = item.nilai.toString().replaceAll(RegExp(r'\.0$'), '');
    String potongan = item.tipe == "persen"
        ? "$displayNilai%"
        : CurrencyFormatter.formatToRupiah(item.nilai);

    return ManagementCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 104,
                padding: const EdgeInsets.all(10),
                color: item.isActive ? AppPalette.primary : AppPalette.muted,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FittedBox(
                      child: Text(
                        potongan,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: AppFont.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const Text(
                      'POTONGAN',
                      style: TextStyle(
                        fontSize: 10,
                        letterSpacing: 1,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 0, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.nama,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: AppFont.w800,
                          color: AppPalette.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        [jadwalUtama, ?jadwalLanjutan].join('\n'),
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: AppPalette.muted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ManagementStatusPill(
                        label: item.isActive ? 'Aktif' : 'Nonaktif',
                        active: item.isActive,
                      ),
                    ],
                  ),
                ),
              ),
              Align(
                alignment: Alignment.topCenter,
                child: ManagementActionMenu(
                  onEdit: canUpdate
                      ? () => _showModalForm(existing: item)
                      : null,
                  onDelete: canDelete ? () => _confirmDelete(item.id) : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showModalForm({Diskon? existing}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DiskonFormScreen(existing: existing),
      ),
    );
  }

  void _confirmDelete(String id) {
    HapticFeedback.heavyImpact();
    final scaffoldContext = context;
    showDialog(
      context: context,
      builder: (dContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          "Hapus Diskon?",
          style: TextStyle(fontWeight: AppFont.w700),
        ),
        content: const Text(
          "Diskon yang sudah digunakan dalam transaksi tidak dapat dihapus.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dContext),
            child: const Text(
              "BATAL",
              style: TextStyle(color: Colors.grey, fontWeight: AppFont.w700),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              final provider = scaffoldContext.read<DiskonProvider>();
              Navigator.pop(dContext);
              final res = await provider.deleteDiscount(id);
              if (!mounted) return;
              if (res['success']) {
                CustomToast.show(
                  scaffoldContext,
                  message: "Diskon berhasil dihapus",
                );
              } else {
                CustomToast.show(
                  scaffoldContext,
                  message: res['message'],
                  isError: true,
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 0,
            ),
            child: const Text(
              "HAPUS",
              style: TextStyle(color: Colors.white, fontWeight: AppFont.w700),
            ),
          ),
        ],
      ),
    );
  }
}
