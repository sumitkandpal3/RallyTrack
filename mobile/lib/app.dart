import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/providers.dart';
import 'core/theme.dart';
import 'features/admin/campaigns_screen.dart';
import 'features/admin/dashboard_screen.dart';
import 'features/admin/management_screen.dart';
import 'features/admin/vehicles_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/president/home_screen.dart';
import 'features/president/my_vehicles_screen.dart';
import 'features/shared/account_screen.dart';
import 'l10n/app_localizations.dart';
import 'widgets/common.dart';

class RallyTrackApp extends ConsumerWidget {
  const RallyTrackApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final user = session.value?.user;
    final app = MaterialApp(
      onGenerateTitle: (context) => context.l.appTitle,
      theme: buildTheme(),
      locale: ref.watch(localeProvider),
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      home: session.isLoading && !session.hasValue
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : user == null
          ? LoginScreen(sessionEnded: session.value?.ended ?? false)
          : user.isAdmin
          ? const _Tabs.admin()
          : const _Tabs.president(),
    );
    return ProviderScope(
      // A new key per user discards every open screen on login and logout.
      key: ValueKey(user?.id),
      overrides: [if (user != null) userProvider.overrideWithValue(user)],
      child: app,
    );
  }
}

class _Tabs extends StatefulWidget {
  const _Tabs.admin() : isAdmin = true;
  const _Tabs.president() : isAdmin = false;
  final bool isAdmin;

  @override
  State<_Tabs> createState() => _TabsState();
}

class _TabsState extends State<_Tabs> {
  int _index = 0;
  final _opened = {0};

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final tabs = widget.isAdmin
        ? [
            (l.navDashboard, Icons.dashboard_outlined, Icons.dashboard_rounded, const DashboardScreen()),
            (l.navCampaigns, Icons.campaign_outlined, Icons.campaign_rounded, const CampaignsScreen()),
            (l.navVehicles, Icons.directions_car_outlined, Icons.directions_car_rounded, const VehiclesScreen()),
            (l.navManagement, Icons.tune_outlined, Icons.tune_rounded, const ManagementScreen()),
          ]
        : [
            (l.navHome, Icons.home_outlined, Icons.home_rounded, const HomeScreen()),
            (l.navMyVehicles, Icons.directions_car_outlined, Icons.directions_car_rounded, const MyVehiclesScreen()),
            (l.navProfile, Icons.person_outline_rounded, Icons.person_rounded, const AccountScreen()),
          ];
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => _index = 0);
      },
      child: Scaffold(
        body: IndexedStack(
          index: _index,
          children: [
            // A tab loads its data the first time it is opened, then keeps its place.
            for (final (i, tab) in tabs.indexed) _opened.contains(i) ? tab.$4 : const SizedBox(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() {
            _index = i;
            _opened.add(i);
          }),
          destinations: [
            for (final (label, icon, selected, _) in tabs)
              NavigationDestination(icon: Icon(icon), selectedIcon: Icon(selected), label: label),
          ],
        ),
      ),
    );
  }
}
