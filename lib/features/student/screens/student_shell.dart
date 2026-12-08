import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/app_state.dart';
import '../../../data/notifications_repository.dart';
import '../data/student_repository.dart';
import '../state/student_state.dart';
import '../widgets/student_design.dart';
import 'student_dashboard_screen.dart';
import 'student_details_screen.dart';
import 'student_department_screen.dart';
import 'student_history_screen.dart';
import 'student_notifications_screen.dart';
import 'student_profile_screen.dart';
import 'student_request_screen.dart';
import 'student_review_screen.dart';
import 'student_status_screen.dart';

/// Student area with bottom navigation.
class StudentShell extends StatefulWidget {
  const StudentShell({super.key});

  @override
  State<StudentShell> createState() => _StudentShellState();
}

class _StudentShellState extends State<StudentShell>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final StudentState _state;
  late final AnimationController _tabAnimation;
  double _slideDirection = 1;
  int _index = 0;
  ThemeMode _themeMode = ThemeMode.light;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Reuses the shared ApiClient (and its token) from AppState.
    final app = context.read<AppState>();
    final studentNotifications = app.studentDemo == null
        ? NotificationFeedController(repository: app.notificationsRepository)
        : null;
    _state = StudentState(
      repository:
          app.studentDemo?.repository ?? StudentRepository(app.apiClient),
      email: app.studentUser?.email,
      notifications: studentNotifications,
    );
    _tabAnimation = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
      value: 1,
    );
    unawaited(_state.loadProfile());
    unawaited(_state.refreshDashboard());
    unawaited(_state.notifications?.refresh(quiet: true));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabAnimation.dispose();
    _state.notifications?.dispose();
    _state.dispose();
    super.dispose();
  }

  /// Reload the saved results when the app returns to the foreground.
  /// A normal GET. It never triggers a check.
  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycleState) {
    if (lifecycleState == AppLifecycleState.resumed) {
      unawaited(_state.refreshDashboard(quiet: true));
    }
  }

  /// Switches tab. Opening the Dashboard or Status tab reloads saved results.
  void _goTo(int i) {
    if (i != _index) {
      setState(() {
        _slideDirection = i > _index ? 1 : -1;
        _index = i;
      });
      _tabAnimation.forward(from: 0);
    }
    if (i == 0) {
      unawaited(_state.refreshDashboard(quiet: true));
    } else if (i == 2) {
      unawaited(_state.refreshStatus());
    }
  }

  ThemeData _studentTheme(BuildContext context) {
    final base = Theme.of(context);
    final brightness = switch (_themeMode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system => MediaQuery.platformBrightnessOf(context),
    };
    return studentPreviewTheme(base, brightness: brightness);
  }

  void _push(Widget screen) {
    final theme = _studentTheme(context);
    Widget page(BuildContext context) => Theme(
      data: theme,
      child: ChangeNotifierProvider<StudentState>.value(
        value: _state,
        child: screen,
      ),
    );
    Navigator.push(context, studentSlideRoute(page));
  }

  void _openReview() {
    _push(StudentReviewScreen(onGoToTab: _goTo));
  }

  void _openDetails([String? requestId]) =>
      _push(StudentDetailsScreen(requestId: requestId));

  void _openDepartment(String requestId, DepartmentStatusItem department) =>
      _push(
        StudentDepartmentScreen(requestId: requestId, department: department),
      );

  void _openHistory() =>
      _push(StudentHistoryScreen(onViewRequest: _openDetails));

  void _openNotifications() {
    final controller = _state.notifications;
    if (controller == null) return;
    _push(StudentNotificationsScreen(controller: controller));
  }

  @override
  Widget build(BuildContext context) {
    final tabs = IndexedStack(
      index: _index,
      children: [
        StudentDashboardScreen(
          onNewRequest: () => _goTo(1),
          onViewStatus: () => _goTo(2),
          onViewHistory: _openHistory,
        ),
        StudentRequestScreen(onReview: _openReview),
        StudentStatusScreen(
          onViewDetails: _openDetails,
          onViewDepartment: _openDepartment,
        ),
        StudentProfileScreen(
          themeMode: _themeMode,
          onThemeModeChanged: (mode) => setState(() => _themeMode = mode),
          onOpenNotifications: _state.notifications == null
              ? null
              : _openNotifications,
        ),
      ],
    );
    return ChangeNotifierProvider<StudentState>.value(
      value: _state,
      child: Theme(
        data: _studentTheme(context),
        child: Scaffold(
          body: ClipRect(
            child: SlideTransition(
              position: _tabAnimation
                  .drive(CurveTween(curve: Curves.easeOutCubic))
                  .drive(
                    Tween(
                      begin: Offset(_slideDirection * .1, 0),
                      end: Offset.zero,
                    ),
                  ),
              child: tabs,
            ),
          ),
          bottomNavigationBar: NavigationBar(
            height: 64,
            selectedIndex: _index,
            onDestinationSelected: _goTo,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                label: 'Dashboard',
              ),
              NavigationDestination(
                icon: Icon(Icons.note_add_outlined),
                label: 'Request',
              ),
              NavigationDestination(
                icon: Icon(Icons.checklist),
                label: 'Status',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                label: 'Profile',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
