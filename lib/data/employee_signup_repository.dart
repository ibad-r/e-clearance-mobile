import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';

/// In-memory proof returned by `POST /api/v1/auth/employee/signup/verify`.
/// Never persist to disk or write to logs.
class EmployeeSignupVerification {
  const EmployeeSignupVerification({
    required this.signupProof,
    required this.expiresAt,
  });

  final String signupProof;
  final DateTime expiresAt;

  bool isExpired(DateTime now) => !now.isBefore(expiresAt);
}

/// Normalizes an Employee email address before sending to the backend.
String normalizeEmployeeEmail(String raw) => raw.trim().toLowerCase();

/// Abstract boundary for Employee OTP signup so screens stay decoupled from HTTP
/// and remain easy to unit-test with doubles.
abstract class EmployeeSignupService {
  Duration get resendRemaining;
  bool get codeExpired;

  Future<String> start({required String email});
  Future<EmployeeSignupVerification> verify({
    required String email,
    required String otp,
  });
  Future<String> complete({
    required String signupProof,
    required String password,
    required String confirmPassword,
  });
  void reset();
}

/// Live repository for Ahad's PR #48 Employee OTP signup endpoints:
/// - `POST /api/v1/auth/employee/signup/start`
/// - `POST /api/v1/auth/employee/signup/verify`
/// - `POST /api/v1/auth/employee/signup/complete`
///
/// Roster membership is validated exclusively on the backend; no demo emails
/// or employee profiles are hardcoded here.
class EmployeeSignupRepository implements EmployeeSignupService {
  EmployeeSignupRepository(this._api, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  static const _basePath = '/auth/employee/signup';
  static const resendCooldown = Duration(seconds: 60);
  static const otpLifetime = Duration(minutes: 5);
  static const minPasswordLength = 12;
  static const maxPasswordLength = 128;

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final _otpPattern = RegExp(r'^\d{6}$');
  static final _proofPattern = RegExp(r'^[a-f0-9]{64}$');

  final ApiClient _api;
  final DateTime Function() _now;
  DateTime? _resendAvailableAt;
  DateTime? _otpExpiresAt;

  static String? validateEmail(String? raw) {
    final email = normalizeEmployeeEmail(raw ?? '');
    if (email.isEmpty) return 'Employee email is required.';
    if (email.length > 254 || !_emailPattern.hasMatch(email)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  static String? validateOtp(String? raw) {
    final value = (raw ?? '').trim();
    if (!_otpPattern.hasMatch(value)) {
      return 'Enter the 6-digit verification code.';
    }
    return null;
  }

  static String? validatePassword(String? raw) {
    final value = raw ?? '';
    if (value.isEmpty) return 'Password is required.';
    if (value.length < minPasswordLength) {
      return 'Password must be at least $minPasswordLength characters.';
    }
    if (value.length > maxPasswordLength) {
      return 'Password must be at most $maxPasswordLength characters.';
    }
    return null;
  }

  static String? validateConfirmPassword(String? confirm, String password) {
    final value = confirm ?? '';
    if (value.isEmpty) return 'Confirm your password.';
    if (value != password) return 'Passwords do not match.';
    return null;
  }

  @override
  Duration get resendRemaining {
    final remaining = _resendAvailableAt?.difference(_now()) ?? Duration.zero;
    return remaining.isNegative ? Duration.zero : remaining;
  }

  @override
  bool get codeExpired =>
      _otpExpiresAt != null && !_now().isBefore(_otpExpiresAt!);

  @override
  Future<String> start({required String email}) async {
    final normalized = normalizeEmployeeEmail(email);
    final emailError = validateEmail(normalized);
    if (emailError != null) {
      throw ApiException(
        message: emailError,
        statusCode: 400,
        code: 'VALIDATION_ERROR',
      );
    }

    final requestedAt = _now();
    try {
      final response = await _api.postPublic(
        '$_basePath/start',
        body: {'email': normalized},
        expectedStatus: 202,
      );
      final message = _extractMessage(response);
      _resendAvailableAt = _now().add(resendCooldown);
      _otpExpiresAt = requestedAt.add(otpLifetime);
      return message;
    } on ApiException catch (e) {
      throw _mapSignupError(e, step: 'start');
    }
  }

  @override
  Future<EmployeeSignupVerification> verify({
    required String email,
    required String otp,
  }) async {
    final normalized = normalizeEmployeeEmail(email);
    final otpTrimmed = otp.trim();
    final otpError = validateOtp(otpTrimmed);
    if (otpError != null) {
      throw ApiException(
        message: otpError,
        statusCode: 400,
        code: 'VALIDATION_ERROR',
      );
    }

    final requestedAt = _now();
    try {
      final response = await _api.postPublic(
        '$_basePath/verify',
        body: {'email': normalized, 'otp': otpTrimmed},
        expectedStatus: 200,
      );
      if (response case {
        'signupProof': final String proof,
        'expiresIn': final num seconds,
      } when _proofPattern.hasMatch(proof) && seconds > 0) {
        return EmployeeSignupVerification(
          signupProof: proof,
          expiresAt: requestedAt.add(Duration(seconds: seconds.toInt())),
        );
      }
      throw _unexpected();
    } on ApiException catch (e) {
      throw _mapSignupError(e, step: 'verify');
    }
  }

  @override
  Future<String> complete({
    required String signupProof,
    required String password,
    required String confirmPassword,
  }) async {
    final pwError = validatePassword(password);
    if (pwError != null) {
      throw ApiException(
        message: pwError,
        statusCode: 400,
        code: 'VALIDATION_ERROR',
      );
    }
    final confirmError = validateConfirmPassword(confirmPassword, password);
    if (confirmError != null) {
      throw ApiException(
        message: confirmError,
        statusCode: 400,
        code: 'VALIDATION_ERROR',
      );
    }

    try {
      final response = await _api.postPublic(
        '$_basePath/complete',
        body: {
          'signupProof': signupProof,
          'password': password,
          'confirmPassword': confirmPassword,
        },
        expectedStatus: 201,
      );
      return _extractMessage(response);
    } on ApiException catch (e) {
      throw _mapSignupError(e, step: 'complete');
    }
  }

  @override
  void reset() {
    _resendAvailableAt = null;
    _otpExpiresAt = null;
  }

  String _extractMessage(dynamic response) {
    if (response case {
      'message': final String message,
    } when message.trim().isNotEmpty) {
      return message;
    }
    throw _unexpected();
  }

  ApiException _mapSignupError(ApiException e, {required String step}) {
    if (e.isNetworkError) return e;
    if (e.statusCode == 503 || e.code == 'SIGNUP_UNAVAILABLE') {
      return ApiException(
        message:
            'Employee signup is temporarily unavailable. Please ensure the demo server and local Mailpit service are running, then try again.',
        statusCode: e.statusCode ?? 503,
        code: e.code ?? 'SIGNUP_UNAVAILABLE',
      );
    }
    if (e.statusCode == 404 || e.code == 'NOT_FOUND') {
      return ApiException(
        message:
            'Employee signup endpoint is not enabled on this server. Please check the backend configuration.',
        statusCode: 404,
        code: 'NOT_FOUND',
      );
    }
    if (step == 'start' &&
        (e.statusCode == 400 || e.code == 'VALIDATION_ERROR')) {
      return ApiException(
        message:
            'This email address is not eligible for Employee signup. Check your email and try again.',
        statusCode: e.statusCode,
        code: e.code,
      );
    }
    if (step == 'verify' &&
        (e.code == 'INVALID_SIGNUP_CODE' || e.statusCode == 400)) {
      return ApiException(
        message:
            'Invalid or expired verification code. Check the 6-digit code or request a new one.',
        statusCode: e.statusCode,
        code: e.code ?? 'INVALID_SIGNUP_CODE',
      );
    }
    if (step == 'complete' &&
        (e.code == 'INVALID_SIGNUP_PROOF' || e.statusCode == 400)) {
      return ApiException(
        message:
            'Your verification session expired or is invalid. Please verify your email again.',
        statusCode: e.statusCode,
        code: e.code ?? 'INVALID_SIGNUP_PROOF',
      );
    }
    return e;
  }

  ApiException _unexpected() => const ApiException(
    message: 'Unexpected response from the employee signup service.',
  );
}
