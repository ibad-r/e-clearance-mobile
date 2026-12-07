import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/network/api_exception.dart';
import '../models/student_api_models.dart';
import 'student_repository.dart';

enum StudentEvidenceStatus { submitted, accepted, rejected }

enum StudentRecheckMode { auto, notResolved, unavailable }

class StudentEvidence {
  const StudentEvidence(this.status, this.submittedOn);

  static const fileName = 'challan_receipt_2500.jpg';
  static const fileSize = '184 KB';

  final StudentEvidenceStatus status;
  final DateTime submittedOn;
}

class StudentDemoRepository implements StudentDataSource {
  StudentDemoRepository({
    required StudentProfileDto profile,
    required FlutterSecureStorage storage,
    required String storageKey,
    required this.latency,
  }) : _profile = profile,
       _storage = storage,
       _storageKey = storageKey;

  static const feeDepartment = 'FEE_DUES';
  static const feeAmount = 'Rs. 2,500';
  static final _submittedAt = DateTime(2026, 10, 14);
  static final _completedAt = DateTime(2026, 10, 19);

  final StudentProfileDto _profile;
  final FlutterSecureStorage _storage;
  final String _storageKey;
  final Duration latency;
  List<_DemoRequest>? _requests;
  bool _writing = false;

  Future<List<_DemoRequest>> _read() async {
    if (_requests case final requests?) return requests;
    final raw = await _storage.read(key: _storageKey);
    return _requests ??= raw == null
        ? const [
            _DemoRequest(
              id: 'archive',
              reason: StudentReasons.discontinuingStudies,
            ),
            _DemoRequest(
              id: 'archive-completed',
              reason: StudentReasons.degreeCompleted,
              completed: true,
            ),
          ]
        : (jsonDecode(raw) as List).map(_DemoRequest.fromJson).toList();
  }

  Future<void> _save(List<_DemoRequest> requests) async {
    await _storage.write(
      key: _storageKey,
      value: jsonEncode(requests.map((request) => request.toJson()).toList()),
    );
    _requests = requests;
  }

  Future<T> _write<T>(Future<T> Function(List<_DemoRequest>) write) async {
    if (_writing) {
      throw const ApiException(
        message: 'An update is already in progress.',
        statusCode: 409,
      );
    }
    _writing = true;
    try {
      await Future<void>.delayed(latency);
      return await write(await _read());
    } finally {
      _writing = false;
    }
  }

  _DemoRequest _byId(List<_DemoRequest> requests, String requestId) {
    return requests.where((item) => item.id == requestId).firstOrNull ??
        (throw const ApiException(
          message: 'Request not found.',
          statusCode: 404,
        ));
  }

  StudentRequestSummaryDto _summary(_DemoRequest request) {
    final archived = request.id == 'archive';
    final oldCompleted = request.id == 'archive-completed';
    final submittedOn = archived
        ? DateTime(2025, 6, 8)
        : oldCompleted
        ? DateTime(2025, 1, 12)
        : _submittedAt;
    return StudentRequestSummaryDto(
      id: request.id,
      requestReference: archived
          ? 'SCR-2025-0112'
          : oldCompleted
          ? 'SCR-2025-0041'
          : 'SCR-2026-${(317 + int.parse(request.id)).toString().padLeft(4, '0')}',
      reason: request.reason,
      isActive: request.isActive,
      status: archived
          ? RequestParentStatus.cancelled
          : request.completed
          ? RequestParentStatus.completed
          : RequestParentStatus.inProgress,
      submittedAt: submittedOn,
      closedAt: archived || oldCompleted
          ? submittedOn
          : request.completed
          ? _completedAt
          : null,
    );
  }

  static DepartmentDto _department(
    String code,
    String name,
    DepartmentApiStatus status,
    String remarks, {
    int? updated,
  }) => DepartmentDto(
    code: code,
    displayName: name,
    applicability: status == DepartmentApiStatus.notRequired
        ? DepartmentApplicability.notRequired
        : DepartmentApplicability.mandatory,
    status: status,
    remarks: remarks,
    updatedAt: updated == null ? null : DateTime(2026, 10, updated),
  );

