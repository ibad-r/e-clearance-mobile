import 'package:flutter/material.dart';
import '../features/auth/screens/employee_signup_screen.dart';
import '../features/auth/screens/login_screen.dart';
import '../features/clearance/screens/certificate_screen.dart';
import '../features/clearance/screens/completion_screen.dart';
import '../features/clearance/screens/dashboard_screen.dart';
import '../features/clearance/screens/history_screen.dart';
import '../features/clearance/screens/new_clearance_screen.dart';
import '../features/clearance/screens/notifications_screen.dart';
import '../features/clearance/screens/profile_screen.dart';
import '../features/clearance/screens/progress_screen.dart';
import '../features/clearance/screens/review_screen.dart';
import '../features/clearance/screens/success_screen.dart';
import '../features/role_selection/role_selection_screen.dart';
import '../features/student/screens/student_access_denied_screen.dart';
import '../features/student/screens/student_login_screen.dart';
import '../features/student/screens/student_shell.dart';

class AppRoutes {
  // Shared entry
  static const roleSelection = '/role-selection';

  // Employee
  static const login = '/';
  static const employeeSignup = '/employee/signup';
  static const dashboard = '/dashboard';
  static const newClearance = '/clearance/new';
  static const review = '/clearance/review';
  static const success = '/clearance/success';
  static const progress = '/clearance/progress';
  static const completion = '/clearance/completed';
  static const certificate = '/clearance/certificate';
  static const employeeHistory = '/clearance/history';
  static const employeeNotifications = '/employee/notifications';
  static const employeeProfile = '/employee/profile';

  // Student (untouched)
  static const studentLogin = '/student/login';
  static const studentHome = '/student/home';
  static const studentAccessDenied = '/student/access-denied';

  static Map<String, WidgetBuilder> get table => {
    roleSelection: (_) => const RoleSelectionScreen(),
    login: (_) => const LoginScreen(),
    employeeSignup: (_) => const EmployeeSignupScreen(),
    dashboard: (_) => const DashboardScreen(),
    newClearance: (_) => const NewClearanceScreen(),
    review: (_) => const ReviewScreen(),
    success: (_) => const SuccessScreen(),
    progress: (_) => const ProgressScreen(),
    completion: (_) => const CompletionScreen(),
    certificate: (_) => const CertificateScreen(),
    employeeHistory: (_) => const EmployeeHistoryScreen(),
    employeeNotifications: (_) => const EmployeeNotificationsScreen(),
    employeeProfile: (_) => const EmployeeProfileScreen(),
    studentLogin: (_) => const StudentLoginScreen(),
    studentHome: (_) => const StudentShell(),
    studentAccessDenied: (_) => const StudentAccessDeniedScreen(),
  };
}
