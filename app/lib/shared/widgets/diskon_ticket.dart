import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';

const Color _merah = Color(0xFFD71F3A);
const Color _merahTua = Color(0xFFA5112A);
const Color _ink = Color(0xFF1F2937);
const Color _muted = Color(0xFF6B7280);

/// Kartu kupon diskon bernuansa merah putih: bagian kiri merah,
/// bagian kanan putih dengan sentuhan merah muda, dan takik di kiri dan kanan.
class DiskonTicket extends StatelessWidget {
  final String nilai;
  final String nama;
  final String keterangan;
  final String jadwal;
  final bool active;
  final bool expired;
  final VoidCallback? onUbah;
  final VoidCallback? onHapus;
  final bool showActions;
  final double height;
  final Widget? trailing;

  const DiskonTicket({
    super.key,
    required this.nilai,
    required this.nama,
    required this.keterangan,
    required this.jadwal,
    required this.active,
    this.expired = false,
    this.onUbah,
    this.onHapus,
    this.showActions = true,
    this.height = 124,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final faded = expired || !active;
    final stubColors = faded
        ? const [Color(0xFF9CA3AF), Color(0xFFD1D5DB)]
        : const [_merahTua, _merah];
    final accent = faded ? _muted : _merah;
    final bodyColors = expired
        ? const [Color(0xFFF9FAFB), Color(0xFFE5E7EB)]
        : const [Colors.white, Color(0xFFFFE6EA)];

    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: IntrinsicHeight(
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(
              painter: _TicketShadowPainter(
                torn: expired,
                color: expired
                    ? Colors.black.withValues(alpha: 0.25)
                    : _merah.withValues(alpha: 0.35),
                elevation: expired ? 2 : 4,
              ),
            ),
            ClipPath(
              clipper: _TicketClipper(torn: expired),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: bodyColors,
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      width: 44,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: stubColors,
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                      child: const RotatedBox(
                        quarterTurns: 3,
                        child: Center(
                          child: Text(
                            'DISKON',
                            style: TextStyle(
                              fontSize: 11,
                              letterSpacing: 3,
                              fontWeight: AppFont.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 18, 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    nilai,
                                    style: TextStyle(
                                      fontSize: 34,
                                      height: 1,
                                      fontWeight: AppFont.w900,
                                      color: accent,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  keterangan,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    height: 1.3,
                                    color: _muted,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              jadwal,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10,
                                height: 1.35,
                                color: _muted,
                              ),
                            ),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    nama,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: AppFont.w800,
                                      color: _ink,
                                    ),
                                  ),
                                ),
                                if (expired)
                                  Container(
                                    margin: const EdgeInsets.only(right: 6),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: _muted,
                                        width: 1,
                                      ),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Text(
                                      'KEDALUWARSA',
                                      style: TextStyle(
                                        fontSize: 8,
                                        letterSpacing: .8,
                                        fontWeight: AppFont.w800,
                                        color: _muted,
                                      ),
                                    ),
                                  ),
                                if (showActions)
                                  _ActionLabel(
                                    label: active ? 'UBAH' : 'AKTIFKAN',
                                    onTap: onUbah,
                                  ),
                                const SizedBox(width: 14),
                                if (showActions)
                                  _ActionLabel(label: 'HAPUS', onTap: onHapus),
                                if (trailing != null) ...[
                                  const SizedBox(width: 8),
                                  trailing!,
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bayangan di luar bentuk tiket (termasuk takik dan tepi sobek).
class _TicketShadowPainter extends CustomPainter {
  final bool torn;
  final Color color;
  final double elevation;

  const _TicketShadowPainter({
    required this.torn,
    required this.color,
    required this.elevation,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final path = _TicketClipper(torn: torn).getClip(size);
    canvas.drawShadow(path, color, elevation, true);
  }

  @override
  bool shouldRepaint(covariant _TicketShadowPainter old) =>
      old.torn != torn || old.color != color || old.elevation != elevation;
}

class _ActionLabel extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;

  const _ActionLabel({required this.label, this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            letterSpacing: .6,
            fontWeight: AppFont.w900,
            color: onTap == null ? _muted.withValues(alpha: 0.4) : _merah,
          ),
        ),
      ),
    );
  }
}

/// Bentuk tiket: sudut membulat dengan takik setengah lingkaran di kiri dan kanan.
class _TicketClipper extends CustomClipper<Path> {
  final bool torn;

  const _TicketClipper({this.torn = false});

  static const double _notch = 10;

  @override
  Path getClip(Size size) {
    final Path rect;
    if (torn) {
      // Tepi kanan sobek: zigzag kecil, kupon kedaluwarsa.
      final w = size.width;
      final h = size.height;
      rect = Path()
        ..moveTo(0, 0)
        ..lineTo(w, 0);
      double y = 0;
      var outer = true;
      while (y < h) {
        y = (y + 9).clamp(0, h).toDouble();
        rect.lineTo(outer ? w - 8 : w, y);
        outer = !outer;
      }
      rect.lineTo(0, h);
      rect.close();
    } else {
      rect = Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            Offset.zero & size,
            const Radius.circular(18),
          ),
        );
    }
    final cy = size.height / 2;
    final notches = Path()
      ..addOval(Rect.fromCircle(center: Offset(0, cy), radius: _notch))
      ..addOval(
        Rect.fromCircle(center: Offset(size.width, cy), radius: _notch),
      );
    return Path.combine(PathOperation.difference, rect, notches);
  }

  @override
  bool shouldReclip(covariant _TicketClipper oldClipper) =>
      oldClipper.torn != torn;
}
