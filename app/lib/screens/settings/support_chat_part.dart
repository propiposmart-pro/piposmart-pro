part of 'support_chat_screen.dart';

extension SupportChatUi on _SupportChatScreenState {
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

  Future<void> _loadStatus() async {
    try {
      final response = await ApiClient.get(
        '/support-chat/status',
        token: AuthStorage.token,
      );
      if (!mounted || response.statusCode != 200) return;
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      setState(() {
        _online = data['support_online'] == true;
        _hours = data['hours']?.toString() ?? _hours;
        _phone =
            data['phone']?.toString().replaceAll(RegExp(r'[^0-9]'), '') ?? '';
        _inHours = data['in_hours'] != false;
      });
    } catch (_) {}
  }

  void _onComposerChanged() {
    final id = _id;
    if (id == null || _composer.text.trim().isEmpty) return;
    final now = DateTime.now();
    if (now.difference(_lastTypingPing) < const Duration(seconds: 4)) return;
    _lastTypingPing = now;
    ApiClient.post(
      '/support-chat/$id/typing',
      token: AuthStorage.token,
    ).catchError((_) => http.Response('', 500));
  }

  Future<void> _sendFile(String path, String name) async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      final request = http.MultipartRequest(
        'POST',
        ApiClient.buildUri('/support-chat/upload'),
      );
      request.headers['Authorization'] = 'Bearer ${AuthStorage.token}';
      request.files.add(
        await http.MultipartFile.fromPath('file', path, filename: name),
      );
      final uploaded = await http.Response.fromStream(await request.send());
      final up = jsonDecode(uploaded.body) as Map<String, dynamic>;
      if (uploaded.statusCode != 200) {
        throw StateError(up['message']?.toString() ?? 'Upload gagal');
      }
      final id = _id;
      final response = await ApiClient.post(
        id == null ? '/support-chat' : '/support-chat/$id/messages',
        token: AuthStorage.token,
        body: {
          'body': '',
          'client_id': _newClientId(),
          'attachment_url': up['url'],
          'attachment_type': up['type'],
          'attachment_name': up['name'],
          'attachment_size': up['size'],
        },
      );
      if (response.statusCode != 201) throw StateError('Send failed');
      final message = jsonDecode(response.body);
      if (!mounted) return;
      setState(() {
        _id = message['conversation_id'] as int;
        _draft = false;
      });
      await _refresh();
    } catch (e) {
      if (mounted) {
        final text = e is StateError && !e.message.contains('failed')
            ? e.message
            : 'Lampiran gagal dikirim. Coba lagi.';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(text)));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _pickAttachment() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        Widget option(String key, IconData icon, String label, Color color) =>
            InkWell(
              onTap: () => Navigator.pop(ctx, key),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: color.withValues(alpha: .12),
                      child: Icon(icon, color: color),
                    ),
                    const SizedBox(height: 6),
                    Text(label, style: const TextStyle(fontSize: 12.5)),
                  ],
                ),
              ),
            );
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                option(
                  'camera',
                  Icons.photo_camera_outlined,
                  'Kamera',
                  AppPalette.primary,
                ),
                option(
                  'gallery',
                  Icons.image_outlined,
                  'Galeri',
                  const Color(0xFF7C3AED),
                ),
                option(
                  'file',
                  Icons.description_outlined,
                  'Dokumen',
                  const Color(0xFF2563EB),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (choice == null || !mounted) return;
    if (choice == 'file') {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const [
          'pdf',
          'doc',
          'docx',
          'xls',
          'xlsx',
          'csv',
          'txt',
          'zip',
        ],
      );
      final file = result.firstOrNull;
      if (file?.path != null) await _sendFile(file!.path!, file.name);
      return;
    }
    final image = await ImagePicker().pickImage(
      source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (image != null) await _sendFile(image.path, image.name);
  }

  Future<void> _startRecording() async {
    if (_sending || _recording) return;
    if (!await _recorder.hasPermission()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Izinkan mikrofon untuk pesan suara.')),
        );
      }
      return;
    }
    final dir = await getTemporaryDirectory();
    final path =
        '${dir.path}/pesan_suara_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _recorder.start(const RecordConfig(), path: path);
    final started = DateTime.now();
    setState(() {
      _recording = true;
      _recElapsed = Duration.zero;
    });
    _recTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!mounted) return;
      setState(() => _recElapsed = DateTime.now().difference(started));
      if (_recElapsed >= const Duration(minutes: 3)) _stopRecording(send: true);
    });
  }

  Future<void> _stopRecording({required bool send}) async {
    _recTimer?.cancel();
    final path = await _recorder.stop();
    final long = _recElapsed >= const Duration(seconds: 1);
    if (mounted) setState(() => _recording = false);
    if (send && long && path != null) {
      await _sendFile(path, 'Pesan suara.m4a');
    }
  }

  Future<void> _showCallOptions() async {
    final phone = _phone.startsWith('0') ? '62${_phone.substring(1)}' : _phone;
    Future<void> open(Uri uri) async {
      Navigator.pop(context);
      final ok = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      ).catchError((_) => false);
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tidak bisa membuka aplikasi telepon.')),
        );
      }
    }

    Widget option({
      required IconData icon,
      required Color color,
      required String title,
      required String subtitle,
      required Uri uri,
    }) => ListTile(
      enabled: _inHours,
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: _inHours ? .12 : .06),
        child: Icon(icon, color: _inHours ? color : AppPalette.muted),
      ),
      title: Text(
        title,
        style: const TextStyle(fontSize: 14, fontWeight: AppFont.w600),
      ),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
      onTap: () => open(uri),
    );

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Hubungi Customer Support',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: AppFont.w700,
                    color: AppPalette.ink,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  _inHours
                      ? 'Jam layanan: $_hours'
                      : 'Di luar jam layanan ($_hours). Silakan tinggalkan pesan di chat, CS akan membalas saat jam layanan.',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: _inHours ? AppPalette.muted : AppPalette.primary,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              option(
                icon: Icons.call_rounded,
                color: AppPalette.primary,
                title: 'Telepon',
                subtitle: '+$phone',
                uri: Uri(scheme: 'tel', path: '+$phone'),
              ),
              option(
                icon: Icons.chat_rounded,
                color: const Color(0xFF16A34A),
                title: 'WhatsApp',
                subtitle: 'Chat atau telepon lewat WhatsApp',
                uri: Uri.parse('https://wa.me/$phone'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _newSession() async {
    final id = _id;
    if (id == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text(
          'Mulai chat baru?',
          style: TextStyle(fontSize: 16, fontWeight: AppFont.w700),
        ),
        content: const Text(
          'Percakapan ini akan diselesaikan dan kamu bisa memilih topik dari awal. Riwayatnya tetap tersimpan.',
          style: TextStyle(
            fontSize: 13.5,
            color: AppPalette.muted,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Batal',
              style: TextStyle(color: AppPalette.muted),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppPalette.primary),
            child: const Text('Mulai baru'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _sending = true);
    try {
      final response = await ApiClient.post(
        '/support-chat/$id/close',
        token: AuthStorage.token,
      );
      if (response.statusCode != 204) throw StateError('close failed');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Chat baru gagal dimulai. Coba lagi.')),
        );
      }
      if (mounted) setState(() => _sending = false);
      return;
    }
    if (!mounted) return;
    setState(() => _sending = false);
    _select(null);
  }

  Future<int?> _startSession() async {
    final response = await ApiClient.post(
      '/support-chat/start',
      token: AuthStorage.token,
    );
    if (response.statusCode != 200) return null;
    return (jsonDecode(response.body)['conversation_id'] as num?)?.toInt();
  }

  Future<void> _refresh() async {
    if (_draft) return;
    final request = ++_request;
    final id = _id;
    try {
      if (id == null && !_showHistory) {
        final started = await _startSession();
        if (!mounted || request != _request) return;
        if (started == null) throw StateError('Chat unavailable');
        _select(started, preserveDraft: true);
        return;
      }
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
          _typing = payload['typing'] == true;
          if (payload['support_online'] != null) {
            _online = payload['support_online'] == true;
          }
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
      _pendingClientId = _newClientId();
      _pendingBody = body;
    }
    setState(() => _sending = true);
    try {
      var id = _id ?? await _startSession();
      if (id == null) throw StateError('Send failed');
      var response = await ApiClient.post(
        '/support-chat/$id/messages',
        body: {'body': body, 'client_id': _pendingClientId},
        token: AuthStorage.token,
      );
      if (response.statusCode == 409) {
        // Sesi lama sudah berakhir: mulai sesi baru lalu kirim ulang.
        id = await _startSession();
        if (id == null) throw StateError('Send failed');
        response = await ApiClient.post(
          '/support-chat/$id/messages',
          body: {'body': body, 'client_id': _newClientId()},
          token: AuthStorage.token,
        );
      }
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

  Widget _messageList(BuildContext context) {
    final atStart = _messages.length < 50;
    final rows = <Widget>[
      if (_typing) const SupportTypingBubble(),
      for (var i = 0; i < _messages.length; i++) ...[
        if (i == 0) ..._quickReplies(),
        _messageRow(context, i),
      ],
      if (!atStart)
        Center(
          child: TextButton(
            onPressed: _older,
            child: const Text(
              'Muat pesan lama',
              style: TextStyle(color: AppPalette.primary),
            ),
          ),
        ),
    ];
    return ListView.builder(
      reverse: true,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
      itemCount: rows.length,
      itemBuilder: (context, index) => rows[index],
    );
  }

  Widget _statusLine(bool closed) {
    final String text;
    final Color color;
    if (closed) {
      text = 'Percakapan selesai';
      color = AppPalette.muted;
    } else if (_typing) {
      text = 'sedang mengetik…';
      color = AppPalette.primary;
    } else if (_online) {
      text = 'Online · balas cepat';
      color = const Color(0xFF1E9E4A);
    } else {
      text = 'Offline · balas di jam layanan';
      color = AppPalette.muted;
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!closed && !_typing) ...[
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _online
                  ? const Color(0xFF22C55E)
                  : const Color(0xFFB0B5BD),
            ),
          ),
          const SizedBox(width: 5),
        ],
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, color: color),
          ),
        ),
      ],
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

  Widget _emptyChat(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
    children: [
      const Center(child: SupportChatIcon(size: 56)),
      const SizedBox(height: 12),
      const Center(
        child: Text(
          'Ada yang bisa kami bantu?',
          style: TextStyle(
            fontSize: 16,
            fontWeight: AppFont.w700,
            color: AppPalette.ink,
          ),
        ),
      ),
      const SizedBox(height: 14),
      SupportWelcomeCard(hours: _hours),
    ],
  );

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
    final body = message['body']?.toString() ?? '';
    final hasAttachment =
        (message['attachment_url']?.toString() ?? '').isNotEmpty;
    final read =
        (message['id'] as int) <= ((_thread?['support_read_id'] as int?) ?? 0);
    return Column(
      children: [
        if (at != null &&
            (previous == null || !DateUtils.isSameDay(at, previous)))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xFFE9EBEE),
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
        if (incoming &&
            (index + 1 >= _messages.length ||
                _messages[index + 1]['from_support'] != true))
          Padding(
            padding: const EdgeInsets.only(left: 40, top: 4, bottom: 2),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                message['from_bot'] == true
                    ? 'Asisten Piposmart'
                    : 'Customer Support',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: AppFont.w600,
                  color: AppPalette.muted,
                ),
              ),
            ),
          ),
        _withAvatar(
          show:
              incoming &&
              (index == 0 || _messages[index - 1]['from_support'] != true),
          incoming: incoming,
          child: Align(
            alignment: incoming ? Alignment.centerLeft : Alignment.centerRight,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * .78,
              ),
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 3),
                padding: hasAttachment && message['attachment_type'] == 'image'
                    ? const EdgeInsets.fromLTRB(4, 4, 4, 6)
                    : const EdgeInsets.fromLTRB(12, 8, 12, 6),
                decoration: BoxDecoration(
                  color: incoming ? Colors.white : AppPalette.primary,
                  boxShadow: incoming
                      ? const [
                          BoxShadow(
                            color: Color(0x0F000000),
                            blurRadius: 8,
                            offset: Offset(0, 2),
                          ),
                        ]
                      : null,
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
                    if (hasAttachment)
                      SupportAttachment(message: message, outgoing: !incoming),
                    if (body.isNotEmpty)
                      Padding(
                        padding: EdgeInsets.only(top: hasAttachment ? 6 : 0),
                        child: Text(
                          body,
                          style: TextStyle(
                            fontSize: 14,
                            color: incoming ? AppPalette.ink : Colors.white,
                            height: 1.35,
                          ),
                        ),
                      ),
                    if (at != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 3, right: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              localization.formatTimeOfDay(
                                TimeOfDay.fromDateTime(at),
                                alwaysUse24HourFormat: true,
                              ),
                              style: TextStyle(
                                fontSize: 10.5,
                                color: incoming
                                    ? AppPalette.muted
                                    : Colors.white70,
                              ),
                            ),
                            if (!incoming) ...[
                              const SizedBox(width: 3),
                              Icon(
                                read
                                    ? Icons.done_all_rounded
                                    : Icons.done_rounded,
                                size: 15,
                                color: read
                                    ? const Color(0xFF7DD3FC)
                                    : Colors.white70,
                              ),
                            ],
                          ],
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

  Widget _withAvatar({
    required bool show,
    required bool incoming,
    required Widget child,
  }) {
    if (!incoming) return child;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        SizedBox(
          width: 40,
          child: show
              ? const Padding(
                  padding: EdgeInsets.only(bottom: 4),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: SupportChatIcon(size: 30),
                  ),
                )
              : null,
        ),
        Expanded(child: child),
      ],
    );
  }

  Widget _composerBar(BuildContext context) {
    if (_recording) {
      return Container(
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            IconButton(
              tooltip: 'Batalkan',
              onPressed: () => _stopRecording(send: false),
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: AppPalette.muted,
              ),
            ),
            const Icon(Icons.fiber_manual_record, color: Colors.red, size: 14),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Merekam ${_recElapsed.inMinutes}:${(_recElapsed.inSeconds % 60).toString().padLeft(2, '0')}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: AppFont.w600,
                  color: AppPalette.ink,
                ),
              ),
            ),
            IconButton.filled(
              style: IconButton.styleFrom(
                backgroundColor: AppPalette.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size.square(46),
              ),
              onPressed: () => _stopRecording(send: true),
              tooltip: 'Kirim pesan suara',
              icon: const Icon(Icons.send_rounded, size: 19),
            ),
          ],
        ),
      );
    }
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Color(0x0D000000),
            blurRadius: 10,
            offset: Offset(0, -2),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(6, 8, 12, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          IconButton(
            tooltip: 'Lampiran',
            onPressed: _sending ? null : _pickAttachment,
            icon: const Icon(
              Icons.add_circle_outline_rounded,
              color: AppPalette.primary,
              size: 26,
            ),
          ),
          Expanded(
            child: TextField(
              controller: _composer,
              maxLength: 2000,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                filled: true,
                fillColor: const Color(0xFFF4F5F7),
                hintText: 'Tulis pesan…',
                hintStyle: const TextStyle(color: AppPalette.muted),
                counterText: '',
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          ValueListenableBuilder(
            valueListenable: _composer,
            builder: (context, value, child) {
              final empty = value.text.trim().isEmpty;
              return IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: AppPalette.primary,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: AppPalette.primarySoft,
                  minimumSize: const Size.square(46),
                ),
                onPressed: _sending
                    ? null
                    : empty
                    ? _startRecording
                    : _send,
                tooltip: empty ? 'Rekam pesan suara' : 'Kirim pesan',
                icon: _sending
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppPalette.primary,
                        ),
                      )
                    : Icon(
                        empty ? Icons.mic_rounded : Icons.send_rounded,
                        size: 20,
                      ),
              );
            },
          ),
        ],
      ),
    );
  }
}
