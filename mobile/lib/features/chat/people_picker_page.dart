import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../shared/ui/ui.dart';
import 'chat_store.dart';

/// Most people in a group, the owner included (`ConversationService.MAX_GROUP_MEMBERS`).
const kMaxGroupMembers = 50;

/// Picks people for a new group or to add to one (UI-GUIDE §4.8): optional
/// group name, chips of who is selected, search, and a list with round
/// check boxes. The bottom button is enabled only with enough people.
class PeoplePickerPage extends StatefulWidget {
  /// New group: at least 2 other people, at most 49.
  const PeoplePickerPage.newGroup({super.key})
      : conversation = null,
        inCall = const {},
        room = 0,
        onInvite = null,
        createsGroup = false;

  /// Add people to [conversation] (a group); current members are shown but locked.
  const PeoplePickerPage.addTo({super.key, required Conversation this.conversation})
      : inCall = const {},
        room = 0,
        onInvite = null,
        createsGroup = false;

  /// Ring more people into a call: [inCall] (in it or being rung) are
  /// locked, at most [room] more. [createsGroup]: a 1-to-1 call becomes a
  /// new group chat.
  const PeoplePickerPage.forCall({
    super.key,
    required this.inCall,
    required this.room,
    required Future<void> Function(List<int> userIds) this.onInvite,
    this.createsGroup = false,
  }) : conversation = null;

  final Conversation? conversation;
  final Set<int> inCall;
  final int room;
  final Future<void> Function(List<int> userIds)? onInvite;
  final bool createsGroup;

  @override
  State<PeoplePickerPage> createState() => _PeoplePickerPageState();
}

class _PeoplePickerPageState extends State<PeoplePickerPage> {
  final _title = TextEditingController();
  final _selected = <int, UserSummary>{};
  String _query = '';
  Timer? _debounce;
  List<UserSummary>? _remote;
  bool _saving = false;

  bool get _forCall => widget.onInvite != null;
  bool get _creating => widget.conversation == null && !_forCall;
  late final Set<int> _existing = {
    for (final m in widget.conversation?.members ?? const <Member>[]) m.userId,
    ...widget.inCall,
  };

  /// People who can still be picked.
  int get _room => _forCall ? widget.room : kMaxGroupMembers - (_creating ? 1 : _existing.length);
  int get _minimum => _creating ? 2 : 1;

