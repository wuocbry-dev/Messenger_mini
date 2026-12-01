/// Data models mirroring the backend response DTOs.
library;

/// The backend uses a UTC clock and serializes `LocalDateTime` without an
/// offset, so a bare timestamp is UTC (same rule as the web's `parseUtc`).
DateTime? parseDate(dynamic value) {
  if (value is! String || value.isEmpty) return null;
  final hasZone = RegExp(r'(Z|[+-]\d{2}:?\d{2})$').hasMatch(value);
  return DateTime.tryParse(hasZone ? value : '${value}Z')?.toLocal();
}

int _int(dynamic v) => (v as num).toInt();
int? _intOrNull(dynamic v) => v == null ? null : (v as num).toInt();

/// `UserResponse` — the signed-in user.
class AppUser {
  AppUser({
    required this.id,
    required this.username,
    required this.email,
    required this.displayName,
    this.avatarObjectKey,
    this.avatarUrl,
    this.lastSeenAt,
  });

  final int id;
  final String username;
  final String email;
  final String displayName;
  final String? avatarObjectKey;
  final String? avatarUrl;
  final DateTime? lastSeenAt;

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: _int(j['id']),
        username: j['username'] as String? ?? '',
        email: j['email'] as String? ?? '',
        displayName: j['displayName'] as String? ?? '',
        avatarObjectKey: j['avatarObjectKey'] as String?,
        avatarUrl: j['avatarUrl'] as String?,
        lastSeenAt: parseDate(j['lastSeenAt']),
      );
}

/// `UserSearchResult` — another user in the directory.
class UserSummary {
  UserSummary({
    required this.id,
    required this.username,
    required this.displayName,
    this.avatarUrl,
    this.online = false,
    this.lastSeenAt,
  });

  final int id;
  final String username;
  final String displayName;
  final String? avatarUrl;
  final bool online;
  final DateTime? lastSeenAt;

  factory UserSummary.fromJson(Map<String, dynamic> j) => UserSummary(
        id: _int(j['id']),
        username: j['username'] as String? ?? '',
        displayName: j['displayName'] as String? ?? '',
        avatarUrl: j['avatarUrl'] as String?,
        online: j['online'] as bool? ?? false,
        lastSeenAt: parseDate(j['lastSeenAt']),
      );
}

/// `ConversationMemberResponse`.
class Member {
  Member({
    required this.userId,
    required this.username,
    required this.displayName,
    this.avatarUrl,
    this.role,
  });

  bool get isOwner => role == 'OWNER';

  final int userId;
  final String username;
  final String displayName;
  final String? avatarUrl;
  final String? role;

  factory Member.fromJson(Map<String, dynamic> j) => Member(
        userId: _int(j['userId']),
        username: j['username'] as String? ?? '',
        displayName: j['displayName'] as String? ?? '',
        avatarUrl: j['avatarUrl'] as String?,
        role: j['role'] as String?,
      );
}

/// `ConversationDetailResponse` plus client-side state (last message).
class Conversation {
  Conversation({
    required this.id,
    required this.type,
    this.title,
    this.updatedAt,
    this.members = const [],
    this.lastMessage,
  });

  final int id;
  final String type;
  final String? title;
  final DateTime? updatedAt;
  final List<Member> members;
  ChatMessage? lastMessage;

  bool get isGroup => type == 'GROUP';

