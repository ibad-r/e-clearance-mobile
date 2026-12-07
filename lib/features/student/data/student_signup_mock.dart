import 'dart:math';

import '../../../core/network/api_exception.dart';
import 'student_signup.dart';

/// One local signup attempt, with the same three operations and payloads as
/// the Student signup contract. It never delivers email.
class StudentSignupMock implements StudentSignup {
  StudentSignupMock({
    required Future<void> Function(String email, StudentSignupProfile profile)
    register,
    DateTime Function()? now,
    this.latency = const Duration(milliseconds: 450),
  }) : _register = register,
       _now = now ?? DateTime.now;

  static const code = '123456';
  static const cooldown = Duration(seconds: 30);
  static const _codeLifetime = Duration(minutes: 5);
  static const _proofLifetime = Duration(minutes: 10);
  static final _universityEmail = RegExp(
    r'^(?:\d+@students\.riphah\.edu\.pk|[a-z0-9][a-z0-9._-]*@students\.demo\.riphah\.edu)$',
  );

  final Future<void> Function(String email, StudentSignupProfile profile)
  _register;
  final DateTime Function() _now;
  final Duration latency;

  String? _email;
  DateTime? _expires;
  DateTime? _resendAt;
  String? _proof;
  DateTime? _proofExpires;
  bool _completing = false;

  static String? validateEmail(String? value) {
    final email = normalizeStudentEmail(value ?? '');
    if (email.isEmpty) return 'Enter your university email.';
    if (!_universityEmail.hasMatch(email)) {
      return 'Use your student university email, e.g. student@students.demo.riphah.edu.';
    }
    return null;
  }

  @override
  Duration get resendRemaining {
    final remaining = _resendAt?.difference(_now()) ?? Duration.zero;
    return remaining.isNegative ? Duration.zero : remaining;
  }

  @override
  bool get codeExpired => _expires != null && !_now().isBefore(_expires!);

  @override
  Future<String?> start({required String email}) async {
    await Future<void>.delayed(latency);
    final normalized = normalizeStudentEmail(email);
    final error = validateEmail(normalized);
    if (error != null) throw ApiException(message: error, statusCode: 400);
    if (_email == normalized && resendRemaining > Duration.zero) {
      throw const ApiException(
        message: 'Wait before requesting another code.',
        statusCode: 429,
      );
    }
    final now = _now();
    _email = normalized;
    _expires = now.add(_codeLifetime);
    _resendAt = now.add(cooldown);
    _proof = null;
    return null;
  }

  @override
  Future<StudentSignupVerification> verify({
    required String email,
    required String otp,
  }) async {
    await Future<void>.delayed(latency);
    if (_email != normalizeStudentEmail(email) ||
        _expires == null ||
        !_now().isBefore(_expires!)) {
      throw const ApiException(
        message: 'This code has expired. Request a new code.',
        statusCode: 400,
        code: 'OTP_EXPIRED',
      );
    }
    if (otp != code) {
      throw const ApiException(
        message:
            'Incorrect OTP. Please check the six-digit code and try again.',
        statusCode: 400,
        code: 'OTP_INVALID',
      );
    }
    _expires = null;
    _proofExpires = _now().add(_proofLifetime);
    final random = Random.secure();
    final proof = _proof = List.generate(
      24,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    return StudentSignupVerification(proof, _proofExpires!);
  }

  void expireCode() {
    _expires = _now();
    _resendAt = _expires;
  }

  @override
  void changeEmail() {
    _email = null;
    _expires = null;
    _resendAt = null;
    _proof = null;
    _proofExpires = null;
  }

  @override
  Future<void> complete(StudentSignupProfile profile) async {
    if (_completing) {
      throw const ApiException(
        message: 'Registration is already in progress.',
        statusCode: 409,
      );
    }
    _completing = true;
    try {
      await Future<void>.delayed(latency);
      if (_email == null ||
          _proof != profile.signupProof ||
          _proofExpires == null ||
          !_now().isBefore(_proofExpires!)) {
        throw const ApiException(
          message: 'Verification has expired. Verify your email again.',
          statusCode: 400,
          code: 'SIGNUP_PROOF_EXPIRED',
        );
      }
      if (validateStudentSignupPassword(profile.password, minimum: 8) != null ||
          profile.password != profile.confirmPassword ||
          profile.registrationNumber.trim().isEmpty ||
          profile.fatherName.trim().isEmpty ||
          !semesters.contains(profile.semester)) {
        throw const ApiException(
          message: 'Please check your profile details and password.',
          statusCode: 400,
        );
      }
      await _register(_email!, profile);
      _proof = null;
    } finally {
      _completing = false;
    }
  }

  static const semesters = [
    '1st',
    '2nd',
    '3rd',
    '4th',
    '5th',
    '6th',
    '7th',
    '8th',
  ];
}
