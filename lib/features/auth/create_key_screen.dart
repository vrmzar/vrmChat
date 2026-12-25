import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/phrase/phrase.dart';
import '../../data/auth_repository.dart';

/// Экран «Придумать ключ» — регистрация нового аккаунта по трём словам.
class CreateKeyScreen extends ConsumerStatefulWidget {
  const CreateKeyScreen({super.key});

  @override
  ConsumerState<CreateKeyScreen> createState() => _CreateKeyScreenState();
}

class _CreateKeyScreenState extends ConsumerState<CreateKeyScreen> {
  final List<TextEditingController> _controllers = List.generate(
    PhraseRules.wordCount,
    (_) => TextEditingController(),
  );
  final List<FocusNode> _focusNodes = List.generate(
    PhraseRules.wordCount,
    (_) => FocusNode(),
  );

  bool _busy = false;
  String? _error;
  int? _errorWordIndex;

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    for (final node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();

    final validation = PhraseRules.validate(
      _controllers.map((c) => c.text).toList(growable: false),
    );
    if (!validation.isValid) {
      setState(() {
        _error = validation.error;
        _errorWordIndex = validation.wordIndex;
      });
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _errorWordIndex = null;
    });

    try {
      await ref
          .read(authRepositoryProvider)
          .registerWithPhrase(validation.words!);
      // При успехе роутер сам перейдёт на экран чатов (он слушает статус входа).
    } on PhraseAlreadyTakenException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Не удалось создать аккаунт. Попробуйте ещё раз.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _clearError() {
    if (_error == null) return;
    setState(() {
      _error = null;
      _errorWordIndex = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final globalError = _errorWordIndex == null ? _error : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Придумать ключ')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Придумайте три слова — это ваш ключ для входа. Email и телефон не нужны.',
                style: theme.textTheme.bodyLarge,
              ),
              const SizedBox(height: 20),
              for (var i = 0; i < PhraseRules.wordCount; i++) ...[
                TextField(
                  controller: _controllers[i],
                  focusNode: _focusNodes[i],
                  enabled: !_busy,
                  autocorrect: false,
                  enableSuggestions: false,
                  textCapitalization: TextCapitalization.none,
                  textInputAction: i == PhraseRules.wordCount - 1
                      ? TextInputAction.done
                      : TextInputAction.next,
                  maxLength: PhraseRules.maxWordLength,
                  onChanged: (_) => _clearError(),
                  onSubmitted: (_) {
                    if (i == PhraseRules.wordCount - 1) {
                      _submit();
                    } else {
                      _focusNodes[i + 1].requestFocus();
                    }
                  },
                  decoration: InputDecoration(
                    labelText: 'Слово ${i + 1}',
                    hintText:
                        'от ${PhraseRules.minWordLength} до ${PhraseRules.maxWordLength} букв',
                    errorText: _errorWordIndex == i ? _error : null,
                    border: const OutlineInputBorder(),
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 12),
              ],
              const _KeyWarningBox(),
              if (globalError != null) ...[
                const SizedBox(height: 12),
                Text(
                  globalError,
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
                    : const Text('Создать ключ'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy ? null : () => context.go('/login'),
                child: const Text('У меня уже есть ключ → Войти'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Предупреждение о том, что фраза — единственный ключ к аккаунту.
class _KeyWarningBox extends StatelessWidget {
  const _KeyWarningBox();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.errorContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, color: colors.onErrorContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Эти три слова — единственный ключ к аккаунту. Запишите их в надёжное '
              'место: если забыть фразу, восстановить доступ не получится. '
              'Не используйте очевидные сочетания вроде «привет любовь москва».',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onErrorContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
