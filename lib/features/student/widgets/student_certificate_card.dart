import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_state.dart';
import '../../../core/network/api_exception.dart';
import '../state/student_state.dart';
import '../widgets/student_design.dart';
import '../widgets/student_widgets.dart';

/// Downloads the real server-generated Student clearance certificate PDF
/// (`GET /api/v1/certificates/{studentRequestId}/pdf`) with loading, success,
/// error (`404`/`409`/`503`), and retry states.
class StudentCertificateCard extends StatefulWidget {
  const StudentCertificateCard({
    super.key,
    required this.requestId,
    this.saveDirectory,
  });

  final String requestId;
  final Directory? saveDirectory;

  @override
  State<StudentCertificateCard> createState() => _StudentCertificateCardState();
}

class _StudentCertificateCardState extends State<StudentCertificateCard> {
  bool _downloading = false;
  String? _error;
  String? _savedFilename;
  String? _savedPath;

  Future<void> _download() async {
    if (_downloading) return;
    setState(() {
      _downloading = true;
      _error = null;
    });

    final app = context.read<AppState>();
    final student = context.read<StudentState>();
    try {
      final result = await app.certificates.downloadPdf(widget.requestId);
      final file = await app.certificates.savePdf(
        result,
        directory: widget.saveDirectory,
      );
      unawaited(student.notifications?.refresh(quiet: true));
      if (!mounted) return;
      setState(() {
        _savedFilename = result.filename;
        _savedPath = file.path;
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
    final cs = Theme.of(context).colorScheme;
    return CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle('Clearance Certificate (PDF)'),
          Text(
            'Download your official server-generated clearance certificate PDF, including its live verification QR code.',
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
          if (_savedPath != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cs.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Downloaded ${_savedFilename ?? 'certificate.pdf'}\nSaved to: $_savedPath',
                style: TextStyle(fontSize: 12.5, color: cs.onPrimaryContainer),
              ),
            ),
          ],
          const SizedBox(height: 12),
          StudentButton(
            _downloading
                ? 'Downloading PDF…'
                : _error != null
                ? 'Retry Download PDF'
                : 'Download Certificate PDF',
            loading: _downloading,
            icon: Icons.download_rounded,
            onPressed: _download,
          ),
        ],
      ),
    );
  }
}
