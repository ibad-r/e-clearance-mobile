import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../state/student_state.dart';
import '../widgets/student_design.dart';
import 'student_confirmation_screen.dart';

class StudentReviewScreen extends StatefulWidget {
  const StudentReviewScreen({super.key, required this.onGoToTab});

  /// Switches the Student bottom-navigation tab after leaving this flow.
  final void Function(int) onGoToTab;

  @override
  State<StudentReviewScreen> createState() => _StudentReviewScreenState();
}

class _StudentReviewScreenState extends State<StudentReviewScreen> {
  static const _missing = 'Not available yet';

  // Snapshot of the values being reviewed. They cannot change while this
  // screen is open, and the form is cleared after a successful submit.
  late final StudentProfile? _reviewedProfile;
  late final StudentProfile? _demoDetails;
  late final String _name;
  late final String _sapId;
  late final String _registration;
  late final String _father;
  late final String _program;
  late final String _semester;
  late final ClearanceReason? _reason;

  @override
  void initState() {
    super.initState();
    final state = context.read<StudentState>();
    final d = state.draft;
    final p = state.requestProfile;
    _reviewedProfile = state.profile;
    _demoDetails = state.isDemo ? p : null;
    _name = state.profile?.name ?? _missing;
    _sapId = state.profile?.sapId ?? _missing;
    _registration = p?.registrationNumber ?? _missing;
    _father = p?.fatherName ?? _missing;
    _program = p?.program ?? _missing;
    _semester = p?.semester ?? _missing;
    _reason = d.reason;
    state.submitError = null;
  }

  Future<void> _confirmAndSubmit() async {
    final state = context.read<StudentState>();
    if (state.isSubmitting) return; // ignore repeated taps
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    final outcome = await state.submitRequest(
      reviewedProfile: _reviewedProfile,
      demoDetails: _demoDetails,
    );
    if (!mounted) return;

    switch (outcome) {
      case SubmitOutcome.success:
        state.draft.clear();
        final theme = Theme.of(context);
        Widget confirmation(BuildContext context) => Theme(
          data: theme,
          child: ChangeNotifierProvider<StudentState>.value(
            value: state,
            child: StudentConfirmationScreen(onGoToTab: widget.onGoToTab),
          ),
        );
        nav.pushReplacement(
          state.isDemo
              ? studentSlideRoute(confirmation)
              : MaterialPageRoute(builder: confirmation),
        );
      case SubmitOutcome.conflict:
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              state.submitError ??
                  'You already have an active clearance request.',
            ),
          ),
        );
        nav.pop();
        widget.onGoToTab(0);
      case SubmitOutcome.failed:
        break; // the error is shown on this screen, the form is kept
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<StudentState>();
    final cs = Theme.of(context).colorScheme;
    final submitting = state.isSubmitting;
    final error = state.submitError;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(8, 8, 20, 8),
              decoration: BoxDecoration(
                color: cs.surface,
                border: Border(bottom: BorderSide(color: cs.outlineVariant)),
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, size: 22),
                    tooltip: 'Back to request form',
                    onPressed: submitting ? null : () => Navigator.pop(context),
                  ),
                  Text(
                    'Review Request',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurface,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: _bar()),
                        const SizedBox(width: 6),
                        Expanded(child: _bar()),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Step 2 of 2 · Please confirm your details.',
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 18),
                    const _SectionTitle('STUDENT DETAILS'),
                    Container(
                      decoration: BoxDecoration(
                        color: cs.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: cs.outlineVariant),
                      ),
                      child: Column(
                        children: [
                          _Row('Student Name', _name),
                          _Row('SAP ID', _sapId),
                          _Row('Registration Number', _registration),
                          _Row("Father's Name", _father),
                          _Row('Program', _program),
                          _Row('Semester', _semester, last: true),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const _SectionTitle('CLEARANCE REASON'),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: cs.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: cs.outlineVariant),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _reason?.label ?? '—',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: cs.onSurface,
                            ),
                          ),
                          GestureDetector(
                            onTap: submitting
                                ? null
                                : () => Navigator.pop(context),
                            child: const Text(
                              'Edit',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (error != null && !submitting) ...[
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
                            Icon(
                              Icons.error_outline,
                              size: 18,
                              color: cs.error,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                error,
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
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: cs.primaryContainer,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: cs.outlineVariant),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline,
                            size: 16,
                            color: cs.onPrimaryContainer,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              "After you submit, each department's status "
                              'will appear on the Clearance Status screen. '
                              'Processing rules are confirmed separately.',
                              style: TextStyle(
                                fontSize: 12,
                                color: cs.onPrimaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              decoration: BoxDecoration(
                color: cs.surface,
                border: Border(top: BorderSide(color: cs.outlineVariant)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: submitting ? null : _confirmAndSubmit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: submitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Confirm and Submit',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                  TextButton(
                    onPressed: submitting ? null : () => Navigator.pop(context),
                    child: const Text(
                      'Edit Information',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bar() => Container(
    height: 4,
    decoration: BoxDecoration(
      color: AppTheme.primary,
      borderRadius: BorderRadius.circular(2),
    ),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.5,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.last = false});
  final String label;
  final String value;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        border: last
            ? null
            : Border(bottom: BorderSide(color: cs.outlineVariant)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
          ),
          Expanded(
            flex: 5,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: cs.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
