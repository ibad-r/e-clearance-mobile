import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/student_state.dart';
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
  final ValueChanged<DepartmentStatusItem>? onViewDepartment;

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
              onRefresh: state.refreshDashboard,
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
    final sequential =
        state.isDemo ||
        request?.departments.any(
              (item) => item.status == DepartmentStatus.waiting,
            ) ==
            true;

    return [
      _RequestSummary(
        request: request,
        progress: progress,
        hasClosedRequests: state.closedRequestCount > 0,
        blocker: state.isDemo ? blocker : null,
        prototype: state.isDemo,
      ),
      const SizedBox(height: 14),
      if (sequential && blocker != null)
        InfoBanner(
          icon: Icons.error_outline,
          child: Text(
            'Action required: ${blocker.name}. ${blocker.reason ?? ''}. '
            'The next departments will be checked after this issue is resolved and verified.',
          ),
        )
      else if (!sequential)
        InfoBanner(
          icon: Icons.info_outline,
          child: Text(
            'Each department is shown independently. '
            'No processing order is assumed.',
            style: TextStyle(fontSize: 12.5, color: cs.onPrimaryContainer),
          ),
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
      if (request != null || !state.isDemo)
        for (final (index, area) in kClearanceAreas.indexed) ...[
          _DepartmentCard(
            area: area,
            item: findDepartment(
              request?.departments,
              area.name,
              code: area.code,
            ),
            step: sequential ? index + 1 : null,
            isBlocking: blocker?.code != null && blocker?.code == area.code,
            prototype: state.isDemo,
            onTap: (item) {
              if (item != null && state.isDemo && onViewDepartment != null) {
                onViewDepartment!(item);
              } else {
                onViewDetails();
              }
            },
          ),
          if (state.canRecheck && blocker?.code == area.code) ...[
            const StudentRecheckCard(),
            const SizedBox(height: 12),
          ],
        ],
      const SizedBox(height: 6),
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
    required this.area,
    required this.item,
    required this.onTap,
    required this.step,
    required this.isBlocking,
    required this.prototype,
  });

  final ClearanceArea area;
  final DepartmentStatusItem? item;
  final ValueChanged<DepartmentStatusItem?> onTap;
  final int? step;
  final bool isBlocking;
  final bool prototype;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final i = item;
    final reason = i?.reason;

    final String caption;
    if (i == null) {
      caption = 'No data from the server yet';
    } else if (i.status == DepartmentStatus.waiting) {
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
      onTap: () => onTap(item),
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
            if (step != null) ...[
              Text(
                'Step $step of ${kClearanceAreas.length}',
                style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 6),
            ],
            if (isBlocking && step != null) ...[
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
                    area.name,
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
            StatusBadge(status: i?.status, prototype: prototype),
            const SizedBox(height: 8),
            Text(
              caption,
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
            if (reason != null && i?.status != DepartmentStatus.waiting) ...[
              const SizedBox(height: 4),
              // Plain text only. The reason comes from the backend.
              Text(reason, style: TextStyle(fontSize: 12, color: cs.onSurface)),
            ],
            if (area.note != null) ...[
              const SizedBox(height: 4),
              Text(
                prototype ? 'Conditional · If Required' : area.note!,
                style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
