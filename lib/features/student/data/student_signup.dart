abstract interface class StudentSignup {
  Duration get resendRemaining;
  bool get codeExpired;
  Future<String?> start({required String email});
  Future<StudentSignupVerification> verify({
    required String email,
    required String otp,
  });
  Future<void> complete(StudentSignupProfile profile);
  void changeEmail();
}

class StudentSignupVerification {
  const StudentSignupVerification(this.proof, this.expiresAt);

  final String proof;
  final DateTime expiresAt;
}

class StudentSignupProfile {
  const StudentSignupProfile({
    required this.signupProof,
    required this.password,
    required this.confirmPassword,
    required this.registrationNumber,
    required this.fatherName,
    required this.semester,
  });

  final String signupProof;
  final String password;
  final String confirmPassword;
  final String registrationNumber;
  final String fatherName;
  final String semester;

  Map<String, String> toJson() => {
    'signupProof': signupProof,
    'password': password,
    'confirmPassword': confirmPassword,
    'registrationNumber': registrationNumber.trim(),
    'fatherName': fatherName.trim(),
    'semester': semester.trim(),
  };
}

String normalizeStudentEmail(String value) => value.trim().toLowerCase();

String? validateStudentSignupPassword(String? value, {required int minimum}) {
  if (value == null || value.length < minimum) {
    return 'Password must contain at least $minimum characters.';
  }
  if (value.length > 128) return 'Password must be 128 characters or fewer.';
  return null;
}

String? validateStudentSignupField(String? raw, String requiredMessage) {
  final value = raw?.trim() ?? '';
  if (value.isEmpty) return requiredMessage;
  if (value.length > 200) return 'Enter 200 characters or fewer.';
  if (value.codeUnits.any((unit) => unit < 32 || unit == 127)) {
    return 'Enter text without control characters.';
  }
  return null;
}
