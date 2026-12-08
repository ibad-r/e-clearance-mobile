import 'dart:async';

import 'package:flutter/foundation.dart';
import '../../../core/network/api_exception.dart';
import '../../../data/notifications_repository.dart';
import '../data/student_demo_repository.dart';
import '../data/student_repository.dart';
import '../models/student_api_models.dart';

enum ClearanceReason { degreeCompleted, discontinuingStudies }

extension ClearanceReasonLabel on ClearanceReason {
  String get label => this == ClearanceReason.degreeCompleted
      ? 'Degree Completed'
      : 'Discontinuing Studies';

  /// Literal sent to the server (confirmed contract values).
  String get apiValue => this == ClearanceReason.degreeCompleted
      ? StudentReasons.degreeCompleted
      : StudentReasons.discontinuingStudies;
}

enum LoadState { loading, ready, error }

enum SubmitOutcome { success, conflict, failed }

enum DepartmentStatus {
  pending,
  waiting,
  inReview,
  cleared,
  actionRequired,
  notRequired,

  /// Applicability not decided yet (for example Laboratory).
  undetermined,
  unknown,
}

/// Only the request-specific reason is editable.
class StudentRequestDraft {
  ClearanceReason? reason;
  String? registrationNumber;
  String? fatherName;
  String? program;
  String? semester;

  void clear() {
    reason = null;
    registrationNumber = null;
    fatherName = null;
    program = null;
    semester = null;
  }
}

class StudentProfile {
  const StudentProfile({
    required this.name,
    required this.sapId,
    required this.registrationNumber,
    required this.fatherName,
    required this.program,
    required this.semester,
    this.email,
  });

  final String name;
  final String sapId;
  final String registrationNumber;
  final String fatherName;
  final String program;
  final String semester;
  final String? email;

  factory StudentProfile.fromDto(StudentProfileDto dto, {String? email}) =>
      StudentProfile(
        name: dto.studentName,
        sapId: dto.sapId,
        registrationNumber: dto.registrationNumber,
        fatherName: dto.fatherName,
        program: dto.program,
        semester: dto.semester,
        email: email,
      );
}

class StudentHistoryItem {
  const StudentHistoryItem({
    required this.referenceNumber,
    required this.type,
    required this.dateLabel,
    required this.statusLabel,
    this.requestId,
  });

  final String referenceNumber;
  final String type;
  final String dateLabel;
  final String statusLabel;

  /// Internal UUID, used for the detail request.
  final String? requestId;
}

/// The real result returned by the server after a request is submitted.
class StudentSubmission {
  const StudentSubmission({
    required this.referenceNumber,
    required this.submittedOn,
    required this.status,
    this.completed = false,
  });

  final String referenceNumber;
  final String submittedOn;
  final String status;

  /// True when the server completed the request automatically at submit.
  final bool completed;
}

/// One department's status as reported by the server.
class DepartmentStatusItem {
  const DepartmentStatusItem({
    required this.name,
    required this.status,
    this.updateText,
    this.code,
    this.reason,
  });

  final String name;
  final DepartmentStatus status;
  final String? updateText;

  /// Backend department code, for example LIBRARY.
  final String? code;

  /// Backend-approved Student-visible reason. Plain text only.
  final String? reason;
}

/// The student's request and department statuses.
class StudentRequestStatus {
  const StudentRequestStatus({
    required this.requestId,
    required this.referenceNumber,
    required this.submittedOn,
    required this.overallStatus,
    required this.departments,
    this.reasonLabel,
    this.completed = false,
  });

  final String requestId;
  final String referenceNumber;
  final String submittedOn;
  final String overallStatus;
  final List<DepartmentStatusItem> departments;
  final String? reasonLabel;
  final bool completed;
}

/// Progress counts from GET /student/dashboard.
class StudentProgress {
  const StudentProgress({
    required this.requiredCount,
    required this.clearedRequiredCount,
    required this.actionRequiredCount,
    required this.notRequiredCount,
    required this.undeterminedCount,
  });

