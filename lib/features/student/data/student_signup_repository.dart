import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import 'student_signup.dart';

/// Public signup operations for one open signup flow.
class StudentSignupRepository implements StudentSignup {
  StudentSignupRepository(this._api, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  static const _path = '/auth/student/signup';
  static const _cooldown = Duration(seconds: 60);
  static const _codeLifetime = Duration(minutes: 5);
  static final _emailPattern = RegExp(
    r"^(?!\.)(?!.*\.\.)([a-z0-9_'+.\-]*)[a-z0-9_+-]@students\.riphah\.edu\.pk$",
  );

  final ApiClient _api;
  final DateTime Function() _now;
  DateTime? _resendAt;
  DateTime? _codeExpiresAt;

  static String? validateEmail(String? raw) {
    final email = normalizeStudentEmail(raw ?? '');
    if (email.isEmpty) return 'Enter your university email.';
    if (email.length > 254 || !_emailPattern.hasMatch(email)) {
      return 'Use your @students.riphah.edu.pk email address.';
    }
    return null;
  }

  @override
  Duration get resendRemaining {
    final duration = _resendAt?.difference(_now()) ?? Duration.zero;
    return duration.isNegative ? Duration.zero : duration;
  }

  @override
  bool get codeExpired =>
      _codeExpiresAt != null && !_now().isBefore(_codeExpiresAt!);

  @override
  Future<String> start({required String email}) async {
    final requestedAt = _now();
    final response = await _api.postPublic(
      '$_path/start',
      body: {'email': normalizeStudentEmail(email)},
      expectedStatus: 202,
    );
    final message = _message(response);
    _resendAt = _now().add(_cooldown);
    _codeExpiresAt = requestedAt.add(_codeLifetime);
    return message;
  }

  @override
  Future<StudentSignupVerification> verify({
    required String email,
    required String otp,
  }) async {
    final requestedAt = _now();
    final response = await _api.postPublic(
      '$_path/verify',
      body: {'email': normalizeStudentEmail(email), 'otp': otp},
      expectedStatus: 200,
    );
    if (response case {
      'signupProof': final String proof,
      'expiresIn': final int seconds,
    } when RegExp(r'^[a-f0-9]{64}$').hasMatch(proof) && seconds > 0) {
      return StudentSignupVerification(
        proof,
        requestedAt.add(Duration(seconds: seconds)),
      );
    }
    throw _unexpected();
  }

  @override
  Future<void> complete(StudentSignupProfile profile) async {
    final response = await _api.postPublic(
      '$_path/complete',
      body: profile.toJson(),
      expectedStatus: 201,
    );
    _message(response);
  }

  @override
  void changeEmail() {
    _resendAt = null;
    _codeExpiresAt = null;
  }

  String _message(dynamic response) {
    if (response case {
      'message': final String message,
    } when message.isNotEmpty) {
      return message;
    }
    throw _unexpected();
  }

  ApiException _unexpected() => const ApiException(
    message: 'Unexpected response from the signup service.',
  );
}
