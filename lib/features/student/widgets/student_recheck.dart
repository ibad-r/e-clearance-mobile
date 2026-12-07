import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/student_demo_repository.dart';
import '../state/student_state.dart';
import 'student_design.dart';
import 'student_widgets.dart';

class StudentRecheckCard extends StatelessWidget {
  const StudentRecheckCard({super.key, this.hideAcceptedControls = false});

  final bool hideAcceptedControls;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<StudentState>();
    final colors = Theme.of(context).colorScheme;
    final error = state.recheckError;
    final simulate =
        state.isDemo &&
        (!hideAcceptedControls ||
            state.evidence?.status != StudentEvidenceStatus.accepted);
    return CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(
            state.blockingDepartment == null
                ? 'Check your clearance'
                : 'Resolved the issue?',
          ),
          const Text(
            'Ask the system to check again. Departments after the blocker are checked only after it is cleared.',
          ),
          if (error != null) ...[
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Text(error, style: TextStyle(color: colors.error)),
            ),
          ],
          const SizedBox(height: 12),
          StudentButton(
            state.isRechecking
                ? 'Checking...'
                : error != null
                ? 'Try Again'
                : 'Recheck Clearance',
            loading: state.isRechecking,
            onPressed: state.isUpdatingEvidence ? null : state.recheck,
          ),
          if (simulate) ...[
            const SizedBox(height: 12),
            const Text(
              'PROTOTYPE ONLY · NEXT RECHECK RESULT',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final (mode, label) in const [
                  (StudentRecheckMode.auto, 'Auto'),
                  (StudentRecheckMode.notResolved, 'Not resolved'),
                  (StudentRecheckMode.unavailable, 'Server 503'),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: state.recheckMode == mode,
                    onSelected: state.isRechecking
                        ? null
                        : (_) => state.selectRecheckMode(mode),
                  ),
              ],
            ),
            const Text(
              'Auto succeeds once the department has accepted the evidence. This is a simulated recheck.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}
