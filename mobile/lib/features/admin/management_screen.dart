import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';
import '../../widgets/edit_form.dart';
import '../shared/account_screen.dart';

class ManagementScreen extends StatelessWidget {
  const ManagementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    Widget item(IconData icon, String title, Widget screen) => Padding(
      padding: const EdgeInsets.only(bottom: Gap.m),
      child: Card(
        child: ListTile(
          minTileHeight: 72,
          leading: Icon(icon, color: AppColors.navy),
          title: Text(title, style: context.text.titleMedium),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => context.open<void>(screen),
        ),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text(l.navManagement)),
      body: ListView(
        padding: const EdgeInsets.all(Gap.l),
        children: [
          item(Icons.location_city_rounded, l.mandals, const _MandalsScreen()),
          item(Icons.badge_outlined, l.presidents, const _PresidentsScreen()),
          item(Icons.airport_shuttle_outlined, l.vehicleTypes, const _VehicleTypesScreen()),
          item(Icons.person_outline_rounded, l.myAccount, const AccountScreen()),
        ],
      ),
    );
  }
}

/// A searchable list with an "add" button, shared by the three pages below.
class _ManagedList<T> extends StatefulWidget {
  const _ManagedList({
    required this.title,
    required this.addLabel,
    required this.value,
    required this.onRetry,
    required this.form,
    required this.matches,
    required this.tile,
  });

  final String title;
  final String addLabel;
  final AsyncValue<List<T>> value;
  final VoidCallback onRetry;
  final Widget Function(T? item) form;
  final String Function(T item) matches;
  final ({String title, String subtitle, bool active}) Function(T item) tile;

  @override
  State<_ManagedList<T>> createState() => _ManagedListState<T>();
}

class _ManagedListState<T> extends State<_ManagedList<T>> {
  String _search = '';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title)),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => context.open<void>(widget.form(null)),
      icon: const Icon(Icons.add_rounded),
      label: Text(widget.addLabel),
    ),
    body: AsyncView(
      value: widget.value,
      onRetry: widget.onRetry,
      builder: (all) {
        final shown = all.where((i) => widget.matches(i).toLowerCase().contains(_search)).toList();
        return Column(
          children: [
            if (all.length > 10)
              Padding(
                padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.l, Gap.s),
                child: TextField(
                  onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: context.l.search,
                    prefixIcon: const Icon(Icons.search_rounded),
                  ),
                ),
              ),
            Expanded(
              child: shown.isEmpty
                  ? MessageView(icon: Icons.search_off_rounded, title: context.l.noResults)
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.l, floatingButtonSpace),
                      itemCount: shown.length,
                      itemBuilder: (context, i) {
                        final item = shown[i];
                        final tile = widget.tile(item);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: Gap.m),
                          child: Card(
                            child: ListTile(
                              minTileHeight: 68,
                              title: Text(tile.title, style: context.text.titleMedium),
                              subtitle: Text(tile.subtitle),
                              trailing: tile.active
                                  ? const Icon(Icons.chevron_right_rounded)
                                  : StatusTag((
                                      label: context.l.inactiveLabel,
                                      tone: Tone.neutral,
                                      icon: Icons.pause_circle_outline_rounded,
                                    )),
                              onTap: () => context.open<void>(widget.form(item)),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    ),
  );
}

class _ActiveSwitch extends StatefulWidget {
  const _ActiveSwitch({required this.initial, required this.onChanged, this.helper});
  final bool initial;
  final ValueChanged<bool> onChanged;
  final String? helper;

  @override
  State<_ActiveSwitch> createState() => _ActiveSwitchState();
}

class _ActiveSwitchState extends State<_ActiveSwitch> {
  late bool _on = widget.initial;

  @override
  Widget build(BuildContext context) => Card(
    child: SwitchListTile(
      title: Text(_on ? context.l.activeLabel : context.l.inactiveLabel),
      subtitle: widget.helper == null ? null : Text(widget.helper!),
      value: _on,
      onChanged: (v) {
        setState(() => _on = v);
        widget.onChanged(v);
      },
    ),
  );
}

// --- Mandals -------------------------------------------------------------------

class _MandalsScreen extends ConsumerWidget {
  const _MandalsScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) => _ManagedList<Mandal>(
    title: context.l.mandals,
    addLabel: context.l.newMandal,
    value: ref.watch(mandalsProvider),
    onRetry: () => ref.invalidate(mandalsProvider),
    form: _MandalForm.new,
    matches: (m) => '${m.name.name} ${m.name.nameHi ?? ''}',
    tile: (m) => (
      title: context.nameOf(m.name),
      subtitle: m.presidentName ?? context.l.noPresident,
      active: m.isActive,
    ),
  );
}

