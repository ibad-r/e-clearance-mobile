import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';

/// Temporary in-memory proof returned by `POST /api/v1/auth/forgot-password/verify`.
/// Single-use, expires in 5 minutes, and must never be persisted or logged.
class PasswordRecoveryProof {
  const PasswordRecoveryProof({
    required this.resetProof,
    required this.expiresAt,
  });

  final String resetProof;
  final DateTime expiresAt;

  bool isExpired(DateTime now) => !now.isBefore(expiresAt);
}

/// Shared repository for PR #50 password management:
/// - `POST /api/v1/auth/change-password` (authenticated, `204`)
/// - `POST /api/v1/auth/forgot-password/start` (public, `202`)
/// - `POST /api/v1/auth/forgot-password/verify` (public, `200`)
/// - `POST /api/v1/auth/forgot-password/reset` (public, `204`)
class PasswordRepository {
  PasswordRepository({required ApiClient apiClient, DateTime Function()? now})
    : _api = apiClient,
      _now = now ?? DateTime.now;

  static const minPasswordLength = 12;
  static const maxPasswordLength = 128;
  static const resendCooldown = Duration(seconds: 60);
  static const otpLifetime = Duration(minutes: 5);

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final _otpPattern = RegExp(r'^\d{6}$');
  static final _proofPattern = RegExp(r'^[a-f0-9]{64}$');

  final ApiClient _api;
  final DateTime Function() _now;
  DateTime? _resendAvailableAt;
  DateTime? _otpExpiresAt;

  static String normalizeEmail(String raw) => raw.trim().toLowerCase();