  final int requiredCount;
  final int clearedRequiredCount;
  final int actionRequiredCount;
  final int notRequiredCount;
  final int undeterminedCount;

  factory StudentProgress.fromDto(StudentProgressDto d) => StudentProgress(
    requiredCount: d.requiredCount,
    clearedRequiredCount: d.clearedRequiredCount,
    actionRequiredCount: d.actionRequiredCount,
    notRequiredCount: d.notRequiredCount,
    undeterminedCount: d.undeterminedCount,
  );

  factory StudentProgress.fromDepartments(List<DepartmentDto> departments) {
    final required = departments.where(
      (item) =>
          item.applicability == DepartmentApplicability.mandatory &&
          !item.isExempt,
    );
    return StudentProgress(
      requiredCount: required.length,
      clearedRequiredCount: required
          .where((item) => item.status == DepartmentApiStatus.cleared)
          .length,
      actionRequiredCount: required
          .where((item) => item.status == DepartmentApiStatus.actionRequired)
          .length,
      notRequiredCount: departments.where((item) => item.isExempt).length,
      undeterminedCount: departments
          .where((item) => item.isUndetermined)
          .length,
    );
  }
}

/// Full request record from GET /student/requests/{id}.
class StudentRequestDetail {
  const StudentRequestDetail({
    required this.referenceNumber,
    required this.submittedOn,
    required this.overallStatus,
    required this.reasonLabel,
    required this.departments,
    this.studentName,
    this.sapId,
    this.registrationNumber,
    this.fatherName,
    this.program,
    this.semester,
  });

  final String referenceNumber;
  final String submittedOn;
  final String overallStatus;
  final String reasonLabel;
  final List<DepartmentStatusItem> departments;
  final String? studentName;
  final String? sapId;
  final String? registrationNumber;
  final String? fatherName;
  final String? program;
  final String? semester;
}

// ---------------------------------------------------------------------------
// Mapping helpers (server data -> UI models)
// ---------------------------------------------------------------------------
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _fmtDate(DateTime? d) {
  if (d == null) return 'Not available';
  final l = d.toLocal();
  return '${l.day} ${_months[l.month - 1]} ${l.year}';
}

String _reasonLabel(String raw) => switch (raw) {
  StudentReasons.degreeCompleted => 'Degree Completed',
  StudentReasons.discontinuingStudies => 'Discontinuing Studies',
  _ => raw,
};

String _parentLabel(StudentRequestSummaryDto s) => switch (s.status) {
  RequestParentStatus.inProgress => 'In progress',
  RequestParentStatus.completed => 'Completed',
  RequestParentStatus.cancelled => 'Cancelled',
  RequestParentStatus.unknown => s.isActive ? 'In progress' : 'Closed',
};

DepartmentStatus _mapStatus(DepartmentApiStatus s) => switch (s) {
  DepartmentApiStatus.pending => DepartmentStatus.pending,
  DepartmentApiStatus.waiting => DepartmentStatus.waiting,
  DepartmentApiStatus.inReview => DepartmentStatus.inReview,
  DepartmentApiStatus.cleared => DepartmentStatus.cleared,
  DepartmentApiStatus.actionRequired => DepartmentStatus.actionRequired,
  DepartmentApiStatus.notRequired => DepartmentStatus.notRequired,
  DepartmentApiStatus.unknown => DepartmentStatus.unknown,
};

/// Undetermined is checked first so it is never shown as cleared or exempt.
DepartmentStatusItem _toDept(DepartmentDto d) => DepartmentStatusItem(
  code: d.code,
  name: d.displayName,
  status: d.status == DepartmentApiStatus.waiting
      ? DepartmentStatus.waiting
      : d.isUndetermined
      ? DepartmentStatus.undetermined
      : d.isExempt
      ? DepartmentStatus.notRequired
      : _mapStatus(d.status),
  updateText: d.updatedAt == null ? null : 'Updated ${_fmtDate(d.updatedAt)}',
  reason: d.visibleReason,
);

