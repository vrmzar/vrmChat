import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/chat/chat_rules.dart';
import '../../core/chat/chat_time.dart';
import '../../data/auth_repository.dart';
import '../../data/chat_repository.dart';
import '../../data/profile_repository.dart';
import '../chat/chat_background.dart';

/// Экран чатов: realtime-список личных чатов пользователя.
class ChatsScreen extends ConsumerWidget {
  const ChatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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

          return ListView.separated(
            padding: const EdgeInsets.only(bottom: 96),
            itemCount: chats.length,
            separatorBuilder: (context, index) => const SizedBox(height: 4),
            itemBuilder: (context, index) =>
                _ChatTile(chat: chats[index], myUid: uid),
          );
        },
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
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: unread ? colors.onSurface : colors.onSurfaceVariant,
          fontWeight: unread ? FontWeight.w600 : null,
          fontStyle: hasMessages ? null : FontStyle.italic,
        ),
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
