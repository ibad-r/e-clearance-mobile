import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/app_state.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/employee_design.dart';
import '../../../data/password_repository.dart';

enum _RecoveryStep { email, otp, reset }

/// Shared Forgot Password / OTP recovery flow for both Student and Employee
/// login screens:
/// 1. `POST /api/v1/auth/forgot-password/start`
/// 2. `POST /api/v1/auth/forgot-password/verify` (holds single-use `resetProof`
///    only in temporary in-memory state)
/// 3. `POST /api/v1/auth/forgot-password/reset` -> returns to [returnRoute]
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({
    super.key,
    required this.returnRoute,
    this.initialEmail,
  });

  final String returnRoute;
  final String? initialEmail;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailFormKey = GlobalKey<FormState>();
  final _resetFormKey = GlobalKey<FormState>();

  late final TextEditingController _emailCtrl;
  final _otpCtrl = TextEditingController();
  final _otpFocus = FocusNode();
  final _newPasswordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();

  _RecoveryStep _step = _RecoveryStep.email;
  String _normalizedEmail = '';
  PasswordRecoveryProof? _proof;

  Timer? _cooldownTimer;
  int _secondsLeft = 0;

  bool _busy = false;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  String? _error;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _emailCtrl = TextEditingController(text: widget.initialEmail ?? '');
    context.read<AppState>().passwords.resetRecoveryState();
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _proof = null;
    _emailCtrl.dispose();
    _otpCtrl.dispose();
    _otpFocus.dispose();
    _newPasswordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  void _syncCooldown() {
    _cooldownTimer?.cancel();
    final remaining = context
        .read<AppState>()
        .passwords
        .resendRemaining
        .inSeconds;
    setState(() => _secondsLeft = remaining);
    if (remaining <= 0) return;
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final left = context.read<AppState>().passwords.resendRemaining.inSeconds;
      if (left <= 0) {
        timer.cancel();
        setState(() => _secondsLeft = 0);
      } else {
        setState(() => _secondsLeft = left);
      }
    });
  }

  Future<void> _startRecovery() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    if (!_emailFormKey.currentState!.validate()) return;

    final normalized = PasswordRepository.normalizeEmail(_emailCtrl.text);
    setState(() {
      _busy = true;
      _error = null;
      _statusMessage = null;
    });
    try {
      final message = await context.read<AppState>().passwords.startRecovery(
        email: normalized,
      );
      if (!mounted) return;
      setState(() {
        _normalizedEmail = normalized;
        _step = _RecoveryStep.otp;
        _otpCtrl.clear();
        _proof = null;
        _statusMessage = message;
      });
      _syncCooldown();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _otpFocus.requestFocus();
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not start password recovery. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resendCode() async {
    if (_busy || _secondsLeft > 0) return;
    setState(() {
      _busy = true;
      _error = null;
      _statusMessage = null;
    });
    try {
      final message = await context.read<AppState>().passwords.startRecovery(
        email: _normalizedEmail,
      );
      if (!mounted) return;
      _otpCtrl.clear();
      setState(() => _statusMessage = message);
      _syncCooldown();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not resend code. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyCode() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    final repo = context.read<AppState>().passwords;
    if (repo.codeExpired) {
      setState(() {
        _error = 'This recovery code has expired. Request a new code.';
        _statusMessage = null;
      });
      return;
    }

    final otpErr = PasswordRepository.validateOtp(_otpCtrl.text);
    if (otpErr != null) {
      setState(() {
        _error = otpErr;
        _statusMessage = null;
      });
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _statusMessage = null;
    });
    try {
      final proof = await repo.verifyRecovery(
        email: _normalizedEmail,
        otp: _otpCtrl.text.trim(),
      );
      if (!mounted) return;
      _otpCtrl.clear();
      setState(() {
        _proof = proof;
        _step = _RecoveryStep.reset;
        _error = null;
        _statusMessage = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error = 'Could not verify the recovery code. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPassword() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    if (!_resetFormKey.currentState!.validate()) return;

    final proof = _proof;
    if (proof == null || proof.isExpired(DateTime.now())) {
      setState(() {
        _proof = null;
        _error =
            'Your recovery session has expired. Please request and verify a new code.';
      });
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AppState>().passwords.resetPassword(
        resetProof: proof.resetProof,
        newPassword: _newPasswordCtrl.text,
        confirmPassword: _confirmPasswordCtrl.text,
      );
      _proof = null;
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pushNamedAndRemoveUntil(
        context,
        widget.returnRoute,
        (route) => false,
      );
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Password reset successfully. Sign in with your new password.',
          ),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not reset password. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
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
    final title = switch (_step) {
      _RecoveryStep.email => 'Forgot Password',
      _RecoveryStep.otp => 'Verify Recovery Code',
      _RecoveryStep.reset => 'Set New Password',
    };

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: p.ink),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: p.ink,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: p.line),
        ),
      ),
      body: EmployeeRiseIn(
        key: ValueKey(_step),
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
          child: switch (_step) {
            _RecoveryStep.email => _buildEmailStep(p),
            _RecoveryStep.otp => _buildOtpStep(p),
            _RecoveryStep.reset => _buildResetStep(p),
          },
        ),
      ),
    );
  }

  Widget _buildEmailStep(EmployeePalette p) {
    return Form(
      key: _emailFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const EmployeeLogo(size: 56),
          const SizedBox(height: 20),
          Text(
            'Reset your password',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: p.ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Enter your registered email address to request a six-digit recovery code.',
            style: TextStyle(fontSize: 14.5, height: 1.45, color: p.sub),
          ),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              'Registered Email',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: p.ink,
              ),
            ),
          ),
          TextFormField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            enabled: !_busy,
            onFieldSubmitted: (_) => _startRecovery(),
            validator: PasswordRepository.validateEmail,
            style: TextStyle(fontSize: 15, color: p.ink),
            decoration: const InputDecoration(
              hintText: 'name@university.edu',
              prefixIcon: Icon(Icons.mail_outline, size: 20),
            ),
          ),
          const SizedBox(height: 16),
          const EmployeeCallout(
            tone: CalloutTone.info,
            child: Text(
              'If recovery is available for your account, a 6-digit code valid for 5 minutes will be sent by the server.',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            EmployeeCallout(
              tone: CalloutTone.bad,
              child: Semantics(liveRegion: true, child: Text(_error!)),
            ),
          ],
          const SizedBox(height: 20),
          EmployeeButton(
            label: 'Send Recovery Code',
            loadingLabel: 'Sending code…',
            loading: _busy,
            onPressed: _startRecovery,
          ),
        ],
      ),
    );
  }

  Widget _buildOtpStep(EmployeePalette p) {
    final expired = context.read<AppState>().passwords.codeExpired;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Enter the 6-digit code',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: p.ink,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _normalizedEmail,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: p.ink,
          ),
        ),
        if (_statusMessage != null) ...[
          const SizedBox(height: 14),
          EmployeeCallout(
            tone: CalloutTone.info,
            icon: Icons.mark_email_read_outlined,
            child: Text(_statusMessage!),
          ),
        ],
        const SizedBox(height: 20),
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            'Six-digit Recovery Code',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: p.ink,
            ),
          ),
        ),
        TextField(
          controller: _otpCtrl,
          focusNode: _otpFocus,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          textAlign: TextAlign.center,
          maxLength: 6,
          enabled: !_busy,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          onSubmitted: (_) => _verifyCode(),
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
              'This recovery code has expired. Request a new code to continue.',
            ),
          ),
        ],
        const SizedBox(height: 20),
        EmployeeButton(
          label: 'Verify Code',
          loadingLabel: 'Verifying…',
          loading: _busy,
          onPressed: expired ? null : _verifyCode,
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            if (_secondsLeft > 0)
              Text(
                'Resend in ${_formatCountdown(_secondsLeft)}',
                style: TextStyle(
                  fontFamily: kMonoFont,
                  fontSize: 13,
                  color: p.sub,
                ),
              )
            else
              TextButton(
                onPressed: _busy ? null : _resendCode,
                child: Text(
                  'Resend Code',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: p.primary,
                  ),
                ),
              ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () {
                      setState(() {
                        _step = _RecoveryStep.email;
                        _error = null;
                        _statusMessage = null;
                        _proof = null;
                      });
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
    );
  }

  Widget _buildResetStep(EmployeePalette p) {
    final next = _newPasswordCtrl.text;
    final confirm = _confirmPasswordCtrl.text;
    final lengthOk =
        next.length >= PasswordRepository.minPasswordLength &&
        next.length <= PasswordRepository.maxPasswordLength;
    final matchOk = confirm.isNotEmpty && confirm == next;

    return Form(
      key: _resetFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          EmployeeCallout(
            tone: CalloutTone.ok,
            icon: Icons.check_circle_outline,
            child: Text(
              'Code verified for $_normalizedEmail. Choose a new password within 5 minutes.',
            ),
          ),
          const SizedBox(height: 22),
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              'New Password',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: p.ink,
              ),
            ),
          ),
          TextFormField(
            controller: _newPasswordCtrl,
            obscureText: _obscureNew,
            textInputAction: TextInputAction.next,
            enabled: !_busy,
            onChanged: (_) => setState(() => _error = null),
            validator: (v) => PasswordRepository.validateNewPassword(v),
            style: TextStyle(fontSize: 15, color: p.ink),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.key_outlined, size: 20),
              suffixIcon: IconButton(
                tooltip: _obscureNew ? 'Show password' : 'Hide password',
                icon: Icon(
                  _obscureNew
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 20,
                ),
                onPressed: () => setState(() => _obscureNew = !_obscureNew),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                lengthOk ? Icons.check_circle : Icons.circle_outlined,
                size: 16,
                color: lengthOk ? p.ok : p.sub,
              ),
              const SizedBox(width: 8),
              Text(
                '${PasswordRepository.minPasswordLength}–${PasswordRepository.maxPasswordLength} characters',
                style: TextStyle(fontSize: 13, color: lengthOk ? p.ok : p.sub),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                matchOk ? Icons.check_circle : Icons.circle_outlined,
                size: 16,
                color: matchOk ? p.ok : p.sub,
              ),
              const SizedBox(width: 8),
              Text(
                'Passwords match',
                style: TextStyle(fontSize: 13, color: matchOk ? p.ok : p.sub),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              'Confirm New Password',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: p.ink,
              ),
            ),
          ),
          TextFormField(
            controller: _confirmPasswordCtrl,
            obscureText: _obscureConfirm,
            textInputAction: TextInputAction.done,
            enabled: !_busy,
            onChanged: (_) => setState(() => _error = null),
            onFieldSubmitted: (_) => _resetPassword(),
            validator: (v) => PasswordRepository.validateConfirmPassword(
              v,
              _newPasswordCtrl.text,
            ),
            style: TextStyle(fontSize: 15, color: p.ink),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.key_outlined, size: 20),
              suffixIcon: IconButton(
                tooltip: _obscureConfirm ? 'Show password' : 'Hide password',
                icon: Icon(
                  _obscureConfirm
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 20,
                ),
                onPressed: () =>
                    setState(() => _obscureConfirm = !_obscureConfirm),
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            EmployeeCallout(
              tone: CalloutTone.bad,
              child: Semantics(liveRegion: true, child: Text(_error!)),
            ),
          ],
          const SizedBox(height: 22),
          EmployeeButton(
            label: 'Reset Password',
            loadingLabel: 'Resetting password…',
            loading: _busy,
            onPressed: _resetPassword,
          ),
        ],
      ),
    );
  }
}
