import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_state.dart';
import '../../../core/date_format.dart';
import '../../../core/routes.dart';
import '../../../core/theme/employee_design.dart';
import '../../../core/widgets/app_bottom_nav.dart';
import '../../../core/widgets/step_status_badge.dart';
import '../../../models/clearance_request.dart';

class ActiveDashboardScreen extends StatelessWidget {
  const ActiveDashboardScreen({
    super.key,
    required this.onRefresh,
    required this.refreshing,
    this.error,
  });

  final Future<void> Function() onRefresh;
  final bool refreshing;
  final String? error;

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning,';
    if (hour < 17) return 'Good afternoon,';
    return 'Good evening,';
  }

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    final state = context.watch<AppState>();
    final emp = state.employee;
    final request = state.activeRequest;
    if (request == null) return const Scaffold(body: SizedBox.shrink());

    final current = request.currentStep;
    final total = request.stageCount;
    final percent = (request.progress * 100).round();
    final isOutstanding = current?.status == StepStatus.outstanding;
    final name = emp?.name ?? '';
    final issueReason = current == null
        ? null
        : (request.openIssueFor(current)?.reason ?? current.note);

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        title: Text(
          'E-Clearance',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: p.ink,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: p.line),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: onRefresh,
          child: EmployeeRiseIn(
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              children: [
                if (refreshing) ...[
                  const LinearProgressIndicator(minHeight: 2),
                  const SizedBox(height: 10),
                ],
                if (error != null) ...[
                  EmployeeCallout(
                    tone: CalloutTone.bad,
                    child: Row(
                      children: [
                        Expanded(child: Text(error!)),
                        TextButton(
                          onPressed: onRefresh,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Row(
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(26),
                      onTap: () => Navigator.pushNamedAndRemoveUntil(
                        context,
                        AppRoutes.employeeProfile,
                        (route) => false,
                      ),
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: p.primary,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          _initials(name),
                          style: TextStyle(
                            color: p.primaryInk,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _greeting,
                            style: TextStyle(fontSize: 13, color: p.sub),
                          ),
                          Text(
                            name,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              height: 1.2,
                              color: p.ink,
                            ),
                          ),
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: emp?.id ?? '',
                                  style: const TextStyle(fontFamily: kMonoFont),
                                ),
                                if ((emp?.designation ?? '').isNotEmpty)
                                  TextSpan(text: ' · ${emp!.designation}'),
                              ],
                            ),
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: p.sub),
                          ),
                          if ((emp?.department ?? '').isNotEmpty)
                            Text(
                              emp!.department,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13, color: p.sub),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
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
                                fontWeight: FontWeight.w500,
                                color: p.sub,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          StepStatusBadge(
                            request.overallStatus,
                            labelOverride: request.isCompleted
                                ? 'Completed'
                                : null,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        request.isCompleted
                            ? 'Clearance completed'
                            : current != null
                            ? 'Current: ${current.department}'
                            : 'Waiting for clearance updates',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: p.ink,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              '${request.evaluatedCount} of $total areas cleared',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: p.sub,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '$percent%',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: p.ink,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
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
                            value: value > 0 ? value : 0.04,
                            minHeight: 10,
                            backgroundColor: p.lockSoft,
                            color: request.isCompleted ? p.ok : p.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Last working day · ${formatLongDate(request.lastWorkingDay)}',
                        style: TextStyle(fontSize: 12.5, color: p.sub),
                      ),
                      const SizedBox(height: 16),
                      EmployeeButton(
                        label: request.isCompleted
                            ? 'View Certificate'
                            : 'View Clearance Status',
                        onPressed: () => Navigator.pushNamed(
                          context,
                          request.isCompleted
                              ? AppRoutes.completion
                              : AppRoutes.progress,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isOutstanding) ...[
                  const SizedBox(height: 14),
                  EmployeeCallout(
                    tone: CalloutTone.bad,
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${current!.department}: ',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          TextSpan(
                            text:
                                issueReason ??
                                'An outstanding issue is recorded. ',
                          ),
                          const TextSpan(
                            text:
                                ' Workflow is paused until resolved and rechecked.',
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (request.isCompleted) ...[
                  const SizedBox(height: 14),
                  EmployeeCallout(
                    tone: CalloutTone.ok,
                    icon: Icons.check_circle_outline,
                    child: Text(
                      'All $total areas are cleared or not applicable. Your clearance completion summary is ready.',
                    ),
                  ),
                ],
                const EmployeeSectionTitle('Latest update'),
                EmployeeCard(
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: isOutstanding
                              ? p.badSoft
                              : request.isCompleted
                              ? p.okSoft
                              : p.primarySoft,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isOutstanding
                              ? Icons.warning_amber_rounded
                              : Icons.check,
                          size: 18,
                          color: isOutstanding
                              ? p.bad
                              : request.isCompleted
                              ? p.ok
                              : p.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              request.isCompleted
                                  ? 'Clearance completed'
                                  : isOutstanding
                                  ? '${current!.department} action required'
                                  : 'Clearance request submitted',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: p.ink,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              request.submittedAt == null
                                  ? 'Submission time not available'
                                  : formatDateTime(request.submittedAt!),
                              style: TextStyle(fontSize: 12, color: p.sub),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: const AppBottomNav(currentIndex: 0),
    );
  }
}
