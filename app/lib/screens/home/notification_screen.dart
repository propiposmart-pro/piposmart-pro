import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import '../../shared/widgets/tappable_notification_image.dart';
import '../../shared/widgets/notification_permission_banner.dart';
import '../../core/service/fcm_service.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../providers/notification_provider.dart';
import '../../data/models/notif_model.dart';
import '../../core/utils/api_client.dart';
import '../../shared/widgets/app_cached_network_image.dart';
import 'notification_detail_screen.dart'; // Import screen detail baru
import '../../core/service/notification_navigation_service.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/constants/mascot_assets.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen>
    with WidgetsBindingObserver {
  int _activeTab = 0;
  bool _isSelectionMode = false;
  Set<int> _selectedIds = {};
  final Set<int> _openingIds = {};
  NotificationPermissionFlowState? _permissionState;
  bool _enablingPermission = false;

  Future<void> _refreshPermissionState() async {
    try {
      final state = await FCMService.getPermissionState();
      if (mounted) setState(() => _permissionState = state);
    } catch (_) {
      // Do not show an inaccurate denied banner when the platform check fails.
    }
  }

  Future<void> _enablePermission() async {
    if (_enablingPermission) return;
    setState(() => _enablingPermission = true);
    try {
      await FCMService.ensureNotificationReadiness(
        context: context,
        userInitiated: true,
        reason: 'notification_banner',
      );
      await _refreshPermissionState();
    } finally {
      if (mounted) setState(() => _enablingPermission = false);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<NotificationProvider>().fetchNotifications(force: true);
        _refreshPermissionState();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (mounted && state == AppLifecycleState.resumed) {
      context.read<NotificationProvider>().fetchNotifications(force: true);
      _refreshPermissionState();
    }
  }

  static const _langgananKategori = {
    'MEMBERSHIP',
    'SUBSCRIPTION',
    'LANGGANAN',
    'BILLING',
  };

  bool _inActiveTab(NotifModel n) {
    final isLangganan = _langgananKategori.contains(n.kategori.toUpperCase());
    return _activeTab == 1 ? isLangganan : !isLangganan;
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: _buildAppBar(),
      body: Column(
        children: [
          if (_permissionState != null &&
              _permissionState != NotificationPermissionFlowState.authorized)
            NotificationPermissionBanner(
              onEnable: _enablePermission,
              isBusy: _enablingPermission,
            ),
          _buildHeaderTools(),
          Expanded(
            child: Consumer<NotificationProvider>(
              builder: (context, prov, _) {
                if (prov.isLoading && prov.notifications.isEmpty) {
                  return const ManagementListSkeleton(
                    showSearch: false,
                    itemCount: 5,
                  );
                }

                final filteredList = prov.notifications
                    .where(_inActiveTab)
                    .toList();

                if (filteredList.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Image.asset(
                            MascotAssets.emptyNotifikasi,
                            width: 200,
                            height: 200,
                            fit: BoxFit.contain,
                          ),
                          const SizedBox(height: 18),
                          Text(
                            _activeTab == 0
                                ? "Belum ada promo"
                                : "Belum ada info langganan",
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: AppFont.w700,
                              color: Colors.black,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            "Pesan anda akan muncul di sini.",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return _buildList(filteredList);
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: _isSelectionMode ? _buildSelectionActionBar() : null,
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      elevation: 0,
      foregroundColor: Colors.black,
      titleSpacing: 0,
      centerTitle: false,
      leading: IconButton(
        icon: const Icon(Icons.chevron_left, color: AppPalette.ink, size: 30),
        onPressed: () => Navigator.pop(context),
      ),
      title: const Text(
        "Notifikasi",
        style: TextStyle(
          fontWeight: AppFont.w700,
          fontSize: 17,
          color: AppPalette.ink,
        ),
      ),
      actions: [
        if (_isSelectionMode)
          TextButton(
            onPressed: _toggleSelectAllVisible,
            child: Text(
              _allVisibleSelected() ? "Batal" : "Pilih semua",
              style: const TextStyle(
                color: AppPalette.ink,
                fontWeight: AppFont.w600,
                fontSize: 12,
              ),
            ),
          ),
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildHeaderTools() {
    return Container(
      color: Colors.white,
      child: Row(
        children: [_buildTabItem(0, "PROMO"), _buildTabItem(1, "LANGGANAN")],
      ),
    );
  }

  Widget _buildTabItem(int index, String label) {
    final isActive = _activeTab == index;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() {
          _activeTab = index;
          _isSelectionMode = false;
          _selectedIds.clear();
        }),
        child: Container(
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: isActive ? AppPalette.primary : const Color(0xFFE9EDF2),
                width: isActive ? 2.5 : 1,
              ),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontWeight: AppFont.w700,
              fontSize: 12,
              letterSpacing: 0.6,
              color: isActive ? AppPalette.primary : AppPalette.ink,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildList(List<NotifModel> items) {
    final bottomPadding = _isSelectionMode ? 92.0 : 24.0;
    return RefreshIndicator(
      onRefresh: () =>
          context.read<NotificationProvider>().fetchNotifications(force: true),
      child: ListView.builder(
        padding: EdgeInsets.fromLTRB(14, 14, 14, bottomPadding),
        itemCount: items.length,
        itemBuilder: (context, index) => _buildNotifCard(items[index]),
      ),
    );
  }

  Widget _buildNotifCard(NotifModel notif) {
    final imageUrl = _resolveImageUrl(notif.imageUrl);
    final isSelected = _selectedIds.contains(notif.id);
    final unread = notif.status == 0;
    final style = _NotifStyle.of(notif.kategori);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_isSelectionMode)
          Padding(
            padding: const EdgeInsets.only(top: 22, right: 8),
            child: _buildSelectionCircle(isSelected),
          ),
        Expanded(
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: unread
                    ? style.color.withValues(alpha: 0.35)
                    : const Color(0xFFEEF0F4),
              ),
              boxShadow: AppShadows.cardSoft,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Penanda warna kategori di tepi kiri.
                    Container(width: 4, color: style.color),
                    Expanded(
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onLongPress: () => _enterSelection(notif.id),
                          onTap: () async {
                            if (_isSelectionMode) {
                              _toggleSelected(notif.id);
                              return;
                            }
                            if (_openingIds.contains(notif.id)) return;
                            _openingIds.add(notif.id);
                            try {
                              await context
                                  .read<NotificationProvider>()
                                  .markAsRead(notif.id);
                              if (!mounted) return;
                              // Detail entitas yang valid langsung terbuka. Informasi
                              // umum dan tujuan yang gagal di-resolve tetap bisa dibaca.
                              if (!notif.isPromo &&
                                  NotificationNavigationService.canOpenDirectly(
                                    notif.payload,
                                  )) {
                                final opened =
                                    await NotificationNavigationService.open(
                                      notif.payload,
                                    );
                                if (opened || !mounted) return;
                              }
                              if (!context.mounted) return;
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      NotificationDetailScreen(notif: notif),
                                ),
                              );
                            } finally {
                              _openingIds.remove(notif.id);
                            }
                          },
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _NotifIconTile(style: style),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              _NotifCategoryChip(style: style),
                                              const Spacer(),
                                              Text(
                                                _relativeTime(notif.createdAt),
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  color: AppPalette.muted,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            notif.judul,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontWeight: unread
                                                  ? AppFont.w800
                                                  : AppFont.w600,
                                              fontSize: 14.5,
                                              height: 1.25,
                                              color: AppPalette.ink,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (unread && !_isSelectionMode)
                                      Container(
                                        margin: const EdgeInsets.only(
                                          top: 6,
                                          left: 8,
                                        ),
                                        height: 8,
                                        width: 8,
                                        decoration: BoxDecoration(
                                          color: style.color,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Padding(
                                  padding: const EdgeInsets.only(left: 52),
                                  child: Text(
                                    notif.pesan,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: Color(0xFF4A5563),
                                      height: 1.45,
                                    ),
                                  ),
                                ),
                                if (imageUrl != null) ...[
                                  const SizedBox(height: 10),
                                  Padding(
                                    padding: const EdgeInsets.only(left: 52),
                                    child: TappableNotificationImage(
                                      imageUrl: imageUrl,
                                      enabled: !_isSelectionMode,
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(12),
                                        child: AspectRatio(
                                          aspectRatio: 16 / 9,
                                          child: AppCachedNetworkImage(
                                            imageUrl: imageUrl,
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                                if ((notif.ctaLabel ?? '').isNotEmpty &&
                                    !_isSelectionMode) ...[
                                  const SizedBox(height: 10),
                                  Padding(
                                    padding: const EdgeInsets.only(left: 52),
                                    child: _NotifCtaPill(
                                      label: notif.ctaLabel!,
                                      color: style.color,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSelectionCircle(bool selected) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      height: 18,
      width: 18,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? AppPalette.primaryDeep : Colors.white,
        border: Border.all(
          color: selected ? AppPalette.primaryDeep : const Color(0xFFCED4DA),
          width: 1.3,
        ),
      ),
      child: selected
          ? const Icon(Icons.check_rounded, size: 13, color: Colors.white)
          : null,
    );
  }

  Widget _buildSelectionActionBar() {
    return SafeArea(
      top: false,
      child: Container(
        height: 72,
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFF1F3F5))),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _buildActionItem(
              icon: Icons.visibility_rounded,
              label: "Tandai dibaca",
              onTap: _selectedIds.isEmpty ? null : _markSelectedRead,
            ),
            _buildActionItem(
              icon: Icons.delete_outline_rounded,
              label: "Hapus notifikasi",
              onTap: _selectedIds.isEmpty ? null : _deleteSelected,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionItem({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
  }) {
    final enabled = onTap != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 22,
              color: enabled ? Colors.black : Colors.grey[300],
            ),
            const SizedBox(height: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: AppFont.w700,
                color: enabled ? Colors.black : Colors.grey[300],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<NotifModel> _visibleNotifications() {
    final notifications = context.read<NotificationProvider>().notifications;
    return notifications.where((n) {
      return _inActiveTab(n);
    }).toList();
  }

  void _enterSelection(int id) {
    setState(() {
      _isSelectionMode = true;
      _selectedIds = {id};
    });
  }

  void _toggleSelected(int id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
      if (_selectedIds.isEmpty) _isSelectionMode = false;
    });
  }

  void _toggleSelectAllVisible() {
    final visibleIds = _visibleNotifications().map((n) => n.id).toSet();
    if (visibleIds.isEmpty) return;
    setState(() {
      if (_isSelectionMode && _selectedIds.containsAll(visibleIds)) {
        _isSelectionMode = false;
        _selectedIds.clear();
      } else {
        _isSelectionMode = true;
        _selectedIds = visibleIds;
      }
    });
  }

  bool _allVisibleSelected() {
    final visibleIds = _visibleNotifications().map((n) => n.id).toSet();
    return visibleIds.isNotEmpty && _selectedIds.containsAll(visibleIds);
  }

  Future<void> _markSelectedRead() async {
    final ids = Set<int>.from(_selectedIds);
    await context.read<NotificationProvider>().markSelectedRead(ids);
    if (!mounted) return;
    setState(() {
      _selectedIds.clear();
      _isSelectionMode = false;
    });
  }

  Future<void> _deleteSelected() async {
    final ids = Set<int>.from(_selectedIds);
    await context.read<NotificationProvider>().deleteSelected(ids);
    if (!mounted) return;
    setState(() {
      _selectedIds.clear();
      _isSelectionMode = false;
    });
  }

  String? _resolveImageUrl(String? path) {
    if (path == null || path.isEmpty) return null;
    return ApiClient.resolveImageVariantUrl(path, width: 960);
  }
}

/// Gaya tiap kategori notifikasi: ikon, warna, dan label.
class _NotifStyle {
  final IconData icon;
  final Color color;
  final Color soft;
  final String label;

  const _NotifStyle({
    required this.icon,
    required this.color,
    required this.soft,
    required this.label,
  });

  static _NotifStyle of(String kategori) {
    switch (kategori.trim().toUpperCase()) {
      case 'INVENTORY':
        return const _NotifStyle(
          icon: Icons.inventory_2_rounded,
          color: Color(0xFFE07A1F),
          soft: Color(0xFFFFF1E3),
          label: 'Inventory',
        );
      case 'PAYROLL':
        return const _NotifStyle(
          icon: Icons.payments_rounded,
          color: Color(0xFF13975F),
          soft: Color(0xFFE6F7EF),
          label: 'Gaji',
        );
      case 'LIFECYCLE':
        return const _NotifStyle(
          icon: Icons.rocket_launch_rounded,
          color: Color(0xFF2563EB),
          soft: Color(0xFFE8F0FE),
          label: 'Tips',
        );
      case 'PROMO':
        return const _NotifStyle(
          icon: Icons.local_offer_rounded,
          color: Color(0xFFC91C39),
          soft: Color(0xFFFFE8ED),
          label: 'Promo',
        );
      case 'LANGGANAN':
        return const _NotifStyle(
          icon: Icons.workspace_premium_rounded,
          color: Color(0xFF7C3AED),
          soft: Color(0xFFF1EAFE),
          label: 'Langganan',
        );
      default:
        return const _NotifStyle(
          icon: Icons.notifications_rounded,
          color: Color(0xFFC91C39),
          soft: Color(0xFFFFE8ED),
          label: 'Info',
        );
    }
  }
}

class _NotifIconTile extends StatelessWidget {
  final _NotifStyle style;
  const _NotifIconTile({required this.style});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: style.soft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(style.icon, color: style.color, size: 22),
    );
  }
}

class _NotifCategoryChip extends StatelessWidget {
  final _NotifStyle style;
  const _NotifCategoryChip({required this.style});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: style.soft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        style.label.toUpperCase(),
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: AppFont.w800,
          letterSpacing: .6,
          color: style.color,
        ),
      ),
    );
  }
}

class _NotifCtaPill extends StatelessWidget {
  final String label;
  final Color color;
  const _NotifCtaPill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: AppFont.w700,
                color: color,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.arrow_forward_rounded, size: 14, color: color),
          ],
        ),
      ),
    );
  }
}

/// Waktu relatif untuk kartu notifikasi, mis. "5 menit lalu".
String _relativeTime(DateTime t) {
  final diff = DateTime.now().difference(t);
  if (diff.isNegative || diff.inMinutes < 1) return 'Baru saja';
  if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
  if (diff.inHours < 24) return '${diff.inHours} jam lalu';
  if (diff.inDays < 7) return '${diff.inDays} hari lalu';
  return DateFormat('dd-MM-yyyy').format(t);
}
