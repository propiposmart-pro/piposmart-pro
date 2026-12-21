import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'dart:io';
import 'dart:typed_data';
import 'package:piposmart_pro/providers/app_provider.dart';
import 'package:piposmart_pro/providers/setting_nota_provider.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:crop_your_image/crop_your_image.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:piposmart_pro/shared/widgets/app_cached_network_image.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'outlet_location_picker.dart';

class EditProfileOutletScreen extends StatefulWidget {
  const EditProfileOutletScreen({super.key});

  @override
  State<EditProfileOutletScreen> createState() =>
      _EditProfileOutletScreenState();
}

class _EditProfileOutletScreenState extends State<EditProfileOutletScreen> {
  static const Color _ink = Color(0xFF2C3E50);
  static const Color _muted = Color(0xFF8B98A8);
  static const Color _border = Color(0xFFE6EAF0);
  static const Color _field = Color(0xFFF7F8FA);
  static const List<String> _tabs = ['Info', 'Wilayah', 'Lokasi'];

  final _namaController = TextEditingController();
  final _phoneController = TextEditingController();
  final _alamatController = TextEditingController();

  bool _isLoading = false;
  final bool _isProvinceLoading = false;
  bool _isCityLoading = false;
  bool _isDistrictLoading = false;
  bool _isInitialDataLoading = true;
  int _tab = 0;

  List<dynamic> _provinces = [];
  List<dynamic> _cities = [];
  List<dynamic> _districts = [];

  String? _selectedProvince;
  String? _selectedCity;
  String? _selectedDistrict;

  File? _imageFile;
  String? _currentImageUrl;
  LatLng? _outletLocation;
  int _locationRadiusMeters = 5;

  @override
  void initState() {
    super.initState();
    _loadCurrentOutletData();
  }

  @override
  void dispose() {
    _namaController.dispose();
    _phoneController.dispose();
    _alamatController.dispose();
    super.dispose();
  }

  Future<void> _loadCurrentOutletData() async {
    final appProv = context.read<AppProvider>();
    final auth = context.read<AuthProvider>();

    if (!auth.isOwnerOrAdmin) {
      if (mounted) {
        CustomToast.show(
          context,
          message: 'Hanya owner/admin yang dapat mengubah profil outlet',
          isError: true,
        );
        Navigator.pop(context);
      }
      return;
    }

    final profile = appProv
        .outlet; // Ambil data outlet langsung dari model Outlet di AppProvider
    if (profile == null) {
      await appProv.fetchOutletProfile();
    }

    final data = appProv
        .outlet; // Ambil data outlet langsung dari model Outlet di AppProvider setelah memastikan data sudah dimuat
    if (data != null) {
      _namaController.text = data.nama;
      _phoneController.text = data.noHp ?? '';
      _alamatController.text = data.alamat ?? '';
      _selectedProvince = data.provinsi?.toString();
      _selectedCity = data.kota?.toString();
      _selectedDistrict = data.kecamatan?.toString();
      _currentImageUrl = data.gambar;
      if (data.latitude != null && data.longitude != null) {
        _outletLocation = LatLng(data.latitude!, data.longitude!);
      }
      _locationRadiusMeters = data.locationRadiusMeters;
    }

    // Form langsung tampil dengan data outlet; daftar wilayah dimuat paralel
    // di belakang layar agar tidak menahan layar (sebelumnya tiga request
    // berurutan membuat layar tertahan dan terasa lag).
    if (mounted) {
      setState(() => _isInitialDataLoading = false);
    }

    final results = await Future.wait([
      auth.getProvinces(),
      if (_selectedProvince != null) auth.getCities(_selectedProvince!),
      if (_selectedProvince != null && _selectedCity != null)
        auth.getDistricts(_selectedCity!),
    ]);
    if (!mounted) return;
    setState(() {
      _provinces = results[0];
      if (_selectedProvince != null) _cities = results[1];
      if (_selectedProvince != null && _selectedCity != null) {
        _districts = results[2];
      }
    });
  }

  Future<void> _pickImage() async {
    final XFile? image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 50,
      maxWidth: 800,
    );

    if (image == null) return;

    final imageBytes = await image.readAsBytes();
    if (!mounted) return;

    final croppedFile = await Navigator.of(context).push<File?>(
      MaterialPageRoute(
        builder: (_) => _OutletImageCropScreen(imageBytes: imageBytes),
      ),
    );

