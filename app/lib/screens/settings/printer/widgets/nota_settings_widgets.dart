part of '../nota_settings_page.dart';

const primaryColor = AppPalette.primary;
const darkColor = Color(0xFF2C3E50);

extension _NotaSettingsWidgets on _NotaSettingsPageState {
  Widget _buildErrorState(String message) {
    return Container(
      margin: const EdgeInsets.only(top: 60),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppPalette.primaryBorder),
      ),
      child: Column(
        children: [
          const Icon(Icons.receipt_long_rounded, color: primaryColor, size: 34),
          const SizedBox(height: 12),
          const Text(
            'Pengaturan nota belum bisa dimuat',
            style: TextStyle(
              fontSize: 15,
              fontWeight: AppFont.w800,
              color: darkColor,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: const TextStyle(
              fontSize: 13,
              color: Colors.grey,
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: _refreshData,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Muat Ulang'),
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F7F6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFF3E8B73).withValues(alpha: 0.18),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: Color(0xFF3E8B73),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Perubahan toggle dan ukuran akan langsung tersimpan.',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: AppFont.w600,
                color: Color(0xFF3E8B73),
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontWeight: AppFont.w900,
              fontSize: 14,
              color: darkColor,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 12,
              color: Colors.grey,
              fontWeight: AppFont.w500,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardWrapper({required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildModernReadOnlyField(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Colors.grey.shade400),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: AppFont.w600,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value.isEmpty ? '-' : value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: AppFont.w700,
                    color: darkColor,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.lock_outline_rounded, size: 16, color: Colors.grey),
        ],
      ),
    );
  }

  Widget _buildModernMultilineField({
    required String label,
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    List<String> templates = const [],
  }) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: primaryColor),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: AppFont.w700,
                  color: darkColor,
                ),
              ),
            ],
          ),
          if (templates.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  Icons.auto_awesome_rounded,
                  size: 13,
                  color: Colors.grey.shade500,
                ),
                const SizedBox(width: 5),
                Text(
                  'Pilih template, lalu bebas diedit',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: AppFont.w600,
                    color: Colors.grey.shade500,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, constraints) => Wrap(
                spacing: 8,
                runSpacing: 8,
                children: templates
                    .map(
                      (tpl) => _buildTemplateChip(
                        controller,
                        tpl,
                        maxWidth: constraints.maxWidth,
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF1F3F5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: TextField(
              controller: controller,
              maxLines: 4,
              minLines: 3,
              style: const TextStyle(
                fontSize: 14,
                color: darkColor,
                fontWeight: AppFont.w500,
              ),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: const TextStyle(fontSize: 13, color: Colors.grey),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.all(16),
                isDense: true,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTemplateChip(
    TextEditingController controller,
    String template, {
    required double maxWidth,
  }) {
    final bool isSelected = controller.text.trim() == template.trim();

    return GestureDetector(
      onTap: () {
        // Isi field dengan template; listener controller otomatis menandai
        // draft "dirty" sehingga tombol simpan aktif. setState hanya untuk
        // menyegarkan highlight chip yang aktif.
        _setControllerText(controller, template);
        setState(() {});
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        // Batasi lebar chip ke lebar area yang tersedia agar teks panjang
        // ter-truncate (ellipsis), bukan meluber keluar layar.
        constraints: BoxConstraints(maxWidth: maxWidth),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? primaryColor.withValues(alpha: 0.10)
              : const Color(0xFFF1F3F5),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? primaryColor : Colors.transparent,
            width: 1.2,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isSelected) ...[
              const Icon(Icons.check_rounded, size: 13, color: primaryColor),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                template,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? AppFont.w700 : AppFont.w500,
                  color: isSelected ? primaryColor : darkColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModernToggle(
    String title,
    bool value,
    ValueChanged<bool>? onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: AppFont.w600,
                color: darkColor,
              ),
            ),
          ),
          SizedBox(
            height: 30,
            child: CupertinoSwitch(
              value: value,
              activeTrackColor: primaryColor,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModernRadioOption({
    required String label,
    required bool isSelected,
    required VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: isSelected
              ? primaryColor.withValues(alpha: 0.08)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? primaryColor : Colors.grey.shade300,
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? primaryColor : Colors.transparent,
                border: Border.all(
                  color: isSelected ? primaryColor : Colors.grey.shade400,
                  width: 2,
                ),
              ),
              child: isSelected
                  ? const Center(
                      child: Icon(Icons.circle, size: 8, color: Colors.white),
                    )
                  : null,
            ),
            const SizedBox(width: 10),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: isSelected ? AppFont.w800 : AppFont.w600,
                color: isSelected ? primaryColor : Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogoGuidance() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F7F9),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: 16, color: Color(0xFF8A97A8)),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Printer thermal hanya mencetak HITAM-PUTIH. Untuk hasil terbaik '
              'pakai logo sederhana kontras tinggi (hitam di atas latar terang), '
              'bentuk bujur sangkar / persegi = 500×500px. Logo warna/terang bisa hilang '
              'atau jadi gumpalan saat dicetak.',
              style: TextStyle(
                fontSize: 11.5,
                color: Color(0xFF6E7B8B),
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLogoUploadInfo({
    required NotaSettingsProvider provider,
    required String logoPath,
  }) {
    final imageUrl = logoPath.isNotEmpty
        ? ApiClient.resolveImageVariantUrl(logoPath, width: 240)
        : null;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header: thumbnail + judul/keterangan.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: const Color(0xFFF8F1EE),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppPalette.primaryBorder),
                ),
                clipBehavior: Clip.antiAlias,
                child: imageUrl != null
                    ? AppCachedNetworkImage(
                        imageUrl: imageUrl,
                        fit: BoxFit.cover,
                        errorWidget: const Icon(
                          Icons.storefront_rounded,
                          color: primaryColor,
                        ),
                      )
                    : const Icon(Icons.storefront_rounded, color: primaryColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Logo khusus nota',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: AppFont.w700,
                        color: darkColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      imageUrl != null
                          ? 'Logo ini dipakai khusus untuk nota dan tidak mengikuti foto profil outlet.'
                          : 'Belum ada logo nota khusus. Upload logo agar tampilan nota terpisah dari foto profil outlet.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          // Panduan, preview, dan tombol → full width.
          const SizedBox(height: 14),
          _buildLogoGuidance(),
          if (imageUrl != null) ...[
            const SizedBox(height: 12),
            _LogoPrintPreview(imageUrl: imageUrl),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              OutlinedButton.icon(
                onPressed: provider.isBusy ? null : _pickAndUploadNotaLogo,
                icon: const Icon(Icons.camera_alt_outlined, size: 16),
                label: Text(
                  imageUrl != null ? 'Ubah Logo Nota' : 'Upload Logo Nota',
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: primaryColor,
                  side: const BorderSide(color: AppPalette.primaryBorder),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              if (imageUrl != null)
                OutlinedButton(
                  onPressed: provider.isBusy ? null : _deleteNotaLogo,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red.shade400,
                    side: BorderSide(color: Colors.red.shade100),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text('Hapus'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(NotaSettingsProvider provider) {
    final bool canPreview = provider.notaSettings != null;
    final bool isSaving = provider.isBusy;

    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            onPressed: isSaving || !_hasDraftChanges
                ? null
                : _saveFooterSettings,
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              disabledBackgroundColor: const Color(0xFFFFC8BF),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              elevation: 0,
            ),
            child: isSaving
                ? const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      ),
                      SizedBox(width: 12),
                      Text(
                        'MENYIMPAN...',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: AppFont.w800,
                        ),
                      ),
                    ],
                  )
                : Text(
                    _hasDraftChanges
                        ? 'SIMPAN PERUBAHAN FOOTER'
                        : 'FOOTER SUDAH TERSIMPAN',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: AppFont.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: TextButton(
            onPressed: isSaving || !canPreview ? null : _showPreview,
            style: TextButton.styleFrom(
              foregroundColor: darkColor,
              disabledForegroundColor: Colors.grey.shade400,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: Colors.grey.shade300, width: 1.5),
              ),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.remove_red_eye_rounded, size: 18),
                SizedBox(width: 8),
                Text(
                  'LIHAT PREVIEW STRUK',
                  style: TextStyle(fontWeight: AppFont.w800),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
