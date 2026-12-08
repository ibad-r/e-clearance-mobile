import 'package:flutter/material.dart';
import '../models/employee.dart';
import '../models/clearance_request.dart';
import '../data/clearance_repository.dart';
import '../data/employee_signup_repository.dart';
import '../data/profile_repository.dart';
import '../features/student/data/student_demo_auth.dart';
import 'auth/auth_repository.dart';
import 'auth/auth_user.dart';
import 'network/api_client.dart';
import 'network/api_exception.dart';

enum EmployeeNotificationTone { info, ok, bad }

/// Notification item derived strictly from real backend case state (no fake
/// server push notifications).
class EmployeeNotification {
  const EmployeeNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.timestamp,
    required this.tone,
    required this.unread,
    required this.targetRoute,
    this.stageStepOrder,
  });

  final String id;
  final String title;
  final String message;
  final DateTime? timestamp;
  final EmployeeNotificationTone tone;
  final bool unread;
  final String targetRoute;
  final int? stageStepOrder;
}

class AppState extends ChangeNotifier {
  AppState({
    ApiClient? apiClient,
    AuthRepository? auth,
    ProfileRepository? profile,
    ClearanceRepository? clearance,
    EmployeeSignupService? employeeSignup,
    StudentDemoAuth? studentDemo,
  }) : _api = apiClient ?? ApiClient() {
    _auth = auth ?? AuthRepository(apiClient: _api);
    _profile = profile ?? ProfileRepository(apiClient: _api);
    _clearance = clearance ?? ApiClearanceRepository(apiClient: _api);
    _employeeSignup = employeeSignup ?? EmployeeSignupRepository(_api);
    this.studentDemo =
        studentDemo ??
        (const bool.fromEnvironment('STUDENT_DEMO') ? StudentDemoAuth() : null);
    _api.onUnauthorized = _handleSessionExpired;
  }

  final ApiClient _api;
  late final AuthRepository _auth;
  late final ProfileRepository _profile;
  late final ClearanceRepository _clearance;
  late final EmployeeSignupService _employeeSignup;
  late final StudentDemoAuth? studentDemo;

  /// Shared HTTP client. The Student module reuses it, so there is only one
  /// client and one token store in the app.
  ApiClient get apiClient => _api;

  /// Employee OTP signup service backed by the shared [ApiClient].
  EmployeeSignupService get employeeSignup => _employeeSignup;

  ThemeMode _themeMode = ThemeMode.light;
  ThemeMode get themeMode => _themeMode;