  factory Conversation.fromJson(Map<String, dynamic> j) => Conversation(
        id: _int(j['id']),
        type: j['type'] as String? ?? 'DIRECT',
        title: j['title'] as String?,
        updatedAt: parseDate(j['updatedAt']),
        members: ((j['members'] as List?) ?? const [])
            .map((e) => Member.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  /// The other person in a direct conversation.
  Member? otherMember(int meId) {
    for (final m in members) {
      if (m.userId != meId) return m;
    }
    return null;
  }

  /// Same rule as the web client: title, the other person, or member names.
  String displayTitle(int meId) {
    final t = title?.trim();
    if (t != null && t.isNotEmpty) return t;
    final others = members.where((m) => m.userId != meId).toList();
    if (others.isEmpty) return isGroup ? 'Nhóm chat' : 'Cuộc trò chuyện $id';
    if (!isGroup) return others.first.displayName;
    final names = others.take(3).map((m) => m.displayName).join(', ');
    return others.length > 3 ? '$names +${others.length - 3}' : names;
  }

  DateTime get sortTime =>
      lastMessage?.createdAt ?? updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
}

/// `MessageReceiptResponse`.
class Receipt {
  Receipt({required this.userId, this.deliveredAt, this.readAt});

  final int userId;
  DateTime? deliveredAt;
  DateTime? readAt;

  factory Receipt.fromJson(Map<String, dynamic> j) => Receipt(
        userId: _int(j['userId']),
        deliveredAt: parseDate(j['deliveredAt']),
        readAt: parseDate(j['readAt']),
      );
}

/// `MessageCallResponse`: the call a CALL message records.
class MessageCall {
  MessageCall({
    required this.callId,
    required this.callType,
    required this.status,
    required this.callerId,
    this.startedAt,
    this.answeredAt,
    this.endedAt,
    this.durationSeconds,
    this.groupCall = false,
    this.joinedCount = 0,
  });

  final int callId;

  /// `VOICE` or `VIDEO`.
  final String callType;

  /// `ENDED`, `MISSED`, `CANCELLED`, `REJECTED`, `FAILED` (or a live state).
  final String status;
  final int callerId;
  final DateTime? startedAt;
  final DateTime? answeredAt;
  final DateTime? endedAt;

  /// Talk time; null when nobody answered.
  final int? durationSeconds;
  final bool groupCall;

  /// People who actually joined, the caller included.
  final int joinedCount;

  bool get video => callType == 'VIDEO';

  factory MessageCall.fromJson(Map<String, dynamic> j) => MessageCall(
        callId: _int(j['callId']),
        callType: j['callType'] as String? ?? 'VOICE',
        status: j['status'] as String? ?? 'FAILED',
        callerId: _int(j['callerId']),
        startedAt: parseDate(j['startedAt']),
        answeredAt: parseDate(j['answeredAt']),
        endedAt: parseDate(j['endedAt']),
        durationSeconds: _intOrNull(j['durationSeconds']),
        groupCall: j['groupCall'] as bool? ?? false,
        joinedCount: _intOrNull(j['joinedCount']) ?? 0,
      );
}

/// `MessageAttachmentResponse`.
class Attachment {
  Attachment({
    required this.id,
    required this.fileId,
    required this.originalName,
    this.attachmentType,
    this.mimeType,
    this.sizeBytes,
  });

  final int id;
  final int fileId;
  final String originalName;

  /// `IMAGE` or `FILE`.
  final String? attachmentType;
  final String? mimeType;
  final int? sizeBytes;

  bool get isImage => attachmentType == 'IMAGE' || (mimeType?.startsWith('image/') ?? false);

  factory Attachment.fromJson(Map<String, dynamic> j) => Attachment(
        id: _intOrNull(j['id']) ?? 0,
        fileId: _intOrNull(j['fileId']) ?? 0,
        originalName: j['originalName'] as String? ?? 'Tệp',
        attachmentType: j['attachmentType'] as String?,
        mimeType: j['mimeType'] as String?,
        sizeBytes: _intOrNull(j['sizeBytes']),
      );
}

/// `MessageResponse`.
class ChatMessage {
  ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.senderDisplayName,
    required this.type,
    this.content,
    required this.createdAt,
    required this.receipts,
    this.attachments = const [],
    this.call,
  });

  final int id;
  final int conversationId;
  final int? senderId;
  final String senderDisplayName;

  /// `TEXT`, `IMAGE`, `FILE`, `CALL` or `SYSTEM`.
  final String type;
  final String? content;
  final DateTime createdAt;

  /// Keyed by recipient user id; updated in place by realtime receipt events.
  final Map<int, Receipt> receipts;
  final List<Attachment> attachments;

  /// Set on CALL messages.
  final MessageCall? call;

  List<String> get attachmentNames => attachments.map((a) => a.originalName).toList();

