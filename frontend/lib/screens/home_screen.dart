import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../models/app_notification.dart';
import '../providers/auth_provider.dart';
import '../providers/notification_provider.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import '../widgets/blood_drop.dart';
import '../widgets/recovery_code_dialog.dart';
import 'admin_dashboard_tab.dart';
import 'admin_stats_tab.dart';
import 'admin_verify_tab.dart';
import 'home_tab.dart';
import 'invitations_tab.dart';
import 'notifications_screen.dart';
import 'profile_tab.dart';
import 'requests_tab.dart';

class _TabDef {
  final String labelKey;
  final IconData icon;
  final IconData selectedIcon;
  final Widget Function() builder;

  const _TabDef({
    required this.labelKey,
    required this.icon,
    required this.selectedIcon,
    required this.builder,
  });
}

/// Kerangka utama setelah login: menu bawah yang berbeda untuk pengguna dan admin.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;
  late final NotificationProvider _notifications;

  @override
  void initState() {
    super.initState();
    _notifications = NotificationProvider(context.read<ApiClient>())
      ..onNew = _onNewNotification
      ..start();
    // Pengguna baru: tampilkan kode pemulihan sekali saja.
    final pending = context.read<AuthProvider>().pendingRecoveryCode;
    if (pending != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        final auth = context.read<AuthProvider>();
        await showRecoveryCodeDialog(context, pending);
        auth.clearPendingRecoveryCode();
      });
    }
  }

  @override
  void dispose() {
    _notifications.dispose();
    super.dispose();
  }

  void _onNewNotification(AppNotification notification) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${notification.text.title}\n${notification.text.message}'),
          duration: const Duration(seconds: 6),
          action: SnackBarAction(
            label: 'OK',
            onPressed: _openNotifications,
          ),
        ),
      );
  }

  void _openNotifications() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider<NotificationProvider>.value(
          value: _notifications,
          child: const NotificationsScreen(),
        ),
      ),
    );
  }

  void _goTo(int index) => setState(() => _index = index);

  List<_TabDef> _userTabs() => [
        _TabDef(
          labelKey: 'nav_home',
          icon: Icons.home_outlined,
          selectedIcon: Icons.home_rounded,
          builder: () => HomeTab(onGoToTab: _goTo),
        ),
        const _TabDef(
          labelKey: 'nav_requests',
          icon: Icons.water_drop_outlined,
          selectedIcon: Icons.water_drop_rounded,
          builder: _requests,
        ),
        const _TabDef(
          labelKey: 'nav_invitations',
          icon: Icons.mail_outline,
          selectedIcon: Icons.mail,
          builder: _invitations,
        ),
        const _TabDef(
          labelKey: 'nav_profile',
          icon: Icons.person_outline,
          selectedIcon: Icons.person,
          builder: _userProfile,
        ),
      ];

  List<_TabDef> _adminTabs() => [
        _TabDef(
          labelKey: 'nav_home',
          icon: Icons.home_outlined,
          selectedIcon: Icons.home_rounded,
          builder: () => AdminDashboardTab(onGoToTab: _goTo),
        ),
        const _TabDef(
          labelKey: 'nav_verify',
          icon: Icons.verified_outlined,
          selectedIcon: Icons.verified,
          builder: _verify,
        ),
        const _TabDef(
          labelKey: 'nav_stats',
          icon: Icons.bar_chart_outlined,
          selectedIcon: Icons.bar_chart_rounded,
          builder: _stats,
        ),
        const _TabDef(
          labelKey: 'nav_account',
          icon: Icons.person_outline,
          selectedIcon: Icons.person,
          builder: _adminProfile,
        ),
      ];

  static Widget _requests() => const RequestsTab();

  static Widget _verify() => const AdminVerifyTab();

  static Widget _invitations() => const InvitationsTab();

  static Widget _stats() => const AdminStatsTab();

  static Widget _userProfile() => const ProfileTab(showDonorForm: true);

  static Widget _adminProfile() => const ProfileTab(showDonorForm: false);

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    // Saat keluar, user sesaat bernilai null sebelum layar berganti.
    if (user == null) return const SizedBox.shrink();

    final tabs = user.isAdmin ? _adminTabs() : _userTabs();
    final index = _index >= tabs.length ? 0 : _index;
    final scheme = Theme.of(context).colorScheme;

    return ChangeNotifierProvider<NotificationProvider>.value(
      value: _notifications,
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 20,
          title: Row(
            children: [
              if (index == 0 && !user.isAdmin) ...[
                SiagaLogo(
                  size: 26,
                  drop: scheme.primary,
                  pulse: scheme.onPrimary,
                ),
                const SizedBox(width: 10),
                Text(
                  context.tr('app_name'),
                  style: TextStyle(
                    color: scheme.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ] else
                Text(context.tr(tabs[index].labelKey)),
            ],
          ),
          actions: [
            ListenableBuilder(
              listenable: _notifications,
              builder: (context, _) => IconButton(
                tooltip: context.tr('notifications'),
                onPressed: _openNotifications,
                icon: Badge(
                  backgroundColor: context.palette.heroStart,
                  isLabelVisible: _notifications.unread > 0,
                  label: Text('${_notifications.unread}'),
                  child: const Icon(Icons.notifications_outlined),
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],
        ),
        body: IndexedStack(
          index: index,
          children: [for (final t in tabs) t.builder()],
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: scheme.outlineVariant)),
          ),
          child: NavigationBar(
            selectedIndex: index,
            onDestinationSelected: _goTo,
            destinations: [
              for (final t in tabs)
                NavigationDestination(
                  icon: Icon(t.icon),
                  selectedIcon: Icon(t.selectedIcon),
                  label: context.tr(t.labelKey),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
