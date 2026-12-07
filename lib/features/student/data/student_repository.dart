import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../models/student_api_models.dart';

abstract interface class StudentDataSource {
  Future<StudentProfileDto> fetchProfile();
  Future<StudentDashboardDto> fetchDashboard();
  Future<StudentRequestDto> createRequest({
    required String registrationNumber,
    required String fatherName,
    required String program,
    required String semester,
    required String reason,
  });
  Future<List<StudentRequestSummaryDto>> listRequests();
  Future<StudentRequestDto> fetchRequest(String requestId);
  Future<StudentRequestDto> recheck(String requestId);
}

/// Student API calls. Uses the shared ApiClient (Bearer token, 401 handling,
/// error parsing). Paths are relative: ApiConfig.baseUrl already has /api/v1.
class StudentRepository implements StudentDataSource {
  StudentRepository(this._api);

  final ApiClient _api;

  @override
  Future<StudentProfileDto> fetchProfile() async {
    final data = await _api.get('/student/profile');
    return StudentProfileDto.fromJson(data);
  }

  @override
  Future<StudentDashboardDto> fetchDashboard() async {
    final data = await _api.get('/student/dashboard');
    return StudentDashboardDto.fromJson(data);
  }

  /// Preserves verified profile values exactly and sends the five approved fields. Never sends SAP ID, name,
  /// user id, role, reference or any status: the backend derives them.
  @override
  Future<StudentRequestDto> createRequest({
    required String registrationNumber,
    required String fatherName,
    required String program,
    required String semester,
    required String reason,
  }) async {
    final data = await _api.post(
      '/student/requests',
      body: {
        'registrationNumber': registrationNumber,
        'fatherName': fatherName,
        'program': program,
        'semester': semester,
        'reason': reason,
      },
    );
    return StudentRequestDto.fromJson(data);
  }

  @override
  Future<List<StudentRequestSummaryDto>> listRequests() async {
    final data = await _api.get('/student/requests');
    if (data is! List) {
      throw ApiException(message: 'Unexpected response from the server.');
    }
    return data.map((e) => StudentRequestSummaryDto.fromJson(e)).toList();
  }

  /// [requestId] is the internal UUID, not the human-readable reference.
  @override
  Future<StudentRequestDto> fetchRequest(String requestId) async {
    final data = await _api.get(_requestPath(requestId));
    return StudentRequestDto.fromJson(data);
  }

  @override
  Future<StudentRequestDto> recheck(String requestId) async {
    final data = await _api.postWithoutBody(
      '${_requestPath(requestId)}/recheck',
    );
    return StudentRequestDto.fromJson(data);
  }

  String _requestPath(String requestId) {
    final id = requestId.trim();
    if (id.isEmpty) {
      throw ArgumentError('requestId must not be empty');
    }
    return '/student/requests/${Uri.encodeComponent(id)}';
  }
}
