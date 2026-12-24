import 'dart:async';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'dart:convert';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:web_socket_channel/io.dart';

import 'support_chat_widgets.dart';

import '../../core/theme/app_palette.dart';
import '../../core/utils/api_client.dart';
import '../../core/utils/auth_storage.dart';

part 'support_chat_part.dart';

class SupportChatScreen extends StatefulWidget {
  const SupportChatScreen({super.key, this.conversationId, this.initialDraft});

  final int? conversationId;
  final String? initialDraft;

  @override
  State<SupportChatScreen> createState() => _SupportChatScreenState();
}

class SupportChatIcon extends StatelessWidget {
  const SupportChatIcon({super.key, this.size = 36});

  final double size;

  @override
  Widget build(BuildContext context) {
    // Ilustrasi agen CS; bila aset gagal dimuat, pakai ikon headset lama.
    return Image.asset(
      'assets/asset_piposmartPro/illustrations/support_cs_agent.webp',
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => SizedBox.square(
        dimension: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppPalette.primary,
            borderRadius: BorderRadius.circular(size * .32),
          ),
          child: Icon(
            Icons.headset_mic_rounded,
            size: size * .5,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _SupportChatScreenState extends State<SupportChatScreen> {
  final _composer = TextEditingController();
  List<dynamic> _threads = [];
  List<dynamic> _messages = [];
  Map<String, dynamic>? _thread;
  Timer? _poll;
  IOWebSocketChannel? _socket;
  int? _id;
  int _request = 0;
  bool _draft = false;
  bool _showHistory = false;
  bool _showClosedPreview = false;
  bool _closedPreviewExpanded = false;
  bool _loading = true;
  bool _sending = false;
  bool _moreThreads = false;
  String? _error;
  String? _pendingBody;
  String? _pendingClientId;
  bool _online = false;
  bool _typing = false;
  String _phone = '';
  bool _inHours = true;
  String _hours = 'Senin–Sabtu, 08.00–17.00 WIB';
  DateTime _lastTypingPing = DateTime(2000);
  final _recorder = AudioRecorder();
  bool _recording = false;
  Duration _recElapsed = Duration.zero;
  Timer? _recTimer;

  @override
  void initState() {
    super.initState();
    _id = widget.conversationId;
    final draft = widget.initialDraft;
    if (draft != null && draft.isNotEmpty) {
      _composer.value = TextEditingValue(
        text: draft,
        selection: TextSelection.collapsed(offset: draft.length),
      );
    }
    _composer.addListener(_onComposerChanged);
    _refresh();
    _loadStatus();
    _connect();
    _poll = Timer.periodic(const Duration(seconds: 20), (_) {
      _refresh();
      _loadStatus();
      if (_socket == null) _connect();
    });
  }

  String _newClientId() {
    final random = Random.secure();
    final bytes = List.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  @override
  void dispose() {
    _poll?.cancel();
    _recTimer?.cancel();
    _recorder.dispose();
    _socket?.sink.close();
    _composer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inChat = !_showHistory;
    final colors = Theme.of(context).colorScheme;
    final closed = _thread?['closed'] == true;
    final isClosedSummary =
        closed && _showClosedPreview && !_closedPreviewExpanded;
    final canReturnToSummary =
        closed && _showClosedPreview && _closedPreviewExpanded;
    void returnToSummary() => setState(() => _closedPreviewExpanded = false);
    return PopScope(
      canPop: !canReturnToSummary,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && canReturnToSummary && !_sending) returnToSummary();
      },
      child: Scaffold(
        backgroundColor: colors.surface,
        resizeToAvoidBottomInset: true,
        floatingActionButton: isClosedSummary
            ? FloatingActionButton(
                onPressed: _sending ? null : () => _select(null, draft: true),
                tooltip: 'Chat baru',
                backgroundColor: AppPalette.primary,
                foregroundColor: Colors.white,
                child: const Icon(Icons.add_comment_rounded),
              )
            : null,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: false,
          titleSpacing: 0,
          leading: IconButton(
            icon: const Icon(Icons.chevron_left, size: 30),
            onPressed: _showHistory
                ? () => _select(null)
                : canReturnToSummary
                ? () {
                    if (!_sending) returnToSummary();
                  }
                : () => Navigator.maybePop(context),
          ),
          shadowColor: const Color(0x14000000),
          scrolledUnderElevation: 0,
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(1),
            child: Divider(height: 1, color: Color(0xFFF0F1F3)),
          ),
          title: inChat
              ? Row(
                  children: [
                    const SupportChatIcon(),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Customer Support',
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(
                                  color: colors.onSurface,
                                  fontWeight: AppFont.w700,
                                ),
                          ),
                          _statusLine(closed && !isClosedSummary),
                        ],
                      ),
                    ),
                  ],
                )
              : Text(
                  'Riwayat Chat',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
          actions: [
            if (inChat && _phone.isNotEmpty)
              IconButton(
                onPressed: _showCallOptions,
                tooltip: 'Telepon CS',
                icon: const Icon(Icons.call_outlined, size: 22),
                color: _inHours ? AppPalette.primary : colors.onSurfaceVariant,
              ),
            if (inChat && !closed && _id != null)
              IconButton(
                onPressed: _sending ? null : _newSession,
                tooltip: 'Mulai chat baru',
                icon: const Icon(Icons.add_comment_outlined, size: 22),
                color: colors.onSurfaceVariant,
              ),
            if (inChat)
              IconButton(
                onPressed: _sending ? null : () => _select(null, history: true),
                tooltip: 'Riwayat percakapan',
                icon: const Icon(Icons.history_rounded, size: 22),
                color: colors.onSurfaceVariant,
              ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null && _messages.isEmpty && _threads.isEmpty
            ? Center(
                child: TextButton(onPressed: _refresh, child: Text(_error!)),
              )
            : inChat
            ? Column(
                children: [
                  if (_error != null)
                    TextButton(onPressed: _refresh, child: Text(_error!)),
                  Expanded(
                    child: ColoredBox(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? colors.surfaceContainerLowest
                          : const Color(0xFFF5F6F8),
                      child: isClosedSummary
                          ? _closedPreview(context)
                          : _messages.isEmpty
                          ? _emptyChat(context)
                          : _messageList(context),
                    ),
                  ),
                  if (!isClosedSummary)
                    SafeArea(
                      top: false,
                      minimum: const EdgeInsets.only(bottom: 12),
                      child: closed
                          ? Container(
                              width: double.infinity,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                border: Border(
                                  top: BorderSide(color: colors.outlineVariant),
                                ),
                              ),
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
                              child: FilledButton(
                                onPressed: _sending
                                    ? null
                                    : () => _select(null),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppPalette.primary,
                                  foregroundColor: Colors.white,
                                ),
                                child: const Text('Mulai chat baru'),
                              ),
                            )
                          : _composerBar(context),
                    ),
                ],
              )
            : ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  ListTile(
                    leading: const SupportChatIcon(),
                    title: const Text('Kembali ke chat'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _select(null),
                  ),
                  if (_threads.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(
                        child: Text('Belum ada riwayat percakapan.'),
                      ),
                    ),
                  for (final thread in _threads)
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: colors.surfaceContainerHighest,
                        foregroundColor: colors.onSurfaceVariant,
                        child: const Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 19,
                        ),
                      ),
                      title: Text('Percakapan #${thread['id']}'),
                      subtitle: Text(
                        thread['last_message']?.toString().trim().isNotEmpty ==
                                true
                            ? thread['last_message'].toString()
                            : (thread['closed'] == true
                                  ? 'Selesai'
                                  : 'Terbuka'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: (thread['account_unread'] as int) > 0
                          ? Badge(label: Text('${thread['account_unread']}'))
                          : null,
                      onTap: () => _select(thread['id'] as int),
                    ),
                  if (_moreThreads)
                    TextButton(
                      onPressed: _olderThreads,
                      child: const Text('Muat percakapan lama'),
                    ),
                ],
              ),
      ),
    );
  }

  // Ikon dan warna tiap topik/sub-topik, supaya menu tidak monoton.
  static const _optionStyles = <String, (IconData, Color)>{
    'Akun & Login': (Icons.person_outline_rounded, Color(0xFF2563EB)),
    'Transaksi & Nota': (Icons.receipt_long_outlined, Color(0xFF059669)),
    'Pembayaran & Membership': (
      Icons.workspace_premium_outlined,
      Color(0xFFD97706),
    ),
    'Printer & Perangkat': (Icons.print_outlined, Color(0xFF7C3AED)),
    'Inventory': (Icons.inventory_2_outlined, Color(0xFF0891B2)),
    'Lainnya': (Icons.help_outline_rounded, Color(0xFF64748B)),
    // Akun & Login
    'Tidak bisa masuk / lupa password': (
      Icons.lock_reset_rounded,
      Color(0xFF2563EB),
    ),
    'Ganti nomor HP atau email': (
      Icons.alternate_email_rounded,
      Color(0xFF0891B2),
    ),
    'Kelola karyawan & akses': (Icons.groups_2_outlined, Color(0xFF7C3AED)),
    // Transaksi & Nota
    'Transaksi tidak tersimpan': (Icons.cloud_off_outlined, Color(0xFFDC2626)),
    'Nota tidak terkirim atau salah': (
      Icons.mark_chat_unread_outlined,
      Color(0xFF059669),
    ),
    'Edit / batalkan transaksi': (Icons.edit_note_rounded, Color(0xFFD97706)),
    // Pembayaran & Membership
    'Pembayaran gagal': (Icons.credit_card_off_outlined, Color(0xFFDC2626)),
    'Paket belum aktif': (Icons.hourglass_top_rounded, Color(0xFFD97706)),
    'Tagihan atau invoice': (Icons.request_quote_outlined, Color(0xFF059669)),
    // Printer & Perangkat
    'Printer tidak terhubung': (
      Icons.bluetooth_disabled_rounded,
      Color(0xFF2563EB),
    ),
    'Hasil cetak tidak sesuai': (
      Icons.print_disabled_outlined,
      Color(0xFF7C3AED),
    ),
    'Aplikasi error atau lambat': (
      Icons.bug_report_outlined,
      Color(0xFFDC2626),
    ),
    // Inventory
    'Stok tidak sesuai': (Icons.rule_rounded, Color(0xFFD97706)),
    'Tambah atau edit barang': (Icons.add_box_outlined, Color(0xFF059669)),
    'Laporan inventory': (Icons.bar_chart_rounded, Color(0xFF0891B2)),
  };

  static (IconData, Color) _optionStyle(String option) =>
      _optionStyles[option] ??
      (Icons.chat_bubble_outline_rounded, AppPalette.primary);

  List<Widget> _quickReplies() {
    final last = _messages.isEmpty ? null : _messages.first;
    final all = (last?['options'] as List?)?.cast<String>() ?? const [];
    if (last == null ||
        last['from_bot'] != true ||
        all.isEmpty ||
        _thread?['closed'] == true) {
      return const [];
    }
    const nav = {
      'Kembali': Icons.chevron_left,
      'Ganti topik': Icons.swap_horiz_rounded,
    };
    final options = all.where((o) => !nav.containsKey(o)).toList();
    final navOptions = all.where(nav.containsKey).toList();
    final changeButton = navOptions.isEmpty
        ? null
        : Padding(
            padding: const EdgeInsets.only(left: 36, bottom: 6),
            child: Wrap(
              spacing: 4,
              children: [
                for (final option in navOptions)
                  TextButton.icon(
                    onPressed: _sending
                        ? null
                        : () {
                            _composer.text = option;
                            _send();
                          },
                    icon: Icon(nav[option], size: 18),
                    label: Text(option),
                    style: TextButton.styleFrom(
                      foregroundColor: AppPalette.primary,
                      textStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: AppFont.w600,
                      ),
                    ),
                  ),
              ],
            ),
          );
    // Daftar dibalik karena ListView chat memakai reverse: true.
    return [
      ?changeButton,
      if (options.isNotEmpty)
        Container(
          margin: const EdgeInsets.fromLTRB(40, 6, 24, 8),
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
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < options.length; i++) ...[
                if (i > 0)
                  const Divider(
                    height: 1,
                    indent: 56,
                    color: Color(0xFFF0F1F3),
                  ),
                InkWell(
                  onTap: _sending
                      ? null
                      : () {
                          _composer.text = options[i];
                          _send();
                        },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: _optionStyle(
                              options[i],
                            ).$2.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Icon(
                            _optionStyle(options[i]).$1,
                            size: 18,
                            color: _optionStyle(options[i]).$2,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            options[i],
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: AppFont.w600,
                              color: AppPalette.ink,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: AppPalette.muted,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
    ];
  }
}
