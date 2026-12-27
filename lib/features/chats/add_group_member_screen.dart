import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/auth_repository.dart';
import '../../data/chat_repository.dart';
import '../../data/profile_repository.dart';
import '../chat/chat_background.dart';

/// Добавление участника в группу: контакты (люди из личных чатов), которых
/// ещё нет в группе. Доступно только создателю-админу.
class AddGroupMemberScreen extends ConsumerStatefulWidget {
  const AddGroupMemberScreen({super.key, required this.chatId});

  final String chatId;

  @override
  ConsumerState<AddGroupMemberScreen> createState() =>
      _AddGroupMemberScreenState();
}

class _AddGroupMemberScreenState extends ConsumerState<AddGroupMemberScreen> {
  final Set<String> _adding = {};

  Future<void> _add(String memberUid, String name) async {
    if (_adding.contains(memberUid)) return;
    setState(() => _adding.add(memberUid));
    try {
      await ref.read(chatRepositoryProvider).addGroupMember(
            chatId: widget.chatId,
            memberUid: memberUid,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$name добавлен(а) в группу')),
      );
    } on ChatException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _adding.remove(memberUid));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    final chat = ref.watch(chatProvider(widget.chatId)).value;
    final chatsAsync = ref.watch(chatsProvider(uid ?? ''));

    final candidates = <String>[];
    final memberIds = chat?.memberIds ?? const <String>[];
    for (final c in chatsAsync.value ?? const <Chat>[]) {
      if (!c.isDm) continue;
      final other = c.otherMemberId(uid ?? '');
      if (other != uid && !memberIds.contains(other) && !candidates.contains(other)) {
        candidates.add(other);
      }
    }

    return ChatBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('Добавить участника'),
        ),
        body: SafeArea(
          child: candidates.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.person_search_outlined, size: 56, color: colors.primary),
                        const SizedBox(height: 16),
                        Text(
                          'Некого добавить',
                          style: theme.textTheme.titleLarge,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Все ваши контакты уже в группе. Чтобы добавить '
                          'нового человека, сначала начните с ним личный чат по @username.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: candidates.length,
                  itemBuilder: (context, index) {
                    final candidateUid = candidates[index];
                    final profile = ref.watch(profileProvider(candidateUid)).value;
                    final name = profile?.displayName ?? '…';
                    final initial = (name.isEmpty || name == '…')
                        ? '?'
                        : name.characters.first.toUpperCase();
                    final busy = _adding.contains(candidateUid);
                    return ListTile(
                      leading: CircleAvatar(
                        child: Text(initial, style: theme.textTheme.titleMedium),
                      ),
                      title: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
                      trailing: busy
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : IconButton(
                              onPressed: () => _add(candidateUid, name),
                              tooltip: 'Добавить в группу',
                              icon: Icon(Icons.person_add_alt_1_outlined, color: colors.primary),
                            ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
