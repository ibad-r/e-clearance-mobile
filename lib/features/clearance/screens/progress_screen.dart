import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_state.dart';
import '../../../core/date_format.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/routes.dart';
import '../../../core/theme/employee_design.dart';
import '../../../core/widgets/app_bottom_nav.dart';
import '../../../core/widgets/step_status_badge.dart';
import '../../../models/clearance_request.dart';
import '../employee_department_copy.dart';
import 'department_issue_screen.dart';

String _caseStatusLabel(String status) {
  switch (status) {
    case 'IN_PROGRESS':
      return 'In Progress';
    case 'PENDING_SUBMISSION':
      return 'Pending Submission';
    case 'ACTION_REQUIRED':
      return 'Action Required';
    case 'AWAITING_APPROVAL':
      return 'Awaiting Approval';
    case 'RETURNED_FOR_CORRECTION':
      return 'Returned for Correction';
    case 'COMPLETED':
      return 'Completed';
    case 'CANCELLED':
      return 'Cancelled';
    default:
      return 'Pending';
  }
}

String _approvalStatusLabel(String status) {
  switch (status) {
    case 'WAITING':
      return 'Waiting';
    case 'PENDING':
      return 'Pending';
    case 'APPROVED':
      return 'Approved';
    case 'RETURNED':
      return 'Returned';
    case 'SKIPPED':
      return 'Skipped';
    default:
      return status.isEmpty ? '—' : status;
  }
}

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen>
    with WidgetsBindingObserver {
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        ModalRoute.of(context)?.isCurrent == true) {
      _load();
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    final state = context.read<AppState>();
    setState(() {
      _loading = true;
      _error = null;
    });
    String? error;
    try {
      await state.refreshActiveCase();
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Could not load your clearance status. Please try again.';
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = error;
    });
  }

  Color _segmentColor(EmployeePalette p, ClearanceRequest r, DepartmentStep s) {
    if (s.status == StepStatus.cleared) return p.ok;
    if (s.status == StepStatus.notApplicable) {
      return p.lock.withValues(alpha: 0.6);
    }
    if (identical(s, r.currentStep)) {
      return s.status == StepStatus.outstanding ? p.bad : p.primary;
    }
    return p.line;
  }

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    final request = context.watch<AppState>().activeRequest;

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        title: Text(
          'Clearance Progress',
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
      body: _body(p, request),
      bottomNavigationBar: const AppBottomNav(currentIndex: 1),
    );
  }

  Widget _body(EmployeePalette p, ClearanceRequest? request) {
    if (request == null) {
      if (_loading) {
        return const Center(child: CircularProgressIndicator());
      }
      if (_error != null) {
        return _ErrorView(message: _error!, onRetry: _load);
      }
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 56, 24, 24),
        child: Column(
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: p.lockSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.checklist_rounded, size: 36, color: p.lock),
            ),
            const SizedBox(height: 20),
            Text(
              'No active clearance request',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: p.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Start a clearance request to see your 14 clearance areas here.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: p.sub),
            ),
            const SizedBox(height: 24),
            EmployeeButton(
              label: 'Start Clearance',
              onPressed: () =>
                  Navigator.pushNamed(context, AppRoutes.newClearance),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(onRefresh: _load, child: _content(p, request));
  }

  Widget _content(EmployeePalette p, ClearanceRequest request) {
    final steps = request.steps;
    final stageCount = steps.length;
    final total = request.stageCount;
    final percent = (request.progress * 100).round();

    final current = request.currentStep;
    final stageNo = current == null ? stageCount : steps.indexOf(current) + 1;
    final isOutstanding = current?.status == StepStatus.outstanding;

    String whereAmI;
    if (request.isCompleted) {
      whereAmI = 'Clearance complete';
    } else if (stageCount == 0) {
      whereAmI = 'No stages available yet';
    } else if (current == null) {
      whereAmI = 'Waiting for completion confirmation';
    } else {
      whereAmI = 'Stage $stageNo of $total · ${current.department}';
    }

    String checkingNow;
    if (current == null) {
      checkingNow = 'Nothing pending';
    } else if (current.status == StepStatus.processing) {
      checkingNow = current.department;
    } else if (isOutstanding) {
      checkingNow = 'Paused at ${current.department}';
    } else {
      checkingNow = 'Not started yet';
    }

    final evaluatedText =
        '${request.clearedCount} cleared · ${request.notApplicableCount} not applicable';

    return EmployeeRiseIn(
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        children: [
          if (_loading) ...[
            const LinearProgressIndicator(minHeight: 2),
            const SizedBox(height: 10),
          ],
          if (_error != null) ...[
            EmployeeCallout(
              tone: CalloutTone.bad,
              child: Row(
                children: [
                  Expanded(child: Text(_error!)),
                  TextButton(onPressed: _load, child: const Text('Retry')),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          // Summary card
          EmployeeCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        request.id,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: kMonoFont,
                          fontSize: 13,
                          color: p.sub,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    StepStatusBadge(
                      request.overallStatus,
                      labelOverride: _caseStatusLabel(
                        request.status == 'COMPLETED' && !request.isCompleted
                            ? 'IN_PROGRESS'
                            : request.status,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '$percent%',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        height: 1,
                        color: p.ink,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          'Overall progress · ${request.evaluatedCount} of $total',
                          textAlign: TextAlign.end,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: p.sub,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(
                      begin: 0,
                      end: request.progress.clamp(0.0, 1.0),
                    ),
                    duration: const Duration(milliseconds: 450),
                    curve: Curves.easeOutCubic,
                    builder: (_, value, __) => LinearProgressIndicator(
                      value: value,
                      minHeight: 10,
                      backgroundColor: p.line,
                      color: request.isCompleted ? p.ok : p.primary,
                    ),
                  ),
                ),
                if (stageCount > 0) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (var i = 0; i < stageCount; i++) ...[
                        if (i > 0) const SizedBox(width: 3),
                        Expanded(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            height: 6,
                            decoration: BoxDecoration(
                              color: _segmentColor(p, request, steps[i]),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                Divider(height: 1, color: p.line),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _Info('Where am I?', whereAmI)),
                    const SizedBox(width: 12),
                    Expanded(child: _Info('Evaluated stages', evaluatedText)),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _Info('Checking now', checkingNow)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _Info(
                        'Blocking you',
                        isOutstanding
                            ? (request.openIssueFor(current!)?.reason ??
                                  current.note ??
                                  'Outstanding issue')
                            : 'Nothing',
                        valueColor: isOutstanding ? p.bad : null,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (request.isCompleted) ...[
            EmployeeCallout(
              tone: CalloutTone.ok,
              icon: Icons.check_circle_outline,
              child: Text(
                'Clearance completed. All $total areas are cleared or not applicable.',
              ),
            ),
            const SizedBox(height: 12),
            EmployeeButton(
              label: 'View Completion',
              onPressed: () =>
                  Navigator.pushNamed(context, AppRoutes.completion),
            ),
          ] else if (isOutstanding) ...[
            EmployeeCallout(
              tone: CalloutTone.bad,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: 'Workflow paused at ${current!.department}. ',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    TextSpan(
                      text:
                          '${request.openIssueFor(current)?.reason ?? current.note ?? 'Action required.'} '
                          'Later areas stay waiting until this is resolved and rechecked.',
                    ),
                  ],
                ),
              ),
            ),
          ] else ...[
            const EmployeeCallout(
              tone: CalloutTone.info,
              icon: Icons.checklist_rounded,
              child: Text(
                'Areas are checked one at a time in backend order. Cleared and not applicable areas continue automatically.',
              ),
            ),
          ],
          const SizedBox(height: 14),
          EmployeeInfoRowsCard(
            rows: [
              (
                'Last Working Day',
                Text(
                  formatLongDate(request.lastWorkingDay),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
                  ),
                ),
              ),
              (
                'Reason for Leaving',
                Text(
                  request.reason,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
                  ),
                ),
              ),
              if (request.remarks.trim().isNotEmpty)
                (
                  'Remarks',
                  Text(
                    request.remarks,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: p.ink,
                    ),
                  ),
                ),
              if (request.submittedAt != null)
                (
                  'Submitted',
                  Text(
                    formatDateTime(request.submittedAt!),
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: p.ink,
                    ),
                  ),
                ),
            ],
          ),
          const EmployeeSectionTitle('Clearance areas'),
          if (stageCount == 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'No stages have been created for this request yet.',
                style: TextStyle(fontSize: 13, color: p.sub),
              ),
            ),
          for (var i = 0; i < stageCount; i++)
            _TimelineTile(
              index: i + 1,
              step: steps[i],
              isLast: i == stageCount - 1,
              isCurrentOutstanding:
                  identical(current, steps[i]) && isOutstanding,
              onTap: () => _openDepartment(request, steps[i]),
              waitingFor: i == 0
                  ? 'Waiting to start'
                  : 'Waiting for ${steps[i - 1].department}',
            ),
          if (request.approvals.isNotEmpty) ...[
            const EmployeeSectionTitle('Approvals'),
            EmployeeInfoRowsCard(
              rows: [
                for (final a in request.approvals)
                  (
                    a.positionTitle,
                    Text(
                      _approvalStatusLabel(a.status),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: p.ink,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: () =>
                  Navigator.pushNamed(context, AppRoutes.employeeHistory),
              child: Text(
                'View Clearance History',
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
    );
  }

  Future<void> _openDepartment(
    ClearanceRequest request,
    DepartmentStep step,
  ) async {
    await Navigator.of(context).push<void>(
      employeeSlideRoute(
        (_) => DepartmentIssueScreen(caseId: request.caseId, step: step),
      ),
    );
    if (mounted) await _load();
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_outlined, size: 40, color: p.sub),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: p.ink),
            ),
            const SizedBox(height: 16),
            EmployeeButton(
              label: 'Retry',
              fullWidth: false,
              height: 44,
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info(this.label, this.value, {this.valueColor});

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 12, color: p.sub)),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: valueColor ?? p.ink,
          ),
        ),
      ],
    );
  }
}

