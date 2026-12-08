import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../routes.dart';
import '../theme/employee_design.dart';

class AppBottomNav extends StatelessWidget {
  final int currentIndex;
  const AppBottomNav({super.key, required this.currentIndex});

  void _onTap(BuildContext context, int index) {
    if (index == currentIndex) return;
    final state = context.read<AppState>();
    switch (index) {
      case 0:
        Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.dashboard,
          (route) => false,
        );
      case 1:
        final active = state.activeRequest;
        final route = active == null
            ? AppRoutes.employeeHistory
            : active.isCompleted
            ? AppRoutes.completion
            : AppRoutes.progress;
        Navigator.pushNamedAndRemoveUntil(context, route, (r) => false);
      case 2:
        Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.employeeNotifications,
          (route) => false,
        );
      case 3:
        Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.employeeProfile,
          (route) => false,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    final unread = context.watch<AppState>().unreadNotificationCount;

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: p.line)),
      ),
      child: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: p.surface,
          surfaceTintColor: Colors.transparent,
          indicatorColor: p.primarySoft,
          height: 68,
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: selected ? p.primary : p.sub,
            );
          }),
          iconTheme: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return IconThemeData(size: 22, color: selected ? p.primary : p.sub);
          }),
        ),
        child: NavigationBar(
          selectedIndex: currentIndex,
          onDestinationSelected: (i) => _onTap(context, i),
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            const NavigationDestination(
              icon: Icon(Icons.checklist_rounded),
              label: 'Clearance',
            ),
            NavigationDestination(
              icon: unread > 0
                  ? Badge(
                      smallSize: 8,
                      backgroundColor: p.bad,
                      child: const Icon(Icons.notifications_none_rounded),
                    )
                  : const Icon(Icons.notifications_none_rounded),
              selectedIcon: const Icon(Icons.notifications_rounded),
              label: 'Alerts',
            ),
            const NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}
