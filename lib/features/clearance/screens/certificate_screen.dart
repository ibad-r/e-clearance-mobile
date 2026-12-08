import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_state.dart';
import '../../../core/date_format.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/routes.dart';
import '../../../core/theme/employee_design.dart';
import '../../../models/clearance_request.dart';

/// Employee Digital Certificate screen backed by
/// `GET /api/v1/certificates/{clearanceId}/pdf` (PR #50).
///
/// Displays real backend employee/case details and all 14 area outcomes, and
/// downloads the real server-generated PDF containing the live verification QR.
class CertificateScreen extends StatefulWidget {
  const CertificateScreen({super.key, this.caseOverride, this.saveDirectory});

  final ClearanceRequest? caseOverride;
  final Directory? saveDirectory;

  @override
  State<CertificateScreen> createState() => _CertificateScreenState();
}

class _CertificateScreenState extends State<CertificateScreen> {
  bool _downloading = false;
  String? _error;
  String? _savedFilePath;
  String? _savedFilename;

  Future<void> _downloadPdf(ClearanceRequest request) async {
    if (_downloading) return;
    setState(() {
      _downloading = true;
      _error = null;
    });

    final state = context.read<AppState>();
    try {
      final result = await state.certificates.downloadPdf(request.caseId);
      final file = await state.certificates.savePdf(
        result,
        directory: widget.saveDirectory,
      );
      unawaited(state.employeeNotifications.refresh(quiet: true));
      if (!mounted) return;
      setState(() {
        _savedFilename = result.filename;
        _savedFilePath = file.path;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not download your certificate PDF. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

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

    final certId = request.availableCertificateId ?? 'Issued on PDF download';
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
          child: Column(
            children: [
              if (_error != null) ...[
                EmployeeCallout(
                  tone: CalloutTone.bad,
                  child: Semantics(liveRegion: true, child: Text(_error!)),
                ),
                const SizedBox(height: 14),
              ],
              if (_savedFilePath != null) ...[
                EmployeeCallout(
                  tone: CalloutTone.ok,
                  icon: Icons.check_circle_outline,
                  child: Text(
                    'Certificate PDF downloaded: ${_savedFilename ?? 'certificate.pdf'}\nSaved to: $_savedFilePath',
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Container(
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
                      _CertMetaRow(
                        'Employee No.',
                        employee?.id ?? '—',
                        mono: true,
                      ),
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
                                      request.steps[i].status ==
                                          StepStatus.cleared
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
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: p.primarySoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.qr_code_2_rounded,
                              size: 24,
                              color: p.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'SERVER-GENERATED PDF & QR',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.6,
                                    color: p.ink,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Download the official PDF below to obtain the server-generated clearance certificate with its scannable verification QR code.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    height: 1.4,
                                    color: p.sub,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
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
                  label: _error != null
                      ? 'Retry Download PDF'
                      : 'Download Certificate PDF',
                  loadingLabel: 'Downloading PDF…',
                  icon: Icons.download_rounded,
                  loading: _downloading,
                  onPressed: () => _downloadPdf(request),
                ),
                TextButton(
                  onPressed: _downloading
                      ? null
                      : () => Navigator.pushNamedAndRemoveUntil(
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
