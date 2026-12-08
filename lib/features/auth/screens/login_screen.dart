import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_state.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/routes.dart';
import '../../../core/theme/employee_design.dart';
import 'forgot_password_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final state = context.read<AppState>();
      await state.login(_email.text.trim(), _password.text);
      state.employeeSignupJustCompleted = false;
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Something went wrong. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String? _validateEmail(String? v) {
    final value = v?.trim() ?? '';
    if (value.isEmpty) return 'Email is required';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)) {
      return 'Enter a valid email address';
    }
    return null;
  }

  String? _validatePassword(String? v) {
    if (v == null || v.isEmpty) return 'Password is required';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    final justRegistered = context
        .watch<AppState>()
        .employeeSignupJustCompleted;

    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: EmployeeRiseIn(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 36, 20, 28),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const EmployeeLogo(size: 64),
                  const SizedBox(height: 24),
                  Text(
                    'E-Clearance',
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                      height: 1.15,
                      color: p.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Riphah International University · Faculty of Computing. '
                    'Sign in to track your employee clearance.',
                    style: TextStyle(fontSize: 15, height: 1.45, color: p.sub),
                  ),
                  if (justRegistered) ...[
                    const SizedBox(height: 18),
                    const EmployeeCallout(
                      tone: CalloutTone.ok,
                      icon: Icons.check_circle_outline,
                      child: Text(
                        'Account created. Log in with your new password.',
                      ),
                    ),
                  ],
                  const SizedBox(height: 30),
                  _FieldLabel('Email', color: p.ink),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    validator: _validateEmail,
                    style: TextStyle(fontSize: 15, color: p.ink),
                    decoration: const InputDecoration(
                      hintText: 'name@university.edu',
                      prefixIcon: Icon(Icons.mail_outline, size: 20),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _FieldLabel('Password', color: p.ink),
                  TextFormField(
                    controller: _password,
                    obscureText: _obscure,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _submit(),
                    validator: _validatePassword,
                    style: TextStyle(fontSize: 15, color: p.ink),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.lock_outline, size: 20),
                      suffixIcon: IconButton(
                        tooltip: _obscure ? 'Show password' : 'Hide password',
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 20,
                        ),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _loading
                          ? null
                          : () => Navigator.of(context).push(
                              employeeSlideRoute(
                                (_) => ForgotPasswordScreen(
                                  returnRoute: AppRoutes.login,
                                  initialEmail: _email.text.trim(),
                                ),
                              ),
                            ),
                      child: Text(
                        'Forgot password?',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: p.primary,
                        ),
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    EmployeeCallout(
                      tone: CalloutTone.bad,
                      child: Semantics(liveRegion: true, child: Text(_error!)),
                    ),
                    const SizedBox(height: 14),
                  ],
                  const SizedBox(height: 4),
                  EmployeeButton(
                    label: 'Log in',
                    loadingLabel: 'Signing in…',
                    loading: _loading,
                    onPressed: _submit,
                  ),
                  const SizedBox(height: 12),
                  EmployeeButton(
                    label: 'Create Account',
                    variant: EmployeeButtonVariant.secondary,
                    onPressed: _loading
                        ? null
                        : () {
                            context.read<AppState>().employeeSignup.reset();
                            Navigator.pushNamed(
                              context,
                              AppRoutes.employeeSignup,
                            );
                          },
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: Text(
                      'Use your university-issued email. Contact IT support if you cannot sign in.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: p.sub),
                    ),
                  ),
                  const SizedBox(height: 28),
                  const EmployeeCallout(
                    tone: CalloutTone.info,
                    icon: Icons.verified_user_outlined,
                    child: Text(
                      'Sign in with your registered employee account or create an account if your address is on the university roster.',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text, {required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
