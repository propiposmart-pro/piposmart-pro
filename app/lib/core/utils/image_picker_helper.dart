import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:image_picker/image_picker.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';

class ImagePickerHelper {
  static final ImagePicker _imagePicker = ImagePicker();
  static const String _sourceGallery = 'gallery';
  static const String _sourceCamera = 'camera';

  static Future<bool> _requestPhotoPermission() async {
    if (Platform.isAndroid) {
      // FilePicker di Android memakai system document picker, jadi
      // tidak perlu memaksa runtime permission galeri lebih dulu.
      return true;
    } else if (Platform.isIOS) {
      final status = await Permission.photos.request();
      return status.isGranted || status.isLimited;
    }
    return true;
  }

  /// Check and request camera permission
  static Future<bool> _requestCameraPermission() async {
    final status = await Permission.camera.request();
    return status.isGranted;
  }

  /// Show permission denied dialog
  static void _showPermissionDeniedDialog(
    BuildContext context,
    String permissionType,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Izin Diperlukan'),
        content: Text(
          'Aplikasi memerlukan izin $permissionType untuk melanjutkan. '
          'Silakan aktifkan di pengaturan aplikasi.',
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              openAppSettings();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF5350),
            ),
            child: const Text('Buka Pengaturan'),
          ),
        ],
      ),
    );
  }

  /// Pick image from gallery using file_picker (More reliable)
  static Future<File?> pickImageFromGallery(BuildContext context) async {
    try {
      // Request permission first
      final hasPermission = await _requestPhotoPermission();

      if (!hasPermission) {
        if (context.mounted) {
          _showPermissionDeniedDialog(context, 'akses galeri');
        }
        return null;
      }

      if (Platform.isIOS) {
        final XFile? image = await _imagePicker.pickImage(
          source: ImageSource.gallery,
          imageQuality: 80,
          maxWidth: 1280,
          maxHeight: 1280,
        );

        if (image == null) return null;

        final file = File(image.path);

        // Validate file size (max 5MB)
        final fileSize = await file.length();
        if (fileSize > 5 * 1024 * 1024) {
          if (context.mounted) {
            CustomToast.show(
              context,
              message: 'Ukuran gambar terlalu besar (maksimal 5MB)',
              isError: true,
            );
          }
          return null;
        }

        return file;
      }

      final result = await FilePicker.pickFiles(type: FileType.image);

      if (result.isNotEmpty && result.single.path != null) {
        final file = File(result.single.path!);

        final fileSize = await file.length();
        if (fileSize > 5 * 1024 * 1024) {
          if (context.mounted) {
            CustomToast.show(
              context,
              message: 'Ukuran gambar terlalu besar (maksimal 5MB)',
              isError: true,
            );
          }
          return null;
        }

        return file;
      }

      return null;
    } catch (e) {
      debugPrint('Error picking image from gallery: $e');
      if (context.mounted) {
        CustomToast.show(
          context,
          message: 'Gagal memilih gambar: ${e.toString()}',
          isError: true,
        );
      }
      return null;
    }
  }

  /// Pick image from camera using image_picker (fallback to file if fails)
  static Future<File?> pickImageFromCamera(BuildContext context) async {
    try {
      // Request permission first
      final hasPermission = await _requestCameraPermission();

      if (!hasPermission) {
        if (context.mounted) {
          _showPermissionDeniedDialog(context, 'kamera');
        }
        return null;
      }

      // Try using image_picker first for camera
      try {
        final XFile? image = await _imagePicker.pickImage(
          source: ImageSource.camera,
          imageQuality: 80,
          maxWidth: 1024,
          maxHeight: 1024,
        );

        if (image != null) {
          return File(image.path);
        }
      } catch (e) {
        debugPrint('Image picker failed, trying alternative: $e');

        if (Platform.isIOS) {
          rethrow;
        }

        final result = await FilePicker.pickFiles(type: FileType.image);

        if (result.isNotEmpty && result.single.path != null) {
          return File(result.single.path!);
        }
      }

      return null;
    } catch (e) {
      debugPrint('Error picking image from camera: $e');
      if (context.mounted) {
        CustomToast.show(
          context,
          message: 'Gagal mengambil foto: ${e.toString()}',
          isError: true,
        );
      }
      return null;
    }
  }

  /// Lembar pilihan sumber gambar: dua kartu Galeri / Kamera berdampingan.
  static Future<File?> showImageSourceDialog(
    BuildContext context, {
    String title = 'Tambah gambar',
    String subtitle = 'Pilih foto dari galeri atau ambil foto baru.',
  }) async {
    final source = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        final navigator = Navigator.of(context);
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            minimum: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE5E7EB),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: AppFont.w800,
                      color: AppPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      color: AppPalette.muted,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _SourceTile(
                          icon: Icons.photo_library_rounded,
                          label: 'Galeri',
                          hint: 'Pilih foto',
                          onTap: () => navigator.pop(_sourceGallery),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _SourceTile(
                          icon: Icons.photo_camera_rounded,
                          label: 'Kamera',
                          hint: 'Ambil foto baru',
                          onTap: () => navigator.pop(_sourceCamera),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: TextButton(
                      onPressed: () => navigator.pop(),
                      style: TextButton.styleFrom(
                        foregroundColor: AppPalette.muted,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Batal',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: AppFont.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (source == _sourceGallery) {
      if (!context.mounted) return null;
      return pickImageFromGallery(context);
    }

    if (source == _sourceCamera) {
      if (!context.mounted) return null;
      return pickImageFromCamera(context);
    }

    return null;
  }
}

class _SourceTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String hint;
  final VoidCallback onTap;

  const _SourceTile({
    required this.icon,
    required this.label,
    required this.hint,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppPalette.primaryPale,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppPalette.primaryBorder),
          ),
          child: Column(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: AppPalette.brandGradient,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: AppPalette.primary.withValues(alpha: 0.28),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Icon(icon, color: Colors.white, size: 26),
              ),
              const SizedBox(height: 12),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: AppFont.w800,
                  color: AppPalette.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                hint,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: AppPalette.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
