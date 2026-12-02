import 'package:flutter/foundation.dart';
import '../../../core/network/api_exception.dart';

/// Confirmed reason literals from the Student API contract.
class StudentReasons {
  static const degreeCompleted = 'degree completed';
  static const discontinuingStudies = 'discontinuing studies';
}

ApiException _unexpected() =>
    ApiException(message: 'Unexpected response from the server.');

Map<String, dynamic> _asMap(dynamic v) {
  if (v is Map) return Map<String, dynamic>.from(v);
  throw _unexpected();
}

String _reqStr(Map<String, dynamic> m, String key) {
  final v = m[key];
  if (v is String && v.trim().isNotEmpty) return v;
  throw _unexpected();
}

String? _optStr(Map<String, dynamic> m, String key) {
  final v = m[key];
  return v is String ? v : null;
}

int _reqInt(Map<String, dynamic> m, String key) {
  final v = m[key];
  if (v is int) return v;
  throw _unexpected();
}

DateTime? _optDate(Map<String, dynamic> m, String key) {
  final v = m[key];
  return v is String ? DateTime.tryParse(v) : null;
}

// ---------------------------------------------------------------------------
// Department
// ---------------------------------------------------------------------------
enum DepartmentApiStatus {
  pending,
  waiting,
  inReview,
  cleared,
  actionRequired,
  notRequired,
  unknown,
}

enum DepartmentApplicability { mandatory, notRequired, undetermined, unknown }

DepartmentApiStatus parseApiDepartmentStatus(String? raw) {
  final s = switch (raw) {
    'PENDING' => DepartmentApiStatus.pending,
    'WAITING' => DepartmentApiStatus.waiting,
    'IN_REVIEW' => DepartmentApiStatus.inReview,
    'CLEARED' => DepartmentApiStatus.cleared,
    'ACTION_REQUIRED' => DepartmentApiStatus.actionRequired,
    'NOT_REQUIRED' || 'NOT_APPLICABLE' => DepartmentApiStatus.notRequired,
    _ => DepartmentApiStatus.unknown,
  };
  if (s == DepartmentApiStatus.unknown) {
    debugPrint('Unknown department status received: $raw');
  }
  return s;
}

DepartmentApplicability parseApiApplicability(String? raw) => switch (raw) {
  'REQUIRED' => DepartmentApplicability.mandatory,
  'NOT_REQUIRED' => DepartmentApplicability.notRequired,
  'UNDETERMINED' => DepartmentApplicability.undetermined,
  _ => DepartmentApplicability.unknown,
};

class DepartmentDto {
  const DepartmentDto({
    required this.code,
    required this.displayName,
    required this.applicability,
    required this.status,
    this.remarks,
    this.updatedAt,
  });

  final String code;
  final String displayName;
  final DepartmentApplicability applicability;
  final DepartmentApiStatus status;

  /// Backend-approved Student-visible reason (plain text, nullable).
  /// Show with a plain Text widget only, and only when non-empty.
  final String? remarks;
  final DateTime? updatedAt;

  /// True when the backend has not yet decided if this department applies
  /// (for example Laboratory). Must never be shown as cleared or exempt.
  bool get isUndetermined =>
      applicability == DepartmentApplicability.undetermined;

  /// Explicit backend exemption. Separate from cleared.
  bool get isExempt =>
      applicability == DepartmentApplicability.notRequired ||
      status == DepartmentApiStatus.notRequired;

  /// Reason to display, or null when there is nothing safe to show.
  String? get visibleReason {
    final r = remarks?.trim();
    return (r == null || r.isEmpty) ? null : r;
  }

  factory DepartmentDto.fromJson(dynamic json) {
    final m = _asMap(json);
    final code = _reqStr(m, 'departmentCode');
    return DepartmentDto(
      code: code,
      displayName: _optStr(m, 'displayName') ?? code,
      applicability: parseApiApplicability(_optStr(m, 'applicability')),
      status: parseApiDepartmentStatus(_optStr(m, 'status')),
      remarks: _optStr(m, 'remarks'),
      updatedAt: _optDate(m, 'updatedAt'),
    );
  }
}

List<DepartmentDto> _departments(dynamic v) {
  if (v == null) return const [];
  if (v is! List) throw _unexpected();
  return v.map((e) => DepartmentDto.fromJson(e)).toList();
}

// ---------------------------------------------------------------------------
// Profile
// ---------------------------------------------------------------------------
class StudentProfileDto {
  const StudentProfileDto({
    required this.sapId,
    required this.studentName,
    required this.registrationNumber,
    required this.fatherName,
    required this.program,
    required this.semester,
  });

  final String sapId;
  final String studentName;
  final String registrationNumber;
  final String fatherName;
  final String program;
  final String semester;

