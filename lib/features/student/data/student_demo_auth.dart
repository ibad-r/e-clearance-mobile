import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/auth/auth_user.dart';
import '../../../core/network/api_exception.dart';
import '../models/student_api_models.dart';
import 'student_demo_repository.dart';
import 'student_signup.dart';
import 'student_signup_mock.dart';

/// Opt-in, device-local authentication and data for the Student prototype.
class StudentDemoAuth {
  StudentDemoAuth({
    FlutterSecureStorage? storage,
    this.latency = const Duration(milliseconds: 450),
  }) : _storage = storage ?? const FlutterSecureStorage();

  static const _sessionKey = 'student_demo_session';
  static const sampleEmail = 'sara.malik@students.demo.riphah.edu';
  static const sampleSapId = '48217';
  static const samplePassword = 'demopassword';

  final FlutterSecureStorage _storage;
  final Duration latency;
  StudentDemoRepository? repository;

  StudentSignupMock createSignup() =>
      StudentSignupMock(register: _register, latency: latency);

  Future<_DemoStudent?> _readAccount(String email) async {
    if (email == sampleEmail) return _DemoStudent.sample;
    final data = await _storage.read(key: 'student_demo_account/$email');
    return data == null ? null : _DemoStudent.fromJson(jsonDecode(data));
  }

  String _digest(String salt, String password) =>
      sha256.convert(utf8.encode('$salt:$password')).toString();

  Future<void> _register(String email, StudentSignupProfile profile) async {
    final sapId = email.split('@').first;
    if (await _readAccount(email) != null || sapId == sampleSapId) {
      throw const ApiException(
        statusCode: 409,
        message: 'An account already exists for this email. Log in instead.',
      );
    }
    final random = Random.secure();
    final salt = List.generate(16, (_) => random.nextInt(256));
    final saltText = base64Url.encode(salt);
    final account = {
      'sapId': sapId,
      'studentName': 'Demo Student',
      'registrationNumber': profile.registrationNumber.trim(),
      'fatherName': profile.fatherName.trim(),
      'program': 'BS Computer Science',
      'semester': profile.semester,
      'salt': saltText,
      'digest': _digest(saltText, profile.password),
    };
    await _storage.write(
      key: 'student_demo_account/$email',
      value: jsonEncode(account),
    );
  }

  Future<AuthUser> login(String identifier, String password) async {
    await Future<void>.delayed(latency);
    final normalized = normalizeStudentEmail(identifier);
    var email = normalized;
    if (normalized == sampleSapId) {
      email = sampleEmail;
    } else if (!normalized.contains('@')) {
      email = '$normalized@students.riphah.edu.pk';
      if (await _readAccount(email) == null) {
        email = '$normalized@students.demo.riphah.edu';
      }
    }
    final account = await _readAccount(email);
    if (account == null ||
        (email == sampleEmail
            ? password != samplePassword
            : _digest(account.salt, password) != account.digest)) {
      throw const ApiException(
        message: 'The email, SAP ID or password is incorrect.',
        statusCode: 401,
      );
    }
    await _storage.write(key: _sessionKey, value: email);
    return _open(email, account);
  }

  Future<AuthUser?> restoreSession() async {
    final email = await _storage.read(key: _sessionKey);
    if (email == null) return null;
    final account = await _readAccount(email);
    if (account == null) {
      await logout();
      return null;
    }
    return _open(email, account);
  }

  AuthUser _open(String email, _DemoStudent account) {
    final profile = account.profile;
    repository = StudentDemoRepository(
      profile: profile,
      storage: _storage,
      storageKey: 'student_demo_clearance/$email',
      latency: latency,
    );
    return AuthUser(
      id: 'student-demo/$email',
      email: email,
      fullName: profile.studentName,
      role: 'STUDENT',
    );
  }

  Future<void> logout() async {
    await _storage.delete(key: _sessionKey);
    repository = null;
  }
}

class _DemoStudent {
  const _DemoStudent(this.profile, this.salt, this.digest);

  static const sample = _DemoStudent(
    StudentProfileDto(
      sapId: StudentDemoAuth.sampleSapId,
      studentName: 'Sara Malik',
      registrationNumber: 'RIU-2022-CS-0187',
      fatherName: '',
      program: 'BS Computer Science',
      semester: '8th',
    ),
    '',
    '',
  );

  final StudentProfileDto profile;
  final String salt;
  final String digest;

  factory _DemoStudent.fromJson(Map<String, dynamic> json) => _DemoStudent(
    StudentProfileDto.fromJson(json),
    json['salt'] as String,
    json['digest'] as String,
  );
}
