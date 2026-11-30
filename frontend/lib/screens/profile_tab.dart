import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../providers/auth_provider.dart';
import '../providers/settings_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/blood_drop.dart';
import '../widgets/motion.dart';
import 'achievements_screen.dart';
import 'admin_users_screen.dart';
import 'donor_profile_screen.dart';
import 'education_screen.dart';
import 'events_screen.dart';
import 'settings_screen.dart';

/// Tab Profil: kartu akun, menu profil pendonor, pengaturan, dan keluar.
class ProfileTab extends StatelessWidget {
  final bool showDonorForm;

  const ProfileTab({super.key, required this.showDonorForm});

  Future<void> _choose({
    required BuildContext context,
    required String title,
    required List<(String, String)> options,
    required String current,
    required ValueChanged<String> onSelected,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  title,
                  style: Theme.of(sheet)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            for (final o in options)
              ListTile(
                title: Text(o.$2),
                trailing: o.$1 == current
                    ? Icon(Icons.check_circle,
                        color: Theme.of(sheet).colorScheme.primary)
                    : null,
                onTap: () {
                  Navigator.pop(sheet);
                  onSelected(o.$1);
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _chooseLanguage(BuildContext context) {
    final settings = context.read<SettingsProvider>();
    _choose(
      context: context,
      title: context.tr('menu_language'),
      options: [
        ('system', context.tr('lang_system')),
        ('id', context.tr('lang_id')),
        ('en', context.tr('lang_en')),
      ],
      current: settings.localeCode ?? 'system',
      onSelected: (v) => settings.setLocaleCode(v == 'system' ? null : v),
    );
  }

  void _chooseTheme(BuildContext context) {
    final settings = context.read<SettingsProvider>();
    _choose(
      context: context,
      title: context.tr('menu_theme'),
      options: [
        ('system', context.tr('theme_system')),
        ('light', context.tr('theme_light')),
        ('dark', context.tr('theme_dark')),
      ],
      current: settings.themeMode.name,
      onSelected: (v) => settings.setThemeMode(switch (v) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      }),
    );
  }

  void _about(BuildContext context) {
    final palette = context.palette;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            SiagaLogo(
              size: 34,
              drop: Theme.of(ctx).colorScheme.primary,
              pulse: Theme.of(ctx).colorScheme.onPrimary,
            ),
            const SizedBox(width: 12),
            Text(ctx.tr('app_name'),
                style: TextStyle(
                    color: palette.heroStart, fontWeight: FontWeight.w800)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(ctx.tr('about_desc')),
            const SizedBox(height: 12),
            Text('${ctx.tr('version')} 1.0.0',
                style: TextStyle(
                    color: Theme.of(ctx).colorScheme.onSurfaceVariant)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(ctx.tr('close')),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('logout')),
        content: Text(ctx.tr('logout_confirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(ctx.tr('cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.tr('logout')),
          ),
        ],
      ),
    );
    if (ok == true) await auth.logout();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (user == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final profile = user.donor;
    final initial =
        user.name.trim().isEmpty ? '?' : user.name.trim()[0].toUpperCase();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        FadeSlideIn(
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [palette.heroStart, palette.heroEnd],
              ),
              borderRadius: BorderRadius.circular(28),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: Colors.white,
                  child: Text(
                    initial,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: palette.heroStart,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85)),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _Tag(user.isAdmin
                              ? context.tr('role_admin')
                              : context.tr('role_user')),
                          if (profile != null) _Tag(profile.bloodLabel),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        FadeSlideIn(
          delay: const Duration(milliseconds: 100),
          child: AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                if (showDonorForm) ...[
                  _MenuTile(
                    icon: Icons.emoji_events_outlined,
                    title: context.tr('menu_ach'),
                    subtitle: context.tr('menu_ach_sub'),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const AchievementsScreen()),
                    ),
                  ),
                  const Divider(indent: 70),
                  _MenuTile(
                    icon: Icons.volunteer_activism_outlined,
                    title: context.tr('menu_donor_profile'),
                    subtitle: context.tr('menu_donor_profile_sub'),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const DonorProfileScreen()),
                    ),
                  ),
                  const Divider(indent: 70),
                ],
                _MenuTile(
                  icon: Icons.event_available_outlined,
                  title: context.tr(
                      user.isAdmin ? 'menu_events_admin' : 'menu_events'),
                  subtitle: context.tr(
                      user.isAdmin ? 'menu_events_admin_sub' : 'menu_events_sub'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const EventsScreen()),
                  ),
                ),
                if (user.isAdmin) ...[
                  const Divider(indent: 70),
                  _MenuTile(
                    icon: Icons.admin_panel_settings_outlined,
                    title: context.tr('menu_users_admin'),
                    subtitle: context.tr('menu_users_admin_sub'),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const AdminUsersScreen()),
                    ),
                  ),
                ],
                const Divider(indent: 70),
                _MenuTile(
                  icon: Icons.menu_book_outlined,
                  title: context.tr('menu_edu'),
                  subtitle: context.tr('menu_edu_sub'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const EducationScreen()),
                  ),
                ),
                const Divider(indent: 70),
                _MenuTile(
                  icon: Icons.manage_accounts_outlined,
                  title: context.tr('menu_settings'),
                  subtitle: context.tr('menu_settings_sub'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SettingsScreen()),
                  ),
                ),
                const Divider(indent: 70),
                _MenuTile(
                  icon: Icons.language_rounded,
                  title: context.tr('menu_language'),
                  subtitle: Localizations.localeOf(context).languageCode == 'en'
                      ? context.tr('lang_en')
                      : context.tr('lang_id'),
                  onTap: () => _chooseLanguage(context),
                ),
                const Divider(indent: 70),
                _MenuTile(
                  icon: Icons.palette_outlined,
                  title: context.tr('menu_theme'),
                  subtitle: switch (
                      context.watch<SettingsProvider>().themeMode) {
                    ThemeMode.light => context.tr('theme_light'),
                    ThemeMode.dark => context.tr('theme_dark'),
                    ThemeMode.system => context.tr('theme_system'),
                  },
                  onTap: () => _chooseTheme(context),
                ),
                const Divider(indent: 70),
                _MenuTile(
                  icon: Icons.info_outline_rounded,
                  title: context.tr('menu_about'),
                  onTap: () => _about(context),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        FadeSlideIn(
          delay: const Duration(milliseconds: 180),
          child: AppButton(
            label: context.tr('logout'),
            icon: Icons.logout_rounded,
            style: AppButtonStyle.outlined,
            onPressed: () => _confirmLogout(context),
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: Text(
            '${context.tr('app_name')} 1.0.0',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}

class _Tag extends StatelessWidget {
  final String text;

  const _Tag(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  const _MenuTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: scheme.primaryContainer,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(icon, color: scheme.primary, size: 22),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: Icon(Icons.chevron_right_rounded,
          color: scheme.onSurfaceVariant),
    );
  }
}
