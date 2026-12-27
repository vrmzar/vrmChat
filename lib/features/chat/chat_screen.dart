import 'dart:collection';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/chat/chat_rules.dart';
import '../../core/chat/chat_time.dart';
import '../../core/widgets/glass.dart';
import '../../data/auth_repository.dart';
import '../../data/chat_repository.dart';
import '../../data/profile_repository.dart';
import 'chat_background.dart';

/// Экран чата: сообщения в реальном времени, подгрузка старых при прокрутке
/// вверх, разделители дат и поле ввода.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.chatId});

  final String chatId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  final _scrollController = ScrollController();

  /// Все когда-либо показанные сообщения (по id) — чтобы не терять старые,
  /// когда окно последних 30 сдвигается от новых сообщений.
  final LinkedHashMap<String, Message> _known = LinkedHashMap();

  /// Id сообщений, которые сейчас приходят из «живого» окна последних 30.
  final Set<String> _liveIds = {};

  bool _loadingOlder = false;
  bool _hasMoreOlder = true;
  Message? _replyTo;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _markRead());
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    // Список перевёрнут: «верх» (старые сообщения) — у maxScrollExtent.
    if (position.pixels >= position.maxScrollExtent - 250) {
      _loadOlder();
    }
  }

  void _markRead() {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return;
    ref
        .read(chatRepositoryProvider)
        .markChatRead(uid: uid, chatId: widget.chatId)
        .catchError((Object _) {});
  }

  Future<void> _loadOlder() async {
    if (_loadingOlder || !_hasMoreOlder) return;

    DateTime? oldest;
    for (final message in _known.values) {
      final sentAt = message.sentAt;
      if (sentAt == null) continue;
      if (oldest == null || sentAt.isBefore(oldest)) oldest = sentAt;
    }
    if (oldest == null) return;

    setState(() => _loadingOlder = true);
    try {
      final page = await ref.read(chatRepositoryProvider).fetchOlderMessages(
            widget.chatId,
            before: oldest,
          );
      if (!mounted) return;
      setState(() {
        for (final message in page) {
          _known.putIfAbsent(message.id, () => message);
        }
        _hasMoreOlder = page.length >= ChatRules.messagesPageSize;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось загрузить старые сообщения.')),
      );
      setState(() => _hasMoreOlder = false);
    } finally {
      if (mounted) setState(() => _loadingOlder = false);
    }
  }

  void _startReply(Message message) {
    setState(() => _replyTo = message);
    _focusNode.requestFocus();
  }

  /// Меню по долгому нажатию на сообщение: «Ответить» и (для своих) «Удалить».
  Future<void> _showMessageActions(Message message) async {
    final myUid = ref.read(authRepositoryProvider).currentUser?.uid;
    final isMine = message.senderId == myUid;
    final theme = Theme.of(context);
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text(
                message.text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.reply_rounded),
              title: const Text('Ответить'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _startReply(message);
              },
            ),
            if (isMine)
              ListTile(
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: theme.colorScheme.error,
                ),
                title: Text(
                  'Удалить',
                  style: TextStyle(color: theme.colorScheme.error),
                ),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _deleteMessage(message);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteMessage(Message message) async {
    final error = await ref.read(chatRepositoryProvider).deleteMessage(
          chatId: widget.chatId,
          messageId: message.id,
        );
    if (!mounted) return;
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
    } else {
      // Убираем из локального списка сразу, не дожидаясь перезахода в чат.
      setState(() {
        _known.remove(message.id);
        _liveIds.remove(message.id);
        if (_replyTo?.id == message.id) _replyTo = null;
      });
    }
  }

  /// Сообщение выпало из живого окна: если оно удалено (его нет в базе) —
  /// убираем из списка; если просто сдвинулось от новых — оставляем.
  Future<void> _verifyDropped(String messageId) async {
    final exists = await ref
        .read(chatRepositoryProvider)
        .messageExists(widget.chatId, messageId);
    if (!mounted || exists) return;
    setState(() {
      _known.remove(messageId);
      if (_replyTo?.id == messageId) _replyTo = null;
    });
  }

  Future<void> _send() async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return;

    final text = _controller.text.trim();
    if (text.isEmpty) return;

    final replyToId = _replyTo?.id;
    // Поле очищаем сразу: сообщение появится в списке локально («отправляется…»),
    // а после подтверждения сервером получит настоящее время.
    _controller.clear();
    if (_replyTo != null) setState(() => _replyTo = null);
    final error = await ref.read(chatRepositoryProvider).sendMessage(
          chatId: widget.chatId,
          senderId: uid,
          text: text,
          replyToId: replyToId,
        );
    if (error != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error)),
      );
    }
  }

  /// Порядок для отображения (сверху вниз в `ListView(reverse: true)` —
  /// снизу вверх по индексу): новые первыми, ещё не подтверждённые — в самом начале.
  List<Message> _orderedMessages() {
    final pending = <Message>[];
    final dated = <Message>[];
    for (final message in _known.values) {
      if (message.isPending || message.sentAt == null) {
        pending.add(message);
      } else {
        dated.add(message);
      }
    }
    dated.sort((a, b) => b.sentAt!.compareTo(a.sentAt!));
    return <Message>[...pending.reversed, ...dated];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final myUid = ref.watch(authRepositoryProvider).currentUser?.uid;
    final chat = ref.watch(chatProvider(widget.chatId)).value;
    final isGroup = chat?.isGroup ?? false;
    final otherUid =
        (chat == null || myUid == null) ? null : chat.otherMemberId(myUid);
    final other =
        (isGroup || otherUid == null)
            ? null
            : ref.watch(profileProvider(otherUid)).value;
    final messagesAsync = ref.watch(messagesProvider(widget.chatId));

    final live = messagesAsync.value ?? const <Message>[];
    final liveIds = <String>{};
    for (final message in live) {
      _known[message.id] = message;
      liveIds.add(message.id);
    }

    // Имена отправителей для группового чата (для подписей и цитат).
    final senderNames = <String, String>{};
    if (isGroup) {
      final senderIds = <String>{
        for (final m in _known.values)
          if (m.senderId.isNotEmpty && m.senderId != myUid) m.senderId,
      };
      for (final id in senderIds) {
        final profile = ref.watch(profileProvider(id)).value;
        senderNames[id] = profile?.displayName ?? 'Участник';
      }
    }
    String? authorOf(Message? message) {
      if (message == null) return null;
      if (message.senderId == myUid) return 'Вы';
      if (isGroup) return senderNames[message.senderId] ?? 'Участник';
      return other?.displayName ?? 'Собеседник';
    }
    final dropped = _liveIds.difference(liveIds);
    _liveIds
      ..clear()
      ..addAll(liveIds);
    if (dropped.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final id in dropped) {
          _verifyDropped(id);
        }
      });
    }

    // Пока экран открыт, каждое обновление списка сообщений отмечает чат прочитанным.
    ref.listen<AsyncValue<List<Message>>>(
      messagesProvider(widget.chatId),
      (previous, next) {
        if (next.hasValue) _markRead();
      },
    );

    return ChatBackground(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: chat != null && isGroup
            ? InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => context.push('/group/${chat.id}'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        chat.groupTitle.isEmpty ? 'Группа' : chat.groupTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        ChatRules.membersLabel(chat.memberIds.length),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : other == null
            ? const Text('Чат')
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(other.displayName, style: theme.textTheme.titleMedium),
                  Text(
                    other.status.isNotEmpty
                        ? other.status
                        : '@${other.username}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontStyle: other.status.isNotEmpty
                          ? FontStyle.italic
                          : FontStyle.normal,
                    ),
                  ),
                ],
              ),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: messagesAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, stackTrace) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Не удалось загрузить сообщения. Проверьте подключение к интернету.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(color: colors.error),
                    ),
                  ),
                ),
                data: (_) {
                  final messages = _orderedMessages();
                  if (messages.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.chat_bubble_outline,
                              size: 56,
                              color: colors.primary,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Сообщений пока нет',
                              style: theme.textTheme.titleLarge,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Напишите первое сообщение.',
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

                  final now = DateTime.now();
                  return ListView.builder(
                    controller: _scrollController,
                    reverse: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    // +1 — индикатор подгрузки старых сообщений в самом «верху».
                    itemCount: messages.length + 1,
                    itemBuilder: (context, index) {
                      if (index == messages.length) {
                        return _OlderLoader(
                          loading: _loadingOlder,
                          hasMore: _hasMoreOlder,
                        );
                      }

                      final message = messages[index];
                      final older = index + 1 < messages.length
                          ? messages[index + 1]
                          : null;
                      final messageTime = message.sentAt ?? now;
                      final olderTime = older?.sentAt ?? now;
                      final showDateSeparator = older == null ||
                          !isSameDay(messageTime, olderTime);

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (showDateSeparator)
                            _DateSeparator(
                              label: formatDateSeparator(
                                message.sentAt,
                                now: now,
                              ),
                            ),
                          _MessageBubble(
                            message: message,
                            isMine: message.senderId == myUid,
                            senderName: isGroup && message.senderId != myUid
                                ? (senderNames[message.senderId] ?? 'Участник')
                                : null,
                            replyTo: message.replyToId == null
                                ? null
                                : _known[message.replyToId],
                            replyAuthor: message.replyToId == null
                                ? null
                                : authorOf(_known[message.replyToId]),
                            onLongPress: () => _showMessageActions(message),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
            _Composer(
              controller: _controller,
              focusNode: _focusNode,
              onSend: _send,
              replyTo: _replyTo,
              replyAuthor: _replyTo == null
                  ? null
                  : (_replyTo!.senderId == myUid
                      ? 'Вы'
                      : (other?.displayName ?? 'Собеседник')),
              onCancelReply: () => setState(() => _replyTo = null),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

/// Индикатор вверху списка: идёт подгрузка старых сообщений / они закончились.
class _OlderLoader extends StatelessWidget {
  const _OlderLoader({required this.loading, required this.hasMore});

  final bool loading;
  final bool hasMore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: SizedBox(
            height: 22,
            width: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (!hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: Text(
            'Начало переписки',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    return const SizedBox(height: 8);
  }
}

/// Подпись-разделитель дня («Сегодня», «Вчера», «25 декабря»).
class _DateSeparator extends StatelessWidget {
  const _DateSeparator({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: GlassContainer(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          borderRadius: 12,
          blur: 16,
          shadow: false,
          opacity: Theme.of(context).brightness == Brightness.dark ? 0.45 : 0.65,
          child: Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

/// Пузырь сообщения: свои — справа и цветные, чужие — слева.
class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.isMine,
    required this.replyTo,
    required this.replyAuthor,
    required this.onLongPress,
    this.senderName,
  });

  final Message message;
  final bool isMine;
  final String? senderName;
  final Message? replyTo;
  final String? replyAuthor;
  final VoidCallback onLongPress;

  static const _senderPaletteDark = <Color>[
    Color(0xFFFFB74D),
    Color(0xFF4DD0E1),
    Color(0xFF81C784),
    Color(0xFFF06292),
    Color(0xFFBA68C8),
    Color(0xFF64B5F6),
    Color(0xFFFFD54F),
  ];
  static const _senderPaletteLight = <Color>[
    Color(0xFFE65100),
    Color(0xFF00695C),
    Color(0xFF1565C0),
    Color(0xFFAD1457),
    Color(0xFF6A1B9A),
    Color(0xFF2E7D32),
    Color(0xFF8D6E63),
  ];

  Color _senderColor(bool dark) {
    final palette = dark ? _senderPaletteDark : _senderPaletteLight;
    final hash = message.senderId.codeUnits.fold<int>(0, (a, b) => a + b);
    return palette[hash % palette.length];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final dark = theme.brightness == Brightness.dark;
    // «Свои» сообщения — в тёплой янтарной гамме под оранжевый фон,
    // «чужие» — нейтрально-серые.
    final background = isMine
        ? (dark
            ? const Color(0xFF5A3410).withValues(alpha: 0.82)
            : const Color(0xFFFFD79C).withValues(alpha: 0.88))
        : colors.surfaceContainerHighest
            .withValues(alpha: dark ? 0.80 : 0.86);
    final foreground = isMine
        ? (dark ? const Color(0xFFFFEBD2) : const Color(0xFF3A2400))
        : colors.onSurface;
    final pending = message.isPending || message.sentAt == null;
    final metaText =
        pending ? 'отправляется…' : formatChatTime(message.sentAt);

    return GestureDetector(
      onLongPress: onLongPress,
      child: Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (senderName != null && !isMine) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    senderName!,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: _senderColor(dark),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
            if (message.replyToId != null) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: foreground.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border(
                    left: BorderSide(
                      color: foreground.withValues(alpha: 0.5),
                      width: 3,
                    ),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      replyTo == null
                          ? 'Сообщение недоступно'
                          : (replyAuthor ?? ''),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: foreground.withValues(alpha: 0.8),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (replyTo != null)
                      Text(
                        replyTo!.text,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: foreground.withValues(alpha: 0.8),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            Text(
              message.text,
              style: theme.textTheme.bodyLarge?.copyWith(color: foreground),
            ),
            const SizedBox(height: 2),
            Text(
              metaText,
              style: theme.textTheme.bodySmall?.copyWith(
                color: foreground.withValues(alpha: 0.65),
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

/// Поле ввода и кнопка отправки.
class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.focusNode,
    required this.onSend,
    required this.replyTo,
    required this.replyAuthor,
    required this.onCancelReply,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSend;
  final Message? replyTo;
  final String? replyAuthor;
  final VoidCallback onCancelReply;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    // Кнопка отправки — янтарный акцент, по мотивам «своих» пузырей.
    final ownBg = dark ? const Color(0xFFE58A1F) : const Color(0xFFFFC266);
    final ownFg = dark ? const Color(0xFF2A1600) : const Color(0xFF3A2400);

    return GlassContainer(
      radius: const BorderRadius.vertical(top: Radius.circular(22)),
      blur: 28,
      shadow: false,
      padding: EdgeInsets.zero,
      border: Border(
        top: BorderSide(
          color: Colors.white.withValues(alpha: dark ? 0.12 : 0.7),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
          child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (replyTo != null)
            _ReplyPreview(
              message: replyTo!,
              author: replyAuthor ?? '',
              onCancel: onCancelReply,
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  minLines: 1,
                  maxLines: 6,
                  maxLength: ChatRules.maxMessageLength,
                  keyboardType: TextInputType.multiline,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: 'Сообщение…',
                    counterText: '',
                    filled: true,
                    fillColor: colors.surfaceContainerHighest.withValues(alpha: 0.55),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filled(
                onPressed: onSend,
                tooltip: 'Отправить',
                style: IconButton.styleFrom(
                  backgroundColor: ownBg,
                  foregroundColor: ownFg,
                  fixedSize: const Size(48, 48),
                  padding: EdgeInsets.zero,
                ),
                icon: const Icon(Icons.send_rounded),
              ),
            ],
          ),
        ],
      ),
        ),
      ),
    );
  }
}

/// Превью ответа над полем ввода.
class _ReplyPreview extends StatelessWidget {
  const _ReplyPreview({
    required this.message,
    required this.author,
    required this.onCancel,
  });

  final Message message;
  final String author;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Ответ: $author',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  message.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onCancel,
            tooltip: 'Отменить ответ',
            icon: const Icon(Icons.close_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}