  factory ChatMessage.fromJson(Map<String, dynamic> j) {
    final receipts = <int, Receipt>{};
    for (final r in (j['receipts'] as List?) ?? const []) {
      final receipt = Receipt.fromJson(r as Map<String, dynamic>);
      receipts[receipt.userId] = receipt;
    }
    final call = j['call'];
    return ChatMessage(
      id: _int(j['id']),
      conversationId: _int(j['conversationId']),
      senderId: _intOrNull(j['senderId']),
      senderDisplayName: (j['senderDisplayName'] ?? j['senderUsername'] ?? '') as String,
      type: j['type'] as String? ?? 'TEXT',
      content: j['content'] as String?,
      createdAt: parseDate(j['createdAt']) ?? DateTime.now(),
      receipts: receipts,
      attachments: ((j['attachments'] as List?) ?? const [])
          .map((a) => Attachment.fromJson(a as Map<String, dynamic>))
          .toList(),
      call: call is Map<String, dynamic> ? MessageCall.fromJson(call) : null,
    );
  }

  /// Short text for previews when the viewer does not matter. CALL messages
  /// are worded per viewer by `callPreview` in the chat feature.
  String get preview {
    switch (type) {
      case 'IMAGE':
        return '📷 Ảnh';
      case 'FILE':
        return '📎 ${attachmentNames.isNotEmpty ? attachmentNames.first : 'Tệp đính kèm'}';
      case 'CALL':
        return call?.video == true ? '📹 Cuộc gọi video' : '📞 Cuộc gọi thoại';
      default:
        return content ?? '';
    }
  }

  bool readBy(int userId) => receipts[userId]?.readAt != null;

  void applyReceipt(ReceiptEvent e) {
    final r = receipts.putIfAbsent(e.userId, () => Receipt(userId: e.userId));
    r.deliveredAt = e.deliveredAt ?? r.deliveredAt;
    r.readAt = e.readAt ?? r.readAt;
  }
}

/// `TypingIndicator` from `/user/queue/typing`.
class TypingEvent {
  TypingEvent({required this.conversationId, required this.senderId, required this.typing});

  final int conversationId;
  final int senderId;
  final bool typing;

  factory TypingEvent.fromJson(Map<String, dynamic> j) => TypingEvent(
        conversationId: _int(j['conversationId']),
        senderId: _int(j['senderId']),
        typing: j['typing'] as bool? ?? false,
      );
}

/// `PresenceUpdate` from `/user/queue/presence`.
class PresenceEvent {
  PresenceEvent({required this.userId, required this.online, this.lastSeenAt});

  final int userId;
  final bool online;
  final DateTime? lastSeenAt;

  factory PresenceEvent.fromJson(Map<String, dynamic> j) => PresenceEvent(
        userId: _int(j['userId']),
        online: j['online'] as bool? ?? false,
        lastSeenAt: parseDate(j['lastSeenAt']),
      );
}

/// `MessageReceiptUpdate` from `/user/queue/receipts`.
class ReceiptEvent {
  ReceiptEvent({
    required this.messageId,
    required this.conversationId,
    required this.userId,
    required this.state,
    this.deliveredAt,
    this.readAt,
  });

  final int messageId;
  final int conversationId;
  final int userId;
  final String state;
  final DateTime? deliveredAt;
  final DateTime? readAt;

  factory ReceiptEvent.fromJson(Map<String, dynamic> j) => ReceiptEvent(
        messageId: _int(j['messageId']),
        conversationId: _int(j['conversationId']),
        userId: _int(j['userId']),
        state: j['state'] as String? ?? '',
        deliveredAt: parseDate(j['deliveredAt']),
        readAt: parseDate(j['readAt']),
      );
}

/// `CallParticipantResponse`: one person in a call.
class CallParticipant {
  CallParticipant({required this.userId, required this.displayName, this.username = '', this.avatarUrl, this.state = 'INVITED'});

  final int userId;
  final String username;
  final String displayName;
  final String? avatarUrl;

  /// `INVITED`, `JOINED`, `DECLINED`, `LEFT` or `MISSED`.
  final String state;

  bool get joined => state == 'JOINED';
  bool get invited => state == 'INVITED';

  /// In the call or still being rung.
  bool get present => joined || invited;