    if (croppedFile != null && mounted) {
      setState(() => _imageFile = croppedFile);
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
    final data = await context.read<AuthProvider>().getCities(provinceCode);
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
    final data = await context.read<AuthProvider>().getDistricts(cityCode);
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

  void _handleUpdate() async {
    if (_namaController.text.isEmpty || _selectedDistrict == null) {
      CustomToast.show(context, message: "Mohon lengkapi data", isError: true);
      return;
    }

    if (_outletLocation == null) {
      CustomToast.show(
        context,
        message: 'Pilih lokasi outlet di Google Maps terlebih dahulu',
        isError: true,
      );
      return;
    }

    setState(() => _isLoading = true);

    final nama = _namaController.text.trim();
    final noHp = _phoneController.text.trim();
    final alamat = _alamatController.text.trim();

    final res = await context.read<AppProvider>().updateOutletProfile(
      nama: nama,
      noHp: noHp,
      alamat: alamat,
      provinsi: _selectedProvince!,
      kota: _selectedCity!,
      kecamatan: _selectedDistrict!,
      latitude: _outletLocation!.latitude,
      longitude: _outletLocation!.longitude,
      locationRadiusMeters: _locationRadiusMeters,
      imageFile: _imageFile,
    );

    debugPrint('🔍 updateOutletProfile result: $res');

    if (res['success'] == true && mounted) {
      // ✅ Sync nota dulu baru fire event
      await context.read<NotaSettingsProvider>().syncOutletInfoToNota(
        nama: nama,
        alamat: alamat,
        kontak: noHp,
      );

      // ✅ Fire OutletSwitched setelah semua selesai via AppProvider
      if (mounted) context.read<AppProvider>().fireOutletSwitched();
    }

    if (mounted) {
      setState(() => _isLoading = false);
      if (res['success'] == true) {
        CustomToast.show(context, message: "Profil Outlet berhasil diperbarui");
        Navigator.pop(context, true);
      } else {
        CustomToast.show(
          context,
          message: res['message'] ?? 'Gagal update',
          isError: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      backgroundColor: AppPalette.primaryDeep,
      body: _isInitialDataLoading
          ? const SafeArea(child: EditOutletProfileSkeleton())
          : Column(
              children: [
                _buildHero(),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    decoration: const BoxDecoration(
                      color: Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(28),
                      ),
                    ),
                    child: Column(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                            child: Column(
                              children: [
                                _buildTabs(),
                                const SizedBox(height: 16),
                                _buildActiveTab(),
                              ],
                            ),
                          ),
                        ),
                        _buildSaveBar(),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildHero() {
    final bool hasLocation = _outletLocation != null;
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: AppPalette.heroGradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _buildHeroButton(
                    icon: Icons.chevron_left,
                    onTap: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Text(
                      'Profil Outlet',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: AppFont.w900,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Padding(
                padding: EdgeInsets.only(left: 48),
                child: Text(
                  'Atur identitas, wilayah, dan lokasi absensi outlet.',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11.5,
                    height: 1.3,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildHeroStat(
                      icon: Icons.my_location_rounded,
                      label: 'Radius absen',
                      value: '$_locationRadiusMeters m',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildHeroStat(
                      icon: hasLocation
                          ? Icons.place_rounded
                          : Icons.add_location_alt_rounded,
                      label: 'Titik lokasi',
                      value: hasLocation ? 'Aktif' : 'Belum',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white.withValues(alpha: 0.16),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(icon, color: Colors.white, size: 18),
        ),
      ),
    );
  }

  Widget _buildHeroStat({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.white, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: AppFont.w800,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: AppFont.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabs() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          for (int i = 0; i < _tabs.length; i++)
            Expanded(child: _buildTabItem(i)),
        ],
      ),
    );
  }

  Widget _buildTabItem(int index) {
    final bool selected = _tab == index;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _tab = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 11),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppPalette.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          _tabs[index],
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? AppFont.w800 : AppFont.w600,
            color: selected ? Colors.white : _muted,
          ),
        ),
      ),
    );
  }

  Widget _buildActiveTab() {
    switch (_tab) {
      case 1:
        return _buildWilayahTab();
      case 2:
        return _buildLokasiTab();
      default:
        return _buildInfoTab();
    }
  }

  Widget _buildInfoTab() {
    return Column(
      children: [
        _buildCard(
          children: [
            Row(
              children: [
                _buildLogo(),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Logo outlet',
                        style: TextStyle(
                          color: _ink,
                          fontSize: 15,
                          fontWeight: AppFont.w800,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Ketuk ikon kamera untuk mengganti',
                        style: TextStyle(color: _muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),
        _buildCard(
          children: [
            _buildTextField(
              controller: _namaController,
              label: 'Nama outlet',
              hint: 'Contoh: Piposmart Laundry',
            ),
            const SizedBox(height: 16),
            _buildTextField(
              controller: _phoneController,
              label: 'No handphone',
              hint: 'Contoh: 6281234567890',
              keyboardType: TextInputType.phone,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildWilayahTab() {
    return Column(
      children: [
        _buildCard(
          children: [
            _buildSelector(
              label: 'Provinsi',
              value: _getNameFromList(_provinces, _selectedProvince),
              isLoading: _isProvinceLoading,
              onTap: () => _showLocationPicker(
                "Pilih Provinsi",
                _provinces,
                _selectedProvince,
                (c) => _fetchCities(c),
              ),
            ),
            const SizedBox(height: 16),
            _buildSelector(
              label: 'Kabupaten/Kota',
              value: _getNameFromList(_cities, _selectedCity),
              isLoading: _isCityLoading,
              onTap: () => _showLocationPicker(
                "Pilih Kota",
                _cities,
                _selectedCity,
                (c) => _fetchDistricts(c),
              ),
            ),
            const SizedBox(height: 16),
            _buildSelector(
              label: 'Kecamatan',
              value: _getNameFromList(_districts, _selectedDistrict),
              isLoading: _isDistrictLoading,
              onTap: () => _showLocationPicker(
                "Pilih Kecamatan",
                _districts,
                _selectedDistrict,
                (c) => setState(() => _selectedDistrict = c),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _buildCard(
          children: [
            _buildTextField(
              controller: _alamatController,
              label: 'Alamat lengkap',
              hint: 'Nama jalan, nomor, RT/RW',
              maxLines: 3,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLokasiTab() {
    final location = _outletLocation;
    return Column(
      children: [
        _buildCard(
          children: [
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppPalette.primarySoft,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    location == null
                        ? Icons.add_location_alt_rounded
                        : Icons.location_on_rounded,
                    color: AppPalette.primary,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        location == null
                            ? 'Titik outlet belum dipilih'
                            : 'Titik outlet',
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 15,
                          fontWeight: AppFont.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        location == null
                            ? 'Pilih titik lokasi di Google Maps.'
                            : '${location.latitude.toStringAsFixed(6)}, '
                                  '${location.longitude.toStringAsFixed(6)}',
                        style: const TextStyle(
                          color: _muted,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: _pickLocation,
                icon: const Icon(Icons.map_rounded, size: 18),
                label: Text(
                  location == null ? 'Pilih di Google Maps' : 'Ubah lokasi',
                  style: const TextStyle(fontWeight: AppFont.w800),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppPalette.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppPalette.primarySoft,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.info_outline_rounded,
                color: AppPalette.primary,
                size: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Karyawan dapat absen dalam radius $_locationRadiusMeters meter dari titik ini.',
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _pickLocation() async {
    final selected = await Navigator.push<LatLng>(
      context,
      MaterialPageRoute(
        builder: (_) => OutletLocationPicker(initialLocation: _outletLocation),
      ),
    );
    if (selected != null && mounted) {
      setState(() => _outletLocation = selected);
      // Tombol SAVE AREA langsung menyimpan lokasi ke server.
      _handleUpdate();
    }
  }

  Widget _buildCard({required List<Widget> children}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _buildLogo() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: _field,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _border),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(15),
            child: _imageFile != null
                ? Image.file(_imageFile!, fit: BoxFit.cover)
                : (_currentImageUrl != null && _currentImageUrl!.isNotEmpty)
                ? AppCachedNetworkImage(
                    imageUrl: ApiClient.resolveImageVariantUrl(
                      _currentImageUrl,
                      width: 720,
                    ),
                    fit: BoxFit.cover,
                    errorWidget: Image.asset(
                      'assets/asset_piposmartPro/logos/Refined_Piposmart_Pro_red_monogram.png',
                      fit: BoxFit.contain,
                    ),
                  )
                : Image.asset(
                    'assets/asset_piposmartPro/logos/Refined_Piposmart_Pro_red_monogram.png',
                    fit: BoxFit.contain,
                  ),
          ),
        ),
        Positioned(
          bottom: -4,
          right: -4,
          child: GestureDetector(
            onTap: _pickImage,
            child: Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: AppPalette.primary,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: const Icon(
                Icons.camera_alt_rounded,
                color: Colors.white,
                size: 12,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFieldLabel(String text) => Padding(
    padding: const EdgeInsets.only(left: 2, bottom: 8),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: AppFont.w700,
        color: _ink,
      ),
    ),
  );

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel(label),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          minLines: 1,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: AppFont.w600,
            color: _ink,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
              fontSize: 14,
              color: _muted,
              fontWeight: AppFont.w500,
            ),
            filled: true,
            fillColor: _field,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            border: _outline(Colors.transparent),
            enabledBorder: _outline(Colors.transparent),
            focusedBorder: _outline(AppPalette.primary, width: 1.5),
          ),
        ),
      ],
    );
  }

  OutlineInputBorder _outline(Color color, {double width = 1}) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: width),
      );

  Widget _buildSelector({
    required String label,
    required String value,
    required VoidCallback onTap,
    bool isLoading = false,
  }) {
    final bool isPlaceholder = value == 'Pilih';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel(label),
        InkWell(
          onTap: isLoading ? null : onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: _field,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: isPlaceholder ? AppFont.w500 : AppFont.w600,
                      color: isPlaceholder ? _muted : _ink,
                    ),
                  ),
                ),
                isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: AppCircularLoader(strokeWidth: 2),
                      )
                    : const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: _muted,
                      ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSaveBar() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton(
            onPressed: _isLoading ? null : _handleUpdate,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppPalette.primary,
              disabledBackgroundColor: AppPalette.primary.withValues(
                alpha: 0.6,
              ),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: _isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: AppCircularLoader(
                      color: Colors.white,
                      strokeWidth: 3,
                    ),
                  )
                : const Text(
                    'Simpan Perubahan',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: AppFont.w800,
                      fontSize: 15,
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  void _showLocationPicker(
    String title,
    List<dynamic> items,
    String? selectedCode,
    Function(String code) onSelected,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.7,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                title,
                style: const TextStyle(fontWeight: AppFont.w700, fontSize: 16),
              ),
            ),
            Expanded(
              child: items.isEmpty
                  ? const Center(child: AppCircularLoader())
                  : ListView.builder(
                      itemCount: items.length,
                      itemBuilder: (context, i) {
                        final item = items[i];
                        final isSelected =
                            item['code'].toString() == selectedCode;
                        return ListTile(
                          title: Text(
                            item['name'],
                            style: TextStyle(
                              color: isSelected
                                  ? AppPalette.primary
                                  : Colors.black,
                              fontWeight: isSelected
                                  ? AppFont.w700
                                  : AppFont.w400,
                            ),
                          ),
                          onTap: () {
                            onSelected(item['code'].toString());
                            Navigator.pop(context);
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OutletImageCropScreen extends StatefulWidget {
  const _OutletImageCropScreen({required this.imageBytes});

  final Uint8List imageBytes;

  @override
  State<_OutletImageCropScreen> createState() => _OutletImageCropScreenState();
}

class _OutletImageCropScreenState extends State<_OutletImageCropScreen> {
  final _cropController = CropController();

  bool _isReady = false;
  bool _isCropping = false;

  Future<void> _handleCropResult(CropResult result) async {
    switch (result) {
      case CropSuccess(:final croppedImage):
        final file = File(
          '${Directory.systemTemp.path}/outlet_crop_${DateTime.now().millisecondsSinceEpoch}.png',
        );
        await file.writeAsBytes(croppedImage);
        if (mounted) Navigator.pop(context, file);
      case CropFailure(:final cause):
        if (!mounted) return;
        setState(() => _isCropping = false);
        CustomToast.show(
          context,
          message: 'Gagal crop foto: $cause',
          isError: true,
        );
    }
  }

  void _cropImage() {
    if (!_isReady || _isCropping) return;
    setState(() => _isCropping = true);
    _cropController.crop();
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.chevron_left, color: Colors.black, size: 30),
          onPressed: _isCropping ? null : () => Navigator.pop(context),
        ),
        title: const Text(
          'Crop Foto Outlet',
          style: TextStyle(
            color: Colors.black,
            fontWeight: AppFont.w800,
            fontSize: 16,
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: DecoratedBox(
                  decoration: const BoxDecoration(color: Color(0xFFF7F7F7)),
                  child: Crop(
                    image: widget.imageBytes,
                    controller: _cropController,
                    aspectRatio: 1,
                    initialRectBuilder: InitialRectBuilder.withSizeAndRatio(
                      size: 0.82,
                      aspectRatio: 1,
                    ),
                    interactive: true,
                    fixCropRect: true,
                    withCircleUi: true,
                    maskColor: Colors.black.withValues(alpha: 0.48),
                    baseColor: const Color(0xFFF7F7F7),
                    progressIndicator: const Center(child: AppCircularLoader()),
                    onStatusChanged: (status) {
                      final ready = status == CropStatus.ready;
                      if (ready != _isReady && mounted) {
                        setState(() => _isReady = ready);
                      }
                    },
                    onCropped: _handleCropResult,
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                children: [
                  const Text(
                    'Geser dan zoom foto agar pas di area outlet.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF8A8A8A),
                      fontSize: 12,
                      fontWeight: AppFont.w600,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: _isReady && !_isCropping ? _cropImage : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppPalette.primary,
                        disabledBackgroundColor: const Color(0xFFE0E0E0),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: _isCropping
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: AppCircularLoader(
                                color: Colors.white,
                                strokeWidth: 3,
                              ),
                            )
                          : const Text(
                              'GUNAKAN FOTO',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: AppFont.w900,
                                letterSpacing: 0.6,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