  @override
  void dispose() {
    _title.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      if (!mounted) return;
      setState(() {
        _query = value.trim();
        _remote = null;
      });
      if (_query.isEmpty) return;
      // The directory is already loaded; the search endpoint also finds
      // people who signed up after it was fetched.
      try {
        final found = await context.read<ChatStore>().searchUsers(_query);
        if (mounted && value.trim() == _query) setState(() => _remote = found);
      } catch (_) {
        // Local results are enough.
      }
    });
  }

  void _toggle(UserSummary u) {
    setState(() {
      if (_selected.remove(u.id) != null) return;
      if (_selected.length >= _room) {
        AppSnack.show(
          context,
          _forCall ? 'Chỉ thêm được $_room người nữa vào cuộc gọi.' : 'Nhóm có tối đa $kMaxGroupMembers người.',
        );
        return;
      }
      _selected[u.id] = u;
    });
  }

  Future<void> _submit() async {
    final store = context.read<ChatStore>();
    final navigator = Navigator.of(context);
    setState(() => _saving = true);
    try {
      final ids = _selected.keys.toList();
      if (_forCall) {
        await widget.onInvite!(ids);
        navigator.pop();
        return;
      }
      final conv = _creating
          ? await store.createGroup(title: _title.text, memberIds: ids)
          : await store.addMembers(widget.conversation!.id, ids);
      navigator.pop(conv);
    } catch (e) {
      if (!mounted) return;
      AppSnack.error(context, e);
      setState(() => _saving = false);
    }
  }

  List<UserSummary> _candidates(ChatStore store) {
    final q = _query.toLowerCase();
    final byId = <int, UserSummary>{};
    for (final u in store.users) {
      if (q.isEmpty || u.displayName.toLowerCase().contains(q) || u.username.toLowerCase().contains(q)) {
        byId[u.id] = u;
      }
    }
    for (final u in _remote ?? const <UserSummary>[]) {
      byId.putIfAbsent(u.id, () => u);
    }
    byId.remove(store.meId);
    final list = byId.values.toList()
      ..sort((a, b) {
        final oa = store.isOnline(a.id), ob = store.isOnline(b.id);
        if (oa != ob) return oa ? -1 : 1;
        return a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
      });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<ChatStore>();
    final c = context.colors;
    final people = _candidates(store);
    final n = _selected.length;
    final enough = n >= _minimum;

    Widget list;
    if (store.loadingUsers && store.users.isEmpty) {
      list = const SkeletonList(avatarSize: 48, rowHeight: 64);
    } else if (store.usersError != null && store.users.isEmpty) {
      list = ErrorState(message: store.usersError, onRetry: store.loadUsers);
    } else if (people.isEmpty) {
      list = EmptyState(
        icon: Icons.person_search_rounded,
        title: _query.isEmpty ? 'Chưa có ai khác' : 'Không tìm thấy "$_query"',
        message: _query.isEmpty ? null : 'Thử tìm bằng tên hiển thị hoặc tên đăng nhập.',
      );
    } else {
      list = ListView.builder(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        itemCount: people.length,
        itemBuilder: (context, i) {
          final u = people[i];
          final locked = _existing.contains(u.id);
          final checked = locked || _selected.containsKey(u.id);
          final online = store.isOnline(u.id);
          return Semantics(
            checked: checked,
            enabled: !locked,
            child: UserTile(
              avatar: AppAvatar(
                name: u.displayName,
                url: u.avatarUrl,
                size: 48,
                online: online,
                ringColor: c.bg,
                onImageError: store.avatarFailed,
              ),
              name: u.displayName,
              status: locked ? (_forCall ? 'Đang trong cuộc gọi' : 'Đã ở trong nhóm') : '@${u.username}',
              onTap: locked || _saving ? null : () => _toggle(u),
              trailing: Padding(
                padding: const EdgeInsets.only(right: AppSpacing.md),
                child: _RoundCheck(checked: checked, locked: locked),
              ),
            ),
          );
        },
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(_creating ? 'Nhóm mới' : (_forCall ? 'Thêm vào cuộc gọi' : 'Thêm người'))),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_creating)
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.md, AppSpacing.screen, 0),
              child: AppTextField(
                controller: _title,
                hint: 'Tên nhóm (không bắt buộc)',
                icon: Icons.groups_outlined,
                maxLength: 150,
                enabled: !_saving,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
              ),
            ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _selected.isEmpty
                ? const SizedBox(width: double.infinity)
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.md, AppSpacing.screen, 0),
                    child: Row(
                      children: [
                        for (final u in _selected.values) ...[
                          InputChip(
                            avatar: AppAvatar(name: u.displayName, url: u.avatarUrl, size: 24),
                            label: Text(shortName(u.displayName), style: AppText.bodySmall),
                            onDeleted: _saving ? null : () => _toggle(u),
                            deleteButtonTooltipMessage: 'Bỏ chọn ${u.displayName}',
                            backgroundColor: c.primarySoft,
                            side: BorderSide.none,
                            shape: const StadiumBorder(),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                        ],
                      ],
                    ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.md, AppSpacing.screen, AppSpacing.xs),
            child: AppSearchField(hint: 'Tìm người', onChanged: _onSearch),
          ),
          if (_forCall && widget.createsGroup)
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, 0),
              child: Text(
                'Thêm người sẽ tạo một nhóm chat mới với mọi người trong cuộc gọi.',
                style: AppText.bodySmall.copyWith(color: c.textSecondary),
              ),
            ),
          SectionHeader(_creating
              ? 'Chọn ít nhất 2 người'
              : (_forCall ? 'Thêm tối đa $_room người' : 'Chọn người để thêm')),
          Expanded(child: list),
          DecoratedBox(
            decoration: BoxDecoration(color: c.surface, border: Border(top: BorderSide(color: c.border))),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.md, AppSpacing.screen, AppSpacing.md),
                child: AppButton(
                  label: _creating
                      ? (n > 0 ? 'Tạo nhóm ($n)' : 'Tạo nhóm')
                      : (_forCall ? (n > 0 ? 'Gọi thêm ($n)' : 'Gọi thêm') : (n > 0 ? 'Thêm ($n)' : 'Thêm')),
                  loading: _saving,
                  onPressed: enough ? _submit : null,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundCheck extends StatelessWidget {
  const _RoundCheck({required this.checked, this.locked = false});

  final bool checked;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fill = locked ? c.textMuted : c.primary;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: checked ? fill : Colors.transparent,
        border: Border.all(color: checked ? fill : c.textMuted, width: 2),
      ),
      child: checked ? Icon(Icons.check_rounded, size: 16, color: c.onPrimary) : null,
    );
  }
}
