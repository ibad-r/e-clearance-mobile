import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/app_state.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/employee_design.dart';
import '../../../data/employee_signup_repository.dart';
import 'employee_set_password_screen.dart';

class EmployeeOtpScreen extends StatefulWidget {
  const EmployeeOtpScreen({super.key, required this.email, this.startMessage});

  final String email;
  final String? startMessage;

  @override
  State<EmployeeOtpScreen> createState() => _EmployeeOtpScreenState();
}

class _EmployeeOtpScreenState extends State<EmployeeOtpScreen> {
  final _otpController = TextEditingController();
  final _otpFocus = FocusNode();
  Timer? _timer;
  int _secondsLeft = 0;
  bool _verifying = false;
  bool _resending = false;
  String? _error;
  String? _statusNote;

  @override
  void initState() {
    super.initState();
    _statusNote = widget.startMessage;
    _syncCooldown();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _otpFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _otpController.dispose();
    _otpFocus.dispose();
    super.dispose();
  }

  void _syncCooldown() {
    _timer?.cancel();
    final remaining = context
        .read<AppState>()
        .employeeSignup
        .resendRemaining
        .inSeconds;
    setState(() => _secondsLeft = remaining);
    if (remaining <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final left = context
          .read<AppState>()
          .employeeSignup
          .resendRemaining
          .inSeconds;
      if (left <= 0) {
        timer.cancel();
        setState(() => _secondsLeft = 0);
      } else {
        setState(() => _secondsLeft = left);
      }
    });
  }

  Future<void> _verify() async {
    FocusScope.of(context).unfocus();
    final signup = context.read<AppState>().employeeSignup;
    if (signup.codeExpired) {
      setState(() {
        _error = 'This OTP has expired. Request a new code to continue.';
        _statusNote = null;
      });
      return;
    }

    final code = _otpController.text.trim();
    final validationError = EmployeeSignupRepository.validateOtp(code);
    if (validationError != null) {
      setState(() {
        _error = validationError;
        _statusNote = null;
      });
      return;
    }

    setState(() {
      _verifying = true;
      _error = null;
      _statusNote = null;
    });

    try {
      final verification = await signup.verify(email: widget.email, otp: code);
      if (!mounted) return;
      Navigator.of(context).push(
        employeeSlideRoute(
          (_) => EmployeeSetPasswordScreen(
            email: widget.email,
            verification: verification,
          ),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not verify the code. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _resend() async {
    if (_resending || _secondsLeft > 0) return;
    setState(() {
      _resending = true;
      _error = null;
      _statusNote = null;
    });
    try {
      final message = await context.read<AppState>().employeeSignup.start(
        email: widget.email,
      );
      if (!mounted) return;
      _otpController.clear();
      setState(() => _statusNote = message);
      _syncCooldown();
      _otpFocus.requestFocus();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not resend OTP. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  String _formatCountdown(int seconds) {
    final m = seconds ~/ 60;
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    final expired = context.read<AppState>().employeeSignup.codeExpired;

    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: EmployeeRiseIn(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 32, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const EmployeeLogo(size: 56),
                const SizedBox(height: 22),
                Text(
                  'Verify Your Email',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    height: 1.15,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Enter the six-digit code for the email address below.',
                  style: TextStyle(fontSize: 15, height: 1.45, color: p.sub),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.email,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 14),
                const EmployeeCallout(
                  tone: CalloutTone.info,
                  child: Text(
                    'In the demo environment, check local Mailpit for the 6-digit code. Codes expire after 5 minutes.',
                  ),
                ),
                const SizedBox(height: 22),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    'Six-digit OTP',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: p.ink,
                    ),
                  ),
                ),
                TextField(
                  controller: _otpController,
                  focusNode: _otpFocus,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  textAlign: TextAlign.center,
                  maxLength: 6,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  onSubmitted: (_) => _verify(),
                  style: TextStyle(
                    fontFamily: kMonoFont,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 12,
                    color: p.ink,
                  ),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: '••••••',
                    hintStyle: TextStyle(
                      fontFamily: kMonoFont,
                      fontSize: 26,
                      letterSpacing: 12,
                      color: p.sub.withValues(alpha: 0.45),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  EmployeeCallout(
                    tone: CalloutTone.bad,
                    child: Semantics(liveRegion: true, child: Text(_error!)),
                  ),
                ] else if (expired) ...[
                  const SizedBox(height: 12),
                  const EmployeeCallout(
                    tone: CalloutTone.bad,
                    icon: Icons.schedule,
                    child: Text(
                      'This OTP has expired. Request a new code to continue.',
                    ),
                  ),
                ] else if (_statusNote != null) ...[
                  const SizedBox(height: 12),
                  EmployeeCallout(
                    tone: CalloutTone.ok,
                    icon: Icons.mark_email_read_outlined,
                    child: Text(_statusNote!),
                  ),
                ],
                const SizedBox(height: 20),
                EmployeeButton(
                  label: 'Verify OTP',
                  loadingLabel: 'Verifying…',
                  loading: _verifying,
                  onPressed: expired ? null : _verify,
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (_secondsLeft > 0)
                      Row(
                        children: [
                          Icon(Icons.schedule, size: 15, color: p.sub),
                          const SizedBox(width: 6),
                          Text(
                            'Resend OTP in ',
                            style: TextStyle(fontSize: 13.5, color: p.sub),
                          ),
                          Text(
                            _formatCountdown(_secondsLeft),
                            style: TextStyle(
                              fontFamily: kMonoFont,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: p.ink,
                            ),
                          ),
                        ],
                      )
                    else
                      TextButton(
                        onPressed: _resending || _verifying ? null : _resend,
                        child: Text(
                          _resending ? 'Sending…' : 'Resend OTP',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: p.primary,
                          ),
                        ),
                      ),
                    TextButton(
                      onPressed: _verifying || _resending
                          ? null
                          : () {
                              context.read<AppState>().employeeSignup.reset();
                              Navigator.pop(context);
                            },
                      child: Text(
                        'Change Email',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: p.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
