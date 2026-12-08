import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_state.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/routes.dart';
import '../../../core/theme/employee_design.dart';
import '../../../core/widgets/app_bottom_nav.dart';
import 'active_dashboard_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {
  bool _refreshing = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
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
      _refresh();
    }
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    final state = context.read<AppState>();
    setState(() {
      _refreshing = true;
      _error = null;
    });
    String? error;
    try {
      await state.refreshCases();
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Could not load your clearance. Please try again.';
    }
    if (!mounted) return;
    setState(() {
      _refreshing = false;
      _error = error;
    });
  }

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
    final state = context.watch<AppState>();

    if (state.hasActiveRequest) {
      return ActiveDashboardScreen(
        onRefresh: _refresh,
        refreshing: _refreshing,
        error: _error,
      );
    }

    final p = EmployeePalette.of(context);
    final emp = state.employee;
    final name = emp?.name ?? '';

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
          onRefresh: _refresh,
          child: EmployeeRiseIn(
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              children: [
                if (_refreshing) ...[
                  const LinearProgressIndicator(minHeight: 2),
                  const SizedBox(height: 12),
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
                  const SizedBox(height: 12),
                ],
                // Greeting header (tap avatar to open Profile)
                Row(
                  children: [
                    Semantics(
                      button: true,
                      label: 'Open profile',
                      child: InkWell(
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
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: p.lockSoft,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.hourglass_empty_rounded,
                          size: 20,
                          color: p.lock,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'No active clearance',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: p.ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'You have not started a clearance request.',
                              style: TextStyle(fontSize: 13, color: p.sub),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                // Primary hero card matching Figma
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: p.primary,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: p.cardShadow,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'LEAVING THE UNIVERSITY?',
                        style: TextStyle(
                          color: p.primaryInk.withValues(alpha: 0.8),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.7,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Start your clearance in under 2 minutes',
                        style: TextStyle(
                          color: p.primaryInk,
                          fontSize: 23,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'You start your own request. Your details are pre-filled and all 14 areas are checked automatically, one at a time.',
                        style: TextStyle(
                          color: p.primaryInk.withValues(alpha: 0.9),
                          fontSize: 14,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: const Color(0xFF1F4BB5),
                            disabledBackgroundColor: Colors.white.withValues(
                              alpha: 0.7,
                            ),
                            disabledForegroundColor: const Color(0xFF1F4BB5),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: _refreshing
                              ? null
                              : () => Navigator.pushNamed(
                                  context,
                                  AppRoutes.newClearance,
                                ),
                          iconAlignment: IconAlignment.end,
                          icon: const Icon(Icons.arrow_forward, size: 18),
                          label: const Text(
                            'Start Clearance',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const EmployeeSectionTitle('How it works'),
                EmployeeCard(
                  child: Column(
                    children: const [
                      _StepRow(
                        1,
                        'Confirm your details and submit your request',
                      ),
                      SizedBox(height: 14),
                      _StepRow(
                        2,
                        '14 clearance areas are checked automatically, in order',
                      ),
                      SizedBox(height: 14),
                      _StepRow(
                        3,
                        'If an area needs action, resolve it with the department and tap Recheck Clearance',
                      ),
                      SizedBox(height: 14),
                      _StepRow(
                        4,
                        'When every area is cleared, your completion summary is available',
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

class _StepRow extends StatelessWidget {
  const _StepRow(this.number, this.text);

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: p.primarySoft,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(
            '$number',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: p.primary,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 14, height: 1.35, color: p.ink),
          ),
        ),
      ],
    );
  }
}
