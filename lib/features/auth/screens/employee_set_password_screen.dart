import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_state.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/employee_design.dart';
import '../../../data/employee_signup_repository.dart';
import 'employee_signup_success_screen.dart';

class EmployeeSetPasswordScreen extends StatefulWidget {
  const EmployeeSetPasswordScreen({
    super.key,
    required this.email,
    required this.verification,
  });

  final String email;
  final EmployeeSignupVerification verification;

  @override
  State<EmployeeSetPasswordScreen> createState() =>
      _EmployeeSetPasswordScreenState();
}

class _EmployeeSetPasswordScreenState extends State<EmployeeSetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    if (widget.verification.isExpired(DateTime.now())) {
      setState(
        () => _error =
            'Your verification session expired. Please go back and verify a new OTP.',
      );
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final state = context.read<AppState>();
      await state.employeeSignup.complete(
        signupProof: widget.verification.signupProof,
        password: _password.text,
        confirmPassword: _confirm.text,
      );
      state.employeeSignup.reset();
      state.employeeSignupJustCompleted = true;
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        employeeSlideRoute(
          (_) => EmployeeSignupSuccessScreen(email: widget.email),
        ),
        (route) => false,
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error = 'Could not complete account creation. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    final pw = _password.text;
    final cpw = _confirm.text;
    final lengthOk =
        pw.length >= EmployeeSignupRepository.minPasswordLength &&
        pw.length <= EmployeeSignupRepository.maxPasswordLength;
    final matchOk = cpw.isNotEmpty && cpw == pw;

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        iconTheme: IconThemeData(color: p.ink),
        title: Text(
          'Set Password',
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
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EmployeeCallout(
                  tone: CalloutTone.ok,
                  icon: Icons.check_circle_outline,
                  child: Text('Email verified: ${widget.email}'),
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
                  controller: _password,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() => _error = null),
                  validator: EmployeeSignupRepository.validatePassword,
                  style: TextStyle(fontSize: 15, color: p.ink),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.lock_outline, size: 20),
                    suffixIcon: IconButton(
                      tooltip: _obscurePassword
                          ? 'Show password'
                          : 'Hide password',
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 20,
                      ),
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _RuleRow(
                  label:
                      '${EmployeeSignupRepository.minPasswordLength}–${EmployeeSignupRepository.maxPasswordLength} characters',
                  met: lengthOk,
                ),
                const SizedBox(height: 6),
                _RuleRow(label: 'Passwords match', met: matchOk),
                const SizedBox(height: 18),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    'Confirm Password',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: p.ink,
                    ),
                  ),
                ),
                TextFormField(
                  controller: _confirm,
                  obscureText: _obscureConfirm,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => setState(() => _error = null),
                  onFieldSubmitted: (_) => _submit(),
                  validator: (v) =>
                      EmployeeSignupRepository.validateConfirmPassword(
                        v,
                        _password.text,
                      ),
                  style: TextStyle(fontSize: 15, color: p.ink),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.lock_outline, size: 20),
                    suffixIcon: IconButton(
                      tooltip: _obscureConfirm
                          ? 'Show password'
                          : 'Hide password',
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
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: p.surface,
          border: Border(top: BorderSide(color: p.line)),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: EmployeeButton(
              label: 'Continue',
              loadingLabel: 'Creating account…',
              loading: _submitting,
              onPressed: _submit,
            ),
          ),
        ),
      ),
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({required this.label, required this.met});

  final String label;
  final bool met;

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    return Row(
      children: [
        if (met)
          Icon(Icons.check_circle, size: 16, color: p.ok)
        else
          Container(
            width: 15,
            height: 15,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: p.lock.withValues(alpha: 0.6)),
            ),
          ),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: met ? FontWeight.w600 : FontWeight.w400,
            color: met ? p.ok : p.sub,
          ),
        ),
      ],
    );
  }
}
