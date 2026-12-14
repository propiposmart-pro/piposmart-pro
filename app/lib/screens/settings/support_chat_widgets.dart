import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_font.dart';
import '../../core/theme/app_palette.dart';
import '../../core/utils/api_client.dart';

/// Lampiran di dalam gelembung chat: foto, file, atau pesan suara.
class SupportAttachment extends StatelessWidget {
  const SupportAttachment({
    super.key,
    required this.message,
    required this.outgoing,
  });

  final Map<String, dynamic> message;
  final bool outgoing;

  @override
  Widget build(BuildContext context) {
    final url = ApiClient.resolveUploadUrl(
      message['attachment_url']?.toString(),
    );
    final name = message['attachment_name']?.toString() ?? 'File';
    final size = (message['attachment_size'] as num?)?.toInt() ?? 0;
    switch (message['attachment_type']) {
      case 'image':
        return GestureDetector(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => _ImageViewer(url: url)),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 230, maxHeight: 280),
              child: CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                placeholder: (_, _) =>
                    Container(width: 200, height: 160, color: Colors.black12),
                errorWidget: (_, _, _) => Container(
                  width: 200,
                  height: 120,
                  color: Colors.black12,
                  child: const Icon(Icons.broken_image_outlined),
                ),
              ),
            ),
          ),
        );
      case 'audio':
        return SupportAudioPlayer(url: url, outgoing: outgoing);
      default:
        final fg = outgoing ? Colors.white : AppPalette.ink;
        return InkWell(
          onTap: () =>
              launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: outgoing
                  ? Colors.white.withValues(alpha: .15)
                  : const Color(0xFFF4F5F7),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: outgoing ? Colors.white : AppPalette.primarySoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.description_outlined,
                    color: AppPalette.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: AppFont.w600,
                          color: fg,
                        ),
                      ),
                      if (size > 0)
                        Text(
                          supportFileSize(size),
                          style: TextStyle(
                            fontSize: 11,
                            color: fg.withValues(alpha: .7),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
    }
  }
}

String supportFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
}

String _clock(Duration d) =>
    '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

class SupportAudioPlayer extends StatefulWidget {
  const SupportAudioPlayer({
    super.key,
    required this.url,
    required this.outgoing,
  });

  final String url;
  final bool outgoing;

  @override
  State<SupportAudioPlayer> createState() => _SupportAudioPlayerState();
}

class _SupportAudioPlayerState extends State<SupportAudioPlayer> {
  final _player = AudioPlayer();
  final _subs = <StreamSubscription<dynamic>>[];
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    _subs
      ..add(
        _player.onPositionChanged.listen((p) => setState(() => _position = p)),
      )
      ..add(
        _player.onDurationChanged.listen((d) => setState(() => _duration = d)),
      )
      ..add(
        _player.onPlayerStateChanged.listen(
          (s) => setState(() => _playing = s == PlayerState.playing),
        ),
      )
      ..add(
        _player.onPlayerComplete.listen(
          (_) => setState(() => _position = Duration.zero),
        ),
      );
    _player.setSourceUrl(widget.url).catchError((_) {});
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fg = widget.outgoing ? Colors.white : AppPalette.primary;
    final total = _duration.inMilliseconds;
    return SizedBox(
      width: 210,
      child: Row(
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () => _playing
                ? _player.pause()
                : _player.play(UrlSource(widget.url)),
            icon: Icon(
              _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: fg,
              size: 28,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: total == 0 ? 0 : _position.inMilliseconds / total,
                    minHeight: 4,
                    color: fg,
                    backgroundColor: fg.withValues(alpha: .25),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _clock(
                    _playing || _position > Duration.zero
                        ? _position
                        : _duration,
                  ),
                  style: TextStyle(
                    fontSize: 11,
                    color: widget.outgoing ? Colors.white70 : AppPalette.muted,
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

class _ImageViewer extends StatelessWidget {
  const _ImageViewer({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
    ),
    body: Center(
      child: InteractiveViewer(child: CachedNetworkImage(imageUrl: url)),
    ),
  );
}

/// Tiga titik "sedang mengetik".
class SupportTypingBubble extends StatefulWidget {
  const SupportTypingBubble({super.key});

  @override
  State<SupportTypingBubble> createState() => _SupportTypingBubbleState();
}

class _SupportTypingBubbleState extends State<SupportTypingBubble>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(16),
          topRight: Radius.circular(16),
          bottomRight: Radius.circular(16),
          bottomLeft: Radius.circular(4),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x0F000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Opacity(
                  opacity: .3 + .7 * (((_c.value * 3 - i) % 3) < 1 ? 1 : 0),
                  child: const CircleAvatar(
                    radius: 3.5,
                    backgroundColor: AppPalette.muted,
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Kartu sambutan CS di awal percakapan.
class SupportWelcomeCard extends StatelessWidget {
  const SupportWelcomeCard({super.key, required this.hours});

  final String hours;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(4, 6, 4, 10),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0F000000),
          blurRadius: 10,
          offset: Offset(0, 2),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Halo! Selamat datang di Customer Support Piposmart Pro 👋',
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: AppFont.w700,
            color: AppPalette.ink,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Ceritakan kendala atau pertanyaanmu. Kamu juga bisa kirim foto, file, atau pesan suara.',
          style: TextStyle(
            fontSize: 12.5,
            color: AppPalette.muted,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: AppPalette.primarySoft,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.schedule_rounded,
                size: 15,
                color: AppPalette.primary,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'Jam layanan: $hours',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: AppFont.w600,
                    color: AppPalette.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
