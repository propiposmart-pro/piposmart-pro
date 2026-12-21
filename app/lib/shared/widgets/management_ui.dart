import 'package:piposmart_pro/core/constants/mascot_assets.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';

/// Komponen bersama untuk halaman kelola data (layanan, parfum, item, diskon).
const Color managementBorder = Color(0xFFE6EAF0);

/// Header gradien + panel melengkung + tombol aksi di bawah.
class ManagementScaffold extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<ManagementStat> stats;
  final Widget body;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData actionIcon;
  final bool actionLoading;

  /// Header putih ringkas, tanpa gradien.
  final bool light;

  /// Jarak header dari area atas (di bawah status bar). Null = 0 untuk
  /// header putih ringkas (light), 12 untuk header gradien.
  final double? topPadding;

  const ManagementScaffold({
    super.key,
    required this.title,
    this.subtitle = '',
    required this.body,
    this.stats = const [],
    this.actionLabel,
    this.onAction,
    this.actionIcon = Icons.add_rounded,
    this.actionLoading = false,
    this.light = false,
    this.topPadding,
  });

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      backgroundColor: AppPalette.surface,
      body: Column(
        children: [
          _buildHero(context),
          Expanded(child: body),
          if (actionLabel != null && onAction != null) _buildAction(),
        ],
      ),
    );
  }

  Widget _buildHero(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: light ? Colors.white : null,
        gradient: light
            ? null
            : const LinearGradient(
                colors: AppPalette.heroGradient,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            topPadding ?? (light ? 0 : 12),
            20,
            22,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Material(
                    color: light
                        ? Colors.transparent
                        : Colors.white.withValues(alpha: 0.16),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => Navigator.pop(context),
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: Icon(
                          Icons.chevron_left_rounded,
                          color: light ? Colors.black : Colors.white,
                          size: 30,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: light ? AppPalette.ink : Colors.white,
                        fontSize: light ? 18 : 22,
                        fontWeight: AppFont.w900,
                      ),
                    ),
                  ),
                ],
              ),
              if (subtitle.isNotEmpty) ...[
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(left: 58),
                  child: Text(
                    subtitle,
                    style: TextStyle(
                      color: light ? AppPalette.muted : Colors.white70,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
              if (stats.isNotEmpty) ...[
                const SizedBox(height: 18),
                Row(
                  children: [
                    for (int i = 0; i < stats.length; i++) ...[
                      if (i > 0) const SizedBox(width: 12),
                      Expanded(child: stats[i]),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAction() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
        child: ManagementButton(
          label: actionLabel!,
          icon: actionIcon,
          loading: actionLoading,
          onPressed: onAction!,
        ),
      ),
    );
  }
}

class ManagementStat extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;

  const ManagementStat({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.white, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: AppFont.w900,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu putih dengan garis tepi tipis.
class ManagementCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const ManagementCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: managementBorder),
      ),
      child: child,
    );
  }
}

class ManagementIconTile extends StatelessWidget {
  final IconData icon;
  final bool active;

  const ManagementIconTile({super.key, required this.icon, this.active = true});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: active ? AppPalette.primarySoft : const Color(0xFFF1F3F6),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(
        icon,
        size: 22,
        color: active ? AppPalette.primary : AppPalette.muted,
      ),
    );
  }
}

class ManagementStatusPill extends StatelessWidget {
  final String label;
  final bool active;

  const ManagementStatusPill({
    super.key,
    required this.label,
    required this.active,
  });

  @override
  Widget build(BuildContext context) {
    final color = active ? AppPalette.success : AppPalette.muted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 11, fontWeight: AppFont.w700),
      ),
    );
  }
}

/// Menu titik tiga berisi aksi Ubah dan Hapus.
class ManagementActionMenu extends StatelessWidget {
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const ManagementActionMenu({super.key, this.onEdit, this.onDelete});

  @override
  Widget build(BuildContext context) {
    if (onEdit == null && onDelete == null) return const SizedBox.shrink();
    return PopupMenuButton<VoidCallback>(
      tooltip: 'Aksi',
      position: PopupMenuPosition.under,
      color: Colors.white,
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      onSelected: (action) {
        HapticFeedback.lightImpact();
        action();
      },
      icon: const Icon(Icons.more_vert_rounded, color: AppPalette.muted),
      itemBuilder: (_) => [
        if (onEdit != null)
          PopupMenuItem(
            value: onEdit,
            child: const Row(
              children: [
                Icon(Icons.edit_outlined, size: 20, color: AppPalette.ink),
                SizedBox(width: 12),
                Text('Ubah'),
              ],
            ),
          ),
        if (onDelete != null)
          PopupMenuItem(
            value: onDelete,
            child: const Row(
              children: [
                Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: AppPalette.danger,
                ),
                SizedBox(width: 12),
                Text('Hapus', style: TextStyle(color: AppPalette.danger)),
              ],
            ),
          ),
      ],
    );
  }
}

