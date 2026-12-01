import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/models.dart';
import '../../core/realtime.dart';
import '../../shared/ui/ui.dart';
import '../file/upload_service.dart';
import '../user/image_source_picker.dart';
import '../call/call_screens.dart';
import 'attachment_picker.dart';
import 'attachment_sender.dart';
import 'attachment_widgets.dart';
import 'chat_store.dart';
import 'chat_text.dart';
import 'conversation_info_page.dart';
import 'conversation_avatar.dart';
import 'message_widgets.dart';

/// Conversation screen (UI-GUIDE §4.5).
class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.conversation, this.attachmentPicker});

  final Conversation conversation;

  /// Gallery / camera / files; defaults to the device pickers.
  final AttachmentPicker? attachmentPicker;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  static const _pageSize = 30;

  /// Scroll distance from the newest message after which the "↓" button shows.
  static const _farFromBottom = 400.0;

  late final ChatStore _store;
  late final ApiClient _api;
  late final RealtimeService _realtime;
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<StreamSubscription<dynamic>> _subs = [];

  /// Newest first, matching the API order and the reversed list view.
  List<ChatMessage> _messages = [];
  int _page = 0;
  bool _hasNext = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  /// Bubbles whose time is shown (toggled by tapping).
  final Set<int> _timeShown = {};

  /// Messages that arrived live and get the appear animation.
  final Set<int> _fresh = {};

  bool _showJump = false;
  int _newWhileAway = 0;

  bool _typingSent = false;
  Timer? _typingTimer;

  /// For tests: messages held in memory.
  @visibleForTesting
  int get debugMessageCount => _messages.length;

  late final AttachmentSender _attachments;
  late final AttachmentPicker _picker = widget.attachmentPicker ?? DeviceAttachmentPicker();

  void _onAttachmentsChanged() {
    if (mounted) setState(() {});
  }

  /// [+]: gallery, camera or a file; then upload and send.
  void _attach() {
    AppBottomSheet.show(
      context,
      title: 'Gửi kèm',
      actions: [
        AppSheetAction(
          icon: Icons.photo_library_outlined,
          label: 'Ảnh từ thư viện',
          onTap: () => _pick(() => _picker.pickImage(camera: false)),
        ),
        AppSheetAction(
          icon: Icons.photo_camera_outlined,
          label: 'Chụp ảnh',
          onTap: () => _pick(() => _picker.pickImage(camera: true)),
        ),
        AppSheetAction(icon: Icons.attach_file_rounded, label: 'Tệp', onTap: () => _pick(_picker.pickFile)),
      ],
    );
  }

  Future<void> _pick(Future<PickedImage?> Function() pick) async {
    try {
      final file = await pick();
      if (file == null || !mounted) return;
      _attachments.send(file);
      if (_scroll.hasClients && _scroll.offset > 0) _jumpToBottom();
    } catch (e) {
      if (mounted) AppSnack.error(context, e);
    }
  }

  int get _convId => widget.conversation.id;
  int get _meId => _store.meId;

  @override
  void initState() {
    super.initState();
    _store = context.read<ChatStore>();
    _api = context.read<ApiClient>();
    _realtime = context.read<RealtimeService>();
    _store.activeConversationId = _convId;
    _attachments = AttachmentSender(
      api: _api,
      uploads: context.read<UploadService>(),
      conversationId: _convId,
      onSent: _onIncoming,
    )..addListener(_onAttachmentsChanged);

    _subs.add(_realtime.messages.where((m) => m.conversationId == _convId).listen(_onIncoming));
    _subs.add(_realtime.receipts.where((r) => r.conversationId == _convId).listen(_onReceipt));
    _subs.add(_realtime.onConnected.listen((_) => _loadFirstPage()));
    _scroll.addListener(_onScroll);
    _loadFirstPage();
  }

  @override
  void dispose() {
    if (_store.activeConversationId == _convId) _store.activeConversationId = null;
    _stopTyping();
    for (final s in _subs) {
      s.cancel();
    }
    _attachments
      ..removeListener(_onAttachmentsChanged)
      ..dispose();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadFirstPage() async {
    try {
      final page = await _fetch(0);
      if (!mounted) return;
      setState(() {
        // On a reconnect this refreshes the newest page and keeps older pages
        // already loaded; anything that arrived live stays, deduped by id.
        _messages = mergeNewestFirst(_messages, page.messages);
        if (_page == 0) _hasNext = page.hasNext;
        _loading = false;
        _error = null;
      });
      _markRead(_messages);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = friendlyError(e);
        });
      }
    }
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final far = _scroll.offset > _farFromBottom;
    if (far != _showJump) {
      setState(() {
        _showJump = far;
        if (!far) _newWhileAway = 0;
      });
    }
    _maybeLoadMore();
  }

  Future<void> _maybeLoadMore() async {
    if (!_hasNext || _loadingMore) return;
    if (_scroll.position.pixels < _scroll.position.maxScrollExtent - 300) return;
    setState(() => _loadingMore = true);
    try {
      final page = await _fetch(_page + 1);
      if (!mounted) return;
      setState(() {
        // Rows that slid onto this page because newer messages arrived are
        // already on screen; the merge drops them. The list is reversed, so
        // adding older rows at its end keeps the scroll position.
        _messages = mergeNewestFirst(_messages, page.messages);
        _page += 1;
        _hasNext = page.hasNext;
      });
    } on ApiException catch (e) {
      if (mounted) AppSnack.error(context, e);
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
    _attachments.onIncoming(msg);
    if (_messages.any((m) => m.id == msg.id)) return;
    setState(() {
      _messages = mergeNewestFirst(_messages, [msg]);
      _fresh.add(msg.id);
      if (_showJump && msg.senderId != _meId) _newWhileAway++;
    });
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

  void _jumpToBottom() {
    _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOutCubic);
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    _input.clear();
    _stopTyping();
    if (_scroll.hasClients && _scroll.offset > 0) _jumpToBottom();
    if (_realtime.sendText(_convId, text)) return; // Echoed back on /user/queue/messages.

    // Offline from the socket: send over REST instead.
    try {
      final res = await _api.post('/api/v1/conversations/$_convId/messages', {'content': text});
      _onIncoming(ChatMessage.fromJson(res as Map<String, dynamic>));
    } catch (e) {
      if (!mounted) return;
      _input.text = text;
      AppSnack.error(context, e);
    }
  }

  void _call(Conversation conv, {required bool video}) {
    final other = conv.otherMember(_meId);
    if (other == null) return;
    startCallFlow(context, conversationId: conv.id, calleeId: other.userId, video: video);
  }

  void _openInfo(Conversation conv) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider.value(
        value: _store,
        child: ConversationInfoPage(conversation: conv),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<ChatStore>();
    final conv = store.conversationById(_convId) ?? widget.conversation;
    final c = context.colors;

    return Scaffold(
      appBar: AppBar(
        // Hug the back button; keep the page margin when there is none.
        titleSpacing: Navigator.of(context).canPop() ? 0 : AppSpacing.screen,
        toolbarHeight: 64,
        title: Semantics(
          button: true,
          label: 'Thông tin cuộc trò chuyện',
          child: InkWell(
            onTap: () => _openInfo(conv),
            borderRadius: AppRadius.mdAll,
            child: _Header(conversation: conv),
          ),
        ),
        actions: [
          // Group calls come with P6.
          if (!conv.isGroup && conv.otherMember(_meId) != null) ...[
            AppIconButton(
              icon: Icons.call_rounded,
              tooltip: 'Gọi thoại',
              color: c.primary,
              onPressed: () => _call(conv, video: false),
            ),
            AppIconButton(
              icon: Icons.videocam_rounded,
              tooltip: 'Gọi video',
              color: c.primary,
              onPressed: () => _call(conv, video: true),
            ),
          ],
          AppIconButton(
            icon: Icons.info_outline_rounded,
            tooltip: 'Thông tin cuộc trò chuyện',
            color: c.primary,
            onPressed: () => _openInfo(conv),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: Column(
        children: [
          ConnectionBanner(connected: _realtime.connected),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(child: _buildMessages(store, conv)),
                Positioned(
                  right: AppSpacing.lg,
                  bottom: AppSpacing.md,
                  child: AnimatedScale(
                    scale: _showJump ? 1 : 0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    child: _JumpButton(count: _newWhileAway, onTap: _jumpToBottom),
                  ),
                ),
              ],
            ),
          ),
          Composer(
            controller: _input,
            onChanged: _onTextChanged,
            onSend: _send,
            onAttach: _attach,
            background: c.surface,
          ),
        ],
      ),
    );
  }

  Widget _buildMessages(ChatStore store, Conversation conv) {
    if (_loading) return const MessagesSkeleton();
    if (_error != null) {
      return ErrorState(
        title: 'Không tải được tin nhắn',
        message: _error,
        onRetry: () {
          setState(() => _loading = true);
          _loadFirstPage();
        },
      );
    }

    final typingIds = store.typingIn(_convId);
    final pending = _attachments.pending;
    if (_messages.isEmpty && typingIds.isEmpty && pending.isEmpty) {
      return const EmptyState(
        icon: Icons.waving_hand_rounded,
        title: 'Chưa có tin nhắn',
        message: 'Hãy gửi lời chào để bắt đầu cuộc trò chuyện.',
      );
    }

    // My newest message carries the sent / delivered / seen status.
    final myLatest = _messages.indexWhere((m) => m.senderId == _meId && m.type != 'SYSTEM');
    final typingMember = typingIds.isEmpty
        ? null
        : conv.members.where((m) => typingIds.contains(m.userId)).firstOrNull;
    final typingRows = typingIds.isEmpty ? 0 : 1;
    // Bottom up: typing bubble, my uploads in progress, then the messages.
    final lead = typingRows + pending.length;

    return ListView.builder(
      controller: _scroll,
      reverse: true,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.md),
      itemCount: lead + _messages.length + (_loadingMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= typingRows && index < lead) {
          final item = pending[index - typingRows];
          return PendingAttachmentBubble(
            key: ValueKey('pending-${item.localId}'),
            item: item,
            onCancel: () => _attachments.cancel(item),
            onRetry: () => _attachments.retry(item),
          );
        }
        if (index < typingRows) {
          return TypingBubble(
            name: typingMember?.displayName ?? 'Ai đó',
            avatarUrl: typingMember?.avatarUrl,
            onAvatarError: store.avatarFailed,
          );
        }
        final i = index - lead;
        if (i == _messages.length) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: Center(child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))),
          );
        }
        final msg = _messages[i];
        final older = i + 1 < _messages.length ? _messages[i + 1] : null;
        final newer = i > 0 ? _messages[i - 1] : null;
        final layout = MessageLayout.of(msg, older: older, newer: newer);
        final mine = msg.senderId == _meId;

        Widget row = MessageRow(
          message: msg,
          mine: mine,
          layout: layout,
          isGroup: conv.isGroup,
          senderAvatarUrl: conv.members.where((m) => m.userId == msg.senderId).firstOrNull?.avatarUrl,
          showTime: _timeShown.contains(msg.id),
          status: i == myLatest ? _statusFor(msg, conv) : null,
          meId: _meId,
          onCallBack: msg.call == null || conv.isGroup ? null : () => _call(conv, video: msg.call!.video),
          onAvatarError: store.avatarFailed,
          onTap: () => setState(() {
            if (!_timeShown.remove(msg.id)) _timeShown.add(msg.id);
          }),
        );
        if (_fresh.contains(msg.id)) row = AppearIn(key: ValueKey('in-${msg.id}'), child: row);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (layout.showDayChip) DayChip(label: formatDayTime(msg.createdAt)),
            row,
          ],
        );
      },
    );
  }

  String _statusFor(ChatMessage msg, Conversation conv) {
    final others = msg.receipts.values.where((r) => r.userId != _meId);
    final readers = others.where((r) => r.readAt != null).length;
    if (readers > 0) return conv.isGroup ? 'Đã xem bởi $readers người' : 'Đã xem';
    if (others.any((r) => r.deliveredAt != null)) return 'Đã nhận';
    return 'Đã gửi';
  }
}

