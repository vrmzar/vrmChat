import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/chat/chat_rules.dart';
import '../../data/auth_repository.dart';
import '../../data/chat_repository.dart';
import '../../data/profile_repository.dart';
import '../chat/chat_background.dart';

/// Создание группы: название + выбор контактов (люди, с кем уже есть личные чаты).
class NewGroupScreen extends ConsumerStatefulWidget {
  const NewGroupScreen({super.key});

  @override
  ConsumerState<NewGroupScreen> createState() => _NewGroupScreenState();
}

class _NewGroupScreenState extends ConsumerState<NewGroupScreen> {
  final _titleController = TextEditingController();
  final Set<String> _selected = {};

  bool _busy = false;
  String? _titleError;
  String? _generalError;

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _create(String uid) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();

    final title = ChatRules.normalizeGroupTitle(_titleController.text);
    final titleError = ChatRules.validateGroupTitle(title);
    if (titleError != null) {
      setState(() {
        _titleError = titleError;
        _generalError = null;
      });
      return;
    }
    if (_selected.isEmpty) {
      setState(() {
        _titleError = null;
        _generalError = 'Выберите хотя бы одного участника.';
      });
      return;
    }

    setState(() {
      _busy = true;
      _titleError = null;
      _generalError = null;
    });

    try {
      final chatId = await ref.read(chatRepositoryProvider).createGroup(
            myUid: uid,
            title: title,
            memberIds: _selected.toList(),
          );
      if (!mounted) return;
      context.pushReplacement('/chat/$chatId');
    } on ChatException catch (e) {
      if (!mounted) return;
      setState(() => _generalError = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _generalError = 'Не удалось создать группу. Попробуйте ещё раз.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    final chatsAsync = ref.watch(chatsProvider(uid ?? ''));

    // Контакты = собеседники из личных чатов (без групп и без себя).
    final contacts = <String>[];
    for (final chat in chatsAsync.value ?? const <Chat>[]) {
      if (!chat.isDm) continue;
      final other = chat.otherMemberId(uid ?? '');
      if (other != uid && !contacts.contains(other)) contacts.add(other);
    }

    return ChatBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('Новая группа'),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
                child: TextField(
                  controller: _titleController,
                  enabled: !_busy,
                  maxLength: ChatRules.maxGroupTitleLength,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) {
                    if (_titleError != null) {
                      setState(() => _titleError = null);
                    }
                  },
                  decoration: InputDecoration(
                    labelText: 'Название группы',
                    hintText: 'Например, «Наша банда»',
                    errorText: _titleError,
                    border: const OutlineInputBorder(),
                    counterText: '',
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Выберите участников из контактов:',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: contacts.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.group_add_outlined,
                                size: 56,
                                color: colors.primary,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Пока некого добавить',
                                style: theme.textTheme.titleLarge,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Сначала начните личный чат с человеком по @username — '
                                'он появится в контактах.',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 16),
                              FilledButton.icon(
                                onPressed: () => context.push('/new-chat'),
                                icon: const Icon(Icons.person_search_outlined),
                                label: const Text('Найти по @username'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 12),
                        itemCount: contacts.length,
                        itemBuilder: (context, index) {
                          final contactUid = contacts[index];
                          final profile =
                              ref.watch(profileProvider(contactUid)).value;
                          final name = profile?.displayName ?? '…';
                          final initial = (name.isEmpty || name == '…')
                              ? '?'
                              : name.characters.first.toUpperCase();
                          final checked = _selected.contains(contactUid);
                          return CheckboxListTile(
                            value: checked,
                            enabled: !_busy,
                            onChanged: (value) {
                              setState(() {
                                if (value == true) {
                                  _selected.add(contactUid);
                                } else {
                                  _selected.remove(contactUid);
                                }
                                _generalError = null;
                              });
                            },
                            secondary: CircleAvatar(
                              child: Text(
                                initial,
                                style: theme.textTheme.titleMedium,
                              ),
                            ),
                            title: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              profile == null ? '' : '@${profile.username}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            controlAffinity: ListTileControlAffinity.trailing,
                          );
                        },
                      ),
              ),
              if (_generalError != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                  child: Text(
                    _generalError!,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: colors.error),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: (_busy || uid == null) ? null : () => _create(uid),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    icon: _busy
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.group_add_outlined),
                    label: Text(
                      _selected.isEmpty
                          ? 'Создать группу'
                          : 'Создать группу (${_selected.length})',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
