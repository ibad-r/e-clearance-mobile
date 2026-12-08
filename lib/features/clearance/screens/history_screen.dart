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
import 'certificate_screen.dart';

/// Employee Clearance History screen (Figma `m17` "My Clearance"), backed
/// strictly by `GET /api/v1/employee/cases` via `AppState.cases`.
class EmployeeHistoryScreen extends StatefulWidget {
  const EmployeeHistoryScreen({super.key});

  @override
  State<EmployeeHistoryScreen> createState() => _EmployeeHistoryScreenState();
}

class _EmployeeHistoryScreenState extends State<EmployeeHistoryScreen> {
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    String? error;
    try {
      await context.read<AppState>().refreshCases();
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Could not load clearance history. Please try again.';
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    final state = context.watch<AppState>();
    final active = state.activeRequest;
    final previous = state.cases
        .where((c) => active == null || c.caseId != active.caseId)
        .toList();

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: p.ink),
        title: Text(
          'My Clearance',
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
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: EmployeeRiseIn(
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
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
                      TextButton(
                        onPressed: _refresh,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
              const EmployeeSectionTitle('Active request'),
              if (active == null)
                EmployeeCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'You have no active clearance request.',
                        style: TextStyle(fontSize: 14, color: p.sub),
                      ),
                      const SizedBox(height: 14),
                      EmployeeButton(
                        label: 'Start Clearance',
                        onPressed: () => Navigator.pushNamed(
                          context,
                          AppRoutes.newClearance,
                        ),
                      ),
                    ],
                  ),
                )
              else
                _CaseHistoryCard(
                  item: active,
                  primaryLabel: active.isCompleted
                      ? 'View Completion'
                      : 'View Progress',
                  onPrimary: () => Navigator.pushNamed(
                    context,
                    active.isCompleted
                        ? AppRoutes.completion
                        : AppRoutes.progress,
                  ),
                ),
              const EmployeeSectionTitle('Previous requests'),
              if (previous.isEmpty)
                EmployeeCard(
                  child: Text(
                    'No previous clearance requests on record.',
                    style: TextStyle(fontSize: 14, color: p.sub),
                  ),
                )
              else
                for (final item in previous) ...[
                  _CaseHistoryCard(
                    item: item,
                    secondaryButton: true,
                    primaryLabel: item.isCompleted
                        ? 'View Certificate'
                        : 'View Details',
                    onPrimary: () {
                      if (item.isCompleted) {
                        Navigator.of(context).push(
                          employeeSlideRoute(
                            (_) => CertificateScreen(caseOverride: item),
                          ),
                        );
                      } else {
                        Navigator.pushNamed(context, AppRoutes.progress);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: const AppBottomNav(currentIndex: 1),
    );
  }
}

class _CaseHistoryCard extends StatelessWidget {
  const _CaseHistoryCard({
    required this.item,
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryButton = false,
  });

  final ClearanceRequest item;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final bool secondaryButton;

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    final submitted = item.submittedAt != null
        ? 'Submitted ${formatLongDate(item.submittedAt!)}'
        : 'Submitted';
    return EmployeeCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  item.id,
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
                item.overallStatus,
                labelOverride: item.isCompleted ? 'Completed' : null,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            item.reason.isEmpty ? 'Clearance Request' : item.reason,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: p.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$submitted · Last working day ${formatLongDate(item.lastWorkingDay)}',
            style: TextStyle(fontSize: 13, color: p.sub),
          ),
          const SizedBox(height: 14),
          EmployeeButton(
            label: primaryLabel,
            variant: secondaryButton
                ? EmployeeButtonVariant.secondary
                : EmployeeButtonVariant.primary,
            icon: item.isCompleted ? Icons.verified_user_outlined : null,
            height: 46,
            onPressed: onPrimary,
          ),
        ],
      ),
    );
  }
}
