import 'package:flutter/material.dart';

import '../../../core/theme/employee_design.dart';
import '../../../core/widgets/notifications_feed_view.dart';
import '../../../data/notifications_repository.dart';

/// Student persistent in-app notifications screen backed by a Student-scoped
/// [NotificationFeedController] (completely isolated from Employee state).
class StudentNotificationsScreen extends StatelessWidget {
  const StudentNotificationsScreen({super.key, required this.controller});

  final NotificationFeedController controller;

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(
          backgroundColor: p.bg,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          iconTheme: IconThemeData(color: p.ink),
          title: Text(
            'Notifications',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: p.ink,
            ),
          ),
          actions: [
            if (controller.unreadCount > 0)
              TextButton(
                onPressed: controller.marking ? null : controller.markAllRead,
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
        body: NotificationsFeedView(controller: controller),
      ),
    );
  }
}