  factory StudentProfileDto.fromJson(dynamic json) {
    final m = _asMap(json);
    return StudentProfileDto(
      sapId: _reqStr(m, 'sapId'),
      studentName: _reqStr(m, 'studentName'),
      registrationNumber: _reqStr(m, 'registrationNumber'),
      fatherName: _reqStr(m, 'fatherName'),
      program: _reqStr(m, 'program'),
      semester: _reqStr(m, 'semester'),
    );
  }
}

// ---------------------------------------------------------------------------
// Requests
// ---------------------------------------------------------------------------
enum RequestParentStatus { inProgress, completed, cancelled, unknown }

RequestParentStatus parseParentStatus(String? raw) => switch (raw) {
  'IN_PROGRESS' => RequestParentStatus.inProgress,
  'COMPLETED' => RequestParentStatus.completed,
  'CANCELLED' => RequestParentStatus.cancelled,
  _ => RequestParentStatus.unknown,
};

class StudentRequestSummaryDto {
  const StudentRequestSummaryDto({
    required this.id,
    required this.requestReference,
    required this.reason,
    required this.isActive,
    this.status = RequestParentStatus.unknown,
    this.submittedAt,
    this.closedAt,
  });

  /// Internal UUID. Use this (not the reference) for the detail path.
  final String id;
  final String requestReference;
  final String reason;
  final bool isActive;
  final RequestParentStatus status;
  final DateTime? submittedAt;
  final DateTime? closedAt;

  factory StudentRequestSummaryDto.fromJson(dynamic json) {
    final m = _asMap(json);
    final isActive = m['isActive'];
    if (isActive is! bool) throw _unexpected();
    return StudentRequestSummaryDto(
      id: _reqStr(m, 'id'),
      requestReference: _reqStr(m, 'requestReference'),
      reason: _reqStr(m, 'reason'),
      isActive: isActive,
      status: parseParentStatus(_optStr(m, 'status')),
      submittedAt: _optDate(m, 'submittedAt'),
      closedAt: _optDate(m, 'closedAt'),
    );
  }
}

class StudentRequestDto {
  const StudentRequestDto({
    required this.summary,
    required this.departments,
    this.sapId,
    this.studentName,
    this.registrationNumber,
    this.fatherName,
    this.program,
    this.semester,
  });

  final StudentRequestSummaryDto summary;
  final List<DepartmentDto> departments;
  final String? sapId;
  final String? studentName;
  final String? registrationNumber;
  final String? fatherName;
  final String? program;
  final String? semester;

  factory StudentRequestDto.fromJson(dynamic json) {
    final m = _asMap(json);
    return StudentRequestDto(
      summary: StudentRequestSummaryDto.fromJson(m),
      departments: _departments(m['departments']),
      sapId: _optStr(m, 'sapId'),
      studentName: _optStr(m, 'studentName'),
      registrationNumber: _optStr(m, 'registrationNumber'),
      fatherName: _optStr(m, 'fatherName'),
      program: _optStr(m, 'program'),
      semester: _optStr(m, 'semester'),
    );
  }
}

// ---------------------------------------------------------------------------
// Dashboard
// ---------------------------------------------------------------------------
class StudentProgressDto {
  const StudentProgressDto({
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

  factory StudentProgressDto.fromJson(dynamic json) {
    final m = _asMap(json);
    return StudentProgressDto(
      requiredCount: _reqInt(m, 'requiredCount'),
      clearedRequiredCount: _reqInt(m, 'clearedRequiredCount'),
      actionRequiredCount: _reqInt(m, 'actionRequiredCount'),
      notRequiredCount: _reqInt(m, 'notRequiredCount'),
      undeterminedCount: _reqInt(m, 'undeterminedCount'),
    );
  }
}

class StudentDashboardDto {
  const StudentDashboardDto({
    required this.departments,
    required this.closedRequestCount,
    this.profile,
    this.activeRequest,
    this.progress,
    this.latestClosedRequest,
  });

  final StudentProfileDto? profile;
  final StudentRequestSummaryDto? activeRequest;
  final List<DepartmentDto> departments;
  final StudentProgressDto? progress;
  final int closedRequestCount;
  final StudentRequestSummaryDto? latestClosedRequest;

  factory StudentDashboardDto.fromJson(dynamic json) {
    final m = _asMap(json);
    final profile = m['profile'];
    final active = m['activeRequest'];
    final progress = m['progress'];
    final history = m['history'];

    var closedCount = 0;
    StudentRequestSummaryDto? latest;
    if (history != null) {
      final h = _asMap(history);
      final c = h['closedRequestCount'];
      if (c is int) closedCount = c;
      if (h['latestClosedRequest'] != null) {
        latest = StudentRequestSummaryDto.fromJson(h['latestClosedRequest']);
      }
    }

    return StudentDashboardDto(
      profile: profile == null ? null : StudentProfileDto.fromJson(profile),
      activeRequest: active == null
          ? null
          : StudentRequestSummaryDto.fromJson(active),
      departments: _departments(m['departments']),
      progress: progress == null ? null : StudentProgressDto.fromJson(progress),
      closedRequestCount: closedCount,
      latestClosedRequest: latest,
    );
  }
}
