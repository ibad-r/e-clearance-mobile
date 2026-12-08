import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_state.dart';
import '../../../core/date_format.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/routes.dart';
import '../../../core/theme/employee_design.dart';
import '../../../data/certificate_file_actions.dart';
import '../../../data/certificate_repository.dart';
import '../../../models/clearance_request.dart';

/// Employee Digital Certificate screen backed by
/// `GET /api/v1/certificates/{clearanceId}/pdf` (PR #50).
///
/// Downloads the real server-generated PDF containing the live verification QR
/// and lets the user open it in the default PDF viewer, share it, or save it
/// to the device's Downloads / Documents folder.
class CertificateScreen extends StatefulWidget {
  const CertificateScreen({super.key, this.caseOverride});

  final ClearanceRequest? caseOverride;

  @override
  State<CertificateScreen> createState() => _CertificateScreenState();
}

class _CertificateScreenState extends State<CertificateScreen> {
  CertificateDownloadResult? _downloadedPdf;
  bool _downloading = false;
  bool _opening = false;
  bool _sharing = false;
  bool _saving = false;
  String? _error;
  String? _successMessage;

  bool get _anyBusy => _downloading || _opening || _sharing || _saving;

  Future<CertificateDownloadResult?> _ensureDownloaded(
    ClearanceRequest request,
  ) async {
    if (_downloadedPdf != null) return _downloadedPdf;
    setState(() {
      _downloading = true;
      _error = null;
      _successMessage = null;
    });
    final state = context.read<AppState>();
    try {
      final result = await state.certificates.downloadPdf(request.caseId);
      unawaited(state.employeeNotifications.refresh(quiet: true));
      if (!mounted) return null;
      setState(() {
        _downloadedPdf = result;
        _successMessage =
            'Certificate downloaded (${result.filename}). You can open, share, or save it to Downloads.';
      });
      return result;
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
      return null;
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not download your certificate PDF. Please try again.',
        );
      }
      return null;
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _downloadAndOpen(ClearanceRequest request) async {
    if (_anyBusy) return;
    final pdf = await _ensureDownloaded(request);
    if (pdf == null || !mounted) return;
    await _openPdf(pdf);
  }

  Future<void> _openPdf(CertificateDownloadResult pdf) async {
    if (_anyBusy) return;
    setState(() {
      _opening = true;
      _error = null;
    });
    try {
      await context.read<AppState>().certificateActions.openPdf(pdf);
      if (mounted) {
        setState(() => _successMessage = 'Opened ${pdf.filename}.');
      }
    } on CertificateActionException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not open the PDF with the default viewer.',
        );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<void> _sharePdf(ClearanceRequest request) async {
    if (_anyBusy) return;
    final pdf = await _ensureDownloaded(request);
    if (pdf == null || !mounted) return;
    setState(() {
      _sharing = true;
      _error = null;
    });
    try {
      await context.read<AppState>().certificateActions.sharePdf(pdf);
    } on CertificateActionException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not open the share sheet.');
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<void> _saveToDownloads(ClearanceRequest request) async {
    if (_anyBusy) return;
    final pdf = await _ensureDownloaded(request);
    if (pdf == null || !mounted) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final location = await context
          .read<AppState>()
          .certificateActions
          .saveToDownloads(pdf);
      if (mounted) {
        setState(() => _successMessage = 'Saved to $location');
      }
    } on CertificateActionException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not save the certificate to Downloads.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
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
    final hasPdf = _downloadedPdf != null;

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
              if (_successMessage != null) ...[
                EmployeeCallout(
                  tone: CalloutTone.ok,
                  icon: Icons.check_circle_outline,
                  child: Semantics(
                    liveRegion: true,
                    child: Text(_successMessage!),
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
                                  'Download the official PDF below to open it in your PDF viewer, share it, or save it to Downloads with its live verification QR code.',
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
                  label: hasPdf
                      ? 'Open PDF'
                      : _error != null
                      ? 'Retry Download PDF'
                      : 'Download Certificate PDF',
                  loadingLabel: _opening ? 'Opening PDF…' : 'Downloading PDF…',
                  icon: hasPdf
                      ? Icons.open_in_new_rounded
                      : Icons.download_rounded,
                  loading: _downloading || _opening,
                  onPressed: _anyBusy ? null : () => _downloadAndOpen(request),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: EmployeeButton(
                        label: 'Save to Downloads',
                        loadingLabel: 'Saving…',
                        variant: EmployeeButtonVariant.secondary,
                        icon: Icons.save_alt_rounded,
                        height: 46,
                        loading: _saving,
                        onPressed: _anyBusy
                            ? null
                            : () => _saveToDownloads(request),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: EmployeeButton(
                        label: 'Share',
                        loadingLabel: 'Sharing…',
                        variant: EmployeeButtonVariant.secondary,
                        icon: Icons.share_outlined,
                        height: 46,
                        loading: _sharing,
                        onPressed: _anyBusy ? null : () => _sharePdf(request),
                      ),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: _anyBusy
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
