import 'dart:async';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:web_socket_channel/io.dart';

import '../../core/theme/app_palette.dart';
import '../../core/utils/api_client.dart';
import '../../core/utils/auth_storage.dart';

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
    return SizedBox.square(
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
    _refresh();
    _connect();
    _poll = Timer.periodic(const Duration(seconds: 12), (_) {
      _refresh();
      if (_socket == null) _connect();
    });
  }

  void _connect() {
    final base = Uri.parse(ApiClient.baseUrl);
    final token = AuthStorage.token;
    if (token == null) return;
    final socket = IOWebSocketChannel.connect(
      base.replace(
        scheme: base.scheme == 'https' ? 'wss' : 'ws',
        path: '${base.path}/support-chat/live',
      ),
      headers: {'Authorization': 'Bearer $token'},
      connectTimeout: const Duration(seconds: 8),
    );
    _socket = socket;
    socket.stream.listen(
      (_) => _refresh(),
      onError: (Object _) {
        if (identical(_socket, socket)) _socket = null;
      },
      onDone: () {
        if (identical(_socket, socket)) _socket = null;
      },
    );
  }

  Future<void> _refresh() async {
    if (_draft) return;
    final request = ++_request;
    final id = _id;
    try {
      final response = await ApiClient.get(
        id == null ? '/support-chat' : '/support-chat/$id/messages',
        token: AuthStorage.token,
      );
      if (!mounted || request != _request) return;
      if (response.statusCode != 200) throw StateError('Chat unavailable');
      final payload = jsonDecode(response.body);
      if (id == null && !_showHistory) {
        final threads = payload as List<dynamic>;
        for (final thread in threads) {
          if (thread['closed'] == false) {
            _select(thread['id'] as int, preserveDraft: true);
            return;
          }
        }
        if (threads.isNotEmpty && _composer.text.isEmpty) {
          _select(threads.first['id'] as int, previewClosed: true);
          return;
        }
        _select(null, draft: true, preserveDraft: true);
        return;
      }
      setState(() {
        if (id == null) {
          final latest = payload as List<dynamic>;
          final oldest = latest.isEmpty
              ? 0
              : latest.last['last_message_id'] as int;
          final seen = latest.map((row) => row['id']).toSet();
          if (_threads.isEmpty) _moreThreads = latest.length == 50;
          _threads = [
            ...latest,
            ..._threads.where(
              (row) =>
                  (row['last_message_id'] as int) < oldest &&
                  !seen.contains(row['id']),
            ),
          ];
        } else {
          _thread = payload['conversation'] as Map<String, dynamic>;
          final latest = payload['messages'] as List<dynamic>;
          final oldest = latest.isEmpty ? 0 : latest.last['id'] as int;
          _messages = [
            ...latest,
            ..._messages.where((message) => (message['id'] as int) < oldest),
          ];
        }
        _error = null;
        _loading = false;
      });
      final thread = _thread;
      if (id != null &&
          (thread?['account_unread'] as int? ?? 0) > 0 &&
          _messages.isNotEmpty &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
          ModalRoute.of(context)?.isCurrent == true) {
        await ApiClient.post(
          '/support-chat/$id/read',
          token: AuthStorage.token,
          body: {'through': _messages.first['id']},
        );
      }
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() {
        _loading = false;
        _error = 'Chat CS tidak dapat dimuat. Coba lagi.';
      });
    }
  }

  void _select(
    int? id, {
    bool draft = false,
    bool history = false,
    bool preserveDraft = false,
    bool previewClosed = false,
  }) {
    if (_sending) return;
    setState(() {
      _request++;
      _id = id;
      _draft = draft;
      _showHistory = history;
      _showClosedPreview = previewClosed;
      _closedPreviewExpanded = false;
      _thread = null;
      _messages = [];
      _loading = !draft;
      _error = null;
      if (!preserveDraft) _composer.clear();
      _pendingBody = null;
      _pendingClientId = null;
    });
    _refresh();
  }

  Future<void> _older() async {
    final id = _id;
    if (id == null || _messages.isEmpty) return;
    final before = _messages.last['id'];
    try {
      final response = await ApiClient.get(
        '/support-chat/$id/messages?before=$before',
        token: AuthStorage.token,
      );
      if (!mounted || _id != id || response.statusCode != 200) return;
      final older = jsonDecode(response.body)['messages'] as List<dynamic>;
      final known = _messages.map((message) => message['id']).toSet();
      setState(
        () =>
            _messages.addAll(older.where((row) => !known.contains(row['id']))),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Riwayat gagal dimuat.')));
      }
    }
  }

  Future<void> _olderThreads() async {
    if (_threads.isEmpty) return;
    final before = _threads.last['last_message_id'];
    try {
      final response = await ApiClient.get(
        '/support-chat?before=$before',
        token: AuthStorage.token,
      );
      if (!mounted || _id != null || _draft || response.statusCode != 200) {
        return;
      }
      final older = jsonDecode(response.body) as List<dynamic>;
      final known = _threads.map((thread) => thread['id']).toSet();
      setState(() {
        _threads.addAll(older.where((thread) => !known.contains(thread['id'])));
        _moreThreads = older.length == 50;
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Riwayat gagal dimuat.')));
      }
    }
  }

  Future<void> _send() async {
    final body = _composer.text.trim();
    if (body.isEmpty || _sending) return;
    if (_pendingBody != body) {
      final random = Random.secure();
      final bytes = List.generate(16, (_) => random.nextInt(256));
      bytes[6] = (bytes[6] & 15) | 64;
      bytes[8] = (bytes[8] & 63) | 128;
      final hex = bytes
          .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
          .join();
      _pendingClientId =
          '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
          '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
      _pendingBody = body;
    }
    setState(() => _sending = true);
    try {
      final id = _id;
      final response = await ApiClient.post(
        id == null ? '/support-chat' : '/support-chat/$id/messages',
        body: {'body': body, 'client_id': _pendingClientId},
        token: AuthStorage.token,
      );
      if (!mounted) return;
      if (response.statusCode != 201) throw StateError('Send failed');
      final message = jsonDecode(response.body);
      setState(() {
        _id = message['conversation_id'] as int;
        _draft = false;
        _composer.clear();
        _pendingBody = null;
        _pendingClientId = null;
      });
      await _refresh();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pesan gagal dikirim. Coba lagi.')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    _socket?.sink.close();
    _composer.dispose();
    super.dispose();
  }

  Future<void> _reopen() async {
    final id = _id;
    if (id == null || _sending) return;
    int? activeId;
    setState(() => _sending = true);
    try {
      final response = await ApiClient.post(
        '/support-chat/$id/reopen',
        token: AuthStorage.token,
      );
      if (!mounted) return;
      if (response.statusCode == 409) {
        activeId = jsonDecode(response.body)['active_conversation_id'] as int?;
        if (activeId == null) throw StateError('Active conversation missing');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Membuka percakapan yang masih aktif.')),
        );
      } else if (response.statusCode == 204) {
        await _refresh();
      } else {
        throw StateError('Reopen failed');
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Chat gagal dibuka kembali. Coba lagi.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
    if (mounted && activeId != null) _select(activeId);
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
          backgroundColor: colors.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: false,
          titleSpacing: 0,
          leading: BackButton(
            onPressed: _showHistory
                ? () => _select(null)
                : canReturnToSummary
                ? () {
                    if (!_sending) returnToSummary();
                  }
                : null,
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Divider(height: 1, color: colors.outlineVariant),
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
                          Text(
                            closed && !isClosedSummary
                                ? 'Percakapan selesai'
                                : 'Piposmart Pro',
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(color: colors.onSurfaceVariant),
                          ),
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
                          : AppPalette.surface,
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
                                onPressed: _sending ? null : _reopen,
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppPalette.primary,
                                  foregroundColor: Colors.white,
                                ),
                                child: const Text('Buka kembali'),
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

  Widget _messageList(BuildContext context) {
    final shortThread = _messages.length <= 6;
    const padding = EdgeInsets.fromLTRB(12, 12, 12, 14);
    if (shortThread) {
      return CustomScrollView(
        reverse: true,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: padding,
              child: Column(
                children: [
                  for (var index = _messages.length - 1; index >= 0; index--)
                    _messageRow(context, index),
                ],
              ),
            ),
          ),
        ],
      );
    }
    return ListView.builder(
      reverse: true,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: padding,
      itemCount: _messages.length + (_messages.length >= 50 ? 1 : 0),
      itemBuilder: (context, index) => index == _messages.length
          ? Center(
              child: TextButton(
                onPressed: _older,
                child: const Text('Muat pesan lama'),
              ),
            )
          : _messageRow(context, index),
    );
  }

  Widget _closedPreview(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final lastMessage = _messages.isEmpty
        ? null
        : _messages.first['body']?.toString().trim().replaceAll(
            RegExp(r'\s+'),
            ' ',
          );
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 88),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Material(
              color: colors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: colors.outlineVariant),
              ),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                contentPadding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
                title: Text(
                  'Percakapan terakhir',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: AppFont.w700,
                  ),
                ),
                subtitle: Text(
                  lastMessage?.isNotEmpty == true
                      ? lastMessage!
                      : 'Lihat riwayat pesan',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Selesai',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, size: 19),
                  ],
                ),
                onTap: () => setState(() => _closedPreviewExpanded = true),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyChat(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SupportChatIcon(size: 56),
            const SizedBox(height: 14),
            Text(
              'Ada yang bisa kami bantu?',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Tulis pesan untuk tim Piposmart Pro.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Widget _messageRow(BuildContext context, int index) {
    final message = _messages[index];
    final incoming = message['from_support'] == true;
    final at = DateTime.tryParse(
      message['created_at']?.toString() ?? '',
    )?.toLocal();
    final previous = index + 1 < _messages.length
        ? DateTime.tryParse(
            _messages[index + 1]['created_at']?.toString() ?? '',
          )?.toLocal()
        : null;
    final colors = Theme.of(context).colorScheme;
    final localization = MaterialLocalizations.of(context);
    return Column(
      children: [
        if (at != null &&
            (previous == null || !DateUtils.isSameDay(at, previous)))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                child: Text(
                  localization.formatShortDate(at),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        Align(
          alignment: incoming ? Alignment.centerLeft : Alignment.centerRight,
          child: FractionallySizedBox(
            widthFactor: .86,
            alignment: incoming ? Alignment.centerLeft : Alignment.centerRight,
            child: Align(
              alignment: incoming
                  ? Alignment.centerLeft
                  : Alignment.centerRight,
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 3),
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                decoration: BoxDecoration(
                  color: incoming
                      ? colors.surface
                      : Theme.of(context).brightness == Brightness.dark
                      ? Color.alphaBlend(
                          AppPalette.primary.withValues(alpha: .3),
                          colors.surface,
                        )
                      : AppPalette.primarySoft,
                  border: Border.all(
                    color:
                        incoming ||
                            Theme.of(context).brightness == Brightness.dark
                        ? colors.outlineVariant
                        : AppPalette.primaryBorder,
                  ),
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(16),
                    topRight: const Radius.circular(16),
                    bottomLeft: Radius.circular(incoming ? 4 : 16),
                    bottomRight: Radius.circular(incoming ? 16 : 4),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      message['body'] as String,
                      style: TextStyle(color: colors.onSurface, height: 1.35),
                    ),
                    if (at != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          localization.formatTimeOfDay(
                            TimeOfDay.fromDateTime(at),
                          ),
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: colors.onSurfaceVariant),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _composerBar(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final outline = OutlineInputBorder(
      borderRadius: BorderRadius.circular(22),
      borderSide: BorderSide(color: colors.outlineVariant),
    );
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.outlineVariant)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: _composer,
              maxLength: 2000,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                filled: true,
                fillColor: colors.surface,
                hintText: 'Tulis pesan…',
                counterText: '',
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                border: outline,
                enabledBorder: outline,
                focusedBorder: outline.copyWith(
                  borderSide: const BorderSide(
                    color: AppPalette.primary,
                    width: 1.4,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          ValueListenableBuilder(
            valueListenable: _composer,
            builder: (context, value, child) => IconButton.filled(
              style: IconButton.styleFrom(
                backgroundColor: AppPalette.primary,
                foregroundColor: Colors.white,
                disabledBackgroundColor: colors.surfaceContainerHighest,
                disabledForegroundColor: colors.onSurfaceVariant,
                minimumSize: const Size.square(46),
              ),
              onPressed: _sending || value.text.trim().isEmpty ? null : _send,
              tooltip: 'Kirim pesan',
              icon: _sending
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppPalette.primary,
                      ),
                    )
                  : const Icon(Icons.send_rounded, size: 19),
            ),
          ),
        ],
      ),
    );
  }
}
