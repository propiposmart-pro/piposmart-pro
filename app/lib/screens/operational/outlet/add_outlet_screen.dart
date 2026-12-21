import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/providers/app_provider.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:provider/provider.dart';
import '../../../providers/auth_provider.dart';

import '../../../shared/widgets/custom_toast.dart';
import '../../../shared/widgets/ceremonial_success_screen.dart';
import 'outlet_success_screen.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/constants/mascot_assets.dart';
import 'widgets/outlet_form_builders.dart';

class AddOutletScreen extends StatefulWidget {
  const AddOutletScreen({super.key});

  @override
  State<AddOutletScreen> createState() => _AddOutletScreenState();
}

class _AddOutletScreenState extends State<AddOutletScreen>
    with OutletFormBuilders<AddOutletScreen> {
  final _namaController = TextEditingController();
  final _phoneController = TextEditingController();
  final _alamatController = TextEditingController();
  final _instagramController = TextEditingController();
  final _facebookController = TextEditingController();
  final _tiktokController = TextEditingController();

  bool _isLoading = false;
  bool _isProvinceLoading = false;
  bool _isCityLoading = false;
  bool _isDistrictLoading = false;

  List<dynamic> _provinces = [];
  List<dynamic> _cities = [];
  List<dynamic> _districts = [];

  String? _selectedProvince;
  String? _selectedCity;
  String? _selectedDistrict;

  // Data tambahan dari pendaftaran
  static const _businessLocationOptions = [
    'Ruko',
    'Rumah',
    'Kios',
    'Apartemen',
    'Industrial',
    'Pabrik',
  ];
  static const _businessCapitalOptions = [
    'Rp20 juta - Rp50 juta',
    'Rp50 juta - Rp80 juta',
    'Rp100 juta - Rp200 juta',
    'Rp250 juta - Rp500 juta',
    'Di atas Rp500 juta',
  ];
  static const _employeeCountOptions = [
    '1 orang',
    '2 orang',
    '3 orang',
    '4 orang',
    '5 orang',
    'Lebih dari 5 orang',
  ];
  static const _machineCountOptions = [
    '2 unit',
    '4 unit',
    '6 unit',
    '8 unit',
    '10 unit',
    'Lebih dari 10 unit',
  ];

  String? _selectedBusinessLocation;
  String? _selectedBusinessCapital;
  String? _selectedEmployeeCount;
  String? _selectedMachineCount;
  DateTime? _selectedBusinessStartDate;

  static const _bulanOptions = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  @override
  void initState() {
    super.initState();
    _fetchProvinces();
  }

  @override
  void dispose() {
    _namaController.dispose();
    _phoneController.dispose();
    _alamatController.dispose();
    _instagramController.dispose();
    _facebookController.dispose();
    _tiktokController.dispose();
    super.dispose();
  }

  // --- LOGIKA FETCH LOKASI ---

  void _fetchProvinces() async {
    setState(() => _isProvinceLoading = true);
    final auth = context.read<AuthProvider>();
    final data = await auth.getProvinces();
    if (mounted) {
      setState(() {
        _provinces = data;
        _isProvinceLoading = false;
      });
    }
  }

  void _fetchCities(String provinceCode) async {
    setState(() {
      _isCityLoading = true;
      _cities = [];
      _districts = [];
      _selectedProvince = provinceCode;
      _selectedCity = null;
      _selectedDistrict = null;
    });
    final auth = context.read<AuthProvider>();
    final data = await auth.getCities(provinceCode);
    if (mounted) {
      setState(() {
        _cities = data;
        _isCityLoading = false;
      });
    }
  }

  void _fetchDistricts(String cityCode) async {
    setState(() {
      _isDistrictLoading = true;
      _districts = [];
      _selectedCity = cityCode;
      _selectedDistrict = null;
    });
    final auth = context.read<AuthProvider>();
    final data = await auth.getDistricts(cityCode);
    if (mounted) {
      setState(() {
        _districts = data;
        _isDistrictLoading = false;
      });
    }
  }

  String _getNameFromList(List<dynamic> list, String? code) {
    if (code == null || list.isEmpty) return "Pilih";
    final item = list.firstWhere(
      (e) => e['code'].toString() == code,
      orElse: () => null,
    );
    return item != null ? item['name'] : "Pilih";
  }

  // --- UI PICKER ---

  void _handleSave() async {
    if (_namaController.text.isEmpty ||
        _phoneController.text.isEmpty ||
        _alamatController.text.isEmpty ||
        _selectedProvince == null ||
        _selectedCity == null ||
        _selectedDistrict == null) {
      CustomToast.show(
        context,
        message: "Semua data wajib diisi",
        isError: true,
      );
      return;
    }

    if (_selectedBusinessLocation == null ||
        _selectedBusinessCapital == null ||
        _selectedEmployeeCount == null ||
        _selectedMachineCount == null ||
        _selectedBusinessStartDate == null) {
      CustomToast.show(
        context,
        message: "Lengkapi data profil usaha",
        isError: true,
      );
      return;
    }

    setState(() => _isLoading = true);
    final res = await context.read<AppProvider>().createOutlet(
      nama: _namaController.text.trim(),
      noHp: _phoneController.text.trim(),
      alamat: _alamatController.text.trim(),
      provinsi: _selectedProvince!,
      kota: _selectedCity!,
      kecamatan: _selectedDistrict!,
      tipeLokasiUsaha: _selectedBusinessLocation,
      modalUsaha: _selectedBusinessCapital,
      jumlahKaryawan: _selectedEmployeeCount,
      jumlahMesin: _selectedMachineCount,
      tanggalBerjalan: _selectedBusinessStartDate != null
          ? '${_selectedBusinessStartDate!.year}-${_selectedBusinessStartDate!.month.toString().padLeft(2, '0')}-01'
          : null,
      instagram: _instagramController.text.trim(),
      facebook: _facebookController.text.trim(),
      tiktok: _tiktokController.text.trim(),
    );

    if (mounted) {
      setState(() => _isLoading = false);
      if (res['success']) {
        final bool isAdditionalOutlet = res['isAdditionalOutlet'] == true;
        final navigator = Navigator.of(context, rootNavigator: true);
        final appProvider = context.read<AppProvider>();
        final String outletId =
            res['outletId']?.toString() ??
            res['data']?['ot_id']?.toString() ??
            '';
        final String outletName =
            res['outletName']?.toString() ??
            res['data']?['ot_nama']?.toString() ??
            _namaController.text.trim();
        final String outletAddress =
            res['outletAddress']?.toString() ??
            res['data']?['ot_alamat']?.toString() ??
            _alamatController.text.trim();
        final String outletPhone =
            res['outletPhone']?.toString() ??
            res['data']?['ot_nohp']?.toString() ??
            _phoneController.text.trim();
        final locationParts = <String>[
          res['data']?['ot_kecamatan']?.toString() ?? '',
          res['data']?['ot_kota']?.toString() ?? '',
          res['data']?['ot_provinsi']?.toString() ?? '',
        ].where((e) => e.isNotEmpty).toList();
        final String outletLocation = locationParts.join(', ');
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => OutletSuccessScreen(
              mascotAsset: isAdditionalOutlet
                  ? MascotAssets.outletSuccess
                  : MascotAssets.outletNewSuccess,
              badge: isAdditionalOutlet
                  ? 'Outlet Tambahan Dibuat'
                  : 'Outlet Baru Dibuat',
              title: isAdditionalOutlet
                  ? 'Outlet tambahan siap'
                  : 'Outlet utama siap',
              subtitle: isAdditionalOutlet
                  ? 'Outlet sudah dibuat. Pindahkan sesi ke outlet ini untuk lanjut aktivasi.'
                  : 'Outlet sudah dibuat. Masuk ke outlet ini untuk melengkapi setup awal.',
              primaryLabel: 'Pindah ke Outlet Ini',
              onPrimary: () async {
                if (outletId.isEmpty) {
                  navigator.pop();
                  return;
                }
                final result = await appProvider.switchOutlet(outletId);
                if (result['success'] == true) {
                  navigator.popUntil((route) => route.isFirst);
                }
                if (result['success'] != true && navigator.mounted) {
                  navigator.pop();
                }
              },
              chips: isAdditionalOutlet
                  ? [
                      CelebrationChipData(
                        icon: Icons.store_rounded,
                        text: outletName,
                      ),
                      CelebrationChipData(
                        icon: Icons.location_on_rounded,
                        text: outletAddress.isNotEmpty
                            ? outletAddress
                            : 'Alamat belum diisi',
                      ),
                      CelebrationChipData(
                        icon: Icons.map_rounded,
                        text: outletLocation.isNotEmpty
                            ? outletLocation
                            : 'Daerah belum lengkap',
                      ),
                      CelebrationChipData(
                        icon: Icons.call_rounded,
                        text: outletPhone.isNotEmpty
                            ? outletPhone
                            : 'No HP belum diisi',
                      ),
                    ]
                  : [
                      CelebrationChipData(
                        icon: Icons.verified_rounded,
                        text: outletName,
                      ),
                      CelebrationChipData(
                        icon: Icons.location_on_rounded,
                        text: outletAddress.isNotEmpty
                            ? outletAddress
                            : 'Alamat belum diisi',
                      ),
                      CelebrationChipData(
                        icon: Icons.map_rounded,
                        text: outletLocation.isNotEmpty
                            ? outletLocation
                            : 'Daerah belum lengkap',
                      ),
                      CelebrationChipData(
                        icon: Icons.call_rounded,
                        text: outletPhone.isNotEmpty
                            ? outletPhone
                            : 'No HP belum diisi',
                      ),
                    ],
              soundAsset: isAdditionalOutlet
                  ? 'assets/sounds/success_soft_02.m4a'
                  : 'assets/sounds/success_soft_03.m4a',
            ),
          ),
        );
      } else {
        CustomToast.show(context, message: res['message'], isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(
            Icons.chevron_left,
            color: Color(0xFF111827),
            size: 30,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          "Tambah Outlet Baru",
          style: TextStyle(
            color: Color(0xFF111827),
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  sectionCard(
                    step: 1,
                    title: 'Informasi outlet',
                    icon: Icons.storefront_rounded,
                    children: [
                      modernField(
                        controller: _namaController,
                        label: 'Nama outlet',
                        hint: 'Contoh: Piposmart Pro Cabang 2',
                      ),
                      const SizedBox(height: 16),
                      modernField(
                        controller: _phoneController,
                        label: 'No handphone outlet',
                        hint: '08123456789',
                        keyboardType: TextInputType.phone,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  sectionCard(
                    step: 2,
                    title: 'Lokasi outlet',
                    icon: Icons.location_on_rounded,
                    children: [
                      buildLabel("Provinsi", isRequired: true),
                      buildSelectorTrigger(
                        label: _getNameFromList(_provinces, _selectedProvince),
                        isLoading: _isProvinceLoading,
                        onTap: () => showLocationPicker(
                          title: "Pilih Provinsi",
                          items: _provinces,
                          selectedCode: _selectedProvince,
                          onSelected: (code) => _fetchCities(code),
                          isLoading: _isProvinceLoading,
                        ),
                      ),
                      const SizedBox(height: 16),

                      buildLabel("Kabupaten/Kota", isRequired: true),
                      buildSelectorTrigger(
                        label: _getNameFromList(_cities, _selectedCity),
                        isLoading: _isCityLoading,
                        onTap: _selectedProvince == null
                            ? () => CustomToast.show(
                                context,
                                message: "Pilih provinsi dulu",
                              )
                            : () => showLocationPicker(
                                title: "Pilih Kabupaten/Kota",
                                items: _cities,
                                selectedCode: _selectedCity,
                                onSelected: (code) => _fetchDistricts(code),
                                isLoading: _isCityLoading,
                              ),
                      ),
                      const SizedBox(height: 16),

                      buildLabel("Kecamatan", isRequired: true),
                      buildSelectorTrigger(
                        label: _getNameFromList(_districts, _selectedDistrict),
                        isLoading: _isDistrictLoading,
                        onTap: _selectedCity == null
                            ? () => CustomToast.show(
                                context,
                                message: "Pilih kota dulu",
                              )
                            : () => showLocationPicker(
                                title: "Pilih Kecamatan",
                                items: _districts,
                                selectedCode: _selectedDistrict,
                                onSelected: (code) =>
                                    setState(() => _selectedDistrict = code),
                                isLoading: _isDistrictLoading,
                              ),
                      ),
                      const SizedBox(height: 16),

                      modernField(
                        controller: _alamatController,
                        label: 'Alamat lengkap',
                        hint: 'Jl. Ahmad Yani No. 123...',
                        maxLines: 3,
                      ),
                      const SizedBox(height: 16),
                      modernField(
                        controller: _instagramController,
                        label: 'Instagram (opsional)',
                        hint: '@piposmartpro',
                      ),
                      const SizedBox(height: 16),
                      modernField(
                        controller: _facebookController,
                        label: 'Facebook (opsional)',
                        hint: 'piposmartpro',
                      ),
                      const SizedBox(height: 16),
                      modernField(
                        controller: _tiktokController,
                        label: 'TikTok (opsional)',
                        hint: '@piposmartpro',
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  sectionCard(
                    step: 3,
                    title: 'Profil usaha',
                    icon: Icons.business_center_rounded,
                    children: [
                      buildOptionGroup(
                        title: 'Tempat usaha',
                        helper: 'Pilih lokasi utama operasional laundry kamu.',
                        options: _businessLocationOptions,
                        selectedValue: _selectedBusinessLocation,
                        onSelected: (val) =>
                            setState(() => _selectedBusinessLocation = val),
                      ),
                      const SizedBox(height: 18),
                      buildOptionGroup(
                        title: 'Modal awal usaha',
                        helper:
                            'Bantu Piposmart Pro menyesuaikan rekomendasi setup awal.',
                        options: _businessCapitalOptions,
                        selectedValue: _selectedBusinessCapital,
                        onSelected: (val) =>
                            setState(() => _selectedBusinessCapital = val),
                      ),
                      const SizedBox(height: 18),
                      buildOptionGroup(
                        title: 'Jumlah karyawan',
                        helper: 'Termasuk owner jika ikut operasional harian.',
                        options: _employeeCountOptions,
                        selectedValue: _selectedEmployeeCount,
                        onSelected: (val) =>
                            setState(() => _selectedEmployeeCount = val),
                      ),
                      const SizedBox(height: 18),
                      buildOptionGroup(
                        title: 'Jumlah mesin dan pengering',
                        helper:
                            'Total mesin cuci dan pengering yang aktif dipakai.',
                        options: _machineCountOptions,
                        selectedValue: _selectedMachineCount,
                        onSelected: (val) =>
                            setState(() => _selectedMachineCount = val),
                      ),
                      const SizedBox(height: 18),
                      _buildBusinessStartDatePicker(),
                    ],
                  ),

                  const SizedBox(height: 12),
                  const Text(
                    '*Wajib diisi',
                    style: TextStyle(color: AppPalette.primary, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
          _buildActionButton(),
        ],
      ),
    );
  }

  Widget _buildBusinessStartDatePicker() {
    final selected = _selectedBusinessStartDate;
    final now = DateTime.now();
    final years = List.generate(30, (i) => now.year - i);
    final selectedMonth = selected?.month ?? 1;
    final selectedYear = selected?.year ?? now.year;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        buildLabel('Usaha berjalan sejak', isRequired: true),
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            'Bantu team Piposmart Pro mengetahui kapan bisnis laundry kamu mulai beroperasi.',
            style: TextStyle(
              color: Colors.grey.shade500,
              fontSize: 11,
              height: 1.35,
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: buildBottomSheetSelector<int>(
                value: selectedMonth,
                hint: 'Bulan',
                displayText: selected != null
                    ? _bulanOptions[selectedMonth - 1]
                    : null,
                options: List.generate(12, (i) => i + 1),
                itemLabel: (val) => _bulanOptions[val - 1],
                onSelected: (val) {
                  setState(
                    () => _selectedBusinessStartDate = DateTime(
                      selectedYear,
                      val,
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: buildBottomSheetSelector<int>(
                value: selectedYear,
                hint: 'Tahun',
                displayText: selected != null ? '$selectedYear' : null,
                options: years,
                itemLabel: (val) => '$val',
                onSelected: (val) {
                  setState(
                    () => _selectedBusinessStartDate = DateTime(
                      val,
                      selectedMonth,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildActionButton() => SafeArea(
    child: Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFEEF0F4))),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: SizedBox(
        width: double.infinity,
        height: 56,
        child: ElevatedButton(
          onPressed: _isLoading ? null : _handleSave,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppPalette.primary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            elevation: 0,
          ),
          child: _isLoading
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: AppCircularLoader(color: Colors.white, strokeWidth: 2),
                )
              : const Text(
                  'BUAT OUTLET SEKARANG',
                  style: TextStyle(color: Colors.white, letterSpacing: 1),
                ),
        ),
      ),
    ),
  );
}