class ManagementEmpty extends StatelessWidget {
  final IconData icon;
  final String message;

  const ManagementEmpty({super.key, required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 56),
      child: Center(
        child: Column(
          children: [
            EmptyArt(icon: icon),
            const SizedBox(height: 14),
            Text(
              message,
              style: const TextStyle(
                color: AppPalette.muted,
                fontWeight: AppFont.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ManagementButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool loading;
  final VoidCallback onPressed;

  const ManagementButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 54),
      child: ElevatedButton(
        onPressed: loading
            ? null
            : () {
                HapticFeedback.lightImpact();
                onPressed();
              },
        style: ElevatedButton.styleFrom(
          backgroundColor: AppPalette.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: loading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: AppCircularLoader(color: Colors.white, strokeWidth: 2),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: AppFont.w800,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class ManagementFieldLabel extends StatelessWidget {
  final String text;

  const ManagementFieldLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: AppFont.w700,
          color: AppPalette.ink,
        ),
      ),
    );
  }
}

const Color managementField = Color(0xFFF7F8FA);

class ManagementTextField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final String? label;
  final String? prefixText;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;

  const ManagementTextField({
    super.key,
    required this.controller,
    required this.hint,
    this.label,
    this.prefixText,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.onChanged,
  });

  OutlineInputBorder _outline(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: width),
      );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ManagementFieldLabel(label!),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          textCapitalization: textCapitalization,
          inputFormatters: inputFormatters,
          onChanged: onChanged,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: AppFont.w600,
            color: AppPalette.ink,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(fontSize: 13, color: AppPalette.muted),
            prefixText: prefixText,
            filled: true,
            fillColor: managementField,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 15,
            ),
            border: _outline(managementBorder),
            enabledBorder: _outline(managementBorder),
            focusedBorder: _outline(AppPalette.primary, 1.5),
          ),
        ),
      ],
    );
  }
}

class ManagementSelector extends StatelessWidget {
  final String value;
  final bool placeholder;
  final IconData trailing;
  final VoidCallback onTap;

  const ManagementSelector({
    super.key,
    required this.value,
    required this.onTap,
    this.placeholder = false,
    this.trailing = Icons.keyboard_arrow_down_rounded,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: managementField,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: managementBorder),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: AppFont.w600,
                  color: placeholder ? AppPalette.muted : AppPalette.ink,
                ),
              ),
            ),
            Icon(trailing, size: 20, color: AppPalette.muted),
          ],
        ),
      ),
    );
  }
}

/// Pilihan tunggal berbentuk pill. `selected` adalah index opsi aktif.
class ManagementSegment extends StatelessWidget {
  final List<String> options;
  final int selected;
  final ValueChanged<int> onChanged;

  const ManagementSegment({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: managementField,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: managementBorder),
      ),
      child: Row(
        children: [
          for (int i = 0; i < options.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == selected
                        ? AppPalette.primary
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    options[i],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: AppFont.w700,
                      color: i == selected ? Colors.white : AppPalette.muted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ManagementSwitchRow extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const ManagementSwitchRow({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Status aktif',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: AppFont.w700,
                  color: AppPalette.ink,
                ),
              ),
              Text(
                value ? 'Bisa dipakai' : 'Disembunyikan',
                style: const TextStyle(fontSize: 12, color: AppPalette.muted),
              ),
            ],
          ),
        ),
        Switch(
          value: value,
          onChanged: onChanged,
          activeThumbColor: Colors.white,
          activeTrackColor: AppPalette.primary,
        ),
      ],
    );
  }
}

/// Dialog form singkat. Dialog sudah menangani tinggi keyboard sendiri.
class ManagementDialog extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const ManagementDialog({
    super.key,
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 450),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: AppFont.w900,
                        color: AppPalette.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: AppPalette.ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

class ManagementGreeting extends StatelessWidget {
  final String outletName;
  final String caption;
  final IconData fallbackIcon;

  const ManagementGreeting({
    super.key,
    required this.outletName,
    required this.caption,
    required this.fallbackIcon,
  });

  @override
  Widget build(BuildContext context) {
    return ManagementCard(
      child: Row(
        children: [
          Image.asset(
            MascotAssets.robot,
            width: 60,
            height: 60,
            errorBuilder: (_, _, _) => ManagementIconTile(icon: fallbackIcon),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hai, $outletName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppPalette.ink,
                    fontSize: 15,
                    fontWeight: AppFont.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  caption,
                  style: const TextStyle(
                    color: AppPalette.muted,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ManagementMenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String caption;
  final VoidCallback onTap;

  const ManagementMenuTile({
    super.key,
    required this.icon,
    required this.title,
    required this.caption,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: managementBorder),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                ManagementIconTile(icon: icon),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: AppPalette.ink,
                          fontSize: 14,
                          fontWeight: AppFont.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        caption,
                        style: const TextStyle(
                          color: AppPalette.muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
