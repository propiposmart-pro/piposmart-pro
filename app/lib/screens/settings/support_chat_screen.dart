import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:web_socket_channel/io.dart';

import '../../core/utils/api_client.dart';
import '../../core/utils/auth_storage.dart';

class SupportChatScreen extends StatefulWidget {
  const SupportChatScreen({super.key, this.conversationId});

  final int? conversationId;

  @override
  State<SupportChatScreen> createState() => _SupportChatScreenState();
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

  void _select(int? id, {bool draft = false}) {
    if (_sending) return;
    setState(() {
      _request++;
      _id = id;
      _draft = draft;
      _thread = null;
      _messages = [];
      _loading = !draft;
      _error = null;
      _composer.clear();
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

  @override
  Widget build(BuildContext context) {
    final inChat = _draft || _id != null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chat Customer Support'),
        actions: [
          if (inChat)
            IconButton(
              onPressed: _sending ? null : () => _select(null),
              tooltip: 'Daftar percakapan',
              icon: const Icon(Icons.history),
            ),
        ],
      ),
      floatingActionButton: !inChat && !_loading && _error == null
          ? FloatingActionButton.extended(
              onPressed: () {
                for (final thread in _threads) {
                  if (thread['closed'] == false) {
                    _select(thread['id'] as int);
                    return;
                  }
                }
                _select(null, draft: true);
              },
              icon: const Icon(Icons.chat_bubble_outline),
              label: const Text('Mulai chat'),
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: TextButton(onPressed: _refresh, child: Text(_error!)),
            )
          : inChat
          ? Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.all(16),
                    itemCount:
                        _messages.length + (_messages.length >= 50 ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _messages.length) {
                        return TextButton(
                          onPressed: _older,
                          child: const Text('Muat pesan lama'),
                        );
                      }
                      final message = _messages[index];
                      final fromSupport = message['from_support'] == true;
                      final colors = Theme.of(context).colorScheme;
                      return Align(
                        alignment: fromSupport
                            ? Alignment.centerLeft
                            : Alignment.centerRight,
                        child: Card(
                          color: fromSupport
                              ? colors.surfaceContainerHigh
                              : colors.primaryContainer,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(message['body'] as String),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                SafeArea(
                  top: false,
                  child: _thread?['closed'] == true
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: Text('Percakapan selesai'),
                        )
                      : Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _composer,
                                  maxLength: 2000,
                                  maxLines: 4,
                                  minLines: 1,
                                  decoration: const InputDecoration(
                                    hintText: 'Tulis pesan…',
                                    counterText: '',
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: _sending ? null : _send,
                                icon: const Icon(Icons.send),
                                tooltip: 'Kirim',
                              ),
                            ],
                          ),
                        ),
                ),
              ],
            )
          : _threads.isEmpty
          ? const Center(child: Text('Belum ada percakapan.'))
          : ListView(
              children: [
                for (final thread in _threads)
                  ListTile(
                    title: Text('Percakapan #${thread['id']}'),
                    subtitle: Text(
                      thread['closed'] == true ? 'Selesai' : 'Terbuka',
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
    );
  }
}
