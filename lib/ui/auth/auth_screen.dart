import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/auth_repo.dart';
import '../../data/providers.dart';
import '../../l10n/strings.dart';
import '../common.dart';
import '../widgets/lang_toggle.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});
  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pw = TextEditingController();
  bool _signUp = false;
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final repo = ref.read(authRepoProvider);
    try {
      if (_signUp) {
        await repo.signUp(_email.text, _pw.text, name: _name.text);
      } else {
        await repo.signIn(_email.text, _pw.text);
      }
    } catch (e) {
      setState(() => _error = context.t(authErrorKey(e)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    if (_email.text.trim().isEmpty) {
      setState(() => _error = context.t('errInvalidEmail'));
      return;
    }
    try {
      await ref.read(authRepoProvider).sendReset(_email.text);
      if (mounted) snack(context, context.t('resetSent'));
    } catch (e) {
      if (mounted) setState(() => _error = context.t(authErrorKey(e)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(actions: const [LangToggle()]),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.foundation_rounded, size: 72, color: scheme.primary),
                  const SizedBox(height: 8),
                  Text(context.t('appName'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold, color: scheme.primary)),
                  Text(context.t('tagline'), textAlign: TextAlign.center),
                  const SizedBox(height: 28),
                  if (_signUp) ...[
                    TextFormField(
                        controller: _name,
                        decoration:
                            InputDecoration(labelText: context.t('name'))),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    key: const Key('email'),
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(labelText: context.t('email')),
                    validator: (v) => v == null || !v.contains('@')
                        ? context.t('errInvalidEmail')
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const Key('password'),
                    controller: _pw,
                    obscureText: true,
                    textDirection: TextDirection.ltr,
                    decoration:
                        InputDecoration(labelText: context.t('password')),
                    validator: (v) => v == null || v.length < 6
                        ? context.t('errWeakPassword')
                        : null,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: TextStyle(color: scheme.error)),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(context.t(_signUp ? 'signUp' : 'signIn')),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      _signUp = !_signUp;
                      _error = null;
                    }),
                    child: Text(context.t(_signUp ? 'haveAccount' : 'noAccount')),
                  ),
                  if (!_signUp)
                    TextButton(
                        onPressed: _reset, child: Text(context.t('forgot'))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