  List<DepartmentDto> _departments(_DemoRequest request) {
    if (request.id == 'archive') return const [];
    const cleared = DepartmentApiStatus.cleared;
    const waiting = DepartmentApiStatus.waiting;
    const paused = 'Waiting for Fee & Dues Department to be resolved first.';
    final done = request.completed;
    return [
      _department(
        'LIBRARY',
        'Library',
        cleared,
        'No issued books on record.',
        updated: 16,
      ),
      _department(
        feeDepartment,
        'Fee & Dues Department',
        done ? cleared : DepartmentApiStatus.actionRequired,
        done ? 'Dues settled.' : 'Outstanding dues: $feeAmount',
        updated: done ? 18 : 16,
      ),
      _department(
        'STUDENT_SERVICE',
        'Student Service Department',
        done ? cleared : waiting,
        done ? 'Student Service has cleared this request.' : paused,
        updated: done ? 17 : null,
      ),
      _department(
        'LABORATORY',
        'Laboratory',
        done ? DepartmentApiStatus.notRequired : waiting,
        done ? 'Confirmed no lab dues.' : paused,
        updated: done ? 16 : null,
      ),
      _department(
        'COORDINATION_OFFICE',
        'Coordination Office',
        done ? cleared : waiting,
        done ? 'Required documents verified.' : paused,
        updated: done ? 19 : null,
      ),
    ];
  }

  StudentRequestDto _detail(_DemoRequest request) => StudentRequestDto(
    summary: _summary(request),
    departments: _departments(request),
    studentName: _profile.studentName,
    sapId: _profile.sapId,
    registrationNumber:
        request.details?['registrationNumber'] ?? _profile.registrationNumber,
    fatherName: request.details?['fatherName'] ?? _profile.fatherName,
    program: request.details?['program'] ?? _profile.program,
    semester: request.details?['semester'] ?? _profile.semester,
  );

  @override
  Future<StudentProfileDto> fetchProfile() async {
    await Future<void>.delayed(latency);
    return _profile;
  }

  @override
  Future<StudentDashboardDto> fetchDashboard() async {
    await Future<void>.delayed(latency);
    final requests = await _read();
    final active = requests.where((request) => request.isActive).firstOrNull;
    final closed = requests.where((request) => !request.isActive).toList();
    return StudentDashboardDto(
      profile: _profile,
      activeRequest: active == null ? null : _summary(active),
      departments: active == null ? const [] : _departments(active),
      progress: active == null
          ? null
          : const StudentProgressDto(
              requiredCount: 5,
              clearedRequiredCount: 1,
              actionRequiredCount: 1,
              notRequiredCount: 0,
              undeterminedCount: 0,
            ),
      closedRequestCount: closed.length,
      latestClosedRequest: closed.isEmpty ? null : _summary(closed.first),
    );
  }

  @override
  Future<StudentRequestDto> createRequest({
    required String registrationNumber,
    required String fatherName,
    required String program,
    required String semester,
    required String reason,
  }) => _write((requests) async {
    if (requests.any((request) => request.isActive)) {
      throw const ApiException(
        statusCode: 409,
        code: 'ACTIVE_REQUEST_EXISTS',
        message: 'You already have an active clearance request.',
      );
    }
    if (registrationNumber.trim().isEmpty || fatherName.trim().isEmpty) {
      throw const ApiException(
        message: 'Complete all required request fields.',
        statusCode: 422,
      );
    }
    final sequence = (int.tryParse(requests.first.id) ?? 0) + 1;
    final request = _DemoRequest(
      id: sequence.toString(),
      reason: reason,
      details: {
        'registrationNumber': registrationNumber,
        'fatherName': fatherName,
        'program': program,
        'semester': semester,
      },
    );
    await _save([request, ...requests]);
    return _detail(request);
  });

