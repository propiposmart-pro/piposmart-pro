import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
// ignore_for_file: use_build_context_synchronously

import 'package:piposmart_pro/core/theme/app_font.dart';
import 'dart:math' as math;
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/setting_provider.dart';
import '../../../core/utils/api_client.dart';
import '../../../shared/widgets/custom_textfield.dart';
import '../../../shared/widgets/custom_toast.dart';
import '../../../shared/widgets/app_cached_network_image.dart';
import 'change_password_screen.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'widgets/owner_profile_skeleton.dart';

class EditProfileOwnerScreen extends StatefulWidget {
  final bool isEditMode;

  const EditProfileOwnerScreen({super.key, this.isEditMode = false});

  @override
  State<EditProfileOwnerScreen> createState() => _EditProfileOwnerScreenState();
}

class _EditProfileOwnerScreenState extends State<EditProfileOwnerScreen> {
  static const List<Map<String, String>> _deleteReasons = [
    {'value': 'business_closed', 'label': 'Usaha sudah tutup'},
    {'value': 'switch_app', 'label': 'Pindah ke aplikasi lain'},
    {'value': 'privacy_concern', 'label': 'Masalah privasi / keamanan'},
    {'value': 'duplicate_account', 'label': 'Akun ganda'},
    {'value': 'other', 'label': 'Lainnya'},
  ];

  final _namaController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _isInitialLoading = true;
  String _initialNama = '';
  String _initialEmail = '';
  String _initialPhone = '';
  bool _uploadingPhoto = false;
  String? _photoPath;
  File? _pendingPhotoFile;

