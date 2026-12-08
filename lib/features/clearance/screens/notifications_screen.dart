import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_state.dart';
import '../../../core/routes.dart';
import '../../../core/theme/employee_design.dart';
import '../../../core/widgets/app_bottom_nav.dart';
import '../../../core/widgets/notifications_feed_view.dart';

/// Employee Notifications screen backed by persistent server-side notifications
/// (`GET /api/v1/notifications`, `POST /read`, `POST /read-all`) via the
/// Employee-scoped `AppState.employeeNotifications` controller.
class EmployeeNotificationsScreen extends StatelessWidget {
  const EmployeeNotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    final state = context.watch<AppState>();
    final ctrl = state.employeeNotifications;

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
          if (ctrl.unreadCount > 0)
            TextButton(
              onPressed: ctrl.marking ? null : ctrl.markAllRead,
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
        child: NotificationsFeedView(
          controller: ctrl,
          onNotificationTap: (item) {
            if (item.type == 'CERTIFICATE_ISSUED') {
              Navigator.pushNamed(context, AppRoutes.certificate);
            } else if (item.type == 'COMPLETED') {
              Navigator.pushNamed(context, AppRoutes.completion);
            } else {
              Navigator.pushNamed(context, AppRoutes.progress);
            }
          },
        ),
      ),
      bottomNavigationBar: const AppBottomNav(currentIndex: 2),
    );
  }
}
