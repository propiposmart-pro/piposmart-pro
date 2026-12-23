import 'package:piposmart_pro/shared/widgets/management_ui.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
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
import 'package:piposmart_pro/shared/widgets/diskon_ticket.dart';
import 'package:piposmart_pro/core/constants/mascot_assets.dart';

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
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              sliver: SliverToBoxAdapter(
                child: _buildGlobalToggle(isFeatureActive, canUpdate),
              ),
            ),
            if (provider.isLoading && items.isEmpty)
              const SliverPadding(
                padding: EdgeInsets.fromLTRB(20, 18, 20, 12),
                sliver: SliverToBoxAdapter(
                  child: ManagementListSkeleton(
                    showSearch: false,
                    itemCount: 4,
                  ),
                ),
              )
            else if (items.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: const Center(
                  child: EmptyStateWidget(
                    imagePath: MascotAssets.emptyDiskon,
                    imageWidth: 200,
                    message: 'Belum ada data diskon',
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                sliver: SliverList.builder(
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _buildDiskonCard(
                        item,
                        canUpdate: canUpdate,
                        canDelete: canDelete,
                      ),
                    );
                  },
                ),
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
    final String jadwal = item.isRecurring
        ? 'Setiap: ${item.hariText}'
        : item.tanggalMulai == item.tanggalAkhir
        ? formatter.format(item.tanggalMulai)
        : '${formatter.format(item.tanggalMulai)} - '
              '${formatter.format(item.tanggalAkhir)}';

    final String displayNilai = item.nilai.toString().replaceAll(
      RegExp(r'\.0$'),
      '',
    );
    final bool isPersen = item.tipe == "persen";
    final String nilai = isPersen
        ? "$displayNilai%"
        : CurrencyFormatter.formatToRupiah(item.nilai);
    final String keterangan = isPersen
        ? 'Potongan $displayNilai% untuk setiap transaksi'
        : 'Potongan ${CurrencyFormatter.formatToRupiah(item.nilai)} untuk setiap transaksi';

    return DiskonTicket(
      nilai: nilai,
      nama: item.nama,
      keterangan: keterangan,
      jadwal: jadwal,
      active: item.isActive,
      expired: item.isExpired,
      onUbah: canUpdate ? () => _showModalForm(existing: item) : null,
      onHapus: canDelete ? () => _confirmDelete(item.id) : null,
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
              backgroundColor: AppPalette.primary,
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
