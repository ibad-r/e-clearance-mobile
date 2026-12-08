import 'dart:io';
import 'dart:typed_data';

import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';

class CertificateDownloadResult {
  const CertificateDownloadResult({
    required this.bytes,
    required this.filename,
    required this.contentType,
  });

  final Uint8List bytes;
  final String filename;
  final String contentType;
}

/// Shared repository for `GET /api/v1/certificates/{clearanceId}/pdf` (PR #50).
/// Works for both Student (request UUID) and Employee (case UUID) using the
/// signed-in user's bearer token.
class CertificateRepository {
  CertificateRepository({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<CertificateDownloadResult> downloadPdf(String clearanceId) async {
    final trimmed = clearanceId.trim();
    if (trimmed.isEmpty) {
      throw const ApiException(
        message: 'Missing clearance identifier for certificate download.',
        statusCode: 400,
        code: 'VALIDATION_ERROR',
      );
    }

    try {
      final response = await _api.getBytes(
        '/certificates/$trimmed/pdf',
        accept: 'application/pdf',
      );
      if (response.bytes.length < 5 || !_looksLikePdf(response.bytes)) {
        throw const ApiException(
          message: 'The server returned an invalid certificate file.',
        );
      }
      final rawName = response.filename ?? 'clearance-certificate.pdf';
      final safeName = _sanitizeFilename(rawName);
      return CertificateDownloadResult(
        bytes: response.bytes,
        filename: safeName,
        contentType: response.contentType.isEmpty
            ? 'application/pdf'
            : response.contentType,
      );
    } on ApiException catch (e) {
      throw _mapError(e);
    }
  }

  /// Saves the downloaded PDF bytes to a local file in [directory] (defaults to
  /// `Directory.systemTemp`).
  Future<File> savePdf(
    CertificateDownloadResult result, {
    Directory? directory,
  }) async {
    final dir = directory ?? Directory.systemTemp;
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    final file = File('${dir.path}${Platform.pathSeparator}${result.filename}');
    file.writeAsBytesSync(result.bytes, flush: true);
    return file;
  }

  static bool _looksLikePdf(Uint8List bytes) {
    // PDF files start with `%PDF-` (0x25 0x50 0x44 0x46 0x2D).
    return bytes.length >= 5 &&
        bytes[0] == 0x25 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x44 &&
        bytes[3] == 0x46 &&
        bytes[4] == 0x2D;
  }

  static String _sanitizeFilename(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '-');
    if (cleaned.isEmpty) return 'clearance-certificate.pdf';
    return cleaned.toLowerCase().endsWith('.pdf') ? cleaned : '$cleaned.pdf';
  }

  ApiException _mapError(ApiException e) {
    if (e.isNetworkError || e.isUnauthorized) return e;
    if (e.statusCode == 404 || e.code == 'NOT_FOUND') {
      return const ApiException(
        message: 'Clearance record was not found for this account.',
        statusCode: 404,
        code: 'NOT_FOUND',
      );
    }
    if (e.statusCode == 409 || e.code == 'CERTIFICATE_INELIGIBLE') {
      return const ApiException(
        message:
            'This clearance is not eligible for a certificate yet. Complete all required stages first.',
        statusCode: 409,
        code: 'CERTIFICATE_INELIGIBLE',
      );
    }
    if (e.statusCode == 503 || e.code == 'CERTIFICATE_UNAVAILABLE') {
      return const ApiException(
        message:
            'Certificate service is temporarily unavailable. Please try again later.',
        statusCode: 503,
        code: 'CERTIFICATE_UNAVAILABLE',
      );
    }
    return e;
  }
}
