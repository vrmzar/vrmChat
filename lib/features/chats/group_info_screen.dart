import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/chat/chat_rules.dart';
import '../../data/auth_repository.dart';
import '../../data/chat_repository.dart';
import '../../data/profile_repository.dart';
import '../chat/chat_background.dart';

/// Экран «О группе» (по тапу на шапку группового чата, как в Telegram):
/// название, участники, управление (создатель — единственный админ).
class GroupInfoScreen extends ConsumerStatefulWidget {
  const GroupInfoScreen({super.key, required this.chatId});

  final String chatId;

  @override
  ConsumerState<GroupInfoScreen> createState() => _GroupInfoScreenState();
}

class _GroupInfoScreenState extends ConsumerState<GroupInfoScreen> {
  bool _busy = false;

  Future<void> _rename(Chat chat) async {
    final controller = TextEditingController(text: chat.groupTitle);
    final newTitle = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Переименовать группу'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: ChatRules.maxGroupTitleLength,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(counterText: ''),
          onSubmitted: (value) => Navigator.of(dialogContext).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (newTitle == null || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref.read(chatRepositoryProvider).updateGroupTitle(
            chatId: widget.chatId,
            title: newTitle,
          );
    } on ChatException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removeMember(String memberUid, String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Удалить участника?'),
        content: Text('$name больше не будет видеть эту группу и её сообщения.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref.read(chatRepositoryProvider).removeGroupMember(
            chatId: widget.chatId,
            memberUid: memberUid,
          );
    } on ChatException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leave(String myUid) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Выйти из группы?'),
        content: const Text('Группа пропадёт из вашего списка чатов.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Выйти'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref.read(chatRepositoryProvider).leaveGroup(
            chatId: widget.chatId,
            myUid: myUid,
          );
      if (mounted) context.go('/chats');
    } on ChatException catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _deleteGroup() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Удалить группу?'),
        content: const Text(
          'Группа и все её сообщения исчезнут у всех участников. Это необратимо.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref.read(chatRepositoryProvider).deleteGroup(widget.chatId);
      if (mounted) context.go('/chats');
    } on ChatException catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final myUid = ref.watch(authRepositoryProvider).currentUser?.uid;
    final chatAsync = ref.watch(chatProvider(widget.chatId));
    final chat = chatAsync.value;

    if (chat == null || !chat.isGroup) {
      return ChatBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            title: const Text('О группе'),
          ),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    chatAsync.isLoading
                        ? 'Загрузка…'
                        : 'Группа недоступна: вас нет среди участников или она удалена.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => context.go('/chats'),
                    child: const Text('К чатам'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final isAdmin = chat.createdBy == myUid;
    final members = chat.memberIds;
    final title = chat.groupTitle.isEmpty ? 'Группа' : chat.groupTitle;

    return ChatBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('О группе'),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            const SizedBox(height: 8),
            Center(
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: theme.brightness == Brightness.dark ? 0.35 : 0.18,
                      ),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: CircleAvatar(
                  radius: 40,
                  child: Icon(Icons.group, size: 40, color: colors.onPrimaryContainer),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
                if (isAdmin) ...[
                  const SizedBox(width: 4),
                  IconButton(
                    onPressed: _busy ? null : () => _rename(chat),
                    tooltip: 'Переименовать',
                    icon: const Icon(Icons.edit_outlined),
                  ),
                ],
              ],
            ),
            Center(
              child: Text(
                ChatRules.membersLabel(members.length),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
            if (isAdmin)
              Center(
                child: Text(
                  'Вы — создатель и админ группы',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            const SizedBox(height: 20),
            Card(
              margin: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final memberUid in members)
                    _MemberTile(
                      uid: memberUid,
                      myUid: myUid,
                      isAdmin: isAdmin,
                      isCreator: memberUid == chat.createdBy,
                      busy: _busy,
                      onRemove: () {
                        final profile =
                            ref.read(profileProvider(memberUid)).value;
                        _removeMember(
                          memberUid,
                          profile?.displayName ?? 'Участник',
                        );
                      },
                    ),
                  if (isAdmin)
                    ListTile(
                      leading: Icon(Icons.person_add_alt_1_outlined, color: colors.primary),
                      title: Text(
                        'Добавить участника',
                        style: TextStyle(color: colors.primary),
                      ),
                      onTap: _busy
                          ? null
                          : () => context.push('/group/${chat.id}/add-member'),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (isAdmin)
              Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: Icon(Icons.delete_forever_outlined, color: colors.error),
                  title: Text(
                    'Удалить группу',
                    style: TextStyle(color: colors.error),
                  ),
                  subtitle: const Text('Для всех участников, безвозвратно'),
                  onTap: _busy ? null : _deleteGroup,
                ),
              )
            else
              Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: Icon(Icons.logout, color: colors.error),
                  title: Text(
                    'Выйти из группы',
                    style: TextStyle(color: colors.error),
                  ),
                  onTap: _busy || myUid == null ? null : () => _leave(myUid),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MemberTile extends ConsumerWidget {
  const _MemberTile({
    required this.uid,
    required this.myUid,
    required this.isAdmin,
    required this.isCreator,
    required this.busy,
    required this.onRemove,
  });

  final String uid;
  final String? myUid;
  final bool isAdmin;
  final bool isCreator;
  final bool busy;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final profile = ref.watch(profileProvider(uid)).value;
    final name = profile?.displayName ?? '…';
    final initial = (name.isEmpty || name == '…')
        ? '?'
        : name.characters.first.toUpperCase();
    final isMe = uid == myUid;

    return ListTile(
      leading: CircleAvatar(
        child: Text(initial, style: theme.textTheme.titleMedium),
      ),
      title: Row(
        children: [
          Flexible(
            child: Text(
              isMe ? '$name (вы)' : name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (isCreator) ...[
            const SizedBox(width: 6),
            Icon(Icons.star_rounded, size: 16, color: theme.colorScheme.primary),
          ],
        ],
      ),
      subtitle: profile == null
          ? null
          : Text(
              profile.status.isNotEmpty
                  ? '@${profile.username} · ${profile.status}'
                  : '@${profile.username}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
      trailing: isAdmin && !isCreator
          ? IconButton(
              onPressed: busy ? null : onRemove,
              tooltip: 'Удалить из группы',
              icon: const Icon(Icons.person_remove_outlined),
            )
          : null,
    );
  }
}