  static String? validateEmail(String? raw) {
    final email = normalizeEmail(raw ?? '');
    if (email.isEmpty) return 'Email is required.';
    if (email.length > 254 || !_emailPattern.hasMatch(email)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  static String? validateOtp(String? raw) {
    if (!_otpPattern.hasMatch((raw ?? '').trim())) {
      return 'Enter the 6-digit verification code.';
    }
    return null;
  }

  static String? validateCurrentPassword(String? raw) {
    if (raw == null || raw.isEmpty) return 'Current password is required.';
    if (raw.length > maxPasswordLength) {
      return 'Password must be at most $maxPasswordLength characters.';
    }
    return null;
  }

  static String? validateNewPassword(String? raw, {String? currentPassword}) {
    final value = raw ?? '';
    if (value.isEmpty) return 'New password is required.';
    if (value.length < minPasswordLength) {
      return 'Password must be at least $minPasswordLength characters.';
    }
    if (value.length > maxPasswordLength) {
      return 'Password must be at most $maxPasswordLength characters.';
    }
    if (currentPassword != null &&
        currentPassword.isNotEmpty &&
        value == currentPassword) {
      return 'New password must be different from your current password.';
    }
    return null;
  }

  static String? validateConfirmPassword(String? confirm, String newPassword) {
    final value = confirm ?? '';
    if (value.isEmpty) return 'Confirm your new password.';
    if (value != newPassword) return 'Passwords do not match.';
    return null;
  }

  Duration get resendRemaining {
    final remaining = _resendAvailableAt?.difference(_now()) ?? Duration.zero;
    return remaining.isNegative ? Duration.zero : remaining;
  }

  bool get codeExpired =>
      _otpExpiresAt != null && !_now().isBefore(_otpExpiresAt!);

  void resetRecoveryState() {
    _resendAvailableAt = null;
    _otpExpiresAt = null;
  }

  /// Authenticated password change. On `204` success, all earlier JWTs are
  /// invalidated on the server so the caller must clear local session state.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    final curErr = validateCurrentPassword(currentPassword);
    if (curErr != null) {
      throw ApiException(
        message: curErr,
        statusCode: 400,
        code: 'VALIDATION_ERROR',
      );
    }
    final newErr = validateNewPassword(
      newPassword,
      currentPassword: currentPassword,
    );
    if (newErr != null) {
      throw ApiException(
        message: newErr,
        statusCode: 400,
        code: 'VALIDATION_ERROR',
      );
    }
    final confirmErr = validateConfirmPassword(confirmPassword, newPassword);
    if (confirmErr != null) {
      throw ApiException(
        message: confirmErr,
        statusCode: 400,
        code: 'VALIDATION_ERROR',
      );
    }

    try {
      await _api.post(
        '/auth/change-password',
        body: {
          'currentPassword': currentPassword,
          'newPassword': newPassword,
          'confirmPassword': confirmPassword,
        },
      );
    } on ApiException catch (e) {
      if (e.code == 'PASSWORD_CHANGE_REJECTED') {
        throw const ApiException(
          message:
              'Unable to change password. Check your current password and choose a different new password.',
          statusCode: 400,
          code: 'PASSWORD_CHANGE_REJECTED',
        );
      }
      rethrow;
    }
  }

  /// Public step 1: always returns a generic `202` message without revealing
  /// whether the email is registered.
  Future<String> startRecovery({required String email}) async {
    final normalized = normalizeEmail(email);
    final emailErr = validateEmail(normalized);
    if (emailErr != null) {
      throw ApiException(
        message: emailErr,
        statusCode: 400,
        code: 'VALIDATION_ERROR',
      );
    }

    final requestedAt = _now();
    final response = await _api.postPublic(
      '/auth/forgot-password/start',
      body: {'email': normalized},
      expectedStatus: 202,
    );
    final message = switch (response) {
      {'message': final String m} when m.trim().isNotEmpty => m,
      _ => 'If recovery is available for this account, a code will be sent.',
    };
    _resendAvailableAt = _now().add(resendCooldown);
    _otpExpiresAt = requestedAt.add(otpLifetime);
    return message;
  }

  /// Public step 2: verifies the 6-digit OTP and returns a temporary single-use
  /// `resetProof` valid for 5 minutes.
  Future<PasswordRecoveryProof> verifyRecovery({
    required String email,
    required String otp,
  }) async {
    final normalized = normalizeEmail(email);
    final otpTrimmed = otp.trim();
    final otpErr = validateOtp(otpTrimmed);
    if (otpErr != null) {
      throw ApiException(
        message: otpErr,
        statusCode: 400,
        code: 'VALIDATION_ERROR',
      );
    }

    final requestedAt = _now();
    try {
      final response = await _api.postPublic(
        '/auth/forgot-password/verify',
        body: {'email': normalized, 'otp': otpTrimmed},
        expectedStatus: 200,
      );
      if (response case {
        'resetProof': final String proof,
        'expiresIn': final num seconds,
      } when _proofPattern.hasMatch(proof) && seconds > 0) {
        return PasswordRecoveryProof(
          resetProof: proof,
          expiresAt: requestedAt.add(Duration(seconds: seconds.toInt())),
        );
      }
      throw const ApiException(
        message: 'Unexpected response from password recovery service.',
      );
    } on ApiException catch (e) {
      if (e.code == 'INVALID_RECOVERY' || e.statusCode == 400) {
        throw const ApiException(
          message:
              'Invalid or expired recovery code. Check the 6-digit code or request a new one.',
          statusCode: 400,
          code: 'INVALID_RECOVERY',
        );
      }
      rethrow;
    }
  }

  /// Public step 3: completes password reset using the single-use `resetProof`.
  Future<void> resetPassword({
    required String resetProof,
    required String newPassword,
    required String confirmPassword,
  }) async {
    final newErr = validateNewPassword(newPassword);
    if (newErr != null) {
      throw ApiException(
        message: newErr,
        statusCode: 400,
        code: 'VALIDATION_ERROR',
      );
    }
    final confirmErr = validateConfirmPassword(confirmPassword, newPassword);
    if (confirmErr != null) {
      throw ApiException(
        message: confirmErr,
        statusCode: 400,
        code: 'VALIDATION_ERROR',
      );
    }

    try {
      await _api.postPublic(
        '/auth/forgot-password/reset',
        body: {
          'resetProof': resetProof,
          'newPassword': newPassword,
          'confirmPassword': confirmPassword,
        },
        expectedStatus: 204,
      );
    } on ApiException catch (e) {
      if (e.code == 'INVALID_RECOVERY' || e.statusCode == 400) {
        throw const ApiException(
          message:
              'Unable to complete password reset. Your recovery code may have expired or the new password matches your current password.',
          statusCode: 400,
          code: 'INVALID_RECOVERY',
        );
      }
      rethrow;
    }
  }
}
