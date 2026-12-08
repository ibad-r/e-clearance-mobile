import 'package:flutter/material.dart';
import '../../models/clearance_request.dart';
import '../theme/employee_design.dart';

class StepStatusBadge extends StatelessWidget {
  final StepStatus status;
  final String? labelOverride;
  const StepStatusBadge(this.status, {super.key, this.labelOverride});

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    final (label, icon, fg, bg) = switch (status) {
      StepStatus.cleared => (
        'Cleared',
        Icons.check_circle_outline,
        p.ok,
        p.okSoft,
      ),
      StepStatus.notApplicable => (
        'Not Applicable',
        Icons.remove_circle_outline,
        p.lock,
        p.lockSoft,
      ),
      StepStatus.processing => (
        'Checking',
        Icons.autorenew,
        p.primary,
        p.primarySoft,
      ),
      StepStatus.outstanding => (
        'Action Required',
        Icons.error_outline,
        p.bad,
        p.badSoft,
      ),
      StepStatus.locked => ('Pending', Icons.lock_outline, p.lock, p.lockSoft),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 5),
          Text(
            labelOverride ?? label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
