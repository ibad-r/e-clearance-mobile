import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_state.dart';
import '../../../core/date_format.dart';
import '../../../core/routes.dart';
import '../../../core/theme/employee_design.dart';
import '../../../core/widgets/app_bottom_nav.dart';

/// Employee Notifications screen (Figma `m15` "Alerts" tab).
/// Displays notifications derived strictly from loaded backend clearance state
/// without hardcoded or fake server push notifications.
class EmployeeNotificationsScreen extends StatefulWidget {
  const EmployeeNotificationsScreen({super.key});

  @override
  State<EmployeeNotificationsScreen> createState() =>
      _EmployeeNotificationsScreenState();
}

class _EmployeeNotificationsScreenState
    extends State<EmployeeNotificationsScreen> {
  bool _unreadOnly = false;

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    final state = context.watch<AppState>();
    final all = state.notifications;
    final unreadCount = state.unreadNotificationCount;
    final visible = _unreadOnly ? all.where((n) => n.unread).toList() : all;

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        title: Text(
          'Notifications',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: p.ink,
          ),
        ),
        actions: [
          if (unreadCount > 0)
            TextButton(
              onPressed: state.markAllNotificationsRead,
              child: Text(
                'Mark all read',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: p.primary,
                ),
              ),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: p.line),
        ),
      ),
      body: EmployeeRiseIn(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            // All / Unread segmented switcher matching Figma
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: p.lockSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _TabPill(
                      label: 'All',
                      selected: !_unreadOnly,
                      onTap: () => setState(() => _unreadOnly = false),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _TabPill(
                      label: 'Unread ($unreadCount)',
                      selected: _unreadOnly,
                      onTap: () => setState(() => _unreadOnly = true),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (visible.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 56, 16, 24),
                child: Column(
                  children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: p.lockSoft,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.notifications_none_rounded,
                        size: 36,
                        color: p.lock,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      all.isEmpty
                          ? 'No notifications yet'
                          : "You're all caught up",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: p.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Updates about your clearance will appear here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: p.sub),
                    ),
                  ],
                ),
              )
            else
              for (final item in visible) ...[
                _NotificationTile(
                  item: item,
                  onTap: () {
                    state.markNotificationRead(item.id);
                    Navigator.pushNamed(
                      context,
                      item.targetRoute == AppRoutes.completion
                          ? AppRoutes.completion
                          : AppRoutes.progress,
                    );
                  },
                ),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
      bottomNavigationBar: const AppBottomNav(currentIndex: 2),
    );
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? p.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: selected ? p.cardShadow : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: selected ? p.ink : p.sub,
          ),
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.item, required this.onTap});

  final EmployeeNotification item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    final (iconBg, iconFg, icon) = switch (item.tone) {
      EmployeeNotificationTone.ok => (p.okSoft, p.ok, Icons.check_rounded),
      EmployeeNotificationTone.bad => (
        p.badSoft,
        p.bad,
        Icons.warning_amber_rounded,
      ),
      EmployeeNotificationTone.info => (
        p.primarySoft,
        p.primary,
        Icons.schedule,
      ),
    };

    return Material(
      color: item.unread ? p.primarySoft.withValues(alpha: 0.45) : p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: item.unread ? p.primary.withValues(alpha: 0.3) : p.line,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 18, color: iconFg),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: p.ink,
                            ),
                          ),
                        ),
                        if (item.unread)
                          Container(
                            margin: const EdgeInsets.only(top: 5, left: 8),
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: p.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.message,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.35,
                        color: p.sub,
                      ),
                    ),
                    if (item.timestamp != null) ...[
                      const SizedBox(height: 5),
                      Text(
                        formatDateTime(item.timestamp!),
                        style: TextStyle(fontSize: 12, color: p.sub),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
