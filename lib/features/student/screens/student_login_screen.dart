import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/app_state.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/screens/forgot_password_screen.dart';
import '../data/student_demo_auth.dart';
import '../data/student_signup_repository.dart';
import '../widgets/student_design.dart';
import 'student_signup_screen.dart';

class StudentLoginScreen extends StatefulWidget {
  const StudentLoginScreen({super.key});

  @override
  State<StudentLoginScreen> createState() => _StudentLoginScreenState();
}

class _StudentLoginScreenState extends State<StudentLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifierCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _obscure = true;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (context.read<AppState>().studentDemo != null) {
      _identifierCtrl.text = StudentDemoAuth.sampleEmail;
      _passwordCtrl.text = StudentDemoAuth.samplePassword;
    }
  }

  @override
  void dispose() {
    _identifierCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  String? _validateIdentifier(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Enter your email or SAP ID';
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'Enter your password';
    return null;
  }

  Future<void> _submit() async {
    if (_loading) return; // ignore repeated taps
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);
    final app = context.read<AppState>();
    try {
      await app.studentLogin(_identifierCtrl.text, _passwordCtrl.text);
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.studentHome,
        (route) => false,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isRoleMismatch) {
        setState(() => _loading = false);
        Navigator.pushNamed(context, AppRoutes.studentAccessDenied);
      } else {
        setState(() {
          _loading = false;
          _error = e.message;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Something went wrong. Please try again.';
      });
    }
  }

  void _forgotPassword() {
    final text = _identifierCtrl.text.trim();
    Navigator.of(context).push(
      studentSlideRoute(
        (_) => ForgotPasswordScreen(
          returnRoute: AppRoutes.studentLogin,
          initialEmail: text.contains('@') ? text : null,
        ),
      ),
    );
  }

  void _chooseAccessType() {
    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.roleSelection,
      (route) => false,
    );
  }

  Future<void> _openSignup(StudentDemoAuth? demo) async {
    FocusScope.of(context).unfocus();
    final signup =
        demo?.createSignup() ??
        StudentSignupRepository(context.read<AppState>().apiClient);
    final email = await Navigator.of(context).push<String>(
      studentSlideRoute((_) => StudentSignupScreen(signup: signup)),
    );
    if (!mounted || email == null) return;
    _identifierCtrl.text = email;
    _passwordCtrl.clear();
    setState(() => _error = null);
  }

  @override
  Widget build(BuildContext context) {
    final demo = context.read<AppState>().studentDemo;
    return Theme(
      data: studentPreviewTheme(Theme.of(context)),
      child: Builder(builder: (context) => _buildLogin(context, demo)),
    );
  }

  Widget _buildLogin(BuildContext context, StudentDemoAuth? demo) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(20, demo == null ? 14 : 24, 20, 24),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _loading ? null : _chooseAccessType,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      foregroundColor: cs.onSurface,
                      backgroundColor: cs.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(99),
                        side: BorderSide(color: cs.outlineVariant),
                      ),
                    ),
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    label: const Text(
                      'Back',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  width: demo == null ? 52 : 64,
                  height: demo == null ? 52 : 64,
                  decoration: BoxDecoration(
                    color: AppTheme.primary,
                    borderRadius: BorderRadius.circular(demo == null ? 14 : 18),
                  ),
                  child: Icon(
                    Icons.verified_user_outlined,
                    color: Colors.white,
                    size: demo == null ? 28 : 34,
                  ),
                ),
                const SizedBox(height: 28),
                const Text(
                  'STUDENT ACCESS',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: AppTheme.primary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Student Login',
                  style: TextStyle(
                    fontSize: demo == null ? 28 : 30,
                    fontWeight: FontWeight.w800,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  demo == null
                      ? 'Riphah International University. Sign in with your email or SAP ID and password to manage your clearance.'
                      : 'Riphah International University. Sign in with your university email or SAP ID to manage your clearance.',
                  style: TextStyle(
                    fontSize: demo == null ? 13 : 15,
                    height: 1.6,
                    color: cs.onSurfaceVariant,
                  ),
                ),
                SizedBox(height: demo == null ? 24 : 30),
                if (demo == null)
                  const _FieldLabel('Email or SAP ID')
                else
                  const StudentFieldLabel('University Email or SAP ID'),
                TextFormField(
                  controller: _identifierCtrl,
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  enabled: !_loading,
                  validator: _validateIdentifier,
                  decoration: const InputDecoration(
                    hintText: 'name@students.university.edu or SAP ID',
                    prefixIcon: Icon(Icons.mail_outline, size: 20),
                  ),
                ),
                const SizedBox(height: 16),
                if (demo == null)
                  const _FieldLabel('Password')
                else
                  const StudentFieldLabel('Password'),
                TextFormField(
                  controller: _passwordCtrl,
                  obscureText: _obscure,
                  textInputAction: TextInputAction.done,
                  enabled: !_loading,
                  validator: _validatePassword,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    hintText: 'Enter your password',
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
                    onPressed: _loading ? null : _forgotPassword,
                    child: const Text(
                      'Forgot password?',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                if (_error != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: cs.errorContainer,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: cs.error),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.error_outline, size: 18, color: cs.error),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _error!,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: cs.onErrorContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (demo != null)
                  StudentButton(
                    _loading ? 'Logging in…' : 'Log in',
                    loading: _loading,
                    onPressed: _submit,
                  )
                else
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: _loading ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _loading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Log in',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                ...[
                  const SizedBox(height: 20),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cs.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: cs.outlineVariant),
                    ),
                    child: Column(
                      children: [
                        Text(
                          "Don't have an account?",
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 10),
                        StudentButton(
                          'Create Account',
                          outlined: true,
                          icon: Icons.person_add_alt_1_rounded,
                          onPressed: _loading ? null : () => _openSignup(demo),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Center(
                  child: TextButton(
                    onPressed: _loading ? null : _chooseAccessType,
                    child: const Text(
                      'Not a student? Choose access type',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                if (demo != null) ...[
                  const SizedBox(height: 12),
                  const StudentDemoNote(
                    'Prototype using demonstration student data. Not connected to real university systems.',
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: Theme.of(context).colorScheme.onSurface,
        ),
      ),
    );
  }
}
