import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_state.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/routes.dart';
import '../../../core/theme/employee_design.dart';
import '../../../data/employee_signup_repository.dart';
import 'employee_otp_screen.dart';

class EmployeeSignupScreen extends StatefulWidget {
  const EmployeeSignupScreen({super.key, this.initialEmail});

  final String? initialEmail;

  @override
  State<EmployeeSignupScreen> createState() => _EmployeeSignupScreenState();
}

class _EmployeeSignupScreenState extends State<EmployeeSignupScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _email;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _email = TextEditingController(text: widget.initialEmail ?? '');
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final normalized = normalizeEmployeeEmail(_email.text);
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final message = await context.read<AppState>().employeeSignup.start(
        email: normalized,
      );
      if (!mounted) return;
      Navigator.of(context).push(
        employeeSlideRoute(
          (_) => EmployeeOtpScreen(email: normalized, startMessage: message),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not start signup right now. Please check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: EmployeeRiseIn(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 32, 20, 28),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const EmployeeLogo(size: 56),
                  const SizedBox(height: 22),
                  Text(
                    'Create Employee Account',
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
                    'Enter your employee email address to receive a six-digit verification code.',
                    style: TextStyle(fontSize: 15, height: 1.45, color: p.sub),
                  ),
                  const SizedBox(height: 28),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      'Employee Email',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: p.ink,
                      ),
                    ),
                  ),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.email],
                    onFieldSubmitted: (_) => _submit(),
                    validator: EmployeeSignupRepository.validateEmail,
                    style: TextStyle(fontSize: 15, color: p.ink),
                    decoration: const InputDecoration(
                      hintText: 'employee@university.edu',
                      prefixIcon: Icon(Icons.mail_outline, size: 20),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const EmployeeCallout(
                    tone: CalloutTone.info,
                    child: Text(
                      'Eligibility is checked by the server against the employee roster. In the local demo environment, verification codes are delivered to local Mailpit rather than real university mailboxes.',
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
                    label: 'Continue',
                    loadingLabel: 'Sending verification code…',
                    loading: _submitting,
                    onPressed: _submit,
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: TextButton.icon(
                      onPressed: _submitting
                          ? null
                          : () {
                              if (Navigator.canPop(context)) {
                                Navigator.pop(context);
                              } else {
                                Navigator.pushReplacementNamed(
                                  context,
                                  AppRoutes.login,
                                );
                              }
                            },
                      icon: Icon(Icons.arrow_back, size: 17, color: p.primary),
                      label: Text(
                        'Back to Login',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: p.primary,
                        ),
                      ),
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
