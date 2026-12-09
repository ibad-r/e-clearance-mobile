import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'certificate_repository.dart';

class CertificateActionException implements Exception {
  const CertificateActionException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => 'CertificateActionException($code): $message';
}

/// Platform actions for a downloaded clearance certificate PDF:
/// - [openPdf]: opens in the device's default PDF viewer.
/// - [sharePdf]: opens the native share sheet.
/// - [saveToDownloads]: saves to the user's Downloads / Documents folder and
///   returns a human-readable saved location.
abstract class CertificateFileActions {
  Future<void> openPdf(CertificateDownloadResult pdf);
  Future<void> sharePdf(CertificateDownloadResult pdf);
  Future<String> saveToDownloads(CertificateDownloadResult pdf);
}

class PlatformCertificateFileActions implements CertificateFileActions {
  const PlatformCertificateFileActions({
    MethodChannel channel = const MethodChannel(
      'e_clearance_mobile/certificates',
    ),
  }) : _channel = channel;

  final MethodChannel _channel;

  @override
  Future<void> openPdf(CertificateDownloadResult pdf) async {
    if (!kIsWeb && Platform.isAndroid) {
      await _invokeChannel<void>('openPdf', pdf);
      return;
    }
    if (!kIsWeb && Platform.isWindows) {
      final file = _writeFallbackFile(pdf);
      final result = await Process.run('cmd', ['/c', 'start', '', file.path]);
      if (result.exitCode != 0) {
        throw const CertificateActionException(
          'Could not open the PDF with the default viewer.',
        );
      }
      return;
    }
    throw const CertificateActionException(
      'Opening PDFs directly is supported on Android and Windows.',
    );
  }

  @override
  Future<void> sharePdf(CertificateDownloadResult pdf) async {
    if (!kIsWeb && Platform.isAndroid) {
      await _invokeChannel<void>('sharePdf', pdf);
      return;
    }
    throw const CertificateActionException(
      'Sharing is supported on Android devices. Use Save to Downloads instead.',
    );
  }

  @override
  Future<String> saveToDownloads(CertificateDownloadResult pdf) async {
    if (!kIsWeb && Platform.isAndroid) {
      final location = await _invokeChannel<String>('savePdfToDownloads', pdf);
      return (location == null || location.trim().isEmpty)
          ? 'Downloads/${pdf.filename}'
          : location;
    }
    final file = _writeFallbackFile(pdf);
    return file.path;
  }

  Future<T?> _invokeChannel<T>(
    String method,
    CertificateDownloadResult pdf,
  ) async {
    try {
      return await _channel.invokeMethod<T>(method, <String, dynamic>{
        'bytes': pdf.bytes,
        'filename': pdf.filename,
      });
    } on PlatformException catch (e) {
      throw CertificateActionException(
        e.message ?? 'Could not complete the PDF action.',
        code: e.code,
      );
    } on MissingPluginException {
      throw const CertificateActionException(
        'Native PDF actions are unavailable on this platform.',
      );
    }
  }

  File _writeFallbackFile(CertificateDownloadResult pdf) {
    final userHome =
        Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'];
    Directory targetDir = Directory.systemTemp;
    if (userHome != null && userHome.isNotEmpty) {
      final downloads = Directory(
        '$userHome${Platform.pathSeparator}Downloads',
      );
      if (downloads.existsSync()) {
        targetDir = downloads;
      } else {
        final docs = Directory('$userHome${Platform.pathSeparator}Documents');
        if (docs.existsSync()) targetDir = docs;
      }
    }
    final file = File(
      '${targetDir.path}${Platform.pathSeparator}${pdf.filename}',
    );
    file.writeAsBytesSync(pdf.bytes, flush: true);
    return file;
  }
}
