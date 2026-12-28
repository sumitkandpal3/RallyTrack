import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../../widgets/edit_form.dart';

class LanguagePicker extends ConsumerWidget {
  const LanguagePicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SegmentedButton<String>(
    style: SegmentedButton.styleFrom(minimumSize: const Size(0, 48)),
    showSelectedIcon: false,
    segments: const [
      ButtonSegment(value: 'hi', label: Text('हिन्दी')),
      ButtonSegment(value: 'en', label: Text('English')),
    ],
    selected: {ref.watch(localeProvider).languageCode},
    onSelectionChanged: (s) => ref.read(localeProvider.notifier).choose(s.first),
  );
}

/// The president's Profile tab, and the administrator's account page.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final user = ref.watch(userProvider);
    return Scaffold(
      appBar: AppBar(title: Text(user.isAdmin ? l.myAccount : l.navProfile)),
      body: ListView(
        padding: const EdgeInsets.all(Gap.l),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Gap.l),
              child: Column(
                children: [
                  InfoRow(l.fullName, user.name, strong: true),
                  if (user.mandal != null) InfoRow(l.mandalLabel, context.nameOf(user.mandal!)),
                  InfoRow(l.username, user.username),
                  if (user.mobile != null) InfoRow(l.mobile, user.mobile!),
                ],
              ),
            ),
          ),
          SectionTitle(l.language),
          const LanguagePicker(),
          const SizedBox(height: Gap.xl),
          OutlinedButton.icon(
            onPressed: () => context.open<void>(const _ChangePasswordScreen()),
            icon: const Icon(Icons.lock_outline_rounded),
            label: Text(l.changePassword),
          ),
          const SizedBox(height: Gap.m),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.red),
            onPressed: () async {
              if (!await confirm(context, message: l.logoutQuestion, action: l.logout)) return;
              await ref.read(sessionProvider.notifier).logout();
            },
            icon: const Icon(Icons.logout_rounded),
            label: Text(l.logout),
          ),
        ],
      ),
    );
  }
}

class _ChangePasswordScreen extends ConsumerStatefulWidget {
  const _ChangePasswordScreen();
  @override
  ConsumerState<_ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<_ChangePasswordScreen> {
  final _current = TextEditingController();
  final _next = TextEditingController();

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return EditForm(
      title: l.changePassword,
      savedMessage: l.passwordChanged,
      onSave: () => ref.read(sessionProvider.notifier).changePassword(_current.text, _next.text),
      builder: (context) => [
        TextFormField(
          controller: _current,
          obscureText: true,
          decoration: InputDecoration(labelText: l.currentPassword),
          validator: (v) => (v ?? '').isEmpty ? l.requiredField : null,
        ),
        PasswordField(controller: _next, label: l.newPassword),
      ],
    );
  }
}
