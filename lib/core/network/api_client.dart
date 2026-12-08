import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'api_exception.dart';

class BinaryApiResponse {
  const BinaryApiResponse({
    required this.bytes,
    required this.contentType,
    this.filename,
  });

  final Uint8List bytes;
  final String contentType;
  final String? filename;
}

class ApiClient {
  ApiClient({
    http.Client? httpClient,
    String? baseUrl,
    this.timeout = const Duration(seconds: 30),
  }) : _http = httpClient ?? http.Client(),
       baseUrl = baseUrl ?? ApiConfig.baseUrl;

  final http.Client _http;
  final String baseUrl;
  final Duration timeout;

  /// Login token. Set after login, cleared on logout.
  String? authToken;

  /// Called when the server says the session expired (401).
  void Function()? onUnauthorized;

  Future<dynamic> get(String path) => _send('GET', path);

  /// Performs an authenticated binary GET request (e.g. PDF certificate download).
  /// Never attempts to decode the success body as JSON; error responses are still
  /// parsed as JSON `ApiException`s when present.
  Future<BinaryApiResponse> getBytes(
    String path, {
    String accept = 'application/pdf',
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final token = authToken;
    final headers = <String, String>{
      'Accept': accept,
      if (token != null) 'Authorization': 'Bearer $token',
    };

    final http.Response response;
    try {
      response = await _http.get(uri, headers: headers).timeout(timeout);
    } on TimeoutException {
      throw ApiException.network(
        'The server took too long to respond. Please try again.',
      );
    } on SocketException {
      throw ApiException.network(
        'Cannot reach the server. Check your connection and try again.',
      );
    } on http.ClientException {
      throw ApiException.network(
        'Cannot reach the server. Check your connection and try again.',
      );
    }

    final status = response.statusCode;
    if (status >= 200 && status < 300) {
      return BinaryApiResponse(
        bytes: response.bodyBytes,
        contentType: response.headers['content-type'] ?? '',
        filename: _parseAttachmentFilename(
          response.headers['content-disposition'],
        ),
      );
    }

    dynamic decoded;
    if (response.bodyBytes.isNotEmpty) {
      try {
        decoded = jsonDecode(utf8.decode(response.bodyBytes));
      } on FormatException {
        decoded = null;
      }
    }
    if (status == 401 && token != null && authToken == token) {
      onUnauthorized?.call();
    }
    throw ApiException.fromResponse(status, decoded);
  }

  static String? _parseAttachmentFilename(String? header) {
    if (header == null || header.isEmpty) return null;
    final quoted = RegExp(
      r'filename\s*=\s*"([^"]+)"',
      caseSensitive: false,
    ).firstMatch(header);
    if (quoted != null) return quoted.group(1)?.trim();
    final bare = RegExp(
      r'filename\s*=\s*([^;\s]+)',
      caseSensitive: false,
    ).firstMatch(header);
    return bare?.group(1)?.trim();
  }

  Future<dynamic> post(String path, {Map<String, dynamic>? body}) =>
      _send('POST', path, body: body ?? const {});

  Future<dynamic> postPublic(
    String path, {
    required Map<String, dynamic> body,
    int? expectedStatus,
  }) => _send(
    'POST',
    path,
    body: body,
    authenticated: false,
    expectedStatus: expectedStatus,
  );

  Future<dynamic> postWithoutBody(String path) => _send('POST', path);

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
    int? expectedStatus,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final token = authenticated ? authToken : null;
    final headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };

    final http.Response response;
    try {
      final request = method == 'GET'
          ? _http.get(uri, headers: headers)
          : _http.post(
              uri,
              headers: headers,
              body: body == null ? null : jsonEncode(body),
            );
      response = await request.timeout(timeout);
    } on TimeoutException {
      throw ApiException.network(
        'The server took too long to respond. Please try again.',
      );
    } on SocketException {
      throw ApiException.network(
        'Cannot reach the server. Check your connection and try again.',
      );
    } on http.ClientException {
      throw ApiException.network(
        'Cannot reach the server. Check your connection and try again.',
      );
    }

    if (expectedStatus != null &&
        response.statusCode >= 200 &&
        response.statusCode < 300 &&
        response.statusCode != expectedStatus) {
      throw const ApiException(message: 'Unexpected response from the server.');
    }
    return _handle(response, token);
  }

  dynamic _handle(http.Response response, String? token) {
    dynamic decoded;
    if (response.body.isNotEmpty) {
      try {
        decoded = jsonDecode(utf8.decode(response.bodyBytes));
      } on FormatException {
        decoded = null;
      }
    }

    final status = response.statusCode;
    if (status >= 200 && status < 300) {
      // The backend wraps successful answers as { "data": ... }
      if (decoded is Map && decoded.containsKey('data')) {
        return decoded['data'];
      }
      return decoded;
    }

    if (status == 401 && token != null && authToken == token) {
      onUnauthorized?.call();
    }
    throw ApiException.fromResponse(status, decoded);
  }
}
