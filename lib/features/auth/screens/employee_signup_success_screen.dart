import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/routes.dart';
import '../../../core/theme/employee_design.dart';

class EmployeeSignupSuccessScreen extends StatefulWidget {
  const EmployeeSignupSuccessScreen({super.key, required this.email});

  final String email;

  @override
  State<EmployeeSignupSuccessScreen> createState() =>
      _EmployeeSignupSuccessScreenState();
}

class _EmployeeSignupSuccessScreenState
    extends State<EmployeeSignupSuccessScreen> {
  Timer? _timer;
  int _secondsLeft = 5;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        timer.cancel();
        _goToLogin();
      } else {
        setState(() => _secondsLeft -= 1);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _goToLogin() {
    _timer?.cancel();
    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.login,
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: p.bg,
        body: SafeArea(
          child: EmployeeRiseIn(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 56, 20, 24),
              child: Column(
                children: [
                  Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      color: p.okSoft,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.check_rounded, size: 48, color: p.ok),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Account Created Successfully',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                      color: p.ink,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 300),
                    child: Text(
                      'Your employee account has been created. Log in to start your clearance.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.45,
                        color: p.sub,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  EmployeeInfoRowsCard(
                    rows: [
                      (
                        'Verified Email',
                        Text(
                          widget.email,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: p.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Redirecting to login in ${_secondsLeft}s…',
                    style: TextStyle(fontSize: 13, color: p.sub),
                  ),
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
                label: 'Go to Login',
                onPressed: _goToLogin,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