  @override
  Future<List<StudentRequestSummaryDto>> listRequests() async {
    await Future<void>.delayed(latency);
    return (await _read()).map(_summary).toList();
  }

  @override
  Future<StudentRequestDto> fetchRequest(String requestId) async {
    await Future<void>.delayed(latency);
    return _detail(_byId(await _read(), requestId));
  }

  Future<StudentEvidence?> fetchEvidence(String requestId) async {
    final request = _byId(await _read(), requestId);
    final status = request.evidence;
    return status == null ? null : StudentEvidence(status, _submittedAt);
  }

  Future<bool> certificateAvailable(String requestId) async {
    final request = _byId(await _read(), requestId);
    return request.completed && request.certificateAvailable;
  }

  Future<void> updateEvidence(String requestId, StudentEvidenceStatus status) =>
      _write((requests) async {
        final request = _byId(requests, requestId);
        final current = request.evidence;
        if (!request.isActive ||
            (status == StudentEvidenceStatus.submitted
                ? current != null && current != StudentEvidenceStatus.rejected
                : current != StudentEvidenceStatus.submitted)) {
          throw const ApiException(
            message: 'This evidence cannot be updated.',
            statusCode: 409,
          );
        }
        await _replace(requests, request.copyWith(evidence: status));
      });

  @override
  Future<StudentRequestDto> recheck(
    String requestId, {
    StudentRecheckMode mode = StudentRecheckMode.auto,
  }) => _write((requests) async {
    final request = _byId(requests, requestId);
    if (!request.isActive) {
      throw const ApiException(
        message: 'This request is already closed.',
        statusCode: 409,
      );
    }
    if (mode == StudentRecheckMode.unavailable) {
      throw const ApiException(
        message:
            'The clearance service is temporarily unavailable. Please try again shortly.',
        statusCode: 503,
      );
    }
    if (mode == StudentRecheckMode.notResolved ||
        request.evidence != StudentEvidenceStatus.accepted) {
      return _detail(request);
    }
    final completed = request.copyWith(completed: true);
    await _replace(requests, completed);
    return _detail(completed);
  });

  Future<void> confirmCertificate(String requestId) => _write((requests) async {
    final request = _byId(requests, requestId);
    if (!request.completed) {
      throw const ApiException(
        message: 'Clearance is still in progress.',
        statusCode: 409,
      );
    }
    await _replace(requests, request.copyWith(certificateAvailable: true));
  });

  Future<void> _replace(List<_DemoRequest> requests, _DemoRequest updated) =>
      _save([
        for (final request in requests)
          request.id == updated.id ? updated : request,
      ]);
}

class _DemoRequest {
  const _DemoRequest({
    required this.id,
    required this.reason,
    this.completed = false,
    this.certificateAvailable = false,
    this.evidence,
    this.details,
  });

  final String id;
  final String reason;
  final bool completed;
  final bool certificateAvailable;
  final StudentEvidenceStatus? evidence;
  final Map<String, String>? details;

  bool get isActive => !id.startsWith('archive') && !completed;

  _DemoRequest copyWith({
    bool? completed,
    bool? certificateAvailable,
    StudentEvidenceStatus? evidence,
  }) => _DemoRequest(
    id: id,
    reason: reason,
    completed: completed ?? this.completed,
    certificateAvailable: certificateAvailable ?? this.certificateAvailable,
    evidence: evidence ?? this.evidence,
    details: details,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'reason': reason,
    'completed': completed,
    'certificateAvailable': certificateAvailable,
    'evidence': evidence?.name,
    'details': details,
  };

  factory _DemoRequest.fromJson(dynamic json) => _DemoRequest(
    id: json['id'] as String,
    reason: json['reason'] as String,
    completed: json['completed'] == true,
    certificateAvailable: json['certificateAvailable'] == true,
    evidence: StudentEvidenceStatus.values
        .where((status) => status.name == json['evidence'])
        .firstOrNull,
    details: json['details'] is Map
        ? Map<String, String>.from(json['details'] as Map)
        : null,
  );
}