class _TimelineTile extends StatelessWidget {
  const _TimelineTile({
    required this.index,
    required this.step,
    required this.isLast,
    required this.waitingFor,
    required this.isCurrentOutstanding,
    required this.onTap,
  });

  final int index;
  final DepartmentStep step;
  final bool isLast;
  final String waitingFor;
  final bool isCurrentOutstanding;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    final locked = step.status == StepStatus.locked;
    final outstanding = step.status == StepStatus.outstanding;
    final cleared = step.status == StepStatus.cleared;
    final processing = step.status == StepStatus.processing;

    final (dotBg, dotFg) = switch (step.status) {
      StepStatus.cleared => (p.ok, Colors.white),
      StepStatus.notApplicable => (p.lockSoft, p.lock),
      StepStatus.processing => (p.primary, p.primaryInk),
      StepStatus.outstanding => (p.bad, Colors.white),
      StepStatus.locked => (p.lockSoft, p.lock),
    };

    String subtitle;
    if (outstanding) {
      subtitle = step.note ?? 'Action required';
    } else if (locked) {
      subtitle = waitingFor;
    } else if (processing) {
      subtitle = 'Checking records automatically…';
    } else if (step.status == StepStatus.notApplicable) {
      subtitle = step.note ?? 'Not applicable';
    } else {
      subtitle = step.note ?? employeeDepartmentClearedMessage(step.department);
    }