StudentRequestStatus _toStatus(
  StudentRequestSummaryDto s,
  List<DepartmentDto> deps,
) => StudentRequestStatus(
  requestId: s.id,
  referenceNumber: s.requestReference,
  submittedOn: _fmtDate(s.submittedAt),
  overallStatus: _parentLabel(s),
  departments: deps.map(_toDept).toList(),
  reasonLabel: _reasonLabel(s.reason),
  completed: s.status == RequestParentStatus.completed,
);

StudentHistoryItem _toHistory(StudentRequestSummaryDto s) => StudentHistoryItem(
  requestId: s.id,
  referenceNumber: s.requestReference,
  type: _reasonLabel(s.reason),
  dateLabel: _fmtDate(s.closedAt ?? s.submittedAt),
  statusLabel: _parentLabel(s),
);

StudentRequestDetail _toDetail(StudentRequestDto d) => StudentRequestDetail(
  referenceNumber: d.summary.requestReference,
  submittedOn: _fmtDate(d.summary.submittedAt),
  overallStatus: _parentLabel(d.summary),
  reasonLabel: _reasonLabel(d.summary.reason),
  departments: d.departments.map(_toDept).toList(),
  studentName: d.studentName,
  sapId: d.sapId,
  registrationNumber: d.registrationNumber,
  fatherName: d.fatherName,
  program: d.program,
  semester: d.semester,
);

/// Safe message for the UI. Never shows raw server details.
String _friendly(ApiException e) {
  if (e.isNetworkError) return e.message;
  if (e.isUnauthorized) return 'Your session has expired. Please log in again.';
  if (e.isForbidden) return 'You do not have access to this information.';
  if (e.isNotFound) return 'The requested record was not found.';
  if (e.isConflict) {
    return 'This action conflicts with an existing request. '
        'Please refresh and try again.';
  }
  if (e.isValidation) {
    return 'Some of the information is not valid. Please check and try again.';
  }
  if (e.statusCode == 503) {
    return 'The clearance service is temporarily unavailable. '
        'Please try again shortly.';
  }
  if (e.isServerError) return 'Server error. Please try again later.';
  return 'Something went wrong. Please try again.';
}

// ---------------------------------------------------------------------------
// State
// ---------------------------------------------------------------------------
class StudentState extends ChangeNotifier {
  StudentState({
    required StudentDataSource repository,
    String? email,
    this.notifications,
  }) : _repo = repository,
       _email = email;

  final StudentDataSource _repo;
  final String? _email;

  /// Student-scoped persistent notification feed (isolated from Employee state).
  final NotificationFeedController? notifications;
  bool _disposed = false;
  int _dashboardRead = 0;
  int _detailRead = 0;

  /// Set after an uncertain submit (timeout or unreadable reply). The dashboard
  /// must be refreshed before another submit is allowed.
  bool _mustRefreshFirst = false;
  String? _closedBeforeSubmit;
  bool _hadDashboardBeforeSubmit = false;

  StudentProfile? profile;
  LoadState profileLoad = LoadState.loading;
  String? profileError;
  bool _loadingProfile = false;
  bool get hasVerifiedProfile =>
      profileLoad == LoadState.ready && profile != null;

  LoadState dashboardLoad = LoadState.loading;
  String? dashboardError;
  String? statusRefreshError;
  bool hasActiveRequest = false;
  StudentRequestStatus? currentRequest;
  StudentProgress? progress;
  int closedRequestCount = 0;
  StudentHistoryItem? latestClosed;

  /// Saved results of the latest closed request (for example one that was
  /// completed automatically at submit). Null if it could not be loaded.
  StudentRequestStatus? latestClosedStatus;

  /// The request to show: the active one, or else the latest closed one.
  StudentRequestStatus? get displayRequest =>
      currentRequest ?? latestClosedStatus;

