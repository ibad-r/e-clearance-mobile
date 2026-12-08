import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_state.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/employee_design.dart';
import '../../../data/password_repository.dart';

/// Shared Change Password screen for both Student and Employee accounts.
/// Calls `POST /api/v1/auth/change-password`. On `204` success, clears local
/// session state and returns to [returnRoute] because earlier JWTs are
/// invalidated by the server.
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key, required this.returnRoute});

  final String returnRoute;

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    final app = context.read<AppState>();
    try {
      await app.passwords.changePassword(
        currentPassword: _currentCtrl.text,
        newPassword: _newCtrl.text,
        confirmPassword: _confirmCtrl.text,
      );
      await app.logout();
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
            'Password changed. Please sign in with your new password.',
          ),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = 'Could not change password. Please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    final current = _currentCtrl.text;
    final next = _newCtrl.text;
    final confirm = _confirmCtrl.text;
    final lengthOk =
        next.length >= PasswordRepository.minPasswordLength &&
        next.length <= PasswordRepository.maxPasswordLength;
    final differentOk =
        next.isNotEmpty && current.isNotEmpty && next != current;
    final matchOk = confirm.isNotEmpty && confirm == next;

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: p.ink),
        title: Text(
          'Change Password',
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
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const EmployeeCallout(
                  tone: CalloutTone.info,
                  icon: Icons.security_outlined,
                  child: Text(
                    'After changing your password, you will be signed out and asked to sign in again with your new password.',
                  ),
                ),
                const SizedBox(height: 22),
                _Label('Current Password', color: p.ink),
                TextFormField(
                  controller: _currentCtrl,
                  obscureText: _obscureCurrent,
                  textInputAction: TextInputAction.next,
                  enabled: !_submitting,
                  onChanged: (_) => setState(() => _error = null),
                  validator: PasswordRepository.validateCurrentPassword,
                  style: TextStyle(fontSize: 15, color: p.ink),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.lock_outline, size: 20),
                    suffixIcon: IconButton(
                      tooltip: _obscureCurrent
                          ? 'Show password'
                          : 'Hide password',
                      icon: Icon(
                        _obscureCurrent
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 20,
                      ),
                      onPressed: () =>
                          setState(() => _obscureCurrent = !_obscureCurrent),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                _Label('New Password', color: p.ink),
                TextFormField(
                  controller: _newCtrl,
                  obscureText: _obscureNew,
                  textInputAction: TextInputAction.next,
                  enabled: !_submitting,
                  onChanged: (_) => setState(() => _error = null),
                  validator: (v) => PasswordRepository.validateNewPassword(
                    v,
                    currentPassword: _currentCtrl.text,
                  ),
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
                      onPressed: () =>
                          setState(() => _obscureNew = !_obscureNew),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _RuleItem(
                  label:
                      '${PasswordRepository.minPasswordLength}–${PasswordRepository.maxPasswordLength} characters',
                  met: lengthOk,
                ),
                const SizedBox(height: 6),
                _RuleItem(
                  label: 'Different from current password',
                  met: differentOk,
                ),
                const SizedBox(height: 6),
                _RuleItem(label: 'Passwords match', met: matchOk),
                const SizedBox(height: 18),
                _Label('Confirm New Password', color: p.ink),
                TextFormField(
                  controller: _confirmCtrl,
                  obscureText: _obscureConfirm,
                  textInputAction: TextInputAction.done,
                  enabled: !_submitting,
                  onChanged: (_) => setState(() => _error = null),
                  onFieldSubmitted: (_) => _submit(),
                  validator: (v) => PasswordRepository.validateConfirmPassword(
                    v,
                    _newCtrl.text,
                  ),
                  style: TextStyle(fontSize: 15, color: p.ink),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.key_outlined, size: 20),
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
              label: 'Update Password',
              loadingLabel: 'Updating password…',
              loading: _submitting,
              onPressed: _submit,
            ),
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text, {required this.color});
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

class _RuleItem extends StatelessWidget {
  const _RuleItem({required this.label, required this.met});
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
