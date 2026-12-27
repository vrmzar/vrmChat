import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/chat/chat_rules.dart';
import '../../core/chat/chat_time.dart';
import '../../data/auth_repository.dart';
import '../../data/chat_repository.dart';
import '../../data/draft_store.dart';
import '../../data/profile_repository.dart';
import '../chat/chat_background.dart';

enum _ChatFilter { all, unread, groups }

/// Экран чатов: realtime-список личных чатов и групп, локальный поиск и фильтры.
class ChatsScreen extends ConsumerStatefulWidget {
  const ChatsScreen({super.key});

  @override
  ConsumerState<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends ConsumerState<ChatsScreen> {
  final _searchController = TextEditingController();
  _ChatFilter _filter = _ChatFilter.all;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;

    if (uid == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final chatsAsync = ref.watch(chatsProvider(uid));
    final profile = ref.watch(profileProvider(uid)).value;

    return ChatBackground(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => context.push('/profile-edit'),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('vrmChat'),
                if (profile != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '@${profile.username}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.edit_outlined,
                        size: 12,
                        color: colors.onSurfaceVariant,
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Выйти',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
          ),
        ],
      ),
      body: chatsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Не удалось загрузить чаты. Проверьте подключение к интернету.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(color: colors.error),
            ),
          ),
        ),
        data: (chats) {
          if (chats.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.forum_outlined, size: 56, color: colors.primary),
                    const SizedBox(height: 16),
                    Text(
                      'Пока нет чатов',
                      style: theme.textTheme.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Откройте вкладку «Контакты», чтобы найти собеседника '
                      'по @username и начать переписку.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          // Заголовок и признак непрочитанного для локального поиска/фильтра.
          String titleOf(Chat chat) {
            if (chat.isGroup) {
              return chat.groupTitle.isEmpty ? 'Группа' : chat.groupTitle;
            }
            final otherUid = chat.otherMemberId(uid);
            return ref.watch(profileProvider(otherUid)).value?.displayName ??
                '…';
          }

          bool isUnread(Chat chat) {
            final meta =
                ref.watch(chatMetaProvider((uid: uid, chatId: chat.id))).value;
            return ChatRules.hasUnread(
              myUid: uid,
              lastMessageSenderId: chat.lastMessageSenderId,
              lastMessageSentAt: chat.lastMessageSentAt,
              lastReadAt: meta?.lastReadAt,
            );
          }

          final query = _query.trim().toLowerCase();
          final visible = chats.where((chat) {
            if (_filter == _ChatFilter.groups && !chat.isGroup) return false;
            if (_filter == _ChatFilter.unread && !isUnread(chat)) return false;
            if (query.isEmpty) return true;
            final title = titleOf(chat).toLowerCase();
            final last = (chat.lastMessageText ?? '').toLowerCase();
            return title.contains(query) || last.contains(query);
          }).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _query = value),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Поиск по чатам',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Очистить',
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                          ),
                    filled: true,
                    fillColor: colors.surfaceContainerHighest
                        .withValues(alpha: 0.55),
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: [
                    _FilterChip(
                      label: 'Все',
                      selected: _filter == _ChatFilter.all,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _filter = _ChatFilter.all);
                      },
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'Непрочитанные',
                      selected: _filter == _ChatFilter.unread,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _filter = _ChatFilter.unread);
                      },
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'Группы',
                      selected: _filter == _ChatFilter.groups,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _filter = _ChatFilter.groups);
                      },
                    ),
                  ],
                ),
              ),
              Expanded(
                child: visible.isEmpty
                    ? Center(
                        child: Text(
                          'Ничего не найдено',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.only(bottom: 96),
                        itemCount: visible.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(height: 4),
                        itemBuilder: (context, index) =>
                            _ChatTile(chat: visible[index], myUid: uid),
                      ),
              ),
            ],
          );
        },
      ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: selected
          ? colors.primary.withValues(alpha: 0.22)
          : colors.surfaceContainerHighest.withValues(alpha: 0.45),
      shape: StadiumBorder(
        side: BorderSide(
          color: selected
              ? colors.primary.withValues(alpha: 0.7)
              : colors.outlineVariant.withValues(alpha: 0.4),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: selected ? colors.primary : colors.onSurfaceVariant,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

/// Детерминированный цвет аватара по uid/chatId: 6 приглушённых оттенков,
/// не ярче янтарного акцента.
Color _avatarColor(String seed, bool dark) {
  const light = <Color>[
    Color(0xFFB26A00),
    Color(0xFF00796B),
    Color(0xFF1565C0),
    Color(0xFFAD1457),
    Color(0xFF6A1B9A),
    Color(0xFF2E7D32),
  ];
  const darkPalette = <Color>[
    Color(0xFFC77C1A),
    Color(0xFF1F8A7E),
    Color(0xFF3B7DD8),
    Color(0xFFB84277),
    Color(0xFF8E5BC4),
    Color(0xFF4C9A57),
  ];
  final palette = dark ? darkPalette : light;
  final hash = seed.codeUnits.fold<int>(0, (a, b) => (a * 31 + b) & 0x7fffffff);
  return palette[hash % palette.length];
}

/// Строка списка чатов: собеседник, последнее сообщение, время, непрочитанные.
class _ChatTile extends ConsumerWidget {
  const _ChatTile({required this.chat, required this.myUid});

  final Chat chat;
  final String myUid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final isGroup = chat.isGroup;
    final otherUid = chat.otherMemberId(myUid);
    final other = isGroup ? null : ref.watch(profileProvider(otherUid)).value;
    final meta = ref.watch(chatMetaProvider((uid: myUid, chatId: chat.id))).value;

    final unread = ChatRules.hasUnread(
      myUid: myUid,
      lastMessageSenderId: chat.lastMessageSenderId,
      lastMessageSentAt: chat.lastMessageSentAt,
      lastReadAt: meta?.lastReadAt,
    );

    final title = isGroup
        ? (chat.groupTitle.isEmpty ? 'Группа' : chat.groupTitle)
        : (other?.displayName ?? '…');
    final hasMessages = chat.lastMessageText != null;
    var subtitle = hasMessages ? chat.lastMessageText! : 'Нет сообщений';
    if (isGroup && hasMessages && chat.lastMessageSenderId != null) {
      if (chat.lastMessageSenderId == myUid) {
        subtitle = 'Ты: $subtitle';
      } else {
        final sender =
            ref.watch(profileProvider(chat.lastMessageSenderId!)).value;
        if (sender != null) {
          subtitle = '${sender.displayName}: $subtitle';
        }
      }
    }
    final avatarSeed = isGroup ? chat.id : otherUid;
    final avatarBg = _avatarColor(avatarSeed, theme.brightness == Brightness.dark);

    return ListTile(
      onTap: () => context.push('/chat/${chat.id}'),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: theme.brightness == Brightness.dark ? 0.35 : 0.18,
              ),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: CircleAvatar(
          radius: 24,
          backgroundColor: avatarBg,
          foregroundColor: Colors.white,
          child: isGroup
              ? const Icon(Icons.group, size: 26)
              : Text(
                  _initial(title),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
        ),
      ),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      subtitle: ValueListenableBuilder<int>(
        valueListenable: DraftStore.instance.revision,
        builder: (context, _, _) {
          final draft = DraftStore.instance.get(chat.id).trim();
          final hasDraft = draft.isNotEmpty;
          return Text(
            hasDraft ? 'Черновик: $draft' : subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: hasDraft
                  ? colors.primary
                  : (unread ? colors.onSurface : colors.onSurfaceVariant),
              fontWeight: unread || hasDraft ? FontWeight.w600 : null,
              fontStyle: hasMessages || hasDraft ? null : FontStyle.italic,
            ),
          );
        },
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (chat.lastMessageSentAt != null)
            Text(
              formatChatTime(chat.lastMessageSentAt),
              style: theme.textTheme.bodySmall?.copyWith(
                color: unread ? colors.primary : colors.onSurfaceVariant,
                fontWeight: unread ? FontWeight.w600 : null,
              ),
            ),
          if (unread) ...[
            const SizedBox(height: 6),
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: colors.primary,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _initial(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed == '…') return '?';
    return trimmed.characters.first.toUpperCase();
  }
}
