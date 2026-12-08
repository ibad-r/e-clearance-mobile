import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_state.dart';
import '../../../core/date_format.dart';
import '../../../core/routes.dart';
import '../../../core/theme/employee_design.dart';
import '../../../models/clearance_request.dart';

/// Figma Digital Certificate Preview (`m14`).
///
/// Renders real backend employee/case details and all 14 area results when the
/// case is completed. Because backend PDF download and QR verification endpoints
/// are not yet published, those actions are honestly labeled as preview-only /
/// not yet available.
class CertificateScreen extends StatefulWidget {
  const CertificateScreen({super.key, this.caseOverride});

  final ClearanceRequest? caseOverride;

  @override
  State<CertificateScreen> createState() => _CertificateScreenState();
}

class _CertificateScreenState extends State<CertificateScreen> {
  bool _pdfNoticeVisible = false;

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    final state = context.watch<AppState>();
    final employee = state.employee;
    final request = widget.caseOverride ?? state.activeRequest;

    if (request == null || !request.isCompleted) {
      return Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(
          backgroundColor: p.bg,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          iconTheme: IconThemeData(color: p.ink),
          title: Text(
            'Digital Certificate',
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
                'Certificate not available yet',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: p.ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'It becomes available only after all 14 clearance areas are cleared or not applicable.',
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
      );
    }

    final certId = request.availableCertificateId ?? 'Pending issuance';
    final completionDate = request.completedAt ?? request.submittedAt;
    final total = request.stageCount;

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: p.ink),
        title: Text(
          'Digital Certificate',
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
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: p.primary.withValues(alpha: 0.35),
                width: 2,
              ),
              boxShadow: p.cardShadow,
            ),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.line),
              ),
              child: Column(
                children: [
                  const EmployeeLogo(size: 44),
                  const SizedBox(height: 12),
                  Text(
                    'E-CLEARANCE MANAGEMENT SYSTEM',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.6,
                      color: p.sub,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Riphah International University',
                    style: TextStyle(fontSize: 12, color: p.sub),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Certificate of Clearance',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: p.ink,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'This records that',
                    style: TextStyle(fontSize: 13, color: p.sub),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    employee?.name ?? 'Employee',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: p.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'has completed all $total clearance areas.',
                    style: TextStyle(fontSize: 13, color: p.sub),
                  ),
                  const SizedBox(height: 18),
                  Divider(height: 1, color: p.line),
                  const SizedBox(height: 14),
                  _CertMetaRow('Employee No.', employee?.id ?? '—', mono: true),
                  _CertMetaRow('Designation', employee?.designation ?? '—'),
                  _CertMetaRow('Department', employee?.department ?? '—'),
                  _CertMetaRow('Request ID', request.id, mono: true),
                  _CertMetaRow(
                    'Completion Date',
                    completionDate == null
                        ? '—'
                        : formatLongDate(completionDate),
                  ),
                  _CertMetaRow(
                    'Status',
                    'COMPLETED · ${request.evaluatedCount}/$total',
                    mono: true,
                  ),
                  _CertMetaRow('Certificate ID', certId, mono: true),
                  const SizedBox(height: 16),
                  Divider(height: 1, color: p.line),
                  const SizedBox(height: 14),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'CLEARANCE AREAS ($total)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                        color: p.ink,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (var i = 0; i < request.steps.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${i + 1}. ${request.steps[i].department}',
                              style: TextStyle(fontSize: 12, color: p.ink),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            request.steps[i].status == StepStatus.cleared
                                ? 'Cleared'
                                : 'Not applicable',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color:
                                  request.steps[i].status == StepStatus.cleared
                                  ? p.ok
                                  : p.lock,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 16),
                  Divider(height: 1, color: p.line),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _SampleQrBox(seed: certId),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'QR VERIFICATION (PREVIEW)',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                                color: p.ink,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'QR verification is not yet available from the backend. Placeholder preview for ID $certId (not scannable).',
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.35,
                                color: p.sub,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Divider(height: 1, color: p.line),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(width: 110, height: 1, color: p.ink),
                          const SizedBox(height: 5),
                          Text(
                            'Authorised signatory',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: p.ink,
                            ),
                          ),
                          Text(
                            'Placeholder',
                            style: TextStyle(fontSize: 11, color: p.sub),
                          ),
                        ],
                      ),
                      Container(
                        width: 66,
                        height: 66,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: p.primary.withValues(alpha: 0.6),
                            width: 2,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.verified_user_outlined,
                              size: 18,
                              color: p.primary,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'E-STAMP',
                              style: TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w800,
                                color: p.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Preview only. Certificate PDF generation and live QR verification are not yet enabled on the backend. Not an official or legally certified document.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, height: 1.4, color: p.sub),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: p.surface,
          border: Border(top: BorderSide(color: p.line)),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                EmployeeButton(
                  label: 'Download PDF (Unavailable)',
                  icon: Icons.download_rounded,
                  variant: EmployeeButtonVariant.secondary,
                  onPressed: () => setState(() => _pdfNoticeVisible = true),
                ),
                if (_pdfNoticeVisible) ...[
                  const SizedBox(height: 8),
                  Text(
                    'PDF certificate download is not yet available from the backend.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: p.sub),
                  ),
                ],
                TextButton(
                  onPressed: () => Navigator.pushNamedAndRemoveUntil(
                    context,
                    AppRoutes.dashboard,
                    (route) => false,
                  ),
                  child: Text(
                    'Back to Home',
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
      ),
    );
  }
}

class _CertMetaRow extends StatelessWidget {
  const _CertMetaRow(this.label, this.value, {this.mono = false});

  final String label;
  final String value;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final p = EmployeePalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 13, color: p.sub)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontFamily: mono ? kMonoFont : kSansFont,
                fontSize: mono ? 12 : 13,
                fontWeight: FontWeight.w600,
                color: p.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Decorative deterministic QR-like pattern matching Figma's `QrSample`.
/// Explicitly non-scannable preview only.
class _SampleQrBox extends StatelessWidget {
  const _SampleQrBox({required this.seed});

  final String seed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Sample QR code preview, not scannable',
      child: Container(
        width: 88,
        height: 88,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: EmployeePalette.light.line),
        ),
        child: CustomPaint(painter: _SampleQrPainter(seed)),
      ),
    );
  }
}

class _SampleQrPainter extends CustomPainter {
  _SampleQrPainter(this.seed);

  final String seed;

  @override
  void paint(Canvas canvas, Size size) {
    const n = 21;
    final cell = size.width / n;
    final paint = Paint()..color = const Color(0xFF0F1B33);
    var hash = 0;
    for (final code in seed.codeUnits) {
      hash = (hash * 31 + code) & 0xFFFFFFFF;
    }

    bool isFinder(int x, int y) =>
        (x < 7 && y < 7) || (x >= n - 7 && y < 7) || (x < 7 && y >= n - 7);

    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        bool on;
        if (isFinder(x, y)) {
          final lx = x < 7 ? x : x - (n - 7);
          final ly = y < 7 ? y : y - (n - 7);
          on =
              lx == 0 ||
              lx == 6 ||
              ly == 0 ||
              ly == 6 ||
              (lx >= 2 && lx <= 4 && ly >= 2 && ly <= 4);
        } else {
          hash = (hash * 1103515245 + 12345) & 0xFFFFFFFF;
          on = ((hash >> 16) % 2) == 0;
        }
        if (on) {
          canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SampleQrPainter oldDelegate) =>
      oldDelegate.seed != seed;
}
