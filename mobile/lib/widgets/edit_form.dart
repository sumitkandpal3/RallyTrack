import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_failure.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import 'common.dart';

/// The frame every edit screen shares: validation, saving, errors and closing.
/// A failure keeps everything that was typed.
class EditForm extends ConsumerStatefulWidget {
  const EditForm({
    super.key,
    required this.title,
    required this.onSave,
    required this.builder,
    this.savedMessage,
    this.footer = const [],
    this.actions = const [],
  });

  final String title;
  final Future<void> Function() onSave;
  final List<Widget> Function(BuildContext context) builder;
  final String? savedMessage;
  final List<Widget> footer;
  final List<Widget> actions;

  @override
  ConsumerState<EditForm> createState() => _EditFormState();
}

class _EditFormState extends ConsumerState<EditForm> {
  final _form = GlobalKey<FormState>();
  ApiFailure? _failure;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _failure = null);
    try {
      await widget.onSave();
      if (!mounted) return;
      ref.read(revisionProvider.notifier).bump();
      context.notify(widget.savedMessage ?? context.l.saved);
      Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _failure = ApiFailure.from(e));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title), actions: widget.actions),
    body: Form(
      key: _form,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(Gap.l, Gap.l, Gap.l, Gap.l + MediaQuery.paddingOf(context).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final field in widget.builder(context)) ...[field, const SizedBox(height: Gap.l)],
            if (_failure != null) ...[
              Notice(tone: Tone.bad, icon: Icons.error_outline_rounded, lines: [_failure!.message(context.l)]),
              const SizedBox(height: Gap.l),
            ],
            BusyButton(label: context.l.save, onPressed: _save),
            ...widget.footer,
          ],
        ),
      ),
    ),
  );
}

class PasswordField extends StatefulWidget {
  const PasswordField({super.key, required this.controller, required this.label});
  final TextEditingController controller;
  final String label;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = false;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    obscureText: _hidden,
    autocorrect: false,
    enableSuggestions: false,
    validator: (v) => (v ?? '').length < 8 ? context.l.passwordHelp : null,
    decoration: InputDecoration(
      labelText: widget.label,
      helperText: context.l.passwordHelp,
      suffixIcon: IconButton(
        tooltip: _hidden ? context.l.showPassword : context.l.hidePassword,
        onPressed: () => setState(() => _hidden = !_hidden),
        icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
      ),
    ),
  );
}

/// A plain text field with the usual "required" check.
class LabeledField extends StatelessWidget {
  const LabeledField({
    super.key,
    required this.controller,
    required this.label,
    this.required = true,
    this.maxLength,
    this.maxLines = 1,
    this.helper,
    this.keyboard,
    this.validator,
  });

  final TextEditingController controller;
  final String label;
  final bool required;
  final int? maxLength;
  final int maxLines;
  final String? helper;
  final TextInputType? keyboard;
  final String? Function(String value)? validator;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    maxLength: maxLength,
    maxLines: maxLines,
    keyboardType: keyboard,
    validator: (v) {
      final value = (v ?? '').trim();
      if (value.isEmpty) return required ? context.l.requiredField : null;
      return validator?.call(value);
    },
    // The limit is enforced; the counter would only add clutter.
    decoration: InputDecoration(labelText: label, helperText: helper, counterText: ''),
  );
}
