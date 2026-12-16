import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// A failed call to the portal, with a message that can be shown as it is.
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, Map<String, List<String>>? fieldErrors})
      : fieldErrors = fieldErrors ?? const {};

  final String message;
  final int? statusCode;

  /// Validation errors by field, e.g. {"rows.3.status_id": ["Attendance already marked ..."]}.
  final Map<String, List<String>> fieldErrors;

  bool get isUnauthorized => statusCode == 401;

  /// No answer at all: offline, wrong address, server down.
  bool get isConnectionProblem => statusCode == null;

  String? firstErrorFor(String field) {
    final messages = fieldErrors[field];
    return (messages == null || messages.isEmpty) ? null : messages.first;
  }

  @override
  String toString() => message;
}

/// Talks JSON to the portal's /api/v1 endpoints.
class ApiClient {
  ApiClient({required this.baseUrl, this.token, this.onUnauthorized});

  /// e.g. http://10.0.2.2:8001 (no trailing slash).
  String baseUrl;

  /// The bearer token from sign-in, or null when signed out.
  String? token;

  /// Called when the portal says the token is no longer valid.
  VoidCallback? onUnauthorized;

  final http.Client _http = http.Client();
  static const Duration _timeout = Duration(seconds: 40);

  Future<Map<String, dynamic>> get(String path, {Map<String, Object?>? query}) =>
      _send('GET', path, query: query);

  Future<Map<String, dynamic>> post(String path, {Object? body}) => _send('POST', path, body: body);

  Future<Map<String, dynamic>> put(String path, {Object? body}) => _send('PUT', path, body: body);

  Future<Map<String, dynamic>> delete(String path) => _send('DELETE', path);

  Uri _uri(String path, Map<String, Object?>? query) {
    final base = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
    final uri = Uri.parse('$base/api/v1/$path');

    final params = <String, String>{};
    query?.forEach((key, value) {
      if (value != null && value.toString().isNotEmpty) {
        params[key] = value.toString();
      }
    });

    return params.isEmpty ? uri : uri.replace(queryParameters: params);
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, Object?>? query,
    Object? body,
  }) async {
    final Uri uri;
    try {
      uri = _uri(path, query);
    } on FormatException {
      throw ApiException('The server address "$baseUrl" is not valid. Check it on the sign-in screen.');
    }

    final request = http.Request(method, uri);
    request.headers['Accept'] = 'application/json';
    if (token != null) {
      request.headers['Authorization'] = 'Bearer $token';
    }
    if (body != null) {
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      request.body = jsonEncode(body);
    }

    final http.Response response;
    try {
      final streamed = await _http.send(request).timeout(_timeout);
      response = await http.Response.fromStream(streamed).timeout(_timeout);
    } on TimeoutException {
      throw ApiException('The portal took too long to answer. Check it is running on your PC and try again.');
    } catch (_) {
      // Offline, wrong address, or the portal is not running. (Works the
      // same on phones and in Chrome, so no dart:io here.)
      throw ApiException('Could not reach the portal at $baseUrl. Check it is running on your PC and the address under Server.');
    }

    final text = utf8.decode(response.bodyBytes, allowMalformed: true);
    Object? decoded;
    if (text.isNotEmpty) {
      try {
        decoded = jsonDecode(text);
      } on FormatException {
        decoded = null;
      }
    }

    final status = response.statusCode;
    if (status >= 200 && status < 300) {
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
      throw ApiException(
        'The server did not answer like the FMS portal. Check the server address on the sign-in screen.',
        statusCode: status,
      );
    }

    final errors = <String, List<String>>{};
    String? message;
    if (decoded is Map) {
      final rawMessage = decoded['message'];
      if (rawMessage is String && rawMessage.isNotEmpty) {
        message = rawMessage;
      }
      final rawErrors = decoded['errors'];
      if (rawErrors is Map) {
        rawErrors.forEach((key, value) {
          if (value is List) {
            errors[key.toString()] = value.map((item) => item.toString()).toList();
          } else if (value != null) {
            errors[key.toString()] = [value.toString()];
          }
        });
      }
    }

    if (status == 401) {
      onUnauthorized?.call();
    }

    throw ApiException(
      message ?? _defaultMessage(status),
      statusCode: status,
      fieldErrors: errors,
    );
  }

  String _defaultMessage(int status) {
    switch (status) {
      case 401:
        return 'Your session has ended. Please sign in again.';
      case 403:
        return 'You do not have permission to do this.';
      case 404:
        return 'Not found. If this keeps happening, check the server address and that the portal has the mobile API installed.';
      case 419:
      case 405:
        return 'The server refused the request. Check that the portal has the mobile API installed.';
      case 429:
        return 'Too many attempts. Wait a minute and try again.';
      default:
        return status >= 500
            ? 'The server had a problem ($status). Try again, and tell your administrator if it continues.'
            : 'The request failed ($status).';
    }
  }
}