    Widget nodeCircle = Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: dotBg,
        shape: BoxShape.circle,
        border: (locked || step.status == StepStatus.notApplicable)
            ? Border.all(color: p.line)
            : null,
      ),
      alignment: Alignment.center,
      child: cleared
          ? Icon(Icons.check, size: 18, color: dotFg)
          : outstanding
          ? Text(
              '!',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: dotFg,
              ),
            )
          : Text(
              '$index',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: dotFg,
              ),
            ),
    );
    if (processing) {
      nodeCircle = EmployeePulsingNode(color: p.primary, child: nodeCircle);
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              nodeCircle,
              if (!isLast)
                Expanded(
                  child: Container(width: 2, color: cleared ? p.ok : p.line),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Material(
                color: locked ? p.lockSoft.withValues(alpha: 0.6) : p.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: outstanding
                        ? p.bad.withValues(alpha: 0.5)
                        : processing
                        ? p.primary.withValues(alpha: 0.5)
                        : p.line,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsets.all(15),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                step.department,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: locked ? p.lock : p.ink,
                                ),
                              ),
                            ),
                            Icon(Icons.chevron_right, size: 20, color: p.sub),
                          ],
                        ),
                        const SizedBox(height: 8),
                        StepStatusBadge(step.status),
                        const SizedBox(height: 8),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.35,
                            color: p.sub,
                          ),
                        ),
                        if (isCurrentOutstanding) ...[
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: p.bad,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: onTap,
                            iconAlignment: IconAlignment.end,
                            icon: const Icon(Icons.arrow_forward, size: 15),
                            label: const Text(
                              'View Issue',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
