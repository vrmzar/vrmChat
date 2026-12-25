import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/profile/profile_rules.dart';
import '../../data/auth_repository.dart';
import '../../data/profile_repository.dart';

/// Экран создания профиля: показывается после входа, пока у пользователя нет
/// документа `users/{uid}`. После сохранения роутер сам переведёт на чаты.
class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _usernameFocus = FocusNode();

  bool _busy = false;
  String? _nameError;
  String? _usernameError;
  String? _generalError;

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _usernameFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();

    final name = ProfileRules.normalizeDisplayName(_nameController.text);
    final username = ProfileRules.normalizeUsername(_usernameController.text);
    final nameError = ProfileRules.validateDisplayName(name);
    final usernameError = ProfileRules.validateUsername(username);

    if (nameError != null || usernameError != null) {
      setState(() {
        _nameError = nameError;
        _usernameError = usernameError;
        _generalError = null;
      });
      return;
    }

    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) {
      setState(() => _generalError = 'Сессия истекла. Войдите по ключу заново.');
      return;
    }

    setState(() {
      _busy = true;
      _nameError = null;
      _usernameError = null;
      _generalError = null;
    });

    try {
      await ref.read(profileRepositoryProvider).saveProfile(
            uid: uid,
            displayName: name,
            username: username,
          );
      // При успехе поток профиля обновится, и роутер сам откроет /chats.
    } on UsernameTakenException {
      if (!mounted) return;
      setState(
        () => _usernameError = 'Этот @username уже занят. Придумайте другой.',
      );
    } on ProfileSaveException catch (e) {
      if (!mounted) return;
      setState(() => _generalError = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _generalError = 'Не удалось сохранить профиль. Попробуйте ещё раз.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Профиль'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Как вас будут видеть другие?', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(
                'По @username вас смогут найти, чтобы начать чат. '
                'Имя и username можно будет изменить позже.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _nameController,
                enabled: !_busy,
                textCapitalization: TextCapitalization.sentences,
                maxLength: ProfileRules.maxDisplayNameLength,
                textInputAction: TextInputAction.next,
                onChanged: (_) {
                  if (_nameError != null) {
                    setState(() => _nameError = null);
                  }
                },
                onSubmitted: (_) => _usernameFocus.requestFocus(),
                decoration: InputDecoration(
                  labelText: 'Имя',
                  hintText: 'Например, Стас',
                  errorText: _nameError,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _usernameController,
                focusNode: _usernameFocus,
                enabled: !_busy,
                autocorrect: false,
                enableSuggestions: false,
                textCapitalization: TextCapitalization.none,
                maxLength: ProfileRules.maxUsernameLength,
                textInputAction: TextInputAction.done,
                onChanged: (_) {
                  if (_usernameError != null) {
                    setState(() => _usernameError = null);
                  }
                },
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Username',
                  prefixText: '@',
                  hintText: 'username',
                  helperText:
                      'Латинские буквы, цифры и «_», от ${ProfileRules.minUsernameLength} до ${ProfileRules.maxUsernameLength} символов',
                  errorText: _usernameError,
                  border: const OutlineInputBorder(),
                  counterText: '',
                ),
              ),
              if (_generalError != null) ...[
                const SizedBox(height: 8),
                Text(
                  _generalError!,
                  style: theme.textTheme.bodyMedium?.copyWith(color: colors.error),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy ? null : _submit,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _busy
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Сохранить профиль'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
