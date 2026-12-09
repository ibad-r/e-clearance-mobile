import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/student_demo_repository.dart';
import '../state/student_state.dart';
import '../student_department_copy.dart';
import '../widgets/student_design.dart';
import '../widgets/student_recheck.dart';
import '../widgets/student_widgets.dart';

class StudentDepartmentScreen extends StatefulWidget {
  const StudentDepartmentScreen({
    super.key,
    required this.requestId,
    required this.department,
  });

  final String requestId;
  final DepartmentStatusItem department;

  @override
  State<StudentDepartmentScreen> createState() =>
      _StudentDepartmentScreenState();
}

class _StudentDepartmentScreenState extends State<StudentDepartmentScreen> {
  bool _fileSelected = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !context.read<StudentState>().isDemo) _refresh();
    });
  }

  Future<void> _refresh() {
    final state = context.read<StudentState>();
    return state.isDemo
        ? state.refreshDashboard(quiet: true)
        : state.loadDetail(widget.requestId);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<StudentState>();
    final initial = widget.department;
    final liveDetail = state.detailRequestId == widget.requestId
        ? state.detail
        : null;
    final items = state.isDemo
        ? state.displayRequest?.departments
        : liveDetail?.departments;
    final savedDepartment = findDepartment(
      items,
      initial.name,
      code: initial.code,
    );
    final department = savedDepartment ?? initial;
    final hasDemoIssue =
        state.canSubmitEvidence &&
        department.code == StudentDemoRepository.feeDepartment;
    final showRecheck =
        state.canRecheck &&
        state.currentRequest?.requestId == widget.requestId &&
        department.status == DepartmentStatus.actionRequired;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          department.name,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        leading: const BackButton(),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              if (!state.isDemo && savedDepartment == null)
                CardBox(
                  child:
                      state.detailLoad == LoadState.loading ||
                          state.detailRequestId != widget.requestId
                      ? const Center(child: CircularProgressIndicator())
                      : ErrorRetry(
                          message:
                              state.detailError ??
                              'This department was not returned with the request.',
                          onRetry: _refresh,
                        ),
                )
              else
                CardBox(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionTitle('Current status'),
                      StatusBadge(
                        status: department.status,
                        prototype: state.isDemo,
                      ),
                      if (department.updateText case final updated?) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Last ${updated[0].toLowerCase()}${updated.substring(1)}',
                        ),
                      ],
                      if (!hasDemoIssue && department.reason != null) ...[
                        const SizedBox(height: 8),
                        Text(department.reason!),
                      ],
                      if (department.status == DepartmentStatus.cleared &&
                          department.reason == null) ...[
                        const SizedBox(height: 8),
                        Text(
                          studentDepartmentClearedMessage(
                            code: department.code,
                            name: department.name,
                          ),
                        ),
                      ],
                      if (department.status == DepartmentStatus.notRequired &&
                          department.reason == null) ...[
                        const SizedBox(height: 8),
                        Text(
                          studentDepartmentNotRequiredMessage(
                            code: department.code,
                            name: department.name,
                          ),
                        ),
                      ],
                      if (department.status == DepartmentStatus.waiting &&
                          department.reason == null)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Text(
                            'Waiting for the previous department. This area has not been checked yet.',
                          ),
                        ),
                    ],
                  ),
                ),
              if (!state.isDemo &&
                  savedDepartment != null &&
                  state.detailError != null) ...[
                const SizedBox(height: 16),
                CardBox(
                  child: ErrorRetry(
                    message: state.detailError!,
                    onRetry: _refresh,
                  ),
                ),
              ],
              if (hasDemoIssue) ...[
                const SizedBox(height: 16),
                const _FeeIssue(),
                const SizedBox(height: 16),
                _evidence(context, state),
              ],
              if (showRecheck && (state.isDemo || savedDepartment != null)) ...[
                const SizedBox(height: 16),
                const StudentRecheckCard(hideAcceptedControls: true),
              ],
              const SizedBox(height: 16),
              StudentButton(
                'Back to Status',
                outlined: true,
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _evidence(BuildContext context, StudentState state) {
    final evidence = state.evidence;
    final status = evidence?.status;
    final editable = status == null || status == StudentEvidenceStatus.rejected;
    final enabled = !state.isUpdatingEvidence && !state.isRechecking;
    final colors = Theme.of(context).colorScheme;
    final label = _fileSelected
        ? 'File selected'
        : switch (status) {
            null => 'No evidence',
            StudentEvidenceStatus.submitted => 'Submitted',
            StudentEvidenceStatus.accepted => 'Accepted',
            StudentEvidenceStatus.rejected => 'Rejected',
          };
    final badgeColor = switch (status) {
      StudentEvidenceStatus.accepted => const Color(0xff15803d),
      StudentEvidenceStatus.rejected => colors.error,
      _ => colors.onSurfaceVariant,
    };
    return CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'Upload evidence',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              PillBadge(label: label, color: badgeColor),
            ],
          ),
          const SizedBox(height: 8),
          const Text('Payment receipt / challan screenshot'),
          const SizedBox(height: 12),
          if (_fileSelected || (evidence != null && !editable))
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.description_outlined),
              title: const Text(StudentEvidence.fileName),
              subtitle: Text(
                _fileSelected
                    ? '${StudentEvidence.fileSize} · ready to submit'
                    : 'Sent 14 Oct 2026',
              ),
              trailing: _fileSelected
                  ? IconButton(
                      tooltip: 'Remove file',
                      onPressed: enabled
                          ? () => setState(() => _fileSelected = false)
                          : null,
                      icon: const Icon(Icons.close),
                    )
                  : null,
            )
          else if (editable)
            OutlinedButton(
              onPressed: enabled
                  ? () => setState(() => _fileSelected = true)
                  : null,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 100),
                backgroundColor: colors.surface,
                side: BorderSide(color: colors.outlineVariant, width: 2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.cloud_upload_outlined),
                  SizedBox(height: 6),
                  Text('Choose file'),
                  Text(
                    'JPG, PNG or PDF · demo picker, no real upload',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          if (status == StudentEvidenceStatus.submitted) ...[
            const Text(
              'Evidence submitted and awaiting department review. Your status is not cleared yet.',
            ),
            const SizedBox(height: 12),
            for (final (outcome, action) in const [
              (
                StudentEvidenceStatus.accepted,
                'Simulate: department accepts evidence',
              ),
              (
                StudentEvidenceStatus.rejected,
                'Simulate: department rejects evidence',
              ),
            ]) ...[
              StudentDemoNote(
                'PROTOTYPE ONLY · DEMO DATA',
                action: action,
                onPressed: enabled ? () => state.updateEvidence(outcome) : null,
              ),
              const SizedBox(height: 8),
            ],
          ] else if (status == StudentEvidenceStatus.accepted)
            const InfoBanner(
              icon: Icons.check_circle_outline,
              child: Text(
                'Evidence accepted by the department. The department shows as cleared only after a successful recheck.',
              ),
            )
          else if (status == StudentEvidenceStatus.rejected)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text(
                'The department rejected this evidence. Upload a clearer payment receipt and try again.',
              ),
            ),
          if (state.evidenceError case final error?) ...[
            const SizedBox(height: 10),
            Text(error, style: TextStyle(color: colors.error)),
          ],
          if (editable) ...[
            const SizedBox(height: 12),
            StudentButton(
              state.isUpdatingEvidence
                  ? 'Submitting evidence…'
                  : 'Submit Evidence',
              loading: state.isUpdatingEvidence,
              onPressed: _fileSelected && enabled
                  ? () async {
                      await state.updateEvidence(
                        StudentEvidenceStatus.submitted,
                      );
                      if (mounted &&
                          state.evidence?.status ==
                              StudentEvidenceStatus.submitted) {
                        setState(() => _fileSelected = false);
                      }
                    }
                  : null,
            ),
          ],
        ],
      ),
    );
  }
}

class _FeeIssue extends StatelessWidget {
  const _FeeIssue();

  @override
  Widget build(BuildContext context) => CardBox(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('Issue'),
        const Text('Outstanding amount'),
        Text(
          StudentDemoRepository.feeAmount,
          style: TextStyle(
            fontSize: 22,
            color: Theme.of(context).colorScheme.error,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Outstanding dues: ${StudentDemoRepository.feeAmount}. Remaining semester charges are unpaid on your account.',
        ),
        const SizedBox(height: 6),
        const Text(
          'Message provided by the Fee & Dues system (demo data).',
          style: TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 16),
        const SectionTitle('How to resolve'),
        const Text(
          '1. Pay ${StudentDemoRepository.feeAmount} using your fee challan or the university bank channel.',
        ),
        const SizedBox(height: 6),
        const Text(
          '2. Upload a clear photo or screenshot of the payment receipt below.',
        ),
        const SizedBox(height: 6),
        const Text('3. Tap Recheck Clearance to check for updates.'),
      ],
    ),
  );
}
