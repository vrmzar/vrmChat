import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/profile/profile_rules.dart';
import '../../data/auth_repository.dart';
import '../../data/profile_repository.dart';

/// Редактирование профиля: имя и @username.
class ProfileEditScreen extends ConsumerStatefulWidget {
  const ProfileEditScreen({super.key});

  @override
  ConsumerState<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends ConsumerState<ProfileEditScreen> {
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _statusController = TextEditingController();

  bool _initialized = false;
  bool _busy = false;
  String? _nameError;
  String? _usernameError;
  String? _statusError;
  String? _generalError;

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _statusController.dispose();
    super.dispose();
  }

  Future<void> _submit(String uid) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();

    final name = ProfileRules.normalizeDisplayName(_nameController.text);
    final username = ProfileRules.normalizeUsername(_usernameController.text);
    final status = ProfileRules.normalizeStatus(_statusController.text);
    final nameError = ProfileRules.validateDisplayName(name);
    final usernameError = ProfileRules.validateUsername(username);
    final statusError = ProfileRules.validateStatus(status);

    if (nameError != null || usernameError != null || statusError != null) {
      setState(() {
        _nameError = nameError;
        _usernameError = usernameError;
        _statusError = statusError;
        _generalError = null;
      });
      return;
    }

    setState(() {
      _busy = true;
      _nameError = null;
      _usernameError = null;
      _statusError = null;
      _generalError = null;
    });

    try {
      await ref.read(profileRepositoryProvider).saveProfile(
            uid: uid,
            displayName: name,
            username: username,
            status: status,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Профиль сохранён')),
      );
      context.pop();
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
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    final profile = uid == null ? null : ref.watch(profileProvider(uid)).value;

    if (!_initialized && profile != null) {
      _initialized = true;
      _nameController.text = profile.displayName;
      _usernameController.text = profile.username;
      _statusController.text = profile.status;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Профиль')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Имя видят собеседники, по @username вас находят. '
                'При смене username старый освобождается и им снова можно занять.',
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
                  if (_nameError != null) setState(() => _nameError = null);
                },
                decoration: InputDecoration(
                  labelText: 'Имя',
                  errorText: _nameError,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _usernameController,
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
                onSubmitted: (_) => uid == null ? null : _submit(uid),
                decoration: InputDecoration(
                  labelText: 'Username',
                  prefixText: '@',
                  helperText:
                      'Латинские буквы, цифры и «_», от ${ProfileRules.minUsernameLength} до ${ProfileRules.maxUsernameLength} символов',
                  errorText: _usernameError,
                  border: const OutlineInputBorder(),
                  counterText: '',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _statusController,
                enabled: !_busy,
                maxLength: ProfileRules.maxStatusLength,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                onChanged: (_) {
                  if (_statusError != null) setState(() => _statusError = null);
                },
                onSubmitted: (_) => uid == null ? null : _submit(uid),
                decoration: InputDecoration(
                  labelText: 'О себе',
                  hintText: 'Короткий статус для собеседников',
                  helperText: 'Необязательно · до ${ProfileRules.maxStatusLength} символов',
                  errorText: _statusError,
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
                onPressed: (_busy || uid == null) ? null : () => _submit(uid),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _busy
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Сохранить'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
