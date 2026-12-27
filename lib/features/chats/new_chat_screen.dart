import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/profile/profile_rules.dart';
import '../../data/auth_repository.dart';
import '../../data/chat_repository.dart';
import '../../data/profile_repository.dart';
import '../chat/chat_background.dart';

/// Экран «Новый чат»: поиск пользователя по @username и создание личного чата.
class NewChatScreen extends ConsumerStatefulWidget {
  const NewChatScreen({super.key});

  @override
  ConsumerState<NewChatScreen> createState() => _NewChatScreenState();
}

class _NewChatScreenState extends ConsumerState<NewChatScreen> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  bool _searching = false;
  bool _starting = false;
  String? _fieldError;
  String? _error;
  String? _notFoundUsername;
  bool _isSelf = false;
  UserProfile? _found;

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _resetResults() {
    _found = null;
    _notFoundUsername = null;
    _isSelf = false;
    _error = null;
    _fieldError = null;
  }

  Future<void> _search() async {
    if (_searching || _starting) return;
    FocusScope.of(context).unfocus();

    final username = ProfileRules.normalizeUsername(_controller.text);
    final validationError = ProfileRules.validateUsername(username);
    if (validationError != null) {
      setState(() {
        _resetResults();
        _fieldError = validationError;
      });
      return;
    }

    final myUid = ref.read(authRepositoryProvider).currentUser?.uid;
    setState(() {
      _resetResults();
      _searching = true;
    });

    try {
      final user =
          await ref.read(chatRepositoryProvider).findUserByUsername(username);
      if (!mounted) return;
      if (user == null) {
        setState(() => _notFoundUsername = username);
      } else if (user.uid == myUid) {
        setState(() => _isSelf = true);
      } else {
        setState(() => _found = user);
      }
    } on FirebaseException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.code == 'unavailable' || e.code == 'deadline-exceeded'
            ? 'Нет соединения с интернетом. Попробуйте ещё раз.'
            : 'Не удалось выполнить поиск. Попробуйте ещё раз.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Не удалось выполнить поиск. Попробуйте ещё раз.');
    } finally {
      if (mounted) {
        setState(() => _searching = false);
      }
    }
  }

  Future<void> _startChat() async {
    final other = _found;
    final myUid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (other == null || myUid == null || _starting) return;

    setState(() {
      _starting = true;
      _error = null;
    });

    try {
      final chatId = await ref
          .read(chatRepositoryProvider)
          .openDm(myUid: myUid, otherUid: other.uid);
      if (!mounted) return;
      context.push('/chat/$chatId');
    } on ChatException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Не удалось создать чат. Попробуйте ещё раз.');
    } finally {
      if (mounted) {
        setState(() => _starting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final busy = _searching || _starting;
    final found = _found;

    return ChatBackground(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(backgroundColor: Colors.transparent, title: const Text('Новый чат')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Введите @username пользователя, чтобы найти его и начать личный чат.',
                style: theme.textTheme.bodyLarge,
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _controller,
                focusNode: _focusNode,
                enabled: !busy,
                autocorrect: false,
                enableSuggestions: false,
                textCapitalization: TextCapitalization.none,
                textInputAction: TextInputAction.search,
                onChanged: (_) {
                  if (_fieldError != null || _error != null) {
                    setState(() {
                      _fieldError = null;
                      _error = null;
                    });
                  }
                },
                onSubmitted: (_) => _search(),
                decoration: InputDecoration(
                  labelText: 'Username',
                  prefixText: '@',
                  hintText: 'username',
                  errorText: _fieldError,
                  filled: true,
                  fillColor: colors.surface.withValues(alpha: 0.6),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: colors.primary.withValues(alpha: 0.85),
                      width: 1.5,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: colors.primary, width: 2),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: busy ? null : _search,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _searching
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Найти'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: theme.textTheme.bodyMedium?.copyWith(color: colors.error),
                ),
              ],
              if (_notFoundUsername != null) ...[
                const SizedBox(height: 16),
                Text(
                  'Пользователь @$_notFoundUsername не найден. Проверьте username.',
                  style: theme.textTheme.bodyMedium?.copyWith(color: colors.error),
                ),
              ],
              if (_isSelf) ...[
                const SizedBox(height: 16),
                Text(
                  'Это ваш собственный @username. Введите username собеседника.',
                  style: theme.textTheme.bodyMedium,
                ),
              ],
              if (found != null) ...[
                const SizedBox(height: 20),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 24,
                              child: Text(
                                _initial(found.displayName),
                                style: theme.textTheme.titleMedium,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    found.displayName,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  Text(
                                    '@${found.username}',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: colors.primary,
                                    ),
                                  ),
                                  if (found.status.isNotEmpty)
                                    Text(
                                      found.status,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: colors.onSurfaceVariant,
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _starting ? null : _startChat,
                          icon: _starting
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.chat_bubble_outline),
                          label: const Text('Начать чат'),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      ),
    );
  }

  String _initial(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    return trimmed.characters.first.toUpperCase();
  }
}
