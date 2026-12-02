import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../state/student_state.dart';
import '../widgets/student_design.dart';
import '../widgets/student_widgets.dart';
import '../widgets/student_profile_notice.dart';

class StudentDashboardScreen extends StatefulWidget {
  const StudentDashboardScreen({
    super.key,
    required this.onNewRequest,
    required this.onViewStatus,
    required this.onViewHistory,
  });

  final VoidCallback onNewRequest;
  final VoidCallback onViewStatus;
  final VoidCallback onViewHistory;

  @override
  State<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends State<StudentDashboardScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Reload saved results when the app returns to the foreground.
  /// This is a normal GET refresh only. It never triggers a check.
  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycleState) {
    if (lifecycleState == AppLifecycleState.resumed && mounted) {
      context.read<StudentState>().refreshDashboard(quiet: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<StudentState>();
    final cs = Theme.of(context).colorScheme;
    final ready = state.dashboardLoad == LoadState.ready;

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: state.refreshDashboard,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Header(profile: state.profile),
              const StudentProfileNotice(),
              const SizedBox(height: 20),
              _RequestSection(state: state),
              const SizedBox(height: 14),
              if (ready && !state.hasActiveRequest) ...[
                if (state.isDemo)
                  StudentButton(
                    'New Clearance Request',
                    onPressed: widget.onNewRequest,
                  )
                else
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: widget.onNewRequest,
                      icon: const Icon(Icons.note_add_outlined, size: 18),
                      label: const Text('New Clearance Request'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        textStyle: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
              ],
              if (ready && state.isDemo)
                StudentButton(
                  'View Clearance Status',
                  outlined: true,
                  onPressed: widget.onViewStatus,
                )
              else if (ready)
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: widget.onViewStatus,
                    icon: const Icon(Icons.checklist, size: 18),
                    label: const Text('View Clearance Status'),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: cs.surface,
                      foregroundColor: cs.onSurface,
                      side: BorderSide(color: cs.outlineVariant),
                      textStyle: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Clearance History',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurface,
                    ),
                  ),
                  TextButton(
                    onPressed: widget.onViewHistory,
                    child: const Text(
                      'View all',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              if (ready) _HistoryPreview(state: state),
              if (state.isDemo) ...[
                const SizedBox(height: 16),
                Text(
                  'All student data shown is demonstration data, not live university records.',
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.profile});
  final StudentProfile? profile;

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    final first = parts.first[0];
    final last = parts.length > 1 ? parts.last[0] : '';
    return (first + last).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final p = profile;
    return Row(
      children: [
        CircleAvatar(
          radius: 22,
          backgroundColor: AppTheme.primary,
          child: Text(
            p == null ? '?' : _initials(p.name),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Welcome,',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
              Text(
                p?.name ?? 'Student',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: cs.onSurface,
                ),
              ),
              Text(
                p == null
                    ? 'Profile details not available yet'
                    : 'SAP ${p.sapId}',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CardLabel extends StatelessWidget {
  const _CardLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.4,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// Loading / error / request / empty. A failed load is never shown as empty.
class _RequestSection extends StatelessWidget {
  const _RequestSection({required this.state});
  final StudentState state;

  @override
  Widget build(BuildContext context) {
    switch (state.dashboardLoad) {
      case LoadState.loading:
        return const CardBox(
          padding: EdgeInsets.symmetric(vertical: 36, horizontal: 16),
          child: Center(child: CircularProgressIndicator()),
        );
      case LoadState.error:
        return CardBox(
          child: ErrorRetry(
            message:
                state.dashboardError ??
                'Could not load your dashboard. Please try again.',
            onRetry: () => state.refreshDashboard(),
          ),
        );
      case LoadState.ready:
        final r = state.displayRequest;
        if (r == null || (state.isDemo && r.departments.isEmpty)) {
          return _EmptyRequestCard(
            hasClosedRequests: !state.isDemo && state.closedRequestCount > 0,
          );
        }
        final active = state.hasActiveRequest;
        return _RequestCard(
          request: r,
          label: active
              ? 'CURRENT CLEARANCE REQUEST'
              : 'LATEST CLEARANCE REQUEST',
          // Progress is only returned for an active request.
          progress: active ? state.progress : null,
          prototype: state.isDemo,
          actionRequired: state.blockingDepartment != null,
        );
    }
  }
}

class _EmptyRequestCard extends StatelessWidget {
  const _EmptyRequestCard({required this.hasClosedRequests});
  final bool hasClosedRequests;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CardLabel('CURRENT CLEARANCE REQUEST'),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(
                  Icons.hourglass_empty,
                  size: 20,
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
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
                    const SizedBox(height: 2),
                    Text(
                      hasClosedRequests
                          ? 'Your latest request is closed. See your history below.'
                          : 'You have not submitted a clearance request.',
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.request,
    required this.label,
    required this.progress,
    required this.prototype,
    required this.actionRequired,
  });

  final StudentRequestStatus request;
  final String label;
  final StudentProgress? progress;
  final bool prototype;
  final bool actionRequired;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final r = request;
    final badgeColor = prototype && actionRequired
        ? cs.error
        : r.completed
        ? const Color(0xFF16A34A)
        : cs.primary;

    return CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardLabel(label),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.referenceNumber,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Submitted: ${r.submittedOn}',
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              PillBadge(
                label: !prototype
                    ? r.overallStatus
                    : actionRequired
                    ? 'ACTION_REQUIRED'
                    : r.overallStatus.toUpperCase().replaceAll(' ', '_'),
                color: badgeColor,
              ),
            ],
          ),
          if (prototype &&
              progress?.requiredCount != null &&
              progress!.requiredCount > 0) ...[
            const SizedBox(height: 14),
            Text(
              '${progress!.clearedRequiredCount} of ${progress!.requiredCount} areas cleared',
            ),
            const SizedBox(height: 8),
            StudentProgressBar(
              value: progress!.clearedRequiredCount / progress!.requiredCount,
            ),
            const SizedBox(height: 12),
            const Text(
              'Departments are checked in order. A department on hold pauses the ones after it.',
              style: TextStyle(fontSize: 12),
            ),
          ] else if (prototype && r.completed) ...[
            const SizedBox(height: 14),
            const Text('100% · All required departments are cleared.'),
            const SizedBox(height: 8),
            const StudentProgressBar(value: 1),
          ] else if (progress != null) ...[
            const SizedBox(height: 14),
            ProgressSummary(progress: progress!),
          ],
          if (!prototype) ...[
            const SizedBox(height: 16),
            Text(
              'Department progress',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: cs.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            // Exactly what the server returned. No percentage, no locking.
            if (r.departments.isEmpty)
              Text(
                'Department statuses are not available yet.',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              )
            else
              for (final d in r.departments) _DepartmentRow(item: d),
          ],
        ],
      ),
    );
  }
}

class _DepartmentRow extends StatelessWidget {
  const _DepartmentRow({required this.item});
  final DepartmentStatusItem item;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final style = StatusStyle.of(item.status, cs);
    final reason = item.reason;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(style.icon, size: 18, color: style.color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurface,
                  ),
                ),
                if (reason != null) ...[
                  const SizedBox(height: 3),
                  // Plain text only. The reason comes from the backend.
                  Text(
                    reason,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            style.label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: style.color,
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryPreview extends StatelessWidget {
  const _HistoryPreview({required this.state});
  final StudentState state;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final latest = state.latestClosed;
    if (state.closedRequestCount == 0 || latest == null) {
      return CardBox(
        child: Text(
          'No clearance history yet.',
          style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CardBox(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                latest.referenceNumber,
                style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 2),
              Text(
                latest.type,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: cs.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${latest.dateLabel} · ${latest.statusLabel}',
                style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
        if (state.closedRequestCount > 1)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(
              '${state.closedRequestCount} closed requests in total',
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
            ),
          ),
      ],
    );
  }
}
