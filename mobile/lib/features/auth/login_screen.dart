import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_failure.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../shared/account_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, required this.sessionEnded});
  final bool sessionEnded;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  bool _hidden = true;
  ApiFailure? _failure;

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _logIn() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _failure = null);
    try {
      await ref.read(sessionProvider.notifier).login(_identifier.text, _password.text);
    } catch (e) {
      if (mounted) setState(() => _failure = ApiFailure.from(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    String? required(String? v) => (v ?? '').trim().isEmpty ? l.requiredField : null;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Gap.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _form,
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(Icons.directions_car_filled_rounded, size: 56, color: AppColors.navy),
                      const SizedBox(height: Gap.m),
                      Text(
                        l.appTitle,
                        textAlign: TextAlign.center,
                        style: context.text.headlineMedium?.copyWith(
                          color: AppColors.navy,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(l.appTagline, textAlign: TextAlign.center, style: context.text.bodyLarge),
                      const SizedBox(height: Gap.xl),
                      const LanguagePicker(),
                      const SizedBox(height: Gap.xl),
                      if (_failure != null || widget.sessionEnded) ...[
                        Notice(
                          tone: Tone.bad,
                          icon: Icons.error_outline_rounded,
                          lines: [_failure?.message(l) ?? l.sessionEnded],
                        ),
                        const SizedBox(height: Gap.l),
                      ],
                      TextFormField(
                        controller: _identifier,
                        validator: required,
                        autocorrect: false,
                        enableSuggestions: false,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.username],
                        decoration: InputDecoration(
                          labelText: l.loginIdentifier,
                          prefixIcon: const Icon(Icons.person_outline_rounded),
                        ),
                      ),
                      const SizedBox(height: Gap.l),
                      TextFormField(
                        controller: _password,
                        validator: required,
                        obscureText: _hidden,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.password],
                        onFieldSubmitted: (_) => _logIn(),
                        decoration: InputDecoration(
                          labelText: l.loginPassword,
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            tooltip: _hidden ? l.showPassword : l.hidePassword,
                            onPressed: () => setState(() => _hidden = !_hidden),
                            icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                          ),
                        ),
                      ),
                      const SizedBox(height: Gap.xl),
                      BusyButton(label: l.loginButton, icon: Icons.login_rounded, onPressed: _logIn),
                      const SizedBox(height: Gap.l),
                      Text(
                        l.loginHelp,
                        textAlign: TextAlign.center,
                        style: context.text.bodyMedium?.copyWith(color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
