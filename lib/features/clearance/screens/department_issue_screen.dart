import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_state.dart';
import '../../../core/date_format.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/employee_design.dart';
import '../../../core/widgets/step_status_badge.dart';
import '../../../models/clearance_request.dart';
import '../employee_department_copy.dart';

/// Reusable Employee Department Details screen for all 14 clearance areas.
///
/// Strict business rule: NO employee evidence upload, file picker, or evidence
/// reference submission. When a stage is `ACTION_REQUIRED`, the employee
/// resolves the issue with the department and taps **Recheck Clearance**, which
/// calls `POST /api/v1/employee/cases/{caseId}/recheck` and renders only the
/// server-returned result.
class DepartmentIssueScreen extends StatefulWidget {
  const DepartmentIssueScreen({
    super.key,
    required this.caseId,
    required this.step,
  });

  final String caseId;
  final DepartmentStep step;

  @override
  State<DepartmentIssueScreen> createState() => _DepartmentIssueScreenState();
}

class _DepartmentIssueScreenState extends State<DepartmentIssueScreen> {
  bool _loading = false;
  bool _rechecking = false;
  String? _error;
  String? _recheckMessage;
  CalloutTone _recheckTone = CalloutTone.info;

  Future<void> _refresh() async {
    final state = context.read<AppState>();
    if (_loading ||
        _rechecking ||
        state.activeRequest?.caseId != widget.caseId) {
      return;
    }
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
      error = 'Could not refresh status. Please try again.';
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = error;
        });
      }
    }
  }

  Future<void> _recheck(ClearanceRequest request, DepartmentStep step) async {
    if (_rechecking || _loading) return;

    final deptId = request.recheckDepartmentIdFor(step);
    if (deptId == null) {
      setState(() {
        _error =
            'Recheck is unavailable for this case because the server did not return a department identifier.';
        _recheckMessage = null;
      });
      return;
    }

    setState(() {
      _rechecking = true;
      _error = null;
      _recheckMessage = null;
    });

    try {
      final updated = await context.read<AppState>().recheckClearance(
        caseId: request.caseId,
        departmentId: deptId,
      );
      if (!mounted) return;
      final refreshedStep = updated.steps
          .where((s) => s.stepOrder == step.stepOrder)
          .firstOrNull;
      final next = updated.currentStep;

      if (refreshedStep?.status == StepStatus.cleared) {
        setState(() {
          _recheckTone = CalloutTone.ok;
          _recheckMessage = updated.isCompleted
              ? '${step.department} is cleared and your entire clearance is now completed.'
              : next != null
              ? '${step.department} is cleared. Clearance has moved to ${next.department}.'
              : '${step.department} is now cleared.';
        });
      } else if (refreshedStep?.status == StepStatus.notApplicable) {
        setState(() {
          _recheckTone = CalloutTone.info;
          _recheckMessage =
              '${step.department} is marked not applicable by the server.';
        });
      } else if (refreshedStep?.status == StepStatus.outstanding) {
        final latestReason =
            updated.openIssueFor(refreshedStep!)?.reason ??
            refreshedStep.note ??
            'The department still reports an outstanding requirement.';
        setState(() {
          _recheckTone = CalloutTone.bad;
          _recheckMessage =
              'Recheck completed: still requires action. $latestReason';
        });
      } else {
        setState(() {
          _recheckTone = CalloutTone.info;
          _recheckMessage = 'Clearance status updated from the server.';
        });
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isStageChanged) {
        setState(() {
          _recheckTone = CalloutTone.warn;
          _recheckMessage =
              'The active clearance stage changed on the server. Your case has been refreshed.';
        });
      } else {
        setState(() => _error = e.message);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not recheck clearance. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _rechecking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    final request = context.watch<AppState>().activeRequest;
    final step = request?.caseId == widget.caseId
        ? request!.steps
              .where((s) => s.stepOrder == widget.step.stepOrder)
              .firstOrNull
        : null;
    final issue = step == null ? null : request?.openIssueFor(step);
    final total = request?.stageCount ?? 14;
    final index = step != null && request != null
        ? request.steps.indexOf(step) + 1
        : widget.step.stepOrder;
    final prevDepartment = (step != null && request != null && index > 1)
        ? request.steps[index - 2].department
        : null;
    final isCurrentOutstanding =
        step != null &&
        request != null &&
        step.status == StepStatus.outstanding &&
        identical(request.currentStep, step);

    final (heroBg, heroBorder) = switch (step?.status) {
      StepStatus.cleared => (p.okSoft, p.ok.withValues(alpha: 0.3)),
      StepStatus.outstanding => (p.badSoft, p.bad.withValues(alpha: 0.4)),
      StepStatus.processing => (
        p.primarySoft,
        p.primary.withValues(alpha: 0.4),
      ),
      _ => (p.lockSoft, p.line),
    };

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: p.ink),
        title: Text(
          'Department Details',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: p.ink,
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: _loading || _rechecking || step == null
                ? null
                : _refresh,
            icon: const Icon(Icons.refresh, size: 17),
            label: const Text(
              'Refresh Status',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: p.line),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: EmployeeRiseIn(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              if (_loading || _rechecking) ...[
                const LinearProgressIndicator(minHeight: 2),
                const SizedBox(height: 12),
              ],
              if (step == null) ...[
                Text(
                  widget.step.department,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'This stage is unavailable.',
                  style: TextStyle(fontSize: 14, color: p.sub),
                ),
              ] else ...[
                // Hero card matching Figma DeptDetail
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: heroBg,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: heroBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StepStatusBadge(step.status),
                      const SizedBox(height: 14),
                      Text(
                        step.department,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                          color: p.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Area $index of $total',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: p.sub,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  EmployeeCallout(
                    tone: CalloutTone.bad,
                    child: Semantics(liveRegion: true, child: Text(_error!)),
                  ),
                ],
                if (_recheckMessage != null) ...[
                  const SizedBox(height: 14),
                  EmployeeCallout(
                    tone: _recheckTone,
                    child: Semantics(
                      liveRegion: true,
                      child: Text(_recheckMessage!),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                if (step.status == StepStatus.locked)
                  EmployeeCallout(
                    tone: CalloutTone.info,
                    icon: Icons.lock_outline,
                    child: Text(
                      prevDepartment != null
                          ? 'This area is checked automatically after $prevDepartment is cleared. You do not need to do anything here.'
                          : 'This area is checked first, automatically. You do not need to do anything here.',
                    ),
                  ),
                if (step.status == StepStatus.processing)
                  const EmployeeCallout(
                    tone: CalloutTone.info,
                    icon: Icons.timer_outlined,
                    child: Text(
                      'The system is checking this area\'s records now.',
                    ),
                  ),
                if (step.status == StepStatus.cleared)
                  EmployeeCallout(
                    tone: CalloutTone.ok,
                    icon: Icons.check_circle_outline,
                    child: Text(
                      step.note ??
                          employeeDepartmentClearedMessage(step.department),
                    ),
                  ),
                if (step.status == StepStatus.notApplicable)
                  EmployeeCallout(
                    tone: CalloutTone.info,
                    child: Text(
                      'Not applicable. ${step.note ?? 'No obligations recorded for this department.'}',
                    ),
                  ),
                if (step.status == StepStatus.outstanding) ...[
                  const EmployeeSectionTitle('Outstanding issue'),
                  EmployeeCard(
                    borderColor: p.bad.withValues(alpha: 0.4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (step.amountLabel != null) ...[
                          Text(
                            step.amountLabel!,
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              color: p.bad,
                            ),
                          ),
                          const SizedBox(height: 6),
                        ],
                        Text(
                          issue?.reason ??
                              step.note ??
                              'This stage needs your attention.',
                          style: TextStyle(
                            fontSize: 14.5,
                            height: 1.45,
                            fontWeight: FontWeight.w600,
                            color: p.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const EmployeeSectionTitle('How to resolve'),
                  EmployeeCard(
                    child: Text(
                      'Contact ${step.department} to resolve this pending requirement in their records. '
                      'No document or evidence upload is required in the app. Once the department updates your record, tap Recheck Clearance below to re-evaluate this stage.',
                      style: TextStyle(fontSize: 14, height: 1.5, color: p.ink),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(Icons.lock_outline, size: 15, color: p.sub),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Later areas remain waiting until ${step.department} is cleared.',
                          style: TextStyle(fontSize: 13, color: p.sub),
                        ),
                      ),
                    ],
                  ),
                ],
                const EmployeeSectionTitle('Check details'),
                EmployeeInfoRowsCard(
                  rows: [
                    (
                      'Area',
                      Text(
                        step.department,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: p.ink,
                        ),
                      ),
                    ),
                    (
                      'Status',
                      Text(
                        switch (step.status) {
                          StepStatus.cleared => 'CLEARED',
                          StepStatus.notApplicable => 'NOT_APPLICABLE',
                          StepStatus.processing => 'CHECKING',
                          StepStatus.outstanding => 'ACTION_REQUIRED',
                          StepStatus.locked => 'WAITING',
                        },
                        style: TextStyle(
                          fontFamily: kMonoFont,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: p.ink,
                        ),
                      ),
                    ),
                    (
                      'Last checked',
                      Text(
                        step.lastCheckedAt != null
                            ? formatDateTime(step.lastCheckedAt!)
                            : step.clearedAt != null
                            ? formatDateTime(step.clearedAt!)
                            : step.status == StepStatus.locked
                            ? 'Not checked yet'
                            : 'Available after evaluation',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: p.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: isCurrentOutstanding
          ? Container(
              decoration: BoxDecoration(
                color: p.surface,
                border: Border(top: BorderSide(color: p.line)),
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                  child: EmployeeButton(
                    label: _error != null
                        ? 'Try Recheck Again'
                        : 'Recheck Clearance',
                    loadingLabel: 'Rechecking clearance…',
                    icon: Icons.refresh_rounded,
                    loading: _rechecking,
                    onPressed: _loading ? null : () => _recheck(request, step),
                  ),
                ),
              ),
            )
          : null,
    );
  }
}