class _MandalForm extends ConsumerStatefulWidget {
  const _MandalForm(this.mandal);
  final Mandal? mandal;

  @override
  ConsumerState<_MandalForm> createState() => _MandalFormState();
}

class _MandalFormState extends ConsumerState<_MandalForm> {
  late final _name = TextEditingController(text: widget.mandal?.name.name);
  late final _nameHi = TextEditingController(text: widget.mandal?.name.nameHi);
  late bool _active = widget.mandal?.isActive ?? true;

  @override
  void dispose() {
    _name.dispose();
    _nameHi.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final mandal = widget.mandal;
    return EditForm(
      title: mandal == null ? l.newMandal : l.editMandal,
      onSave: () {
        final body = {'name': _name.text.trim(), 'nameHi': _nameHi.text.trim()};
        final api = ref.read(apiProvider);
        return mandal == null
            ? api.post('/mandals', body)
            : api.patch('/mandals/${mandal.id}', {...body, 'isActive': _active});
      },
      builder: (context) => [
        LabeledField(controller: _name, label: l.nameEnglish, maxLength: 100),
        LabeledField(controller: _nameHi, label: l.nameHindiOptional, required: false, maxLength: 100),
        if (mandal != null) _ActiveSwitch(initial: _active, onChanged: (v) => _active = v),
      ],
    );
  }
}

// --- Mandal presidents -----------------------------------------------------------

class _PresidentsScreen extends ConsumerWidget {
  const _PresidentsScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) => _ManagedList<President>(
    title: context.l.presidents,
    addLabel: context.l.newPresident,
    value: ref.watch(presidentsProvider),
    onRetry: () => ref.invalidate(presidentsProvider),
    form: _PresidentForm.new,
    matches: (p) => '${p.name} ${p.username} ${p.mobile ?? ''} ${p.mandal?.name ?? ''} ${p.mandal?.nameHi ?? ''}',
    tile: (p) => (
      title: p.name,
      subtitle: [if (p.mandal != null) context.nameOf(p.mandal!), p.mobile ?? p.username].join(' · '),
      active: p.isActive,
    ),
  );
}

class _PresidentForm extends ConsumerStatefulWidget {
  const _PresidentForm(this.president);
  final President? president;

  @override
  ConsumerState<_PresidentForm> createState() => _PresidentFormState();
}

class _PresidentFormState extends ConsumerState<_PresidentForm> {
  late final _name = TextEditingController(text: widget.president?.name);
  late final _username = TextEditingController(text: widget.president?.username);
  late final _mobile = TextEditingController(text: widget.president?.mobile);
  final _password = TextEditingController();
  late String? _mandalId = widget.president?.mandal?.id;
  late bool _active = widget.president?.isActive ?? true;

