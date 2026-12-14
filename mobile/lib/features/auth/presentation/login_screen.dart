import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/app_localizations.dart';
import 'auth_providers.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isSubmitting = false;
  String? _errorMessage;
  bool _obscurePassword = true;
  bool _showSlowServerHint = false;
  Timer? _slowHintTimer;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _slowHintTimer?.cancel();
    super.dispose();
  }

  void _beginSubmitting() {
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _showSlowServerHint = false;
    });
    // The free backend can take a while to wake up if it's been idle; only
    // show the "this can take a minute" hint once it's actually running
    // long, so a normal fast request never flashes it.
    _slowHintTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _showSlowServerHint = true);
    });
  }

  void _endSubmitting() {
    _slowHintTimer?.cancel();
    if (mounted) setState(() => _isSubmitting = false);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    _beginSubmitting();
    try {
      await ref
          .read(authControllerProvider.notifier)
          .login(email: _emailController.text.trim(), password: _passwordController.text);
    } catch (e) {
      setState(() => _errorMessage = e.toString());
    } finally {
      _endSubmitting();
    }
  }

  Future<void> _continueAsGuest() async {
    // Already a guest (came here via "Sign in to sync"): just go back.
    if (ref.read(isGuestProvider)) {
      context.canPop() ? context.pop() : context.go('/');
      return;
    }
    _beginSubmitting();
    try {
      await ref.read(authControllerProvider.notifier).continueAsGuest();
    } catch (e) {
      setState(() => _errorMessage = e.toString());
    } finally {
      _endSubmitting();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.account_balance_wallet_rounded, size: 56, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(height: 16),
                  Text(l10n.appTitle, style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
                  const SizedBox(height: 4),
                  Text(
                    l10n.appTagline,
                    style: Theme.of(context).textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  if (ref.watch(isGuestProvider)) ...[
                    const SizedBox(height: 12),
                    Text(
                      l10n.guestSignInHint,
                      key: const Key('guestSignInHint'),
                      style: Theme.of(context).textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: 32),
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: InputDecoration(labelText: l10n.email, prefixIcon: const Icon(Icons.email_outlined)),
                    validator: (value) => (value == null || !value.contains('@')) ? l10n.errorInvalidEmail : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    autofillHints: const [AutofillHints.password],
                    decoration: InputDecoration(
                      labelText: l10n.password,
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(_obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                        onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                      ),
                    ),
                    validator: (value) => (value == null || value.length < 8) ? l10n.errorPasswordTooShort : null,
                    onFieldSubmitted: (_) => _submit(),
                  ),
                  if (_showSlowServerHint && _isSubmitting) ...[
                    const SizedBox(height: 12),
                    Text(
                      l10n.serverWakingUpHint,
                      style: Theme.of(context).textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ],
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 12),
                    Text(_errorMessage!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ],
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: _isSubmitting ? null : _submit,
                    child: _isSubmitting
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Text(l10n.logIn),
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: () => context.push('/register'),
                    child: Text(l10n.dontHaveAccountSignUp),
                  ),
                  TextButton(
                    onPressed: _isSubmitting ? null : _continueAsGuest,
                    child: Text(l10n.continueAsGuest),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
