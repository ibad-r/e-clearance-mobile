import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_state.dart';
import '../../../core/routes.dart';
import '../../../core/theme/employee_design.dart';
import '../../../core/widgets/app_bottom_nav.dart';
import '../../../core/widgets/step_status_badge.dart';
import '../../../models/clearance_request.dart';

/// Clearance Completed celebration screen (Figma `m13`), strictly distinct
/// from Request Submitted (`SuccessScreen`). Shown only when backend confirms
/// `COMPLETED` with all required stages evaluated.
class CompletionScreen extends StatelessWidget {
  const CompletionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    final request = context.watch<AppState>().activeRequest;

    if (request == null || !request.isCompleted) {
      return Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(
          backgroundColor: p.bg,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          iconTheme: IconThemeData(color: p.ink),
          title: Text(
            'Clearance Completed',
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
        body: Padding(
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
                child: Icon(Icons.lock_outline, size: 34, color: p.lock),
              ),
              const SizedBox(height: 20),
              Text(
                'Clearance not completed yet',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: p.ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Completion becomes available only after all clearance areas are cleared or marked not applicable by the server.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: p.sub),
              ),
              const SizedBox(height: 24),
              EmployeeButton(
                label: request == null
                    ? 'Start Clearance'
                    : 'View Clearance Status',
                onPressed: () => Navigator.pushNamed(
                  context,
                  request == null ? AppRoutes.newClearance : AppRoutes.progress,
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: const AppBottomNav(currentIndex: 1),
      );
    }

    final total = request.stageCount;
    final hasCertId = request.availableCertificateId != null;

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: p.ink),
        title: Text(
          'Clearance Completed',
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
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
          child: Column(
            children: [
              Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  color: p.okSoft,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: p.okSoft.withValues(alpha: 0.6),
                    width: 8,
                  ),
                ),
                child: Icon(Icons.celebration_rounded, size: 50, color: p.ok),
              ),
              const SizedBox(height: 22),
              Text(
                'Clearance Completed',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: p.ink,
                ),
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300),
                child: Text(
                  'All $total areas are cleared or not applicable. Your certificate preview is available.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, height: 1.45, color: p.sub),
                ),
              ),
              const SizedBox(height: 28),
              EmployeeInfoRowsCard(
                rows: [
                  (
                    'Request ID',
                    Text(
                      request.id,
                      style: TextStyle(
                        fontFamily: kMonoFont,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: p.ink,
                      ),
                    ),
                  ),
                  (
                    'Status',
                    const StepStatusBadge(
                      StepStatus.cleared,
                      labelOverride: 'Completed',
                    ),
                  ),
                  (
                    'Areas cleared',
                    Text(
                      '${request.evaluatedCount}/$total',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: p.ink,
                      ),
                    ),
                  ),
                  (
                    'Progress',
                    Text(
                      '100%',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: p.ink,
                      ),
                    ),
                  ),
                  (
                    'Certificate',
                    StepStatusBadge(
                      hasCertId ? StepStatus.cleared : StepStatus.locked,
                      labelOverride: hasCertId
                          ? 'Preview Ready'
                          : 'Reference Pending',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () =>
                    Navigator.pushNamed(context, AppRoutes.progress),
                child: Text(
                  'View all $total area results',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: p.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            decoration: BoxDecoration(
              color: p.surface,
              border: Border(top: BorderSide(color: p.line)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: EmployeeButton(
              label: 'View Digital Certificate',
              onPressed: () =>
                  Navigator.pushNamed(context, AppRoutes.certificate),
            ),
          ),
          const AppBottomNav(currentIndex: 1),
        ],
      ),
    );
  }
}
