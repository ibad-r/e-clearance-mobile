import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_state.dart';
import '../../../core/routes.dart';
import '../../../core/theme/employee_design.dart';
import '../../../core/widgets/app_bottom_nav.dart';
import '../../auth/screens/change_password_screen.dart';

/// Employee Profile screen (Figma `m16`).
/// Displays authenticated Employee details from `GET /api/v1/employee/profile`,
/// live Appearance switcher (Light / Dark / System Default), and bottom-sheet
/// Logout confirmation matching Figma `S3`.
class EmployeeProfileScreen extends StatelessWidget {
  const EmployeeProfileScreen({super.key});

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  Future<void> _showLogoutSheet(BuildContext context) async {
    final p = EmployeePalette.of(context);
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(24),
          boxShadow: p.cardShadow,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Log out?',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: p.ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'You will need your email and password to sign in again.',
                style: TextStyle(fontSize: 14, color: p.sub),
              ),
              const SizedBox(height: 20),
              EmployeeButton(
                label: 'Log out',
                variant: EmployeeButtonVariant.danger,
                onPressed: () => Navigator.pop(ctx, true),
              ),
              const SizedBox(height: 10),
              EmployeeButton(
                label: 'Cancel',
                variant: EmployeeButtonVariant.secondary,
                onPressed: () => Navigator.pop(ctx, false),
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed == true && context.mounted) {
      await context.read<AppState>().logout();
      if (!context.mounted) return;
      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.login,
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    final state = context.watch<AppState>();
    final emp = state.employee;
    final name = emp?.name ?? 'Employee';

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        title: Text(
          'Profile',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: p.ink,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: p.line),
        ),
      ),
      body: EmployeeRiseIn(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
          children: [
            Column(
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: p.primary,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    _initials(name),
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: p.primaryInk,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  name,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  [
                    if ((emp?.designation ?? '').isNotEmpty) emp!.designation,
                    if ((emp?.department ?? '').isNotEmpty) emp!.department,
                  ].join(' · '),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: p.sub),
                ),
              ],
            ),
            const SizedBox(height: 20),
            EmployeeCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _ProfileInfoRow(
                    icon: Icons.person_outline,
                    label: 'Employee ID',
                    value: emp?.id ?? '—',
                    mono: true,
                  ),
                  Divider(height: 1, color: p.line),
                  _ProfileInfoRow(
                    icon: Icons.mail_outline,
                    label: 'Email',
                    value: emp?.email ?? '—',
                  ),
                  if ((emp?.joiningDate ?? '').isNotEmpty) ...[
                    Divider(height: 1, color: p.line),
                    _ProfileInfoRow(
                      icon: Icons.calendar_today_outlined,
                      label: 'Joining Date',
                      value: emp!.joiningDate,
                    ),
                  ],
                ],
              ),
            ),
            const EmployeeSectionTitle('Appearance'),
            EmployeeCard(
              padding: const EdgeInsets.all(8),
              child: Column(
                children: [
                  _ThemeOption(
                    icon: Icons.light_mode_outlined,
                    label: 'Light',
                    selected: state.themeMode == ThemeMode.light,
                    onTap: () => state.setThemeMode(ThemeMode.light),
                  ),
                  _ThemeOption(
                    icon: Icons.dark_mode_outlined,
                    label: 'Dark',
                    selected: state.themeMode == ThemeMode.dark,
                    onTap: () => state.setThemeMode(ThemeMode.dark),
                  ),
                  _ThemeOption(
                    icon: Icons.phone_android_outlined,
                    label: 'System Default',
                    selected: state.themeMode == ThemeMode.system,
                    onTap: () => state.setThemeMode(ThemeMode.system),
                  ),
                ],
              ),
            ),
            const EmployeeSectionTitle('Account'),
            EmployeeCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  InkWell(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(16),
                    ),
                    onTap: () => Navigator.of(context).push(
                      employeeSlideRoute(
                        (_) => const ChangePasswordScreen(
                          returnRoute: AppRoutes.login,
                        ),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 16,
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.key_outlined, size: 19, color: p.sub),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Change Password',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: p.ink,
                              ),
                            ),
                          ),
                          Icon(Icons.chevron_right, size: 20, color: p.sub),
                        ],
                      ),
                    ),
                  ),
                  Divider(height: 1, color: p.line),
                  InkWell(
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(16),
                    ),
                    onTap: () => _showLogoutSheet(context),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 16,
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.logout_rounded, size: 19, color: p.bad),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Logout',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: p.bad,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const AppBottomNav(currentIndex: 3),
    );
  }
}

class _ProfileInfoRow extends StatelessWidget {
  const _ProfileInfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.mono = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Icon(icon, size: 18, color: p.sub),
          const SizedBox(width: 12),
          Text(label, style: TextStyle(fontSize: 14, color: p.sub)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: mono ? kMonoFont : kSansFont,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: p.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? p.primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: selected ? p.primary : p.sub),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: p.ink,
                ),
              ),
            ),
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? p.primary : p.lock.withValues(alpha: 0.6),
                  width: 2,
                ),
              ),
              alignment: Alignment.center,
              child: selected
                  ? Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: p.primary,
                        shape: BoxShape.circle,
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