  StudentDemoRepository? get _demo => switch (_repo) {
    final StudentDemoRepository repository => repository,
    _ => null,
  };
  bool get isDemo => _demo != null;
  DepartmentStatusItem? get blockingDepartment => currentRequest?.departments
      .where(
        (department) => department.status == DepartmentStatus.actionRequired,
      )
      .firstOrNull;
  bool get canRecheck =>
      currentRequest != null && (!isDemo || blockingDepartment != null);
  bool get canSubmitEvidence =>
      isDemo && blockingDepartment?.code == StudentDemoRepository.feeDepartment;
  StudentEvidence? evidence;
  StudentRecheckMode recheckMode = StudentRecheckMode.auto;
  bool isRechecking = false;
  bool isUpdatingEvidence = false;
  bool certificateAvailable = false;
  bool isConfirmingCertificate = false;
  String? evidenceError;
  String? recheckError;

  void selectRecheckMode(StudentRecheckMode mode) {
    if (isRechecking) return;
    recheckMode = mode;
    recheckError = null;
    notifyListeners();
  }

  Future<void> updateEvidence(StudentEvidenceStatus status) async {
    final repository = _demo;
    final request = currentRequest;
    if (repository == null ||
        request == null ||
        !canSubmitEvidence ||
        isUpdatingEvidence ||
        isRechecking) {
      return;
    }
    isUpdatingEvidence = true;
    evidenceError = null;
    notifyListeners();
    try {
      await repository.updateEvidence(request.requestId, status);
      evidence = await repository.fetchEvidence(request.requestId);
    } on ApiException catch (error) {
      evidenceError = error.message;
    } catch (_) {
      evidenceError = 'Could not update your evidence. Please try again.';
    } finally {
      isUpdatingEvidence = false;
      notifyListeners();
    }
  }

  Future<void> recheck() async {
    final repository = _demo;
    final request = currentRequest;
    if (request == null || !canRecheck || isRechecking || isUpdatingEvidence) {
      return;
    }
    isRechecking = true;
    recheckError = null;
    final mode = recheckMode;
    notifyListeners();
    try {
      final result = repository == null
          ? await _repo.recheck(request.requestId)
          : await repository.recheck(request.requestId, mode: mode);
      if (_disposed) return;
      if (result.summary.id != request.requestId) {
        throw const ApiException(
          message: 'Unexpected response from the clearance service.',
        );
      }
      _dashboardRead++;
      final summary = result.summary;
      final status = _toStatus(summary, result.departments);
      hasActiveRequest = summary.isActive;
      if (summary.isActive) {
        currentRequest = status;
        progress = StudentProgress.fromDepartments(result.departments);
        if (repository != null) {
          recheckError =
              'The issue is still unresolved. Resolve it and try again.';
        }
      } else {
        currentRequest = null;
        progress = null;
        if (latestClosed?.requestId != summary.id) closedRequestCount++;
        latestClosed = _toHistory(summary);
        latestClosedStatus = status;
        evidence = null;
        certificateAvailable = false;
        history = [
          latestClosed!,
          ...history.where((item) => item.requestId != summary.id),
        ];
      }
      if (detailRequestId == summary.id) {
        _detailRead++;
        detail = _toDetail(result);
        detailLoad = LoadState.ready;
        detailError = null;
      }
      dashboardLoad = LoadState.ready;
      dashboardError = null;
      notifyListeners();
      if (repository == null) {
        await Future.wait([
          refreshDashboard(quiet: true),
          loadHistory(quiet: true),
          if (notifications != null) notifications!.refresh(quiet: true),
        ]);
      } else if (historyLoad == LoadState.ready) {
        await loadHistory(quiet: true);
      }
    } on ApiException catch (error) {
      recheckError = error.statusCode == 503
          ? 'Unable to verify right now. Your previous clearance status is still available. Please try again.'
          : error.code == 'RECHECK_NOT_SUPPORTED'
          ? 'This request does not support recheck.'
          : _friendly(error);
    } catch (_) {
      recheckError = 'Could not recheck your clearance. Please try again.';
    } finally {
      isRechecking = false;
      notifyListeners();
    }
  }