  Future<void> _pickOwnerPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Ambil foto dengan kamera'),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Pilih dari galeri'),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
              if (_photoPath != null && _photoPath!.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: Colors.red),
                  title: const Text('Hapus foto profil'),
                  onTap: () {
                    Navigator.pop(context);
                    _removeOwnerPhoto();
                  },
                ),
            ],
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;
    final picked = await ImagePicker().pickImage(source: source);
    if (picked == null || !mounted) return;
    setState(() => _pendingPhotoFile = File(picked.path));
  }

  Future<void> _removeOwnerPhoto() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus foto profil?'),
        content: const Text('Foto profil akan dihapus dari akun Owner.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final result = await context.read<AuthProvider>().deleteOwnerPhoto();
    if (!mounted) return;
    if (result['success'] == true) {
      setState(() {
        _photoPath = null;
        _pendingPhotoFile = null;
      });
    }
    CustomToast.show(
      context,
      message: result['message'],
      isError: result['success'] != true,
    );
  }

  @override
  void initState() {
    super.initState();
    _checkAccessAndLoadData();
  }

  void _checkAccessAndLoadData() async {
    final auth = context.read<AuthProvider>();

    if (auth.actorType != 'user') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        CustomToast.show(
          context,
          message: "Akses Ditolak: Khusus Owner",
          isError: true,
        );
        Navigator.pop(context);
      });
      return;
    }

    final res = await auth.getMe();
    if (res['success'] && mounted) {
      final data = res['data'];
      setState(() {
        _namaController.text = data['usr_nama'] ?? '';
        _emailController.text = data['usr_email'] ?? '';
        _phoneController.text = data['usr_nohp'] ?? '';
        _photoPath = data['usr_foto']?.toString();
        _initialNama = _namaController.text;
        _initialEmail = _emailController.text;
        _initialPhone = _phoneController.text;
        _isInitialLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final isEditMode = widget.isEditMode;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final bottomSafe = math.max(
      MediaQuery.of(context).padding.bottom,
      MediaQuery.of(context).viewPadding.bottom,
    );
    final scrollBottomPadding = isEditMode
        ? 196.0 + bottomSafe
        : 146.0 + bottomSafe;

    return AppScaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.chevron_left, color: Colors.black, size: 30),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          "Profil Owner",
          style: TextStyle(color: Colors.black, fontSize: 16),
        ),
      ),
      body: Stack(
        children: [
          _isInitialLoading
              ? OwnerProfileSkeleton(
                  isEditMode: isEditMode,
                  bottomSafe: bottomSafe,
                )
              : SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(25, 25, 25, scrollBottomPadding),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ...[
                        Center(
                          child: InkWell(
                            onTap: (!isEditMode || _uploadingPhoto)
                                ? null
                                : _pickOwnerPhoto,
                            borderRadius: BorderRadius.circular(52),
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  width: 104,
                                  height: 104,
                                  decoration: BoxDecoration(
                                    color: AppPalette.primarySoft,
                                    shape: BoxShape.circle,
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Color(0x14000000),
                                        blurRadius: 10,
                                        offset: Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  alignment: Alignment.center,
                                  child: _pendingPhotoFile != null
                                      ? ClipOval(
                                          child: Image.file(
                                            _pendingPhotoFile!,
                                            width: 104,
                                            height: 104,
                                            fit: BoxFit.cover,
                                          ),
                                        )
                                      : _photoPath != null &&
                                            _photoPath!.isNotEmpty
                                      ? ClipOval(
                                          child: AppCachedNetworkImage(
                                            imageUrl:
                                                ApiClient.resolveUploadUrl(
                                                  _photoPath,
                                                ),
                                            width: 104,
                                            height: 104,
                                            fit: BoxFit.cover,
                                            memCacheWidth: 208,
                                            memCacheHeight: 208,
                                            maxWidthDiskCache: 208,
                                            maxHeightDiskCache: 208,
                                            errorWidget: const Icon(
                                              Icons.person_rounded,
                                              size: 48,
                                              color: AppPalette.primary,
                                            ),
                                          ),
                                        )
                                      : const Icon(
                                          Icons.person_rounded,
                                          size: 48,
                                          color: AppPalette.primary,
                                        ),
                                ),
                                if (isEditMode)
                                  Positioned(
                                    right: 0,
                                    bottom: 2,
                                    child: Container(
                                      width: 30,
                                      height: 30,
                                      decoration: BoxDecoration(
                                        color: AppPalette.primary,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 2,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.camera_alt_rounded,
                                        size: 15,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),
                      ],
                      const Text(
                        "Informasi Pribadi",
                        style: TextStyle(fontSize: 14, color: Colors.blueGrey),
                      ),
                      const SizedBox(height: 20),
                      CustomTextField(
                        controller: _namaController,
                        labelText: "Nama Lengkap",
                        prefixIcon: const Icon(Icons.person_outline),
                        hintText: "Masukkan nama lengkap Anda",
                        readOnly: !isEditMode,
                        fillColor: isEditMode ? null : Colors.grey[50],
                      ),
                      const SizedBox(height: 16),
                      CustomTextField(
                        controller: _emailController,
                        labelText: "Email",
                        keyboardType: TextInputType.emailAddress,
                        prefixIcon: const Icon(Icons.email_outlined),
                        hintText: "Masukkan alamat email Anda",
                        readOnly: !isEditMode,
                        fillColor: isEditMode ? null : Colors.grey[50],
                      ),
                      const SizedBox(height: 16),
                      CustomTextField(
                        controller: _phoneController,
                        labelText: "Nomor WhatsApp",
                        keyboardType: TextInputType.phone,
                        prefixIcon: const Icon(Icons.phone_android_outlined),
                        hintText: "Masukkan nomor WhatsApp Anda",
                        readOnly: !isEditMode,
                        fillColor: isEditMode ? null : Colors.grey[50],
                      ),
                      if (isEditMode) ...[
                        const SizedBox(height: 30),
                        const Divider(),
                        ListTile(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const ChangePasswordScreen(),
                            ),
                          ),
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(
                            Icons.lock_reset_rounded,
                            color: AppPalette.primary,
                          ),
                          title: const Text(
                            "Ganti Kata Sandi",
                            style: TextStyle(fontSize: 14),
                          ),
                          subtitle: const Text("Keamanan akun Anda"),
                          trailing: const Icon(
                            Icons.arrow_forward_ios,
                            size: 14,
                          ),
                        ),
                        const Divider(),
                        const SizedBox(height: 12),
                        _buildDangerZoneCard(auth),
                      ] else ...[
                        const SizedBox(height: 12),
                      ],
                    ],
                  ),
                ),
          if (_uploadingPhoto || (isEditMode && auth.isLoading))
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black26,
                child: const Center(
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: CircularProgressIndicator(
                      color: AppPalette.primary,
                      strokeWidth: 3,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: _isInitialLoading
          ? null
          : DecoratedBox(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                boxShadow: [
                  BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 16,
                    offset: Offset(0, -4),
                  ),
                ],
              ),
              child: AnimatedPadding(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                padding: EdgeInsets.only(bottom: bottomInset),
                child: SafeArea(
                  top: false,
                  minimum: EdgeInsets.fromLTRB(25, 12, 25, 20 + bottomSafe),
                  child: SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: isEditMode
                          ? auth.isLoading
                                ? null
                                : () async {
                                    final currentContext = context;
                                    if (_pendingPhotoFile != null) {
                                      setState(() => _uploadingPhoto = true);
                                      final photoResult = await auth
                                          .uploadOwnerPhoto(_pendingPhotoFile!);
                                      if (!mounted) return;
                                      setState(() => _uploadingPhoto = false);
                                      if (photoResult['success'] != true) {
                                        CustomToast.show(
                                          currentContext,
                                          message: photoResult['message'],
                                          isError: true,
                                        );
                                        return;
                                      }
                                      _photoPath = photoResult['foto']
                                          ?.toString();
                                      _pendingPhotoFile = null;
                                    }
                                    final dataChanged =
                                        _namaController.text != _initialNama ||
                                        _emailController.text !=
                                            _initialEmail ||
                                        _phoneController.text != _initialPhone;
                                    final res = dataChanged
                                        ? await auth.updateOwnerProfile(
                                            nama: _namaController.text,
                                            email: _emailController.text,
                                            noHp: _phoneController.text,
                                          )
                                        : {'success': true};
                                    if (!mounted) return;
                                    if (res['success']) {
                                      CustomToast.show(
                                        currentContext,
                                        message: "Profil diperbarui",
                                      );
                                      Navigator.pop(currentContext);
                                    }
                                  }
                          : () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const EditProfileOwnerScreen(
                                    isEditMode: true,
                                  ),
                                ),
                              );
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppPalette.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: isEditMode && auth.isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: AppCircularLoader(
                                color: Colors.white,
                                strokeWidth: 3,
                              ),
                            )
                          : Text(
                              isEditMode ? "SIMPAN PROFIL" : "EDIT PROFIL",
                              style: const TextStyle(color: Colors.white),
                            ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildDangerZoneCard(AuthProvider auth) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF5F5),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  color: Colors.redAccent,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Zona Berbahaya",
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: AppFont.w700,
                        color: Color(0xFF2C3E50),
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      "Hapus akun hanya tersedia dari profil owner dan akan diminta alasan dulu.",
                      style: TextStyle(fontSize: 12, color: Colors.grey),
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
            child: OutlinedButton.icon(
              onPressed: auth.isLoading
                  ? null
                  : () => _showDeleteAccountFlow(context),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Colors.redAccent),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(
                Icons.delete_forever_rounded,
                color: Colors.redAccent,
                size: 20,
              ),
              label: const Text(
                "HAPUS AKUN OWNER",
                style: TextStyle(
                  color: Colors.redAccent,
                  fontWeight: AppFont.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showDeleteAccountFlow(BuildContext context) {
    HapticFeedback.mediumImpact();
    final confirmController = TextEditingController();
    final detailController = TextEditingController();
    String? selectedReason;
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetBuildContext, setSheetState) {
            final isConfirmReady =
                selectedReason != null &&
                confirmController.text.trim().toUpperCase() == 'HAPUS AKUN';

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(sheetBuildContext).viewInsets.bottom,
              ),
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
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
                          "Hapus Akun Owner",
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: AppFont.w700,
                            color: Color(0xFF1F2937),
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          "Proses ini permanen. Pilih alasan penghapusan, isi detail bila perlu, lalu ketik HAPUS AKUN untuk melanjutkan.",
                          style: TextStyle(fontSize: 13, color: Colors.grey),
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          "Alasan penghapusan",
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: AppFont.w600,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: _deleteReasons.map((reason) {
                            final value = reason['value']!;
                            final label = reason['label']!;
                            final isSelected = selectedReason == value;
                            return ChoiceChip(
                              label: Text(label),
                              selected: isSelected,
                              selectedColor: Colors.redAccent.withValues(
                                alpha: 0.12,
                              ),
                              labelStyle: TextStyle(
                                color: isSelected
                                    ? Colors.redAccent
                                    : const Color(0xFF2C3E50),
                                fontWeight: isSelected
                                    ? AppFont.w600
                                    : AppFont.w400,
                              ),
                              onSelected: (_) {
                                setSheetState(() {
                                  selectedReason = value;
                                });
                              },
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 16),
                        CustomTextField(
                          controller: detailController,
                          labelText: "Detail alasan",
                          hintText: "Contoh: pindah operasional ke sistem lain",
                          prefixIcon: const Icon(Icons.notes_rounded),
                          maxLines: 3,
                          textCapitalization: TextCapitalization.sentences,
                        ),
                        const SizedBox(height: 16),
                        CustomTextField(
                          controller: confirmController,
                          labelText: "Ketik HAPUS AKUN untuk konfirmasi",
                          hintText: "HAPUS AKUN",
                          prefixIcon: const Icon(Icons.verified_user_rounded),
                          onChanged: (_) {
                            setSheetState(() {});
                          },
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton(
                            onPressed: (!isConfirmReady || isSubmitting)
                                ? null
                                : () async {
                                    final currentContext = context;
                                    if (selectedReason == null) {
                                      CustomToast.show(
                                        currentContext,
                                        message:
                                            "Pilih alasan penghapusan dulu",
                                        isError: true,
                                      );
                                      return;
                                    }

                                    setSheetState(() {
                                      isSubmitting = true;
                                    });

                                    final auth = context.read<AuthProvider>();
                                    final res = await auth.deleteAccount(
                                      reason: selectedReason!,
                                      reasonDetail: detailController.text,
                                    );

                                    if (!mounted) return;
                                    setSheetState(() {
                                      isSubmitting = false;
                                    });

                                    if (res['success'] == true) {
                                      currentContext
                                          .read<SettingProvider>()
                                          .clearData();
                                      Navigator.pop(sheetContext);
                                      Navigator.pushReplacementNamed(
                                        currentContext,
                                        '/login',
                                      );
                                    } else {
                                      CustomToast.show(
                                        currentContext,
                                        message:
                                            res['message'] ??
                                            'Gagal menghapus akun',
                                        isError: true,
                                      );
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.redAccent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              elevation: 0,
                            ),
                            child: isSubmitting
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text(
                                    "HAPUS PERMANEN",
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: AppFont.w600,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          child: const Center(
                            child: Text(
                              "Batal",
                              style: TextStyle(color: Colors.grey),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
