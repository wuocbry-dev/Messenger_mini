import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/models.dart';
import '../../core/realtime.dart';
import '../../shared/widgets.dart';
import 'chat_store.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.conversation});

  final Conversation conversation;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  static const _pageSize = 30;

  late final ChatStore _store;
  late final ApiClient _api;
  late final RealtimeService _realtime;
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<StreamSubscription<dynamic>> _subs = [];

  /// Newest first, matching the API order and the reversed list view.
  final List<ChatMessage> _messages = [];
  int _page = 0;
  bool _hasNext = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  bool _typingSent = false;
  Timer? _typingTimer;

  int get _convId => widget.conversation.id;
  int get _meId => _store.meId;

  @override
  void initState() {
    super.initState();
    _store = context.read<ChatStore>();
    _api = context.read<ApiClient>();
    _realtime = context.read<RealtimeService>();
    _store.activeConversationId = _convId;

    _subs.add(_realtime.messages.where((m) => m.conversationId == _convId).listen(_onIncoming));
    _subs.add(_realtime.receipts.where((r) => r.conversationId == _convId).listen(_onReceipt));
    _subs.add(_realtime.onConnected.listen((_) => _loadFirstPage()));
    _scroll.addListener(_maybeLoadMore);
    _loadFirstPage();
  }

  @override
  void dispose() {
    if (_store.activeConversationId == _convId) _store.activeConversationId = null;
    _stopTyping();
    for (final s in _subs) {
      s.cancel();
    }
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadFirstPage() async {
    try {
      final page = await _fetch(0);
      if (!mounted) return;
      setState(() {
        // Keep anything that arrived live and is not in the page yet.
        final ids = page.messages.map((m) => m.id).toSet();
        final extra = _messages.where((m) => !ids.contains(m.id) && m.createdAt.isAfter(page.oldest));
        _messages
          ..retainWhere((_) => false)
          ..addAll([...extra, ...page.messages])
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        _page = 0;
        _hasNext = page.hasNext;
        _loading = false;
        _error = null;
      });
      _markRead(_messages);
    } on ApiException catch (e) {
      if (mounted) setState(() { _loading = false; _error = e.message; });
    }
  }

  Future<void> _maybeLoadMore() async {
    if (!_hasNext || _loadingMore) return;
    if (_scroll.position.pixels < _scroll.position.maxScrollExtent - 300) return;
    setState(() => _loadingMore = true);
    try {
      final page = await _fetch(_page + 1);
      if (!mounted) return;
      setState(() {
        final ids = _messages.map((m) => m.id).toSet();
        _messages.addAll(page.messages.where((m) => !ids.contains(m.id)));
        _page += 1;
        _hasNext = page.hasNext;
      });
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<_Page> _fetch(int page) async {
    final res = await _api.get('/api/v1/conversations/$_convId/messages?page=$page&size=$_pageSize')
        as Map<String, dynamic>;
    final msgs = (res['messages'] as List).map((e) => ChatMessage.fromJson(e as Map<String, dynamic>)).toList();
    return _Page(msgs, res['hasNext'] as bool? ?? false);
  }

  void _onIncoming(ChatMessage msg) {
    if (_messages.any((m) => m.id == msg.id)) return;
    setState(() => _messages.insert(0, msg));
    _markRead([msg]);
  }

  void _onReceipt(ReceiptEvent e) {
    for (final m in _messages) {
      if (m.id == e.messageId) {
        setState(() => m.applyReceipt(e));
        return;
      }
    }
  }

  void _markRead(Iterable<ChatMessage> msgs) {
    for (final m in msgs) {
      if (m.senderId != null && m.senderId != _meId && !m.readBy(_meId)) {
        _realtime.markReceipt(m.id, read: true);
      }
    }
  }

  void _onTextChanged(String text) {
    if (text.trim().isEmpty) {
      _stopTyping();
      return;
    }
    if (!_typingSent) {
      _typingSent = true;
      _realtime.sendTyping(_convId, true);
    }
    _typingTimer?.cancel();
    _typingTimer = Timer(const Duration(seconds: 3), _stopTyping);
  }

  void _stopTyping() {
    _typingTimer?.cancel();
    if (_typingSent) {
      _typingSent = false;
      _realtime.sendTyping(_convId, false);
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    _input.clear();
    _stopTyping();
    if (_realtime.sendText(_convId, text)) return; // Echoed back on /user/queue/messages.

    // Offline from the socket: send over REST instead.
    try {
      final res = await _api.post('/api/v1/conversations/$_convId/messages', {'content': text});
      _onIncoming(ChatMessage.fromJson(res as Map<String, dynamic>));
    } catch (e) {
      if (!mounted) return;
      _input.text = text;
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<ChatStore>();
    final conv = store.conversationById(_convId) ?? widget.conversation;
    final other = conv.isGroup ? null : conv.otherMember(_meId);
    final title = conv.displayTitle(_meId);

    final typingIds = store.typingIn(_convId);
    String subtitle;
    if (typingIds.isNotEmpty) {
      if (conv.isGroup) {
        final names = conv.members.where((m) => typingIds.contains(m.userId)).map((m) => m.displayName);
        subtitle = '${names.join(', ')} đang soạn tin…';
      } else {
        subtitle = 'Đang soạn tin…';
      }
    } else if (other != null) {
      subtitle = store.isOnline(other.userId) ? 'Đang hoạt động' : formatLastSeen(store.lastSeen(other.userId));
    } else {
      subtitle = '${conv.members.length} thành viên';
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            Avatar(
              name: title,
              url: other?.avatarUrl,
              size: 38,
              online: other != null && store.isOnline(other.userId),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17)),
                  Text(subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: _realtime.connected,
            builder: (_, ok, _) => ok ? const SizedBox.shrink() : const OfflineBar(),
          ),
          Expanded(child: _buildMessages(conv)),
          _buildComposer(),
        ],
      ),
    );
  }

  Widget _buildMessages(Conversation conv) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return InfoState(icon: Icons.error_outline, text: _error!, onRetry: () {
        setState(() => _loading = true);
        _loadFirstPage();
      });
    }
    if (_messages.isEmpty) {
      return const InfoState(icon: Icons.waving_hand_outlined, text: 'Chưa có tin nhắn. Hãy gửi lời chào!');
    }

    // Index of my newest message, which carries the sent/seen status.
    final myLatest = _messages.indexWhere((m) => m.senderId == _meId);

    return ListView.builder(
      controller: _scroll,
      reverse: true,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      itemCount: _messages.length + (_loadingMore ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == _messages.length) {
          return const Padding(
            padding: EdgeInsets.all(12),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }
        final msg = _messages[i];
        final older = i + 1 < _messages.length ? _messages[i + 1] : null;
        final newer = i > 0 ? _messages[i - 1] : null;
        final showTime = older == null || msg.createdAt.difference(older.createdAt).inMinutes >= 30;
        final firstOfRun = showTime || older.senderId != msg.senderId;
        final lastOfRun = newer == null || newer.senderId != msg.senderId ||
            newer.createdAt.difference(msg.createdAt).inMinutes >= 30;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showTime)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(formatDayTime(msg.createdAt),
                    textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
              ),
            _Bubble(
              message: msg,
              mine: msg.senderId == _meId,
              showSender: conv.isGroup && firstOfRun && msg.senderId != _meId,
              tail: lastOfRun,
              status: i == myLatest ? _statusFor(msg, conv) : null,
            ),
          ],
        );
      },
    );
  }

  String _statusFor(ChatMessage msg, Conversation conv) {
    final others = msg.receipts.values.where((r) => r.userId != _meId);
    final readers = others.where((r) => r.readAt != null).length;
    if (conv.isGroup) {
      if (readers > 0) return 'Đã xem bởi $readers người';
    } else if (readers > 0) {
      return 'Đã xem';
    }
    if (others.any((r) => r.deliveredAt != null)) return 'Đã nhận';
    return 'Đã gửi';
  }

  Widget _buildComposer() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _input,
                minLines: 1,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                onChanged: _onTextChanged,
                decoration: InputDecoration(
                  hintText: 'Nhắn tin',
                  filled: true,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                ),
              ),
            ),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _input,
              builder: (_, value, _) => IconButton(
                icon: const Icon(Icons.send_rounded),
                color: kBrandColor,
                onPressed: value.text.trim().isEmpty ? null : _send,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Page {
  _Page(this.messages, this.hasNext);

  final List<ChatMessage> messages;
  final bool hasNext;

  DateTime get oldest => messages.isEmpty ? DateTime.fromMillisecondsSinceEpoch(0) : messages.last.createdAt;
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.message,
    required this.mine,
    required this.showSender,
    required this.tail,
    this.status,
  });

  final ChatMessage message;
  final bool mine;
  final bool showSender;
  final bool tail;
  final String? status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isText = message.type == 'TEXT';
    final bg = mine ? kBrandColor : scheme.surfaceContainerHighest;
    final fg = mine ? Colors.white : scheme.onSurface;
    const r = Radius.circular(18);
    const small = Radius.circular(4);

    return Padding(
      padding: EdgeInsets.only(bottom: tail ? 6 : 2),
      child: Column(
        crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          if (showSender)
            Padding(
              padding: const EdgeInsets.only(left: 12, bottom: 2),
              child: Text(message.senderDisplayName, style: Theme.of(context).textTheme.bodySmall),
            ),
          Tooltip(
            message: DateFormat('HH:mm dd/MM/yyyy').format(message.createdAt),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.75),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: isText ? bg : scheme.surfaceContainer,
                  borderRadius: BorderRadius.only(
                    topLeft: r,
                    topRight: r,
                    bottomLeft: !mine && tail ? small : r,
                    bottomRight: mine && tail ? small : r,
                  ),
                  border: isText ? null : Border.all(color: scheme.outlineVariant),
                ),
                child: Text(
                  message.preview,
                  style: TextStyle(
                    color: isText ? fg : scheme.onSurfaceVariant,
                    fontSize: 15.5,
                    fontStyle: isText ? FontStyle.normal : FontStyle.italic,
                  ),
                ),
              ),
            ),
          ),
          if (status != null)
            Padding(
              padding: const EdgeInsets.only(top: 2, right: 4),
              child: Text(status!, style: Theme.of(context).textTheme.labelSmall),
            ),
        ],
      ),
    );
  }
}