  void setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
  }

  Employee? employee;

  /// Set when a Student is signed in. Employee data is not touched.
  AuthUser? studentUser;
  bool get isStudentSignedIn => studentUser != null;

  /// All Employee clearance cases returned by `GET /employee/cases`, newest-first.
  List<ClearanceRequest> cases = const [];

  /// The employee's current case, loaded from the backend.
  ClearanceRequest? activeRequest;

  /// Set when loading cases fails (for example no network).
  String? casesError;

  /// Becomes true when the server says the login token has expired.
  bool sessionExpired = false;

  /// Set briefly after Employee signup completes so Login shows confirmation.
  bool employeeSignupJustCompleted = false;

  /// True while a submit request is running. Prevents duplicate submissions.
  bool _submitting = false;
  bool get isSubmitting => _submitting;

  /// True while a department recheck request is in flight.
  bool _rechecking = false;
  bool get isRechecking => _rechecking;

  int _caseReadSequence = 0;
  Set<String> _knownCaseIds = {};
  Set<String>? _casesBeforeUncertainSubmit;
  final Set<String> _readNotificationIds = {};

  // Form values live here, so they survive moving between screens.
  final ClearanceDraft draft = ClearanceDraft();

  bool get hasActiveRequest => activeRequest != null;

  Future<void> login(String email, String password) async {
    _clearLocalData();
    if (studentDemo case final demo?) await demo.logout();
    final user = await _auth.login(email: email, password: password);
    try {
      final profile = await _profile.getProfile();
      employee = Employee.fromProfile(profile, email: user.email);
    } catch (_) {
      // Never stay half logged in.
      await _auth.logout();
      rethrow;
    }
    sessionExpired = false;
    await _loadCasesQuietly();
    notifyListeners();
  }

  /// Student sign-in with the confirmed email/SAP identifier and password. If
  /// the account is not a STUDENT, AuthRepository throws a ROLE_MISMATCH error
  /// and saves nothing.
  Future<void> studentLogin(String identifier, String password) async {
    _clearLocalData();
    final demo = studentDemo;
    final user = demo == null
        ? await _auth.studentLogin(identifier: identifier, password: password)
        : await demo.login(identifier, password);
    studentUser = user;
    sessionExpired = false;
    notifyListeners();
  }

  /// Call when the app starts. Returns true if a saved session is still valid.
  Future<bool> restoreSession() async {
    final localUser = await studentDemo?.restoreSession();
    if (localUser != null) {
      studentUser = localUser;
      sessionExpired = false;
      notifyListeners();
      return true;
    }
    final user = await _auth.restoreSession();
    if (user == null) return false;
    // A saved Student session must not be treated as an Employee session.
    if (user.role == 'STUDENT') {
      studentUser = user;
      sessionExpired = false;
      notifyListeners();
      return true;
    }
    final profile = await _profile.getProfile();
    employee = Employee.fromProfile(profile, email: user.email);
    sessionExpired = false;
    await _loadCasesQuietly();
    notifyListeners();
    return true;
  }

  /// Loads the Employee's saved cases in the backend's newest-first order.
  Future<void> refreshCases() => _loadCases();

  Future<void> _loadCases({bool notify = true}) async {
    final read = ++_caseReadSequence;
    final cases = await _clearance.listCases();
    if (read != _caseReadSequence) return;
    _rememberCases(cases);
    if (notify) notifyListeners();
  }

  void _rememberCases(List<ClearanceRequest> loadedCases) {
    cases = List<ClearanceRequest>.unmodifiable(loadedCases);
    _knownCaseIds = loadedCases.map((item) => item.caseId).toSet();
    final visible = loadedCases.where((item) => item.status != 'CANCELLED');
    activeRequest =
        visible.where((item) => item.status != 'COMPLETED').firstOrNull ??
        visible.firstOrNull;
    casesError = null;
  }

  void _upsertCase(ClearanceRequest saved) {
    activeRequest = saved;
    final updated = List<ClearanceRequest>.of(cases);
    final idx = updated.indexWhere((c) => c.caseId == saved.caseId);
    if (idx >= 0) {
      updated[idx] = saved;
    } else {
      updated.insert(0, saved);
    }
    cases = List<ClearanceRequest>.unmodifiable(updated);
    _knownCaseIds.add(saved.caseId);
    casesError = null;
  }

  /// Notifications derived exclusively from loaded backend clearance cases.
  List<EmployeeNotification> get notifications {
    final list = <EmployeeNotification>[];
    final current = activeRequest;
    if (current != null) {
      if (current.isCompleted) {
        final id = 'completed:${current.caseId}';
        list.add(
          EmployeeNotification(
            id: id,
            title: 'Clearance completed',
            message:
                'All ${current.stageCount} areas are cleared or not applicable for ${current.id}.',
            timestamp: current.completedAt ?? current.submittedAt,
            tone: EmployeeNotificationTone.ok,
            unread: !_readNotificationIds.contains(id),
            targetRoute: '/clearance/completed',
          ),
        );
      } else {
        final step = current.currentStep;
        if (step != null && step.status == StepStatus.outstanding) {
          final reason =
              current.openIssueFor(step)?.reason ??
              step.note ??
              'Action required to continue clearance.';
          final id = 'action:${current.caseId}:${step.stepOrder}:$reason';
          list.add(
            EmployeeNotification(
              id: id,
              title: 'Action required · ${step.department}',
              message: reason,
              timestamp: step.lastCheckedAt ?? current.submittedAt,
              tone: EmployeeNotificationTone.bad,
              unread: !_readNotificationIds.contains(id),
              targetRoute: '/clearance/progress',
              stageStepOrder: step.stepOrder,
            ),
          );
        }
        for (final cleared in current.steps.reversed) {
          if (cleared.status == StepStatus.cleared) {
            final id = 'cleared:${current.caseId}:${cleared.stepOrder}';
            list.add(
              EmployeeNotification(
                id: id,
                title: 'Department cleared',
                message: '${cleared.department} is cleared.',
                timestamp: cleared.clearedAt ?? cleared.lastCheckedAt,
                tone: EmployeeNotificationTone.ok,
                unread: !_readNotificationIds.contains(id),
                targetRoute: '/clearance/progress',
                stageStepOrder: cleared.stepOrder,
              ),
            );
          }
        }
      }
      final submitId = 'submitted:${current.caseId}';
      list.add(
        EmployeeNotification(
          id: submitId,
          title: 'Clearance request submitted',
          message: 'Request ${current.id} was recorded for sequential review.',
          timestamp: current.submittedAt,
          tone: EmployeeNotificationTone.info,
          unread: !_readNotificationIds.contains(submitId),
          targetRoute: '/clearance/progress',
        ),
      );
    }
    return list;
  }

  int get unreadNotificationCount =>
      notifications.where((n) => n.unread).length;

  void markNotificationRead(String id) {
    if (_readNotificationIds.add(id)) {
      notifyListeners();
    }
  }

  void markAllNotificationsRead() {
    var changed = false;
    for (final n in notifications) {
      if (_readNotificationIds.add(n.id)) changed = true;
    }
    if (changed) notifyListeners();
  }

  /// Calls `POST /api/v1/employee/cases/{caseId}/recheck` and updates local
  /// state strictly from the backend response. Never mutates stage status locally.
  Future<ClearanceRequest> recheckClearance({
    required String caseId,
    required String departmentId,
  }) async {
    if (_rechecking) {
      throw const ApiException(
        message: 'A clearance recheck is already in progress.',
      );
    }
    _rechecking = true;
    notifyListeners();
    try {
      final read = ++_caseReadSequence;
      final updated = await _clearance.recheckClearance(
        caseId: caseId,
        departmentId: departmentId,
      );
      if (read == _caseReadSequence) {
        _upsertCase(updated);
      }
      return updated;
    } on ApiException catch (e) {
      if (e.isStageChanged) {
        try {
          await refreshActiveCase();
        } catch (_) {}
      }
      rethrow;
    } finally {
      _rechecking = false;
      notifyListeners();
    }
  }

  Future<void> _loadCasesQuietly() async {
    try {
      await _loadCases(notify: false);
    } on ApiException catch (e) {
      casesError = e.message;
    }
  }

  /// Reloads the current case from GET /employee/cases/:caseId.
  /// If no case is known yet, loads the list instead.
  Future<void> refreshActiveCase() async {
    final current = activeRequest;
    if (current == null) {
      await refreshCases();
      return;
    }
    final read = ++_caseReadSequence;
    final saved = await _clearance.getCase(current.caseId);
    if (read != _caseReadSequence) return;
    _upsertCase(saved);
    notifyListeners();
  }

  Future<void> logout() async {
    if (studentDemo case final demo?) await demo.logout();
    await _auth.logout();
    _clearLocalData();
    notifyListeners();
  }

  void _handleSessionExpired() {
    _auth.logout();
    _clearLocalData();
    sessionExpired = true;
    notifyListeners();
  }

  void _clearLocalData() {
    employee = null;
    studentUser = null;
    cases = const [];
    activeRequest = null;
    casesError = null;
    draft.clear();
    _caseReadSequence++;
    _knownCaseIds.clear();
    _casesBeforeUncertainSubmit = null;
    _readNotificationIds.clear();
  }

  /// Submits the request and keeps the draft if the server does not confirm it.
  Future<void> submit() async {
    if (_submitting) return;

    final owner = employee;
    _submitting = true;
    notifyListeners();
    try {
      final previousIds = _casesBeforeUncertainSubmit;
      if (previousIds != null) {
        final cases = await _clearance.listCases();
        if (!identical(employee, owner)) return;
        _caseReadSequence++;
        _rememberCases(cases);
        _casesBeforeUncertainSubmit = null;

        final saved = cases
            .where(
              (item) =>
                  !previousIds.contains(item.caseId) &&
                  item.status != 'CANCELLED' &&
                  item.lastWorkingDay == draft.lastWorkingDay &&
                  item.reason == draft.reason?.trim() &&
                  item.remarks == draft.remarks.trim(),
            )
            .firstOrNull;
        if (saved != null) {
          activeRequest = saved;
          draft.clear();
          return;
        }
        if (activeRequest != null && activeRequest!.status != 'COMPLETED') {
          throw ApiException(
            message: 'You already have an active clearance case.',
            statusCode: 409,
            code: 'ACTIVE_CASE_EXISTS',
          );
        }
      }

      final caseIdsAtSubmit = Set<String>.of(_knownCaseIds);
      try {
        final saved = await _clearance.submit(draft);
        if (!identical(employee, owner)) return;
        _caseReadSequence++;
        _upsertCase(saved);
        draft.clear();
      } on ApiException catch (e) {
        if (identical(employee, owner) &&
            (e.isNetworkError || e.isServerError)) {
          _casesBeforeUncertainSubmit = caseIdsAtSubmit;
        }
        rethrow;
      }
    } finally {
      _submitting = false;
      notifyListeners();
    }
  }
}
