import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_state.dart';
import '../../../core/network/api_exception.dart';
import '../../../data/certificate_file_actions.dart';
import '../../../data/certificate_repository.dart';
import '../state/student_state.dart';
import '../widgets/student_design.dart';
import '../widgets/student_widgets.dart';

/// Downloads the real server-generated Student clearance certificate PDF
/// (`GET /api/v1/certificates/{studentRequestId}/pdf`) and lets the Student
/// open it in the default PDF viewer, share it, or save it to Downloads.
class StudentCertificateCard extends StatefulWidget {
  const StudentCertificateCard({super.key, required this.requestId});

  final String requestId;

  @override
  State<StudentCertificateCard> createState() => _StudentCertificateCardState();
}

class _StudentCertificateCardState extends State<StudentCertificateCard> {
  CertificateDownloadResult? _downloadedPdf;
  bool _downloading = false;
  bool _opening = false;
  bool _sharing = false;
  bool _saving = false;
  String? _error;
  String? _successMessage;

  bool get _anyBusy => _downloading || _opening || _sharing || _saving;

  Future<CertificateDownloadResult?> _ensureDownloaded() async {
    if (_downloadedPdf != null) return _downloadedPdf;
    setState(() {
      _downloading = true;
      _error = null;
      _successMessage = null;
    });

    final app = context.read<AppState>();
    final student = context.read<StudentState>();
    try {
      final result = await app.certificates.downloadPdf(widget.requestId);
      unawaited(student.notifications?.refresh(quiet: true));
      if (!mounted) return null;
      setState(() {
        _downloadedPdf = result;
        _successMessage = 'Certificate downloaded (${result.filename}).';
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

  Future<void> _downloadAndOpen() async {
    if (_anyBusy) return;
    final pdf = await _ensureDownloaded();
    if (pdf == null || !mounted) return;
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

  Future<void> _saveToDownloads() async {
    if (_anyBusy) return;
    final pdf = await _ensureDownloaded();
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

  Future<void> _share() async {
    if (_anyBusy) return;
    final pdf = await _ensureDownloaded();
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

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hasPdf = _downloadedPdf != null;
    return CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle('Clearance Certificate (PDF)'),
          Text(
            'Download your official server-generated clearance certificate PDF to open it, save it to Downloads, or share it.',
            style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Text(
                _error!,
                style: TextStyle(fontSize: 13, color: cs.error),
              ),
            ),
          ],
          if (_successMessage != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cs.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _successMessage!,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: cs.onPrimaryContainer,
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          StudentButton(
            _downloading
                ? 'Downloading PDF…'
                : _opening
                ? 'Opening PDF…'
                : hasPdf
                ? 'Open PDF'
                : _error != null
                ? 'Retry Download PDF'
                : 'Download Certificate PDF',
            loading: _downloading || _opening,
            icon: hasPdf ? Icons.open_in_new_rounded : Icons.download_rounded,
            onPressed: _anyBusy ? null : _downloadAndOpen,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: StudentButton(
                  _saving ? 'Saving…' : 'Save to Downloads',
                  outlined: true,
                  loading: _saving,
                  icon: Icons.save_alt_rounded,
                  onPressed: _anyBusy ? null : _saveToDownloads,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StudentButton(
                  _sharing ? 'Sharing…' : 'Share',
                  outlined: true,
                  loading: _sharing,
                  icon: Icons.share_outlined,
                  onPressed: _anyBusy ? null : _share,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