  @override
  void dispose() {
    for (final c in [_name, _username, _mobile, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() {
    final api = ref.read(apiProvider);
    final president = widget.president;
    final body = {
      'name': _name.text.trim(),
      'username': _username.text.trim(),
      'mobile': _mobile.text.trim(),
      'mandalId': _mandalId,
    };
    return president == null
        ? api.post('/users', {...body, 'password': _password.text})
        : api.patch('/users/${president.id}', {...body, 'isActive': _active}
            // An unchanged mandal is left out: it may have been deactivated since.
            ..removeWhere((key, value) => key == 'mandalId' && value == president.mandal?.id));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final president = widget.president;
    final mandals = (ref.watch(mandalsProvider).value ?? const <Mandal>[])
        .where((m) => m.isActive || m.id == president?.mandal?.id)
        .toList();
    return EditForm(
      title: president == null ? l.newPresident : l.editPresident,
      onSave: _save,
      builder: (context) => [
        LabeledField(controller: _name, label: l.fullName, maxLength: 100),
        DropdownButtonFormField<String>(
          key: ValueKey(mandals.length),
          isExpanded: true,
          initialValue: mandals.any((m) => m.id == _mandalId) ? _mandalId : null,
          decoration: InputDecoration(labelText: l.mandalLabel),
          validator: (v) => v == null ? l.requiredField : null,
          items: [
            for (final m in mandals) DropdownMenuItem(value: m.id, child: Text(context.nameOf(m.name))),
          ],
          onChanged: (id) => _mandalId = id,
        ),
        TextFormField(
          controller: _username,
          autocorrect: false,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[a-zA-Z0-9._]'))],
          validator: (v) =>
              RegExp(r'^[a-zA-Z][a-zA-Z0-9._]{2,39}$').hasMatch(v ?? '') ? null : l.usernameHelp,
          decoration: InputDecoration(labelText: l.username, helperText: l.usernameHelp),
        ),
        LabeledField(
          controller: _mobile,
          label: l.mobileOptional,
          required: false,
          maxLength: 14,
          keyboard: TextInputType.phone,
        ),
        if (president == null)
          PasswordField(controller: _password, label: l.loginPassword)
        else
          _ActiveSwitch(initial: _active, helper: l.activeAccountHelp, onChanged: (v) => _active = v),
      ],
      footer: [
        if (president != null) ...[
          const SizedBox(height: Gap.m),
          OutlinedButton.icon(
            onPressed: () => context.open<void>(_ResetPasswordForm(president)),
            icon: const Icon(Icons.lock_reset_rounded),
            label: Text(l.resetPassword),
          ),
        ],
      ],
    );
  }
}

class _ResetPasswordForm extends ConsumerStatefulWidget {
  const _ResetPasswordForm(this.president);
  final President president;

  @override
  ConsumerState<_ResetPasswordForm> createState() => _ResetPasswordFormState();
}

class _ResetPasswordFormState extends ConsumerState<_ResetPasswordForm> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => EditForm(
    title: context.l.resetPassword,
    savedMessage: context.l.passwordChanged,
    onSave: () => ref
        .read(apiProvider)
        .post('/users/${widget.president.id}/reset-password', {'password': _password.text}),
    builder: (context) => [
      Text(widget.president.name, style: context.text.titleMedium),
      PasswordField(controller: _password, label: context.l.newPassword),
    ],
  );
}

// --- Vehicle types ---------------------------------------------------------------

class _VehicleTypesScreen extends ConsumerWidget {
  const _VehicleTypesScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) => _ManagedList<VehicleType>(
    title: context.l.vehicleTypes,
    addLabel: context.l.newVehicleType,
    value: ref.watch(vehicleTypesProvider),
    onRetry: () => ref.invalidate(vehicleTypesProvider),
    form: _VehicleTypeForm.new,
    matches: (t) => '${t.name.name} ${t.name.nameHi}',
    tile: (t) => (
      title: context.nameOf(t.name),
      subtitle: context.l.occupancyValue(t.expectedOccupancy),
      active: t.isActive,
    ),
  );
}

class _VehicleTypeForm extends ConsumerStatefulWidget {
  const _VehicleTypeForm(this.type);
  final VehicleType? type;

  @override
  ConsumerState<_VehicleTypeForm> createState() => _VehicleTypeFormState();
}

class _VehicleTypeFormState extends ConsumerState<_VehicleTypeForm> {
  late final _nameEn = TextEditingController(text: widget.type?.name.name);
  late final _nameHi = TextEditingController(text: widget.type?.name.nameHi);
  late final _occupancy = TextEditingController(text: widget.type?.expectedOccupancy.toString());
  late bool _active = widget.type?.isActive ?? true;

  @override
  void dispose() {
    for (final c in [_nameEn, _nameHi, _occupancy]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final type = widget.type;
    return EditForm(
      title: type == null ? l.newVehicleType : l.editVehicleType,
      onSave: () {
        final body = {
          'nameEn': _nameEn.text.trim(),
          'nameHi': _nameHi.text.trim(),
          'expectedOccupancy': int.parse(_occupancy.text.trim()),
        };
        final api = ref.read(apiProvider);
        return type == null
            ? api.post('/vehicle-types', body)
            : api.patch('/vehicle-types/${type.id}', {...body, 'isActive': _active});
      },
      builder: (context) => [
        LabeledField(controller: _nameEn, label: l.nameEnglish, maxLength: 60),
        LabeledField(controller: _nameHi, label: l.nameHindi, maxLength: 60),
        LabeledField(
          controller: _occupancy,
          label: l.occupancyField,
          helper: l.occupancyHelp,
          keyboard: TextInputType.number,
          maxLength: 3,
          validator: (v) {
            final n = int.tryParse(v);
            return n != null && n >= 1 && n <= 150 ? null : l.passengersInvalid;
          },
        ),
        if (type != null) _ActiveSwitch(initial: _active, onChanged: (v) => _active = v),
      ],
    );
  }
}
