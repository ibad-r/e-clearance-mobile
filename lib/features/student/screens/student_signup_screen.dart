import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/network/api_exception.dart';
import '../data/student_signup.dart';
import '../data/student_signup_mock.dart';
import '../data/student_signup_repository.dart';
import '../widgets/student_design.dart';

enum _SignupStep { universityEmail, otp, profile, success }

class StudentSignupScreen extends StatefulWidget {
  const StudentSignupScreen({super.key, required this.signup});

  final StudentSignup signup;

  @override
  State<StudentSignupScreen> createState() => _StudentSignupScreenState();
}

class _StudentSignupScreenState extends State<StudentSignupScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _registration = TextEditingController();
  final _fatherName = TextEditingController();
  final _liveSemester = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  final _emailForm = GlobalKey<FormState>();
  final _profileForm = GlobalKey<FormState>();
  Timer? _timer;
  _SignupStep _step = _SignupStep.universityEmail;
  StudentSignupVerification? _verification;
  String? _semester;
  String? _busy;
  String? _error;
  String? _message;
  String? _deliveryMessage;
  bool _completionUncertain = false;
  int _redirect = 5;
  bool _showPassword = false;
  bool _showConfirmation = false;

  StudentSignup get _signup => widget.signup;
  StudentSignupMock? get _demo =>
      _signup is StudentSignupMock ? _signup as StudentSignupMock : null;
  int get _minimumPasswordLength => _demo == null ? 12 : 8;
  String get _normalizedEmail => normalizeStudentEmail(_email.text);

  @override
  void dispose() {
    _timer?.cancel();
    _verification = null;
    _signup.changeEmail();
    for (final controller in [
      _email,
      _code,
      _registration,
      _fatherName,
      _liveSemester,
      _password,
      _confirmation,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _goTo(_SignupStep step) {
    FocusScope.of(context).unfocus();
    setState(() {
      _step = step;
      _error = null;
      _message = null;
    });
  }

  Future<void> _run(
    String label,
    Future<void> Function() action, {
    bool completing = false,
  }) async {
    if (_busy != null) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = label;
      _error = null;
      _message = null;
    });
    try {
      await action();
    } on ApiException catch (error) {
      if (!mounted) return;
      if (error.code == 'INVALID_SIGNUP_PROOF' ||
          error.code == 'SIGNUP_PROOF_EXPIRED') {
        _restartVerification();
      } else if (completing &&
          _demo == null &&
          (error.isNetworkError || error.isServerError)) {
        setState(() {
          _completionUncertain = true;
          _error =
              'We could not confirm whether your account was created. Try signing in with this email.';
        });
      } else {
        setState(
          () => _error = switch (error.code) {
            'INVALID_SIGNUP_CODE' =>
              'Invalid or expired verification code. Check the code or request a new one.',
            'VALIDATION_ERROR' =>
              'Check the information you entered and try again.',
            'SIGNUP_UNAVAILABLE' =>
              'Student signup is temporarily unavailable. Please try again.',
            _ => error.message,
          },
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Something went wrong. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  void _tick() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_step == _SignupStep.success) {
        if (_redirect == 1) {
          timer.cancel();
          _finish();
          return;
        }
        setState(() => _redirect--);
      } else if (_step == _SignupStep.otp) {
        setState(() {});
        if (_signup.resendRemaining == Duration.zero) timer.cancel();
      } else {
        timer.cancel();
      }
    });
  }

  void _send({bool resend = false}) {
    if (_busy != null || (resend && _signup.resendRemaining > Duration.zero)) {
      return;
    }
    if (!resend && !_emailForm.currentState!.validate()) return;
    _run('Sending code…', () async {
      final message = await _signup.start(email: _normalizedEmail);
      if (!mounted) return;
      _code.clear();
      _verification = null;
      _deliveryMessage = message;
      _goTo(_SignupStep.otp);
      if (resend && _demo != null) {
        setState(() => _message = 'A new demo code is ready.');
      }
      _tick();
    });
  }

  void _verify() {
    if (_busy != null) return;
    if (_verification != null) {
      if (!_proofIsCurrent()) return;
      _goTo(_SignupStep.profile);
      return;
    }
    if (_signup.codeExpired) {
      setState(() => _error = 'This code has expired. Request a new code.');
      return;
    }
    if (_code.text.length != 6) {
      setState(() => _error = 'Enter the six-digit code.');
      return;
    }
    _run('Verifying…', () async {
      final proof = await _signup.verify(
        email: _normalizedEmail,
        otp: _code.text,
      );
      if (!mounted) return;
      setState(() => _verification = proof);
    });
  }

  void _complete() {
    if (_busy != null || !_proofIsCurrent()) return;
    if (!_profileForm.currentState!.validate()) return;
    _run('Creating account…', () async {
      await _signup.complete(
        StudentSignupProfile(
          signupProof: _verification!.proof,
          password: _password.text,
          confirmPassword: _confirmation.text,
          registrationNumber: _registration.text,
          fatherName: _fatherName.text,
          semester: _demo == null ? _liveSemester.text : _semester!,
        ),
      );
      if (!mounted) return;
      _verification = null;
      _completionUncertain = false;
      _password.clear();
      _confirmation.clear();
      _goTo(_SignupStep.success);
      _tick();
    }, completing: true);
  }

  bool _proofIsCurrent() {
    final proof = _verification;
    if (proof != null && DateTime.now().isBefore(proof.expiresAt)) return true;
    _restartVerification();
    return false;
  }

  void _restartVerification() {
    _changeEmail();
    setState(
      () =>
          _error = 'Verification has expired. Request a new code to continue.',
    );
  }

  void _changeEmail() {
    _timer?.cancel();
    _signup.changeEmail();
    _verification = null;
    _deliveryMessage = null;
    _code.clear();
    _goTo(_SignupStep.universityEmail);
  }

  void _finish() {
    _timer?.cancel();
    Navigator.pop(context, _normalizedEmail);
  }

  void _backToOtp() {
    _goTo(_SignupStep.otp);
    if (_signup.resendRemaining > Duration.zero) _tick();
  }

  @override
  Widget build(BuildContext context) {
    final theme = studentPreviewTheme(Theme.of(context));
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: _step == _SignupStep.profile
            ? AppBar(
                title: const Text(
                  'Complete Your Profile',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                leading: BackButton(
                  onPressed: _busy == null ? _backToOtp : () {},
                ),
              )
            : null,
        body: SafeArea(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            transitionBuilder: (child, animation) => SlideTransition(
              position: Tween(begin: const Offset(.12, 0), end: Offset.zero)
                  .animate(
                    CurvedAnimation(
                      parent: animation,
                      curve: Curves.easeOutCubic,
                    ),
                  ),
              child: FadeTransition(opacity: animation, child: child),
            ),
            child: ListView(
              key: ValueKey(_step),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                20,
                _step == _SignupStep.profile ? 16 : 52,
                20,
                24,
              ),
              children: switch (_step) {
                _SignupStep.universityEmail => _emailFields(theme.colorScheme),
                _SignupStep.otp => _otpFields(theme.colorScheme),
                _SignupStep.profile => _profileFields(theme.colorScheme),
                _SignupStep.success => _success(theme.colorScheme),
              },
            ),
          ),
        ),
        bottomNavigationBar: _step == _SignupStep.profile
            ? SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    StudentButton(
                      _busy ?? 'Complete Registration',
                      loading: _busy != null,
                      onPressed: _complete,
                    ),
                    TextButton(
                      onPressed: _busy == null ? _backToOtp : null,
                      child: const Text('Back'),
                    ),
                  ],
                ),
              )
            : _demo != null &&
                  _step == _SignupStep.universityEmail &&
                  MediaQuery.viewInsetsOf(context).bottom == 0
            ? const SafeArea(
                top: false,
                minimum: EdgeInsets.fromLTRB(20, 0, 20, 32),
                child: StudentDemoNote(
                  'Prototype only. No real email is sent and no real account is created.',
                  icon: Icons.verified_user_outlined,
                ),
              )
            : null,
      ),
    );
  }

  Widget _errorText(ColorScheme colors, String error) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 4),
    child: Semantics(
      liveRegion: true,
      child: Text(error, style: TextStyle(color: colors.error, fontSize: 13)),
    ),
  );

  List<Widget> _emailFields(ColorScheme colors) => [
    Align(
      alignment: Alignment.centerLeft,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: colors.primary,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(
          Icons.verified_user_outlined,
          color: colors.onPrimary,
          size: 28,
        ),
      ),
    ),
    const SizedBox(height: 18),
    Text(
      'STUDENT ACCESS',
      style: TextStyle(
        color: colors.primary,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1,
      ),
    ),
    const SizedBox(height: 6),
    const StudentHeading(
      'Create Student Account',
      subtitle: 'Register using your university email address',
    ),
    const SizedBox(height: 24),
    Form(
      key: _emailForm,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const StudentFieldLabel('University Email'),
          TextFormField(
            key: const Key('student-signup-email'),
            controller: _email,
            enabled: _busy == null,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            autocorrect: false,
            validator: _demo == null
                ? StudentSignupRepository.validateEmail
                : StudentSignupMock.validateEmail,
            onFieldSubmitted: (_) => _send(),
            decoration: InputDecoration(
              hintText: _demo == null
                  ? 'name@students.riphah.edu.pk'
                  : 'student@students.demo.riphah.edu',
              prefixIcon: const Icon(Icons.mail_outline, size: 20),
            ),
          ),
        ],
      ),
    ),
    if (_error case final error?) _errorText(colors, error),
    if (_completionUncertain)
      TextButton(onPressed: _finish, child: const Text('Go to Login')),
    const SizedBox(height: 20),
    StudentButton(
      _busy ?? 'Continue',
      loading: _busy != null,
      onPressed: _send,
    ),
    Center(
      child: TextButton.icon(
        onPressed: _busy == null ? () => Navigator.pop(context) : null,
        icon: const Icon(Icons.arrow_back, size: 16),
        label: const Text('Back to Login'),
      ),
    ),
  ];

  List<Widget> _otpFields(ColorScheme colors) {
    final verified = _verification != null;
    final seconds = (_signup.resendRemaining.inMilliseconds / 1000).ceil();
    return [
      StudentHeading(
        'Verify Your Email',
        subtitle:
            _deliveryMessage ??
            'We have sent a verification code to your university email.',
      ),
      const SizedBox(height: 10),
      Text(
        _normalizedEmail,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 24),
      const StudentFieldLabel('Six-digit code'),
      Semantics(
        label: 'Six-digit verification code',
        child: TextField(
          key: const Key('student-signup-otp'),
          controller: _code,
          enabled: !verified && _busy == null,
          autofillHints: const [AutofillHints.oneTimeCode],
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: 'JetBrains Mono',
            fontSize: 26,
            fontWeight: FontWeight.w700,
            letterSpacing: 10,
          ),
          decoration: const InputDecoration(
            hintText: '••••••',
            hintStyle: TextStyle(fontSize: 26, letterSpacing: 10),
          ),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          onSubmitted: (_) => _verify(),
        ),
      ),
      if (_error case final error?) _errorText(colors, error),
      if (verified || _message != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Semantics(
            liveRegion: true,
            child: Text(
              verified ? 'Email verified successfully.' : _message!,
              style: const TextStyle(color: Color(0xff15803d)),
            ),
          ),
        ),
      const SizedBox(height: 20),
      StudentButton(
        _busy ?? (verified ? 'Continue' : 'Verify OTP'),
        loading: _busy != null,
        onPressed: _verify,
      ),
      if (seconds > 0)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(
            'Resend OTP in ${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
        )
      else if (!verified)
        Center(
          child: TextButton(
            onPressed: _busy == null ? () => _send(resend: true) : null,
            child: const Text('Resend OTP'),
          ),
        ),
      Center(
        child: TextButton(
          onPressed: _busy == null ? _changeEmail : null,
          child: const Text('Change Email'),
        ),
      ),
      if (_demo != null) ...[
        const SizedBox(height: 16),
        const StudentDemoNote(
          'Prototype only. No real code is delivered. Use 123456 to continue.',
        ),
      ],
      if (_demo case final demo? when !verified) ...[
        const SizedBox(height: 12),
        StudentDemoNote(
          'PROTOTYPE ONLY · DEMO DATA',
          action: 'Simulate: code expired',
          onPressed: _busy == null
              ? () {
                  demo.expireCode();
                  setState(
                    () => _error = 'This code has expired. Request a new code.',
                  );
                }
              : null,
        ),
      ],
    ];
  }

  List<Widget> _profileFields(ColorScheme colors) => [
    Text(
      'Email verified: $_normalizedEmail',
      style: const TextStyle(
        color: Color(0xff15803d),
        fontWeight: FontWeight.w600,
      ),
    ),
    const SizedBox(height: 18),
    Form(
      key: _profileForm,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const StudentFieldLabel('Registration Number'),
          TextFormField(
            key: const Key('student-signup-registration'),
            controller: _registration,
            enabled: _busy == null,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(hintText: 'RIU-2022-CS-0187'),
            validator: (value) => validateStudentSignupField(
              value,
              'Registration number is required.',
            ),
          ),
          const SizedBox(height: 16),
          const StudentFieldLabel("Father's Name"),
          TextFormField(
            key: const Key('student-signup-father'),
            controller: _fatherName,
            enabled: _busy == null,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(hintText: "Father's full name"),
            validator: (value) =>
                validateStudentSignupField(value, "Father's name is required."),
          ),
          const SizedBox(height: 16),
          const StudentFieldLabel('Semester'),
          if (_demo == null)
            TextFormField(
              key: const Key('student-signup-semester'),
              controller: _liveSemester,
              enabled: _busy == null,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(hintText: 'Enter semester'),
              validator: (value) =>
                  validateStudentSignupField(value, 'Semester is required.'),
            )
          else
            DropdownButtonFormField<String>(
              key: const Key('student-signup-semester'),
              initialValue: _semester,
              isExpanded: true,
              hint: const Text('Select semester'),
              items: [
                for (final semester in StudentSignupMock.semesters)
                  DropdownMenuItem(value: semester, child: Text(semester)),
              ],
              onChanged: _busy == null
                  ? (value) => setState(() => _semester = value)
                  : null,
              validator: (value) =>
                  value == null ? 'Select your semester.' : null,
            ),
          const SizedBox(height: 16),
          const StudentFieldLabel('Password'),
          _passwordField(confirmation: false),
          const SizedBox(height: 16),
          const StudentFieldLabel('Confirm Password'),
          _passwordField(confirmation: true),
        ],
      ),
    ),
    if (_error case final error?) _errorText(colors, error),
    if (_completionUncertain)
      TextButton(onPressed: _finish, child: const Text('Go to Login')),
  ];

  Widget _passwordField({required bool confirmation}) {
    final visible = confirmation ? _showConfirmation : _showPassword;
    return TextFormField(
      key: Key(
        confirmation ? 'student-signup-confirm' : 'student-signup-password',
      ),
      controller: confirmation ? _confirmation : _password,
      enabled: _busy == null,
      obscureText: !visible,
      enableSuggestions: false,
      autocorrect: false,
      textInputAction: confirmation
          ? TextInputAction.done
          : TextInputAction.next,
      autofillHints: const [AutofillHints.newPassword],
      decoration: InputDecoration(
        helperText: confirmation
            ? null
            : 'At least $_minimumPasswordLength characters.',
        suffixIcon: IconButton(
          tooltip: visible ? 'Hide password' : 'Show password',
          icon: AnimatedSwitcher(
            duration: const Duration(milliseconds: 150),
            child: Icon(
              visible
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              key: ValueKey(visible),
              size: 20,
            ),
          ),
          onPressed: _busy == null
              ? () => setState(() {
                  if (confirmation) {
                    _showConfirmation = !visible;
                  } else {
                    _showPassword = !visible;
                  }
                })
              : null,
        ),
      ),
      validator: confirmation
          ? (value) =>
                value != _password.text ? 'Passwords do not match.' : null
          : (value) => validateStudentSignupPassword(
              value,
              minimum: _minimumPasswordLength,
            ),
      onFieldSubmitted: confirmation ? (_) => _complete() : null,
    );
  }

  List<Widget> _success(ColorScheme colors) => [
    const SizedBox(height: 52),
    const Icon(Icons.check_circle_outline, size: 64, color: Color(0xff15803d)),
    const SizedBox(height: 24),
    const Text(
      'Registration Successful',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
    ),
    const SizedBox(height: 10),
    const Text(
      'Your student account has been created. Please log in to continue. You are not signed in automatically.',
      textAlign: TextAlign.center,
    ),
    const SizedBox(height: 16),
    Text(
      'Redirecting to login in ${_redirect}s…',
      textAlign: TextAlign.center,
      style: TextStyle(color: colors.primary),
    ),
    const SizedBox(height: 20),
    if (_demo != null)
      const StudentDemoNote(
        'Prototype demonstration only. No real account was created.',
      ),
    const SizedBox(height: 20),
    StudentButton('Go to Login', onPressed: _finish),
  ];
}
