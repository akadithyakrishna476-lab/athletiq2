import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Exception thrown when an AthletiQ backend API call fails.
class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
  });

  final int? statusCode;
  final String message;

  @override
  String toString() => 'ApiException($statusCode): $message';
}

/// Reusable HTTP client for communicating with the FastAPI backend.
class ApiService {
  ApiService({
    http.Client? client,
    String? baseUrl,
    this.timeout = const Duration(seconds: 15),
  })  : _client = client ?? http.Client(),
        _baseUrlOverride = baseUrl;

  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  final http.Client _client;
  final String? _baseUrlOverride;
  final Duration timeout;

  /// Resolves the backend base URL from constructor override, `--dart-define`,
  /// or platform defaults (`10.0.2.2:8000` for Android emulators, `127.0.0.1:8000` otherwise).
  String get baseUrl {
    final override = _baseUrlOverride?.trim();
    if (override != null && override.isNotEmpty) {
      return _stripTrailingSlash(override);
    }
    if (_envBaseUrl.trim().isNotEmpty) {
      return _stripTrailingSlash(_envBaseUrl.trim());
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://127.0.0.1:8000';
  }

  static String _stripTrailingSlash(String value) {
    return value.endsWith('/') ? value.substring(0, value.length - 1) : value;
  }

  /// Sends a JSON `POST` request to [path] and returns the decoded JSON map.
  Future<Map<String, dynamic>> postJson(
    String path, {
    required Map<String, dynamic> body,
    String? bearerToken,
  }) =>
      _sendJson('POST', path, body: body, bearerToken: bearerToken);

  /// Sends a JSON `GET` request to [path] and returns the decoded JSON map.
  Future<Map<String, dynamic>> getJson(
    String path, {
    String? bearerToken,
  }) =>
      _sendJson('GET', path, bearerToken: bearerToken);

  /// Sends a JSON `PUT` request to [path] and returns the decoded JSON map.
  Future<Map<String, dynamic>> putJson(
    String path, {
    required Map<String, dynamic> body,
    String? bearerToken,
  }) =>
      _sendJson('PUT', path, body: body, bearerToken: bearerToken);

  /// Sends a JSON `DELETE` request to [path] and returns the decoded JSON map.
  Future<Map<String, dynamic>> deleteJson(
    String path, {
    String? bearerToken,
  }) =>
      _sendJson('DELETE', path, bearerToken: bearerToken);

  Future<Map<String, dynamic>> _sendJson(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? bearerToken,
  }) async {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$baseUrl$normalizedPath');

    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (bearerToken != null && bearerToken.isNotEmpty)
        'Authorization': 'Bearer $bearerToken',
    };

    late final http.Response response;
    try {
      switch (method) {
        case 'GET':
          response = await _client.get(uri, headers: headers).timeout(timeout);
        case 'PUT':
          response = await _client
              .put(uri, headers: headers, body: jsonEncode(body ?? const {}))
              .timeout(timeout);
        case 'DELETE':
          response =
              await _client.delete(uri, headers: headers).timeout(timeout);
        default:
          response = await _client
              .post(uri, headers: headers, body: jsonEncode(body ?? const {}))
              .timeout(timeout);
      }
    } on TimeoutException {
      throw const ApiException(
        message: 'Request timed out. Please check your connection and try again.',
      );
    } on SocketException {
      throw const ApiException(
        message: 'Unable to connect to the AthletiQ server. Please verify your network connection.',
      );
    } on http.ClientException {
      throw const ApiException(
        message: 'Network request failed while contacting the AthletiQ server.',
      );
    }

    Map<String, dynamic> decoded = const <String, dynamic>{};
    if (response.body.trim().isNotEmpty) {
      try {
        final raw = jsonDecode(response.body);
        if (raw is Map<String, dynamic>) {
          decoded = raw;
        }
      } on FormatException {
        throw ApiException(
          statusCode: response.statusCode,
          message: 'Received an unexpected response from the server.',
        );
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }

    final serverMessage = (decoded['message'] as String?)?.trim() ??
        (decoded['detail'] is String ? (decoded['detail'] as String).trim() : null);

    throw ApiException(
      statusCode: response.statusCode,
      message: (serverMessage != null && serverMessage.isNotEmpty)
          ? serverMessage
          : _defaultErrorMessage(response.statusCode),
    );
  }

  String _defaultErrorMessage(int statusCode) {
    switch (statusCode) {
      case 400:
        return 'Invalid registration information. Please review your details.';
      case 401:
        return 'Authentication session expired. Please try again.';
      case 409:
        return 'An athlete profile with conflicting details already exists.';
      case 500:
      case 502:
      case 503:
        return 'Server error while saving your profile. Please try again shortly.';
      default:
        return 'Unable to complete request (HTTP $statusCode).';
    }
  }
}