  Future<void> confirmCertificate() async {
    final repository = _demo;
    final request = displayRequest;
    if (repository == null ||
        request == null ||
        !request.completed ||
        certificateAvailable ||
        isConfirmingCertificate) {
      return;
    }
    isConfirmingCertificate = true;
    notifyListeners();
    try {
      await repository.confirmCertificate(request.requestId);
      certificateAvailable = await repository.certificateAvailable(
        request.requestId,
      );
    } catch (_) {
      recheckError =
          'Could not check certificate availability. Please try again.';
    } finally {
      isConfirmingCertificate = false;
      notifyListeners();
    }
  }

  LoadState historyLoad = LoadState.loading;
  String? historyError;
  List<StudentHistoryItem> history = const [];

  LoadState detailLoad = LoadState.loading;
  String? detailError;
  StudentRequestDetail? detail;
  String? detailRequestId;

  StudentSubmission? lastSubmission;
  final StudentRequestDraft draft = StudentRequestDraft();
  bool isSubmitting = false;
  String? submitError;

  StudentProfile? get requestProfile {
    final saved = profile;
    if (saved == null || !isDemo) return saved;
    return StudentProfile(
      name: saved.name,
      sapId: saved.sapId,
      registrationNumber: draft.registrationNumber ?? saved.registrationNumber,
      fatherName: draft.fatherName ?? saved.fatherName,
      program: draft.program ?? saved.program,
      semester: draft.semester ?? saved.semester,
      email: saved.email,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    // A request can finish after the screen is gone (for example after logout).
    if (!_disposed) super.notifyListeners();
  }

  // ---- Profile: GET /student/profile ----
  Future<void> loadProfile() async {
    if (_loadingProfile) return;
    _loadingProfile = true;
    profileLoad = LoadState.loading;
    profile = null;
    profileError = null;
    notifyListeners();
    try {
      final p = await _repo.fetchProfile();
      if (_disposed) return;
      profile = StudentProfile.fromDto(p, email: _email);
      profileLoad = LoadState.ready;
    } on ApiException catch (e) {
      profileLoad = LoadState.error;
      profileError = e.isNotFound
          ? 'Your student profile was not found. Contact the administration.'
          : _friendly(e);
    } catch (_) {
      profileLoad = LoadState.error;
      profileError = 'Could not load your profile. Please try again.';
    } finally {
      _loadingProfile = false;
      notifyListeners();
    }
  }

  // ---- Dashboard: GET /student/dashboard ----
  /// [quiet] keeps the data already on screen if this refresh fails
  /// (used when the app returns to the foreground and after a submit).
  Future<void> refreshDashboard({bool quiet = false}) async {
    final read = ++_dashboardRead;
    if (dashboardLoad != LoadState.ready) {
      dashboardLoad = LoadState.loading;
      dashboardError = null;
      notifyListeners();
    }
    try {
      final dto = await _repo.fetchDashboard();
      final active = dto.activeRequest;
      final closed = dto.latestClosedRequest;
      final closedStatus = active == null && closed != null
          ? await _loadClosedStatus(closed)
          : null;
      final demo = _demo;
      final savedEvidence = demo != null && active != null
          ? await demo.fetchEvidence(active.id)
          : null;
      final certificate = demo != null && closedStatus?.completed == true
          ? await demo.certificateAvailable(closedStatus!.requestId)
          : false;
      if (_disposed || read != _dashboardRead) return;
      // Only /student/profile updates verified form data. Dashboard loads are independent.
      hasActiveRequest = active != null;
      currentRequest = active == null
          ? null
          : _toStatus(active, dto.departments);
      final p = dto.progress;
      progress = p == null ? null : StudentProgress.fromDto(p);
      closedRequestCount = dto.closedRequestCount;
      latestClosed = closed == null ? null : _toHistory(closed);
      latestClosedStatus =
          closedStatus ??
          (latestClosedStatus?.requestId == closed?.id && active == null
              ? latestClosedStatus
              : null);
      evidence = savedEvidence;
      certificateAvailable = certificate;

      dashboardLoad = LoadState.ready;
      dashboardError = null;
    } on ApiException catch (e) {
      if (_disposed || read != _dashboardRead) return;
      // A failed load is an error, never "no active request".
      if (!(quiet && dashboardLoad == LoadState.ready)) {
        dashboardLoad = LoadState.error;
        dashboardError = _friendly(e);
      }
    } catch (_) {
      if (_disposed || read != _dashboardRead) return;
      if (!(quiet && dashboardLoad == LoadState.ready)) {
        dashboardLoad = LoadState.error;
        dashboardError = 'Unexpected error. Please try again.';
      }
    }
    notifyListeners();
  }

  Future<StudentRequestStatus?> _loadClosedStatus(
    StudentRequestSummaryDto closed,
  ) async {
    try {
      final full = await _repo.fetchRequest(closed.id);
      return _toStatus(full.summary, full.departments);
    } catch (_) {
      // The history card is still shown; department results are just missing.
      return null;
    }
  }

  Future<void> refreshStatus() async {
    statusRefreshError = null;
    await refreshDashboard(quiet: true);
    final request = currentRequest;
    if (_disposed || request == null || isDemo) return;
    final read = _dashboardRead;
    try {
      final result = await _repo.fetchRequest(request.requestId);
      if (_disposed || read != _dashboardRead) return;
      if (result.summary.isActive) {
        currentRequest = _toStatus(result.summary, result.departments);
        progress = StudentProgress.fromDepartments(result.departments);
      } else {
        await refreshDashboard(quiet: true);
      }
    } on ApiException catch (error) {
      if (_disposed || read != _dashboardRead) return;
      statusRefreshError = _friendly(error);
    } catch (_) {
      if (_disposed || read != _dashboardRead) return;
      statusRefreshError = 'Could not refresh the request. Please try again.';
    }
    notifyListeners();
  }

  // ---- History: GET /student/requests ----
  Future<void> loadHistory({bool quiet = false}) async {
    if (!quiet) historyLoad = LoadState.loading;
    historyError = null;
    notifyListeners();
    try {
      final list = await _repo.listRequests();
      history = list.where((r) => !r.isActive).map(_toHistory).toList();
      historyLoad = LoadState.ready;
    } on ApiException catch (e) {
      if (!quiet || history.isEmpty) historyLoad = LoadState.error;
      historyError = _friendly(e);
    } catch (_) {
      if (!quiet || history.isEmpty) historyLoad = LoadState.error;
      historyError = 'Unexpected error. Please try again.';
    }
    notifyListeners();
  }

  // ---- Request details: GET /student/requests/{id} ----
  Future<void> loadDetail([String? requestId]) async {
    final read = ++_detailRead;
    // displayRequest also covers a request that completed at submit, before
    // the dashboard has been reloaded.
    final id =
        requestId ?? displayRequest?.requestId ?? latestClosed?.requestId;
    if (id == null) {
      detail = null;
      detailRequestId = null;
      detailLoad = LoadState.ready;
      notifyListeners();
      return;
    }
    if (detailRequestId != id) detail = null;
    detailRequestId = id;
    detailLoad = LoadState.loading;
    detailError = null;
    notifyListeners();
    try {
      final result = await _repo.fetchRequest(id);
      if (_disposed || read != _detailRead) return;
      detail = _toDetail(result);
      detailLoad = LoadState.ready;
    } on ApiException catch (e) {
      if (_disposed || read != _detailRead) return;
      detailLoad = LoadState.error;
      detailError = e.isNotFound
          ? 'This request could not be found.'
          : _friendly(e);
    } catch (_) {
      if (_disposed || read != _detailRead) return;
      detailLoad = LoadState.error;
      detailError = 'Unexpected error. Please try again.';
    }
    notifyListeners();
  }

  // ---- Submit: POST /student/requests ----
  Future<SubmitOutcome> submitRequest({
    StudentProfile? reviewedProfile,
    StudentProfile? demoDetails,
  }) async {
    if (isSubmitting) return SubmitOutcome.failed; // no duplicate taps
    final p = profile;
    if (!hasVerifiedProfile || p == null) {
      submitError = 'Load your verified student profile before submitting.';
      notifyListeners();
      return SubmitOutcome.failed;
    }
    if (reviewedProfile != null && !identical(reviewedProfile, p)) {
      submitError =
          'Your student details have changed. Return to the request form and review again.';
      notifyListeners();
      return SubmitOutcome.failed;
    }
    final reason = draft.reason;
    if (reason == null) {
      submitError = 'Please select a clearance reason.';
      notifyListeners();
      return SubmitOutcome.failed;
    }
    final requestDetails = isDemo ? demoDetails ?? requestProfile! : p;

    isSubmitting = true;
    submitError = null;
    notifyListeners();
    try {
      if (_mustRefreshFirst) {
        // The last submit may or may not have reached the server.
        await refreshDashboard();
        if (dashboardLoad == LoadState.error) {
          submitError =
              'We could not confirm your earlier submission. '
              'Please check your connection and try again.';
          return SubmitOutcome.failed;
        }
        _mustRefreshFirst = false;
        if (hasActiveRequest) {
          submitError = 'You already have an active clearance request.';
          return SubmitOutcome.conflict;
        }
        // A submit can finish immediately and only appear in closed history.
        if (latestClosed != null &&
            (!_hadDashboardBeforeSubmit ||
                latestClosed?.requestId != _closedBeforeSubmit)) {
          submitError =
              'A saved request may be your earlier submission. Check your clearance history before submitting again.';
          return SubmitOutcome.conflict;
        }
      }

      _hadDashboardBeforeSubmit = dashboardLoad == LoadState.ready;
      _closedBeforeSubmit = latestClosed?.requestId;
      final created = await _repo.createRequest(
        registrationNumber: requestDetails.registrationNumber,
        fatherName: requestDetails.fatherName,
        program: requestDetails.program,
        semester: requestDetails.semester,
        reason: reason.apiValue,
      );

      // Success only after the server answered 201 with a valid request.
      final s = created.summary;
      _dashboardRead++;
      final status = _toStatus(s, created.departments);
      lastSubmission = StudentSubmission(
        referenceNumber: s.requestReference,
        submittedOn: _fmtDate(s.submittedAt),
        status: status.overallStatus,
        completed: s.status == RequestParentStatus.completed,
      );
      hasActiveRequest = s.isActive;
      currentRequest = s.isActive ? status : null;
      evidence = null;
      certificateAvailable = false;
      recheckMode = StudentRecheckMode.auto;
      recheckError = null;
      // Immediate completion: keep the returned results and ID, because the
      // request is no longer the dashboard's active request.
      latestClosedStatus = s.isActive ? null : status;
      if (!s.isActive) latestClosed = _toHistory(s);
      // Progress comes from the dashboard. The confirmation screen reloads it.
      progress = s.isActive
          ? StudentProgress.fromDepartments(created.departments)
          : null;
      dashboardLoad = LoadState.ready;
      dashboardError = null;
      unawaited(notifications?.refresh(quiet: true));
      return SubmitOutcome.success;
    } on ApiException catch (e) {
      if (e.code == 'PROFILE_MISMATCH') {
        profile = null;
        profileLoad = LoadState.error;
        profileError =
            'Your student details have changed. Reload your profile and review the request again.';
        submitError = profileError;
        return SubmitOutcome.failed;
      }
      if (e.isActiveRequestExists) {
        await refreshDashboard();
        submitError = 'You already have an active clearance request.';
        return SubmitOutcome.conflict;
      }
      if (e.isNetworkError) {
        // Timeout or unreadable reply: the request may have been created.
        _mustRefreshFirst = true;
        submitError =
            '${e.message} Your request may not have been sent. '
            'We will check before you try again.';
        return SubmitOutcome.failed;
      }
      submitError = _friendly(e);
      return SubmitOutcome.failed;
    } catch (_) {
      _mustRefreshFirst = true;
      submitError = 'Unexpected error. We will check before you try again.';
      return SubmitOutcome.failed;
    } finally {
      isSubmitting = false;
      notifyListeners();
    }
  }
}
