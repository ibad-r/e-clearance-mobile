import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/student_state.dart';
import '../student_department_copy.dart';
import '../widgets/student_certificate_card.dart';
import '../widgets/student_design.dart';
import '../widgets/student_recheck.dart';
import '../widgets/student_widgets.dart';

class StudentStatusScreen extends StatelessWidget {
  const StudentStatusScreen({
    super.key,
    required this.onViewDetails,
    this.onViewDepartment,
  });

  final VoidCallback onViewDetails;
  final void Function(String requestId, DepartmentStatusItem department)?
  onViewDepartment;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<StudentState>();
    final cs = Theme.of(context).colorScheme;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
            decoration: BoxDecoration(
              color: cs.surface,
              border: Border(bottom: BorderSide(color: cs.outlineVariant)),
            ),
            child: Text(
              'Clearance Status',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: cs.onSurface,
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: state.refreshStatus,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: _content(context, state),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _content(BuildContext context, StudentState state) {
    final cs = Theme.of(context).colorScheme;

    if (state.dashboardLoad == LoadState.loading) {
      return const [
        SizedBox(height: 80),
        Center(child: CircularProgressIndicator()),
      ];
    }
    if (state.dashboardLoad == LoadState.error) {
      return [
        CardBox(
          child: ErrorRetry(
            message:
                state.dashboardError ??
                'Could not load your clearance status. Please try again.',
            onRetry: () => state.refreshDashboard(),
          ),
        ),
      ];
    }

    // The active request, or else the latest closed one (for example a request
    // that the server completed automatically at submit).
    final displayed = state.displayRequest;
    final request = state.isDemo && displayed?.departments.isEmpty == true
        ? null
        : displayed;
    final progress = state.hasActiveRequest ? state.progress : null;
    final blocker = state.blockingDepartment;
    final departments = request?.departments ?? const <DepartmentStatusItem>[];
    final sequential =
        state.isDemo ||
        departments.any((item) => item.status == DepartmentStatus.waiting);

    return [
      _RequestSummary(
        request: request,
        progress: progress,
        hasClosedRequests: state.closedRequestCount > 0,
        blocker: state.isDemo ? blocker : null,
        prototype: true,
      ),
      const SizedBox(height: 14),
      if (sequential && blocker != null)
        InfoBanner(
          icon: Icons.error_outline,
          child: Text(
            'Action required: ${blocker.name}. ${blocker.reason ?? ''}. '
            'The next departments will be checked after this issue is resolved and verified.',
          ),
        ),
      if (state.statusRefreshError case final message?)
        CardBox(
          child: ErrorRetry(message: message, onRetry: state.refreshStatus),
        ),
      const SizedBox(height: 20),
      Text(
        sequential ? 'Departments, in order' : 'Departments',
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: cs.onSurface,
        ),
      ),
      const SizedBox(height: 10),
      if (request != null)
        for (final (index, item) in departments.indexed) ...[
          _DepartmentCard(
            item: item,
            step: index + 1,
            total: departments.length,
            isBlocking: identical(blocker, item),
            prototype: state.isDemo,
            onTap: onViewDepartment == null
                ? onViewDetails
                : () => onViewDepartment!(request.requestId, item),
          ),
          if (state.canRecheck && identical(blocker, item)) ...[
            const StudentRecheckCard(),
            const SizedBox(height: 12),
          ],
        ],
      if (state.canRecheck && blocker == null) const StudentRecheckCard(),
      const SizedBox(height: 6),
      if (!state.isDemo && request?.completed == true) ...[
        StudentCertificateCard(requestId: request!.requestId),
        const SizedBox(height: 12),
        const _PostClearanceNotesBanner(),
        const SizedBox(height: 12),
      ],
      if (state.isDemo && request?.completed == true) ...[
        if (state.certificateAvailable)
          CardBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionTitle('Certificate available'),
                const Text('Confirmed by the clearance system.'),
                const SizedBox(height: 12),
                StudentButton(
                  'View Certificate',
                  outlined: true,
                  icon: Icons.workspace_premium_outlined,
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Clearance Certificate'),
                      content: Text(
                        'Demo certificate · ${request!.referenceNumber}\n'
                        'Clearance completed for ${state.profile?.name ?? 'Student'}.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          StudentDemoNote(
            'PROTOTYPE ONLY · DEMO DATA',
            action: 'Simulate: system confirms certificate is available',
            onPressed: state.isConfirmingCertificate
                ? null
                : state.confirmCertificate,
          ),
        if (state.recheckError case final error?) Text(error),
        const SizedBox(height: 12),
      ],
      if (state.isDemo)
        InfoBanner(
          icon: Icons.school_outlined,
          child: RichText(
            text: TextSpan(
              style: TextStyle(
                fontSize: 12.5,
                color: cs.onPrimaryContainer,
                height: 1.35,
              ),
              children: const [
                TextSpan(
                  text: 'Next step after clearance: ',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(
                  text:
                      'once you are cleared by all required '
                      'areas, take your cleared certificate to the '
                      'Examination Department. It verifies the '
                      'certificate and issues your final '
                      'transcript. This is not a clearance stage.',
                ),
              ],
            ),
          ),
        ),
      const SizedBox(height: 14),
      if (request != null || state.latestClosed != null)
        SizedBox(
          width: double.infinity,
          height: 46,
          child: OutlinedButton(
            onPressed: onViewDetails,
            style: OutlinedButton.styleFrom(
              backgroundColor: cs.surface,
              foregroundColor: cs.onSurface,
              side: BorderSide(color: cs.outlineVariant),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'View Request Details',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ),
    ];
  }
}

class _RequestSummary extends StatelessWidget {
  const _RequestSummary({
    required this.request,
    required this.progress,
    required this.hasClosedRequests,
    required this.prototype,
    this.blocker,
  });

  final StudentRequestStatus? request;
  final StudentProgress? progress;
  final bool hasClosedRequests;
  final bool prototype;
  final DepartmentStatusItem? blocker;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final r = request;
    if (r == null) {
      return CardBox(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'No active request',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: cs.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              hasClosedRequests
                  ? 'Your latest request is closed. '
                        'See your history on the dashboard.'
                  : 'Department statuses appear here after a clearance '
                        'request has been submitted.',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
          ],
        ),
      );
    }

    final badgeColor = blocker != null
        ? cs.error
        : r.completed
        ? const Color(0xFF16A34A)
        : cs.primary;
    final fraction = r.completed
        ? 1.0
        : (progress?.clearedRequiredCount ?? 0) /
              (progress?.requiredCount ?? 1);

    return CardBox(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  r.referenceNumber,
                  style: TextStyle(
                    fontSize: 12,
                    fontFamily: 'monospace',
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
              PillBadge(
                label: blocker != null
                    ? 'ACTION_REQUIRED'
                    : prototype
                    ? r.overallStatus.toUpperCase().replaceAll(' ', '_')
                    : r.overallStatus,
                color: badgeColor,
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (prototype && r.reasonLabel != null) ...[
            Text(
              'Clearance reason',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
            Text(
              r.reasonLabel!,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
          ],
          Text(
            'Submitted ${r.submittedOn}',
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
          if (prototype &&
              (r.completed || (progress?.requiredCount ?? 0) > 0)) ...[
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Overall progress'),
                Text('${(fraction * 100).round()}%'),
              ],
            ),
            const SizedBox(height: 8),
            StudentProgressBar(value: fraction),
            if (r.completed) ...[
              const SizedBox(height: 12),
              const Text('All required departments are cleared.'),
            ],
          ] else if (progress != null) ...[
            const SizedBox(height: 14),
            ProgressSummary(progress: progress!),
          ],
        ],
      ),
    );
  }
}

class _DepartmentCard extends StatelessWidget {
  const _DepartmentCard({
    required this.item,
    required this.onTap,
    required this.step,
    required this.total,
    required this.isBlocking,
    required this.prototype,
  });

  final DepartmentStatusItem item;
  final VoidCallback onTap;
  final int step;
  final int total;
  final bool isBlocking;
  final bool prototype;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final i = item;
    final reason = i.reason;

    final String caption;
    if (i.status == DepartmentStatus.waiting) {
      caption =
          reason ??
          'Waiting for the previous department. This area has not been checked yet.';
    } else if (i.status == DepartmentStatus.undetermined) {
      caption = 'Whether this department applies has not been decided yet.';
    } else {
      caption = i.updateText ?? 'No update yet';
    }

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isBlocking ? cs.error : cs.outlineVariant),
          boxShadow: isBlocking
              ? [
                  BoxShadow(
                    color: cs.error.withValues(alpha: .2),
                    spreadRadius: 2,
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Step $step of $total',
              style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 6),
            if (isBlocking) ...[
              Text(
                'CURRENT BLOCKING DEPARTMENT',
                style: TextStyle(
                  color: cs.error,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    i.name,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurface,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right, size: 20, color: cs.onSurfaceVariant),
              ],
            ),
            const SizedBox(height: 8),
            StatusBadge(status: i.status, prototype: prototype),
            const SizedBox(height: 8),
            Text(
              caption,
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
            if (reason != null && i.status != DepartmentStatus.waiting) ...[
              const SizedBox(height: 4),
              // Plain text only. The reason comes from the backend.
              Text(reason, style: TextStyle(fontSize: 12, color: cs.onSurface)),
            ] else if (i.status == DepartmentStatus.cleared) ...[
              const SizedBox(height: 4),
              Text(
                studentDepartmentClearedMessage(code: i.code, name: i.name),
                style: TextStyle(fontSize: 12, color: cs.onSurface),
              ),
            ] else if (i.status == DepartmentStatus.notRequired) ...[
              const SizedBox(height: 4),
              Text(
                studentDepartmentNotRequiredMessage(code: i.code, name: i.name),
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
            ],
            if (i.code == 'LABORATORY') ...[
              const SizedBox(height: 4),
              Text(
                'Conditional · If Required',
                style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PostClearanceNotesBanner extends StatelessWidget {
  const _PostClearanceNotesBanner();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InfoBanner(
      icon: Icons.info_outline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Post-clearance instructions',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: cs.onPrimaryContainer,
            ),
          ),
          const SizedBox(height: 4),
          for (final (index, note) in studentPostClearanceNotes.indexed)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '${index + 1}. $note',
                style: TextStyle(
                  fontSize: 12.5,
                  color: cs.onPrimaryContainer,
                  height: 1.35,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