class _Page {
  _Page(this.messages, this.hasNext);

  final List<ChatMessage> messages;
  final bool hasNext;
}

/// Avatar 40 + name + presence / typing line.
class _Header extends StatelessWidget {
  const _Header({required this.conversation});

  final Conversation conversation;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<ChatStore>();
    final c = context.colors;
    final conv = conversation;
    final me = store.meId;
    final other = conv.isGroup ? null : conv.otherMember(me);
    final typingIds = store.typingIn(conv.id);

    String status;
    Color statusColor = c.textSecondary;
    if (typingIds.isNotEmpty) {
      status = conv.isGroup
          ? typingLabel([
              for (final m in conv.members)
                if (typingIds.contains(m.userId)) shortName(m.displayName),
            ])
          : 'Đang soạn tin…';
      statusColor = c.primary;
    } else if (other != null) {
      final online = store.isOnline(other.userId);
      status = online ? 'Đang hoạt động' : formatLastSeen(store.lastSeen(other.userId));
      if (online) statusColor = c.success;
    } else {
      status = '${conv.members.length} thành viên';
    }

    return Row(
      children: [
        ConversationAvatar(conversation: conv, size: 40),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                conv.displayTitle(me),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.title.copyWith(color: c.textPrimary),
              ),
              Text(
                status,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.bodySmall.copyWith(color: statusColor),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
      ],
    );
  }
}

/// Round "↓" button with a count of messages that arrived while scrolled up.
class _JumpButton extends StatelessWidget {
  const _JumpButton({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Badge(
      isLabelVisible: count > 0,
      label: Text(count > 99 ? '99+' : '$count'),
      offset: const Offset(-2, -2),
      child: Material(
        color: c.surface,
        shape: CircleBorder(side: BorderSide(color: c.border)),
        elevation: 2,
        child: AppIconButton(
          icon: Icons.keyboard_arrow_down_rounded,
          tooltip: count > 0 ? 'Xuống tin mới nhất, $count tin mới' : 'Xuống tin mới nhất',
          color: c.primary,
          onPressed: onTap,
        ),
      ),
    );
  }
}
