import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/utils/contact_phone_formatter.dart';
import 'package:piposmart_pro/data/models/customer_model.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:piposmart_pro/shared/widgets/app_search_field.dart';
import 'package:flutter/services.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:provider/provider.dart';
import '../../../providers/customer_provider.dart';
import '../../../providers/auth_provider.dart';
import 'customer_deposit_screen.dart';
import 'customer_detail_screen.dart';
import '../../../shared/widgets/custom_textfield.dart';
import '../../../shared/widgets/custom_toast.dart';
import 'manage_customer_screen.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

part 'widgets/customer_bulk_contact_import.dart';
part 'widgets/customer_list_support_widgets.dart';
part 'widgets/customer_list_content.dart';
part 'widgets/customer_birthday_filter.dart';

enum _BirthdayFilter { all, today, next3Days, next7Days, date, range }

class CustomerListScreen extends StatefulWidget {
  const CustomerListScreen({super.key});

  @override
  State<CustomerListScreen> createState() => _CustomerListScreenState();
}

class _CustomerListScreenState extends State<CustomerListScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  String _searchQuery = "";
  bool _selectionMode = false;
  final Set<String> _selectedCustomerIds = <String>{};
  _BirthdayFilter _birthdayFilter = _BirthdayFilter.all;
  DateTime? _birthdayDate;
  DateTimeRange? _birthdayRange;

  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  DateTime _birthdayInYear(DateTime birthDate, int year) {
    if (birthDate.month == 2 && birthDate.day == 29) {
      final leapYear = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0);
      if (!leapYear) return DateTime(year, 2, 28);
    }
    return DateTime(year, birthDate.month, birthDate.day);
  }

  DateTime? _nextBirthday(Customer customer) {
    final birthDate = customer.birthDate;
    if (birthDate == null) return null;
    var result = _birthdayInYear(birthDate, _today.year);
    if (result.isBefore(_today)) {
      result = _birthdayInYear(birthDate, _today.year + 1);
    }
    return result;
  }

  int? _daysUntilBirthday(Customer customer) {
    final birthday = _nextBirthday(customer);
    return birthday?.difference(_today).inDays;
  }

  bool _matchesBirthdayFilter(Customer customer) {
    final birthDate = customer.birthDate;
    if (_birthdayFilter == _BirthdayFilter.all) return true;
    if (birthDate == null) return false;
    final days = _daysUntilBirthday(customer)!;
    switch (_birthdayFilter) {
      case _BirthdayFilter.all:
        return true;
      case _BirthdayFilter.today:
        return days == 0;
      case _BirthdayFilter.next3Days:
        return days >= 0 && days <= 3;
      case _BirthdayFilter.next7Days:
        return days >= 0 && days <= 7;
      case _BirthdayFilter.date:
        final selected = _birthdayDate;
        return selected != null &&
            birthDate.month == selected.month &&
            birthDate.day == selected.day;
      case _BirthdayFilter.range:
        final range = _birthdayRange;
        if (range == null) return false;
        for (var year = range.start.year; year <= range.end.year; year++) {
          final occurrence = _birthdayInYear(birthDate, year);
          if (!occurrence.isBefore(range.start) &&
              !occurrence.isAfter(range.end)) {
            return true;
          }
        }
        return false;
    }
  }

  bool get _hasBirthdayFilter => _birthdayFilter != _BirthdayFilter.all;

  String formatPhoneNumber(String phone) {
    String cleanPhone = phone.replaceAll(RegExp(r'\D'), '');
    return cleanPhone
        .replaceAllMapped(RegExp(r'.{4}'), (match) => '${match.group(0)}-')
        .replaceAll(RegExp(r'-$'), '');
  }

  String customerDisplayId(Customer customer) {
    final raw = customer.id.trim();
    final value = raw.isEmpty ? customer.kode : raw;
    return value.length <= 5 ? value : value.substring(value.length - 5);
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Dua avatar didekode sekali di awal; tiap baris lalu memakai cache ini.
      for (final asset in const [
        'assets/asset_piposmartPro/avatars/customer_man.webp',
        'assets/asset_piposmartPro/avatars/customer_woman.webp',
      ]) {
        precacheImage(AssetImage(asset), context, size: const Size(96, 96));
      }
      if (context.read<AuthProvider>().canAccess('pelanggan', 'read')) {
        context.read<CustomerProvider>().fetchCustomers();
      }
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.pixels <
        _scrollController.position.maxScrollExtent - 500)
      return;
    context.read<CustomerProvider>().fetchCustomers(loadMore: true);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _showCustomerPreview(dynamic customer, CustomerProvider provider) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CustomerDetailScreen(customer: customer),
      ),
    );
    return;
    /* showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => CustomerPreviewSheet(
        customer: customer,
        onEdit: () {
          final auth = context.read<AuthProvider>();
          if (!auth.isOwnerOrAdmin && !auth.hasAccess('pelanggan', 'update')) {
            CustomToast.show(
              context,
              message:
                  "Mohon maaf Anda tidak dapat melakukan Edit, Otorisasi tidak diberikan.",
              isError: true,
            );
            return;
          }
          Navigator.pop(context);
          _goToManageCustomer(existingCustomer: customer);
        },
        onDelete: () {
          final auth = context.read<AuthProvider>();
          if (!auth.isOwnerOrAdmin && !auth.hasAccess('pelanggan', 'delete')) {
            CustomToast.show(
              context,
              message:
                  "Mohon maaf Anda tidak dapat melakukan Hapus, Otorisasi tidak diberikan.",
              isError: true,
            );
            return;
          }
          Navigator.pop(context);
          _showDeleteDialog(this.context, customer.id, provider);
        },
      ),
    ); */
  }

  void _goToManageCustomer({dynamic existingCustomer}) {
    final customerProvider = context.read<CustomerProvider>();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            ManageCustomerScreen(existingCustomer: existingCustomer),
      ),
    ).then((_) {
      customerProvider.fetchCustomers();
    });
  }

  void _toggleSelectionMode([bool enabled = true]) {
    setState(() {
      _selectionMode = enabled;
      if (!enabled) {
        _selectedCustomerIds.clear();
      }
    });
  }

  void _toggleCustomerSelection(String customerId) {
    setState(() {
      if (_selectedCustomerIds.contains(customerId)) {
        _selectedCustomerIds.remove(customerId);
      } else {
        _selectedCustomerIds.add(customerId);
      }
    });
  }

  Future<void> _confirmBulkDelete(
    List<Customer> customers,
    CustomerProvider provider,
  ) async {
    final selected = customers
        .where((customer) => _selectedCustomerIds.contains(customer.id))
        .toList();
    if (selected.isEmpty) return;

    HapticFeedback.mediumImpact();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text("Hapus pelanggan terpilih?"),
        content: Text(
          "${selected.length} pelanggan akan diproses. Pelanggan yang punya riwayat transaksi tidak akan bisa dihapus.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text("Batal", style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text("Hapus", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final res = await provider.deleteCustomersBulk(
      selected.map((customer) => customer.id).toList(),
    );
    if (!mounted) return;

    if (!(res['success'] == true)) {
      CustomToast.show(
        context,
        message:
            res['message']?.toString() ?? 'Gagal menghapus pelanggan terpilih',
        isError: true,
      );
      return;
    }

    _toggleSelectionMode(false);

    final data = Map<String, dynamic>.from(
      (res['data'] as Map?)?.cast<String, dynamic>() ?? const {},
    );
    final successCount = data['success_count'] ?? 0;
    final failedCount = data['failed_count'] ?? 0;
    final rawResults = (data['results'] as List? ?? const [])
        .cast<dynamic>()
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _BulkDeleteResultSheet(
        successCount: successCount,
        failedCount: failedCount,
        results: rawResults,
      ),
    );
  }

  void _showAddCustomerActions() {
    HapticFeedback.mediumImpact();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final bottomSafe = MediaQuery.of(sheetContext).viewPadding.bottom;
        return Container(
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + bottomSafe),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 48,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                "Tambah Pelanggan",
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: AppFont.w700,
                  color: Color(0xFF1F2937),
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                "Pilih cara menambahkan pelanggan ke database outlet.",
                style: TextStyle(fontSize: 13, color: Colors.grey),
              ),
              const SizedBox(height: 18),
              _ActionTile(
                icon: Icons.person_add_alt_1_rounded,
                title: "Tambah Satu Pelanggan",
                subtitle:
                    "Input manual atau ambil satu kontak seperti flow saat ini.",
                onTap: () {
                  Navigator.pop(sheetContext);
                  _goToManageCustomer();
                },
              ),
              const SizedBox(height: 12),
              _ActionTile(
                icon: Icons.contacts_rounded,
                title: "Import Banyak dari Kontak",
                subtitle:
                    "Pilih banyak kontak, review dulu, lalu simpan sekaligus.",
                onTap: () {
                  Navigator.pop(sheetContext);
                  _startBulkContactImport();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  String get _birthdayFilterLabel {
    switch (_birthdayFilter) {
      case _BirthdayFilter.all:
        return 'Semua ulang tahun';
      case _BirthdayFilter.today:
        return 'Ulang tahun hari ini';
      case _BirthdayFilter.next3Days:
        return 'Ulang tahun 3 hari ke depan';
      case _BirthdayFilter.next7Days:
        return 'Ulang tahun 7 hari ke depan';
      case _BirthdayFilter.date:
        return _birthdayDate == null
            ? 'Tanggal tertentu'
            : DateFormat('d MMMM', 'id_ID').format(_birthdayDate!);
      case _BirthdayFilter.range:
        final range = _birthdayRange;
        return range == null
            ? 'Rentang tanggal'
            : '${DateFormat('d MMM', 'id_ID').format(range.start)} – ${DateFormat('d MMM', 'id_ID').format(range.end)}';
    }
  }

  Future<void> _sendBirthdayGreeting(Customer customer) async {
    final digits = customer.phone.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) {
      CustomToast.show(
        context,
        message: 'Nomor WhatsApp pelanggan belum diisi.',
        isError: true,
      );
      return;
    }
    final phone = digits.startsWith('0')
        ? '62${digits.substring(1)}'
        : digits.startsWith('8')
        ? '62$digits'
        : digits;
    final firstName = customer.name.trim().split(RegExp(r'\s+')).first;
    final days = _daysUntilBirthday(customer) ?? 0;
    final message = days == 0
        ? 'Selamat ulang tahun, Kak $firstName! 🎉 Semoga sehat, bahagia, dan segala urusannya lancar. Salam hangat dari kami.'
        : 'Hai Kak $firstName! 🎉 Sebentar lagi hari ulang tahun Kakak. Semoga selalu sehat, bahagia, dan segala urusannya lancar. Salam hangat dari kami.';
    final uri = Uri.https('wa.me', '/$phone', {'text': message});
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        mounted) {
      CustomToast.show(
        context,
        message: 'WhatsApp tidak dapat dibuka.',
        isError: true,
      );
    }
  }

  Future<void> _startBulkContactImport() async {
    HapticFeedback.mediumImpact();

    // Apple 5.1.2: minta persetujuan eksplisit & jelaskan bahwa kontak yang
    // dipilih akan diunggah ke server Piposmart Pro sebelum mengakses kontak.
    final consent = await _showContactConsentDialog();
    if (consent != true || !mounted) return;

    try {
      final status = await FlutterContacts.permissions.request(
        PermissionType.read,
      );

      if (status != PermissionStatus.granted &&
          status != PermissionStatus.limited) {
        if (!mounted) return;
        CustomToast.show(
          context,
          message: "Akses kontak ditolak",
          isError: true,
        );
        return;
      }

      final contacts = await FlutterContacts.getAll(
        properties: const {ContactProperty.name, ContactProperty.phone},
      );

      if (!mounted) return;

      final selectedContacts =
          await Navigator.push<List<_BulkContactCandidate>>(
            context,
            MaterialPageRoute(
              builder: (_) => _BulkContactPickerScreen(contacts: contacts),
            ),
          );

      if (!mounted || selectedContacts == null || selectedContacts.isEmpty) {
        return;
      }

      final reviewResult = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) =>
              _BulkCustomerImportReviewScreen(items: selectedContacts),
        ),
      );

      if (reviewResult == true && mounted) {
        context.read<CustomerProvider>().fetchCustomers();
      }
    } catch (e) {
      debugPrint("Error bulk import contact: $e");
      if (!mounted) return;
      CustomToast.show(
        context,
        message: "Gagal mengambil daftar kontak",
        isError: true,
      );
    }
  }

  /// Dialog persetujuan sebelum mengakses & mengunggah kontak (Apple 5.1.2).
  /// Menjelaskan data apa yang diunggah, ke mana, dan untuk apa.
  Future<bool?> _showContactConsentDialog() {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.white,
          insetPadding: const EdgeInsets.symmetric(horizontal: 28),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppPalette.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.contacts_rounded,
                        color: AppPalette.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        "Impor dari Kontak",
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: AppFont.w700,
                          color: Color(0xFF2C3E50),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  "Untuk mempercepat pendaftaran pelanggan, aplikasi akan membuka daftar kontak di perangkat Anda.\n\n"
                  "Hanya kontak yang Anda pilih (nama & nomor telepon) yang akan diunggah ke server Piposmart Pro dan disimpan sebagai data pelanggan laundry Anda. Kontak yang tidak dipilih tidak akan dikirim ke mana pun.\n\n"
                  "Dengan melanjutkan, Anda menyetujui pengunggahan kontak yang dipilih ke server Piposmart Pro.",
                  style: TextStyle(
                    fontSize: 13,
                    color: Color(0xFF5B6675),
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: Colors.grey.shade300),
                          foregroundColor: Colors.grey.shade700,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          minimumSize: const Size.fromHeight(48),
                        ),
                        child: const Text(
                          "Batal",
                          style: TextStyle(fontWeight: AppFont.w600),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(dialogContext, true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppPalette.primary,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          minimumSize: const Size.fromHeight(48),
                        ),
                        child: const Text(
                          "Setuju & Lanjut",
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: AppFont.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CustomerProvider>();
    final auth = context.watch<AuthProvider>();
    final canRead = auth.canAccess('pelanggan', 'read');
    final canCreate = auth.canAccess('pelanggan', 'create');
    final canDelete = auth.canAccess('pelanggan', 'delete');

    if (!canRead) {
      return const _CustomerAccessDenied();
    }

    final filteredCustomers = provider.customers.where((c) {
      final query = _searchQuery.toLowerCase();
      final matchesSearch =
          c.name.toLowerCase().contains(query) ||
          c.phone.contains(query) ||
          c.kode.contains(query);
      return matchesSearch && _matchesBirthdayFilter(c);
    }).toList();

    filteredCustomers.sort((a, b) {
      if (_hasBirthdayFilter) {
        final dateCompare = (_nextBirthday(a) ?? DateTime(9999)).compareTo(
          _nextBirthday(b) ?? DateTime(9999),
        );
        if (dateCompare != 0) return dateCompare;
      }
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

    final totalDeposit = filteredCustomers.fold<num>(
      0,
      (sum, c) => sum + c.depositRupiah,
    );
    final rupiah = NumberFormat.decimalPattern('id_ID');

    Widget roundButton({
      required IconData icon,
      required String tooltip,
      required VoidCallback? onTap,
      Color color = AppPalette.ink,
      bool badge = false,
    }) {
      return Tooltip(
        message: tooltip,
        child: Material(
          color: Colors.white,
          shape: const CircleBorder(side: BorderSide(color: Color(0xFFEEF0F4))),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 42,
              height: 42,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(icon, color: color, size: 20),
                  if (badge)
                    Positioned(
                      right: 9,
                      top: 9,
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: AppPalette.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        children: [
          roundButton(
            icon: _selectionMode
                ? Icons.close_rounded
                : Icons.arrow_back_ios_new_rounded,
            tooltip: _selectionMode ? 'Batal' : 'Kembali',
            onTap: () => _selectionMode
                ? _toggleSelectionMode(false)
                : Navigator.pop(context),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _selectionMode
                      ? '${_selectedCustomerIds.length} dipilih'
                      : 'Pelanggan',
                  style: const TextStyle(
                    color: AppPalette.ink,
                    fontSize: 20,
                    fontWeight: AppFont.w800,
                  ),
                ),
                Text(
                  '${filteredCustomers.length} pelanggan',
                  style: const TextStyle(color: AppPalette.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          if (_selectionMode) ...[
            roundButton(
              icon: Icons.select_all_rounded,
              tooltip: 'Pilih semua',
              color: AppPalette.primary,
              onTap: filteredCustomers.isEmpty
                  ? null
                  : () {
                      setState(() {
                        final allSelected = filteredCustomers.every(
                          (c) => _selectedCustomerIds.contains(c.id),
                        );
                        if (allSelected) {
                          _selectedCustomerIds.clear();
                        } else {
                          _selectedCustomerIds
                            ..clear()
                            ..addAll(filteredCustomers.map((c) => c.id));
                        }
                      });
                    },
            ),
            const SizedBox(width: 8),
            roundButton(
              icon: Icons.delete_outline_rounded,
              tooltip: 'Hapus terpilih',
              color: Colors.red,
              onTap: _selectedCustomerIds.isEmpty
                  ? null
                  : () => _confirmBulkDelete(filteredCustomers, provider),
            ),
          ] else ...[
            roundButton(
              icon: Icons.tune_rounded,
              tooltip: 'Filter ulang tahun',
              color: _hasBirthdayFilter ? AppPalette.primary : AppPalette.ink,
              badge: _hasBirthdayFilter,
              onTap: _openBirthdayFilter,
            ),
            if (canDelete) ...[
              const SizedBox(width: 8),
              roundButton(
                icon: Icons.checklist_rounded,
                tooltip: 'Pilih pelanggan',
                color: AppPalette.primary,
                onTap: () => _toggleSelectionMode(true),
              ),
            ],
          ],
        ],
      ),
    );

    final summary = Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFEEF0F4)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Total saldo deposit',
                    style: TextStyle(color: AppPalette.muted, fontSize: 11),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Rp ${rupiah.format(totalDeposit)}',
                    style: const TextStyle(
                      color: AppPalette.primary,
                      fontSize: 18,
                      fontWeight: AppFont.w800,
                    ),
                  ),
                ],
              ),
            ),
            Container(width: 1, height: 36, color: const Color(0xFFEEF0F4)),
            const SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Pelanggan',
                  style: TextStyle(color: AppPalette.muted, fontSize: 11),
                ),
                const SizedBox(height: 4),
                Text(
                  '${filteredCustomers.length}',
                  style: const TextStyle(
                    color: AppPalette.ink,
                    fontSize: 18,
                    fontWeight: AppFont.w800,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    final search = Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
      child: AppSearchField(
        controller: _searchController,
        onChanged: (val) => setState(() => _searchQuery = val),
        hintText: 'Cari nama, No. WA, atau kode',
      ),
    );

    final birthdayChip = !_hasBirthdayFilter
        ? null
        : Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Row(
              children: [
                const Text('🎂', style: TextStyle(fontSize: 13)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '$_birthdayFilterLabel • ${filteredCustomers.length} pelanggan',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppPalette.primary,
                      fontSize: 12,
                      fontWeight: AppFont.w700,
                    ),
                  ),
                ),
                InkWell(
                  onTap: () =>
                      setState(() => _birthdayFilter = _BirthdayFilter.all),
                  child: const Icon(
                    Icons.close_rounded,
                    color: AppPalette.primary,
                    size: 18,
                  ),
                ),
              ],
            ),
          );

    final body = provider.isLoading
        ? const CustomerListSkeleton()
        : filteredCustomers.isEmpty
        ? EmptyStateWidget.pelanggan(
            message: _hasBirthdayFilter
                ? 'Tidak ada pelanggan pada periode ulang tahun ini'
                : 'Tidak ada data pelanggan',
          )
        : _buildList(filteredCustomers, provider);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const SizedBox(height: 4),
            header,
            if (!_selectionMode) summary,
            search,
            ?birthdayChip,
            const SizedBox(height: 18),
            Expanded(child: body),
          ],
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: _selectionMode || !canCreate
          ? null
          : Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: SizedBox(
                width: MediaQuery.of(context).size.width * 0.72,
                height: 52,
                child: FilledButton.icon(
                  onPressed: _showAddCustomerActions,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppPalette.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(26),
                    ),
                    elevation: 6,
                    shadowColor: AppPalette.primary.withValues(alpha: 0.35),
                  ),
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 19),
                  label: const Text(
                    'Tambah pelanggan',
                    style: TextStyle(fontWeight: AppFont.w700, fontSize: 14),
                  ),
                ),
              ),
            ),
    );
  }
}