  factory CallParticipant.fromJson(Map<String, dynamic> j) => CallParticipant(
        userId: _int(j['userId']),
        username: j['username'] as String? ?? '',
        displayName: j['displayName'] as String? ?? '',
        avatarUrl: j['avatarUrl'] as String?,
        state: j['state'] as String? ?? 'INVITED',
      );
}

/// A call as the backend describes it: both the realtime `CallEvent`
/// (`callId`, `type`, `actorId`) and the REST `CallResponse` (`id`) parse here.
class CallInfo {
  CallInfo({
    required this.callId,
    required this.conversationId,
    required this.callerId,
    required this.callType,
    required this.status,
    this.type,
    this.calleeId,
    this.actorId,
    this.agoraChannelName,
    this.startedAt,
    this.answeredAt,
    this.endedAt,
    this.endReason,
    this.groupCall = false,
    this.participants = const [],
  });

  final int callId;
  final int conversationId;
  final int callerId;
  final int? calleeId;

  /// Who caused the event (realtime only).
  final int? actorId;

  /// Event type (realtime only): `INCOMING`, `ACCEPTED`, `REJECTED`, ...
  final String? type;

  /// `VOICE` or `VIDEO`.
  final String callType;

  /// `RINGING`, `ACCEPTED`, `ENDED`, `MISSED`, `CANCELLED`, `REJECTED`, `FAILED`.
  final String status;
  final String? agoraChannelName;
  final DateTime? startedAt;
  final DateTime? answeredAt;
  final DateTime? endedAt;
  final String? endReason;
  final bool groupCall;
  final List<CallParticipant> participants;

  bool get video => callType == 'VIDEO';

  static const terminalStatuses = {'ENDED', 'MISSED', 'CANCELLED', 'REJECTED', 'FAILED'};
  bool get isTerminal => terminalStatuses.contains(status);

  CallParticipant? participant(int userId) {
    for (final p in participants) {
      if (p.userId == userId) return p;
    }
    return null;
  }

  /// People in the call or still being rung, in the server's order.
  List<CallParticipant> get present => [for (final p in participants) if (p.present) p];

  /// A group call: started in a group chat, or more than two people took part.
  bool get isGroup => groupCall || participants.length > 2;

  /// The other person in a 1-to-1 call, seen from [meId].
  CallParticipant? other(int meId) {
    for (final p in participants) {
      if (p.userId != meId) return p;
    }
    return null;
  }

  /// Talk time, when the call was answered and has ended.
  Duration? get talkTime =>
      answeredAt != null && endedAt != null ? endedAt!.difference(answeredAt!) : null;

  factory CallInfo.fromJson(Map<String, dynamic> j) => CallInfo(
        callId: _int(j['callId'] ?? j['id']),
        conversationId: _int(j['conversationId']),
        callerId: _int(j['callerId']),
        calleeId: _intOrNull(j['calleeId']),
        actorId: _intOrNull(j['actorId']),
        type: j['type'] as String?,
        callType: j['callType'] as String? ?? 'VOICE',
        status: j['status'] as String? ?? 'RINGING',
        agoraChannelName: j['agoraChannelName'] as String?,
        startedAt: parseDate(j['startedAt']),
        answeredAt: parseDate(j['answeredAt']),
        endedAt: parseDate(j['endedAt']),
        endReason: j['endReason'] as String?,
        groupCall: j['groupCall'] as bool? ?? false,
        participants: ((j['participants'] as List?) ?? const [])
            .map((p) => CallParticipant.fromJson(p as Map<String, dynamic>))
            .toList(),
      );
}

/// `CallTokenResponse`: a short-lived Agora token. Never stored.
class CallToken {
  CallToken({required this.channelName, required this.token, required this.appId, required this.uid, this.expiresInSeconds = 0});

  final String channelName;
  final String token;
  final String appId;
  final int uid;
  final int expiresInSeconds;

  factory CallToken.fromJson(Map<String, dynamic> j) => CallToken(
        channelName: j['agoraChannelName'] as String,
        token: j['token'] as String,
        appId: j['appId'] as String,
        uid: _int(j['uid']),
        expiresInSeconds: _intOrNull(j['expiresInSeconds']) ?? 0,
      );
}
