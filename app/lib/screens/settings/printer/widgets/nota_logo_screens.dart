part of '../nota_settings_page.dart';

class _LogoPrintPreview extends StatefulWidget {
  const _LogoPrintPreview({required this.imageUrl});

  final String imageUrl;

  @override
  State<_LogoPrintPreview> createState() => _LogoPrintPreviewState();
}

class _LogoPrintPreviewState extends State<_LogoPrintPreview> {
  late Future<Uint8List?> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant _LogoPrintPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) _future = _load();
  }

  Future<Uint8List?> _load() async {
    try {
      final res = await http
          .get(Uri.parse(widget.imageUrl))
          .timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return null;
      final mono = LogoThermal.toMonochrome(res.bodyBytes, targetWidth: 240);
      if (mono == null) return null;
      return LogoThermal.previewPng(mono);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 64,
          height: 64,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE7EBF0)),
          ),
          clipBehavior: Clip.antiAlias,
          child: FutureBuilder<Uint8List?>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Center(
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                );
              }
              final data = snap.data;
              if (data == null) {
                return const Icon(
                  Icons.broken_image_outlined,
                  size: 20,
                  color: Colors.grey,
                );
              }
              return Image.memory(
                data,
                fit: BoxFit.contain,
                gaplessPlayback: true,
              );
            },
          ),
        ),
        const SizedBox(width: 10),
        const Expanded(
          child: Text(
            'Perkiraan hasil cetak (hitam-putih). Beginilah logo tampil di struk thermal.',
            style: TextStyle(
              fontSize: 11.5,
              color: Color(0xFF6E7B8B),
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

class _NotaLogoCropScreen extends StatefulWidget {
  const _NotaLogoCropScreen({required this.imageBytes});

  final Uint8List imageBytes;

  @override
  State<_NotaLogoCropScreen> createState() => _NotaLogoCropScreenState();
}

class _NotaLogoCropScreenState extends State<_NotaLogoCropScreen> {
  final _cropController = CropController();

  bool _isReady = false;
  bool _isCropping = false;

  Future<void> _handleCropResult(CropResult result) async {
    switch (result) {
      case CropSuccess(:final croppedImage):
        final file = File(
          '${Directory.systemTemp.path}/nota_logo_crop_${DateTime.now().millisecondsSinceEpoch}.png',
        );
        await file.writeAsBytes(croppedImage);
        if (mounted) Navigator.pop(context, file);
      case CropFailure(:final cause):
        if (!mounted) return;
        setState(() => _isCropping = false);
        CustomToast.show(
          context,
          message: 'Gagal crop logo nota: $cause',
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
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: Colors.black,
            size: 20,
          ),
          onPressed: _isCropping ? null : () => Navigator.pop(context),
        ),
        title: const Text(
          'Crop Logo Nota',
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
                      size: 0.86,
                      aspectRatio: 1,
                    ),
                    interactive: true,
                    fixCropRect: true,
                    withCircleUi: false,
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
                    'Atur area logo di dalam bingkai kotak.',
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
                              'GUNAKAN LOGO',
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
