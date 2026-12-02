import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../shared/ui/ui.dart';
import '../chat/chat_store.dart';
import '../chat/people_picker_page.dart';
import 'call_controller.dart';
import 'call_device.dart';
import 'call_media.dart';
import 'group_call.dart';

/// "02:15" or "1:02:15".
String formatCallClock(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

/// Asks for the microphone (and camera for video) right before a call.
/// Returns null when the call cannot go ahead; a refused camera only turns
/// the call into audio-only.
Future<CallPermissionResult?> ensureCallPermissions(BuildContext context, {required bool video}) async {
  final permissions = context.read<CallPermissions>();
  final result = await permissions.request(video: video);
  if (!context.mounted) return null;
  if (!result.canCall) {
    final open = await ConfirmDialog.show(
      context,
      title: 'Cần quyền micro',
      message: 'Messenger Mini cần dùng micro để gọi. Hãy bật quyền Micro cho ứng dụng trong Cài đặt rồi thử lại.',
      confirmLabel: 'Mở Cài đặt',
    );
    if (open) await permissions.openSettings();
    return null;
  }
  if (video && !result.canUseCamera && context.mounted) {
    AppSnack.show(context, 'Chưa có quyền camera, cuộc gọi sẽ chỉ có tiếng.');
  }
  return result;
}

/// Starts a call after checking permissions: 1-to-1 with [calleeId], or a
/// group call ringing every other member when [calleeId] is null ([title]
/// is the group's name).
Future<void> startCallFlow(
  BuildContext context, {
  required int conversationId,
  int? calleeId,
  required bool video,
  String? title,
}) async {
  final calls = context.read<CallController>();
  if (calls.busy) {
    AppSnack.show(context, 'Bạn đang trong một cuộc gọi khác.');
    return;
  }
  final perms = await ensureCallPermissions(context, video: video);
  if (perms == null) return;
  await calls.startCall(
    conversationId: conversationId,
    calleeId: calleeId,
    video: video,
    cameraAllowed: perms.canUseCamera,
    title: title,
  );
}

/// The call buttons of a chat: joins the call already running there, or
/// starts one (the other person in a 1-to-1 chat, everyone in a group).
Future<void> callConversation(BuildContext context, Conversation conv, int meId, {required bool video}) async {
  final running = context.read<CallController>().joinableIn(conv.id);
  final title = conv.isGroup ? conv.displayTitle(meId) : null;
  if (running != null) return joinCallFlow(context, running, title: title);
  if (conv.isGroup) {
    return startCallFlow(context, conversationId: conv.id, video: video, title: title);
  }
  final other = conv.otherMember(meId);
  if (other == null) return;
  return startCallFlow(context, conversationId: conv.id, calleeId: other.userId, video: video);
}

/// Green strip under the chat header while a call I can join runs there
/// (UI-GUIDE §4.10): "Đang có cuộc gọi · Tham gia".
class JoinCallBanner extends StatelessWidget {
  const JoinCallBanner({super.key, required this.conversation, required this.meId});

  final Conversation conversation;
  final int meId;

  @override
  Widget build(BuildContext context) {
    final call = context.select<CallController, CallInfo?>((c) => c.joinableIn(conversation.id));
    final c = context.colors;
    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: call == null
          ? const SizedBox(width: double.infinity)
          : Semantics(
              button: true,
              label: 'Đang có cuộc gọi, ${call.present.where((p) => p.joined).length} người. Tham gia',
              excludeSemantics: true,
              child: Material(
                color: c.success,
                child: InkWell(
                  onTap: () => joinCallFlow(
                    context,
                    call,
                    title: conversation.isGroup ? conversation.displayTitle(meId) : null,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.xs, AppSpacing.md, AppSpacing.xs),
                      child: Row(
                        children: [
                          Icon(call.video ? Icons.videocam_rounded : Icons.call_rounded, size: 18, color: Colors.white),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              'Đang có cuộc gọi · ${call.present.where((p) => p.joined).length} người',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.bodySmall.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs + 2),
                            decoration: const BoxDecoration(color: Colors.white, borderRadius: AppRadius.pillAll),
                            child: Text(
                              'Tham gia',
                              style: AppText.bodySmall.copyWith(color: c.success, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

/// Joins a call running in a chat ("Đang có cuộc gọi · Tham gia").
Future<void> joinCallFlow(BuildContext context, CallInfo call, {String? title}) async {
  final calls = context.read<CallController>();
  if (calls.active != null) {
    AppSnack.show(context, 'Bạn đang trong một cuộc gọi khác.');
    return;
  }
  final perms = await ensureCallPermissions(context, video: call.video);
  if (perms == null) return;
  await calls.joinCall(call.callId, cameraAllowed: perms.canUseCamera, title: title);
}

/// Hands the signed-in [ChatStore] to the [CallOverlay] above, so the call
/// screens (which sit above the Navigator) can open the people picker.
class CallChatLink extends StatefulWidget {
  const CallChatLink({super.key, required this.child});

  final Widget child;

  @override
  State<CallChatLink> createState() => _CallChatLinkState();
}

class _CallChatLinkState extends State<CallChatLink> {
  _CallOverlayState? _overlay;
  ChatStore? _store;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _overlay = context.findAncestorStateOfType<_CallOverlayState>();
    _store = context.read<ChatStore>();
    _overlay?._chatStore = _store;
  }

  @override
  void dispose() {
    if (_overlay?._chatStore == _store) _overlay?._chatStore = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// "Thêm người": the picker over the call screen, then `POST /calls/{id}/invite`.
Future<void> openAddPeople(BuildContext context, ActiveCall call) async {
  final calls = context.read<CallController>();
  final store = context.findAncestorStateOfType<_CallOverlayState>()?._chatStore;
  if (store == null) {
    AppSnack.show(context, 'Chưa tải được danh sách mọi người, thử lại sau.');
    return;
  }
  if (call.room <= 0) {
    AppSnack.show(context, 'Cuộc gọi đã đủ $kMaxCallParticipants người.');
    return;
  }
  await Navigator.of(context).push<void>(MaterialPageRoute(
    builder: (_) => ChangeNotifierProvider.value(
      value: store,
      child: PeoplePickerPage.forCall(
        inCall: {for (final p in call.info.present) p.userId},
        room: call.room,
        createsGroup: !call.group,
        onInvite: calls.invite,
      ),
    ),
  ));
}

/// Hosts the call UI above the app's Navigator (`MaterialApp.builder`): the
/// incoming / in-call screens on top, or a slim bar while the call is
/// minimized. Android back minimizes a full-screen call.
class CallOverlay extends StatefulWidget {
  const CallOverlay({super.key, required this.child, this.messengerKey});

  final Widget child;

  /// Where call notices are shown (the app's ScaffoldMessenger).
  final GlobalKey<ScaffoldMessengerState>? messengerKey;

  @override
  State<CallOverlay> createState() => _CallOverlayState();
}

class _CallOverlayState extends State<CallOverlay> with WidgetsBindingObserver {
  StreamSubscription<String>? _notices;

  /// Set by [CallChatLink] while someone is signed in.
  ChatStore? _chatStore;
  final _navKey = GlobalKey<NavigatorState>();

  /// Snackbars over the call screen while it is open (the app's messenger
  /// would draw them on the hidden screens underneath too).
  final _callMessenger = GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final calls = context.read<CallController>();
    if (_calls != calls) {
      _calls?.removeListener(_answerIfAsked);
      _calls = calls..addListener(_answerIfAsked);
    }
    _notices ??= calls.notices.listen((text) {
      if (!mounted) return;
      // Over the call screen while it shows; on the app once the call closed.
      final callVisible = calls.incoming != null || (calls.active != null && !calls.active!.minimized);
      final messenger = (callVisible ? _callMessenger.currentState : null) ??
          widget.messengerKey?.currentState ??
          ScaffoldMessenger.maybeOf(context);
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text)));
    });
  }

  CallController? _calls;
  bool _answering = false;

  /// "Nghe" on the call notification: answer once the incoming screen is up,
  /// from its own Navigator so permission dialogs show above it.
  void _answerIfAsked() {
    final calls = _calls;
    if (calls == null || _answering || !calls.takeAnswerRequest()) return;
    _answering = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final ctx = _navKey.currentContext;
      try {
        if (ctx != null && ctx.mounted) await answerIncomingCall(ctx);
      } finally {
        _answering = false;
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _calls?.removeListener(_answerIfAsked);
    _notices?.cancel();
    super.dispose();
  }

  @override
  Future<bool> didPopRoute() async {
    final calls = context.read<CallController>();
    // Dialogs opened from the call screen close first.
    if (_navKey.currentState?.canPop() ?? false) {
      _navKey.currentState!.pop();
      return true;
    }
    if (calls.incoming != null) return true; // answer or decline, not back
    final call = calls.active;
    if (call != null && !call.minimized) {
      calls.minimize();
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final calls = context.watch<CallController>();
    final call = calls.active;
    final fullScreen = calls.incoming != null || (call != null && !call.minimized);

    return Stack(
      children: [
        Column(
          children: [
            if (call != null && call.minimized) MiniCallBar(call: call),
            Expanded(
              child: call != null && call.minimized
                  ? MediaQuery.removePadding(context: context, removeTop: true, child: widget.child)
                  : widget.child,
            ),
          ],
        ),
        if (fullScreen)
          Positioned.fill(
            // Its own Navigator gives the call screens an Overlay (tooltips,
            // dialogs) even though they sit above the app's Navigator.
            // Light status / navigation icons over the dark call backgrounds.
            child: AnnotatedRegion<SystemUiOverlayStyle>(
              value: AppTheme.barsOnDark,
              child: ScaffoldMessenger(
                key: _callMessenger,
                child: HeroControllerScope.none(
                  child: Navigator(
                    key: _navKey,
                    onGenerateRoute: (_) => PageRouteBuilder<void>(
                      pageBuilder: (_, _, _) => const _CallScreens(),
                      transitionDuration: Duration.zero,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _CallScreens extends StatelessWidget {
  const _CallScreens();

  @override
  Widget build(BuildContext context) {
    final calls = context.watch<CallController>();
    final incoming = calls.incoming;
    if (incoming != null) return IncomingCallScreen(call: incoming);
    final call = calls.active;
    if (call == null) return const SizedBox.shrink();
    if (call.group) return GroupCallScreen(call: call);
    final showVideo = call.video && (call.cameraOn || call.remoteVideoUids.isNotEmpty);
    return showVideo ? VideoCallScreen(call: call) : VoiceCallScreen(call: call);
  }
}

/// The other person in the call, from the event's participant list.
CallParticipant? _peer(CallInfo info, int? meId) =>
    meId == null ? null : (info.other(meId) ?? info.participant(info.callerId));

/// Answers the ringing call after asking for the microphone (and camera).
Future<void> answerIncomingCall(BuildContext context) async {
  final calls = context.read<CallController>();
  final call = calls.incoming;
  if (call == null) return;
  final perms = await ensureCallPermissions(context, video: call.video);
  if (perms == null || calls.incoming?.callId != call.callId) return;
  await calls.accept(cameraAllowed: perms.canUseCamera);
}

BoxDecoration callBackground() => const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: AppColors.callGradient,
      ),
    );

/// Full-screen incoming call (UI-GUIDE §4.10).
class IncomingCallScreen extends StatelessWidget {
  const IncomingCallScreen({super.key, required this.call});

  final CallInfo call;

  @override
  Widget build(BuildContext context) {
    final calls = context.read<CallController>();
    // Added to a running call: the person who added me is the one calling.
    final caller = call.participant(call.actorId ?? call.callerId) ??
        call.participant(call.callerId) ??
        _peer(call, calls.meId);
    final name = caller?.displayName ?? 'Ai đó';
    final c = context.colors;
    final kind = call.video ? 'video' : 'thoại';
    final subtitle = call.isGroup
        ? 'Cuộc gọi nhóm $kind · ${call.present.length} người'
        : 'Cuộc gọi $kind đến…';

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: DecoratedBox(
        decoration: callBackground(),
        child: SafeArea(
          child: Column(
            children: [
              const Spacer(flex: 2),
              _PulsingAvatar(name: name, url: caller?.avatarUrl),
              const SizedBox(height: AppSpacing.xl),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: Text(
                  name,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.headline.copyWith(color: Colors.white),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: AppText.body.copyWith(color: Colors.white70),
                ),
              ),
              const Spacer(flex: 3),
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.xxl, 0, AppSpacing.xxl, AppSpacing.xxl),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _BigCallButton(
                      icon: Icons.call_end_rounded,
                      label: 'Từ chối',
                      color: c.danger,
                      onTap: calls.reject,
                    ),
                    _BigCallButton(
                      icon: call.video ? Icons.videocam_rounded : Icons.call_rounded,
                      label: 'Nghe',
                      color: c.success,
                      onTap: () => answerIncomingCall(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Avatar 120 with two soft rings spreading out.
class _PulsingAvatar extends StatefulWidget {
  const _PulsingAvatar({required this.name, this.url});

  final String name;
  final String? url;

  @override
  State<_PulsingAvatar> createState() => _PulsingAvatarState();
}

class _PulsingAvatarState extends State<_PulsingAvatar> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2000))..repeat();

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const size = 120.0;
    return SizedBox.square(
      dimension: size * 1.8,
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, child) => Stack(
          alignment: Alignment.center,
          children: [
            for (final offset in [0.0, 0.5])
              Builder(builder: (context) {
                final t = (_pulse.value + offset) % 1.0;
                return Container(
                  width: size * (1 + 0.8 * t),
                  height: size * (1 + 0.8 * t),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.18 * (1 - t)),
                  ),
                );
              }),
            child!,
          ],
        ),
        child: AppAvatar(name: widget.name, url: widget.url, size: size, ringColor: Colors.transparent),
      ),
    );
  }
}

class _BigCallButton extends StatelessWidget {
  const _BigCallButton({required this.icon, required this.label, required this.color, required this.onTap});

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: color,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox.square(dimension: 72, child: Icon(icon, color: Colors.white, size: 32)),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(label, style: AppText.bodySmall.copyWith(color: Colors.white)),
        ],
      ),
    );
  }
}

/// Status line under the name: "Đang gọi…", "Đang kết nối…" or the clock.
class CallStatusText extends StatefulWidget {
  const CallStatusText({super.key, required this.call, this.style});

  final ActiveCall call;
  final TextStyle? style;

  @override
  State<CallStatusText> createState() => _CallStatusTextState();
}

class _CallStatusTextState extends State<CallStatusText> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && widget.call.connectedAt != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final call = widget.call;
    final text = switch (call.phase) {
      CallPhase.outgoing => 'Đang gọi…',
      CallPhase.connecting => 'Đang kết nối…',
      CallPhase.inCall => formatCallClock(DateTime.now().difference(call.connectedAt ?? DateTime.now())),
    };
    return Text(text, style: widget.style);
  }
}

/// Round control: 56, white 15% when off, white with a dark icon when on.
class CallControlButton extends StatelessWidget {
  const CallControlButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
    this.size = 56,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool active;
  final double size;

  /// Solid fill (the red end button); overrides [active].
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final bg = color ?? (active ? Colors.white : Colors.white.withValues(alpha: 0.15));
    final fg = color != null ? Colors.white : (active ? const Color(0xFF1F2330) : Colors.white);
    return Semantics(
      button: true,
      toggled: color == null ? active : null,
      label: label,
      excludeSemantics: true,
      child: SizedBox(
        // Wide enough for "Đổi camera"; the row wraps on narrow phones.
        width: math.max(size, 76),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Material(
              color: bg,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onTap,
                child: SizedBox.square(dimension: size, child: Icon(icon, color: fg, size: size * 0.45)),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppText.caption.copyWith(color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mic · Loa · Camera · Thêm người row and the end button.
class CallControls extends StatelessWidget {
  const CallControls({super.key, required this.call, this.gap = AppSpacing.xl});

  final ActiveCall call;

  /// Space between the row and the end button.
  final double gap;

  @override
  Widget build(BuildContext context) {
    final calls = context.read<CallController>();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.md,
          children: [
            CallControlButton(
              icon: call.muted ? Icons.mic_off_rounded : Icons.mic_rounded,
              label: call.muted ? 'Bật mic' : 'Tắt mic',
              active: call.muted,
              onTap: calls.toggleMute,
            ),
            CallControlButton(
              icon: call.speakerOn ? Icons.volume_up_rounded : Icons.volume_down_rounded,
              label: 'Loa',
              active: call.speakerOn,
              onTap: calls.toggleSpeaker,
            ),
            CallControlButton(
              icon: call.cameraOn ? Icons.videocam_rounded : Icons.videocam_off_rounded,
              label: 'Camera',
              active: call.cameraOn,
              onTap: calls.toggleCamera,
            ),
            // Only someone in the call may ring more people.
            if (call.canInvite(calls.meId))
              CallControlButton(
                icon: Icons.person_add_alt_1_rounded,
                label: 'Thêm người',
                onTap: () => openAddPeople(context, call),
              ),
          ],
        ),
        SizedBox(height: gap),
        CallControlButton(
          icon: Icons.call_end_rounded,
          label: call.initiator && call.phase == CallPhase.outgoing ? 'Hủy' : 'Kết thúc',
          size: 64,
          color: context.colors.danger,
          onTap: calls.hangUp,
        ),
      ],
    );
  }
}

class CallMinimizeButton extends StatelessWidget {
  const CallMinimizeButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Thu nhỏ',
      icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white, size: 32),
      onPressed: context.read<CallController>().minimize,
    );
  }
}

/// Voice call (UI-GUIDE §4.10): gradient, avatar 120, name and clock in the
/// top third, controls at the bottom.
class VoiceCallScreen extends StatelessWidget {
  const VoiceCallScreen({super.key, required this.call});

  final ActiveCall call;

  @override
  Widget build(BuildContext context) {
    final calls = context.read<CallController>();
    final peer = _peer(call.info, calls.meId);
    final name = peer?.displayName ?? 'Cuộc gọi';
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: DecoratedBox(
        decoration: callBackground(),
        child: SafeArea(
          child: Column(
            children: [
              const Align(alignment: Alignment.centerLeft, child: CallMinimizeButton()),
              const Spacer(),
              AppAvatar(name: name, url: peer?.avatarUrl, size: 120),
              const SizedBox(height: AppSpacing.xl),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: Text(
                  name,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.headline.copyWith(color: Colors.white),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              CallStatusText(call: call, style: AppText.body.copyWith(color: Colors.white70)),
              const Spacer(flex: 2),
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.xl),
                child: CallControls(call: call),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Video call (UI-GUIDE §4.10): the other person full screen, my camera in a
/// 100×150 frame that snaps to a corner; tap shows or hides the controls,
/// which hide themselves after 4 seconds.
class VideoCallScreen extends StatefulWidget {
  const VideoCallScreen({super.key, required this.call});

  final ActiveCall call;

  @override
  State<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends State<VideoCallScreen> {
  static const _pip = Size(100, 150);
  bool _controls = true;
  Timer? _hide;

  /// 0 top-left, 1 top-right, 2 bottom-left, 3 bottom-right.
  int _corner = 1;
  Offset? _drag;

  @override
  void initState() {
    super.initState();
    _scheduleHide();
  }

  @override
  void dispose() {
    _hide?.cancel();
    super.dispose();
  }

  void _scheduleHide() {
    _hide?.cancel();
    _hide = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _controls = false);
    });
  }

  void _toggleControls() {
    setState(() => _controls = !_controls);
    if (_controls) _scheduleHide();
  }

  Offset _cornerOffset(int corner, Size area, EdgeInsets pad) {
    const m = AppSpacing.lg;
    final left = corner.isEven ? m : area.width - _pip.width - m;
    final top = corner < 2 ? pad.top + 64 : area.height - _pip.height - pad.bottom - 240;
    return Offset(left, top);
  }

  @override
  Widget build(BuildContext context) {
    final calls = context.read<CallController>();
    final media = context.read<CallMedia>();
    final call = widget.call;
    final peer = _peer(call.info, calls.meId);
    final name = peer?.displayName ?? 'Cuộc gọi';
    final remoteUid = call.remoteVideoUids.isEmpty ? null : call.remoteVideoUids.first;

    return Scaffold(
      backgroundColor: Colors.black,
      body: LayoutBuilder(builder: (context, box) {
        final area = box.biggest;
        final pad = MediaQuery.paddingOf(context);
        final home = _cornerOffset(_corner, area, pad);
        final pos = _drag ?? home;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _toggleControls,
          child: Stack(
            children: [
              Positioned.fill(
                child: remoteUid != null
                    ? media.remoteView(remoteUid)
                    : DecoratedBox(
                        decoration: callBackground(),
                        child: Center(child: AppAvatar(name: name, url: peer?.avatarUrl, size: 120)),
                      ),
              ),
              if (call.cameraOn)
                AnimatedPositioned(
                  duration: _drag == null ? const Duration(milliseconds: 200) : Duration.zero,
                  curve: Curves.easeOutCubic,
                  left: pos.dx,
                  top: pos.dy,
                  child: GestureDetector(
                    onPanUpdate: (d) => setState(() => _drag = (_drag ?? home) + d.delta),
                    onPanEnd: (_) => setState(() {
                      final p = _drag ?? home;
                      final right = p.dx + _pip.width / 2 > area.width / 2;
                      final bottom = p.dy + _pip.height / 2 > area.height / 2;
                      _corner = (bottom ? 2 : 0) + (right ? 1 : 0);
                      _drag = null;
                    }),
                    child: Semantics(
                      label: 'Camera của bạn, kéo để đổi góc',
                      excludeSemantics: true,
                      child: ClipRRect(
                        borderRadius: AppRadius.mdAll,
                        child: SizedBox.fromSize(size: _pip, child: media.localView()),
                      ),
                    ),
                  ),
                ),
              AnimatedOpacity(
                key: const ValueKey('call-controls'),
                opacity: _controls ? 1 : 0,
                duration: const Duration(milliseconds: 200),
                child: IgnorePointer(
                  ignoring: !_controls,
                  child: SafeArea(
                    child: Column(
                      children: [
                        DecoratedBox(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.black54, Colors.transparent],
                            ),
                          ),
                          child: Row(
                            children: [
                              const CallMinimizeButton(),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppText.title.copyWith(color: Colors.white),
                                    ),
                                    CallStatusText(call: call, style: AppText.bodySmall.copyWith(color: Colors.white70)),
                                  ],
                                ),
                              ),
                              if (call.cameraOn)
                                IconButton(
                                  tooltip: 'Đổi camera',
                                  icon: const Icon(Icons.cameraswitch_rounded, color: Colors.white),
                                  onPressed: calls.switchCamera,
                                ),
                              const SizedBox(width: AppSpacing.xs),
                            ],
                          ),
                        ),
                        const Spacer(),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.xl),
                          child: CallControls(call: call),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

/// "Đang trong cuộc gọi · 02:15" bar while the call is minimized; tap to open.
class MiniCallBar extends StatelessWidget {
  const MiniCallBar({super.key, required this.call});

  final ActiveCall call;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final calls = context.read<CallController>();
    final peer = _peer(call.info, calls.meId);
    final label = call.group
        ? (call.title ?? 'Cuộc gọi nhóm')
        : (peer == null ? 'Đang trong cuộc gọi' : 'Đang trong cuộc gọi với ${peer.displayName}');
    return Material(
      color: c.success,
      child: InkWell(
        onTap: calls.restore,
        child: SafeArea(
          bottom: false,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.only(left: AppSpacing.lg),
              child: Row(
                children: [
                  Icon(call.video ? Icons.videocam_rounded : Icons.call_rounded, size: 18, color: Colors.white),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: DefaultTextStyle(
                      style: AppText.bodySmall.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Text(' · '),
                          CallStatusText(call: call),
                        ],
                      ),
                    ),
                  ),
                  // No tooltip: this bar sits above the Navigator, where there is
                  // no Overlay to show one.
                  Semantics(
                    button: true,
                    label: 'Kết thúc cuộc gọi',
                    excludeSemantics: true,
                    child: InkResponse(
                      onTap: calls.hangUp,
                      radius: 24,
                      child: const SizedBox.square(
                        dimension: AppSpacing.touch,
                        child: Icon(Icons.call_end_rounded, color: Colors.white, size: 20),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
