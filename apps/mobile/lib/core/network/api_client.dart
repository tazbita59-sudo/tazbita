import 'dart:convert';

import 'package:dio/dio.dart';

/// Mirrors the API error envelope (docs/08 §1). Screens branch on [code].
class ApiException implements Exception {
  ApiException({
    required this.status,
    required this.code,
    required this.message,
    this.messageAr,
    this.details,
  });

  final int status;
  final String code;
  final String message;
  final String? messageAr;
  final Map<String, dynamic>? details;

  String messageFor(String languageCode) =>
      languageCode == 'ar' ? (messageAr ?? message) : message;

  bool get isNetwork => code == 'NETWORK';

  @override
  String toString() => 'ApiException($status, $code): $message';
}

class ApiClient {
  ApiClient({Dio? dio, String? baseUrl})
      : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: baseUrl ?? defaultBaseUrl,
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 20),
                contentType: 'application/json',
                // Non-2xx is handled below so the envelope survives.
                validateStatus: (_) => true,
              ),
            );

  /// Override with: flutter build apk --dart-define=API_URL=http://<host>:3000/api/v1
  static const defaultBaseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'http://192.168.1.9:3000/api/v1',
    ),
  );

  final Dio _dio;

  Future<Map<String, dynamic>> get(
    String path, {
    String? token,
    Map<String, dynamic>? query,
  }) =>
      _send(() => _dio.get<dynamic>(path, queryParameters: query, options: _options(token)));

  Future<Map<String, dynamic>> post(
    String path, {
    String? token,
    Object? body,
    Map<String, String>? headers,
  }) =>
      _send(
        () => _dio.post<dynamic>(
          path,
          data: body,
          options: _options(token, extraHeaders: headers),
        ),
      );

  Future<Map<String, dynamic>> patch(String path, {String? token, Object? body}) =>
      _send(() => _dio.patch<dynamic>(path, data: body, options: _options(token)));

  Future<Map<String, dynamic>> delete(String path, {String? token}) =>
      _send(() => _dio.delete<dynamic>(path, options: _options(token)));

  /// Raw bytes for private documents (CVs). Never cached client- or server-side.
  Future<List<int>> bytes(String path, {String? token}) async {
    late final Response<List<int>> response;
    try {
      response = await _dio.get<List<int>>(
        path,
        options: _options(token, responseType: ResponseType.bytes),
      );
    } on DioException catch (error) {
      throw ApiException(status: 0, code: 'NETWORK', message: error.message ?? 'Download failed.');
    }

    final status = response.statusCode ?? 0;
    if (status >= 200 && status < 300) return response.data ?? const [];

    // Error bodies arrive as JSON even on a byte response.
    final raw = response.data;
    String? code;
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(utf8.decode(raw));
        if (decoded is Map<String, dynamic> && decoded['error'] is Map<String, dynamic>) {
          code = (decoded['error'] as Map<String, dynamic>)['code'] as String?;
        }
      } catch (_) {
        // Fall through to the generic error below.
      }
    }
    throw ApiException(status: status, code: code ?? 'INTERNAL', message: 'Download failed.');
  }

  Options _options(String? token, {Map<String, String>? extraHeaders, ResponseType? responseType}) => Options(
        responseType: responseType,
        headers: {
          if (token != null) 'authorization': 'Bearer $token',
          ...?extraHeaders,
        },
      );

  Future<Map<String, dynamic>> _send(Future<Response<dynamic>> Function() request) async {
    late final Response<dynamic> response;
    try {
      response = await request();
    } on DioException catch (error) {
      if (error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        throw ApiException(status: 0, code: 'NETWORK', message: 'Could not reach the server.');
      }
      throw ApiException(status: 0, code: 'NETWORK', message: error.message ?? 'Request failed.');
    }

    final data = response.data is Map<String, dynamic> ? response.data as Map<String, dynamic> : <String, dynamic>{};
    final status = response.statusCode ?? 0;

    if (status >= 200 && status < 300) return data;

    final error = data['error'];
    if (error is Map<String, dynamic>) {
      throw ApiException(
        status: status,
        code: error['code'] as String? ?? 'INTERNAL',
        message: error['message'] as String? ?? 'Request failed.',
        messageAr: error['messageAr'] as String?,
        details: error['details'] as Map<String, dynamic>?,
      );
    }
    throw ApiException(status: status, code: 'INTERNAL', message: 'Request failed.');
  }
}

/// Turn a path the API handed back (`/v1/...` or `/api/v1/...`) into a full URL
/// the platform browser can open — used for signed CV links and product photos.
String absoluteApiUrl(String path) {
  if (path.startsWith('http')) return path;
  const base = ApiClient.defaultBaseUrl;
  final origin = base.endsWith('/api/v1') ? base.substring(0, base.length - '/api/v1'.length) : base;
  if (path.startsWith('/api/')) return '$origin$path';
  if (path.startsWith('/v1/')) return '$origin/api$path';
  return '$origin$path';
}
