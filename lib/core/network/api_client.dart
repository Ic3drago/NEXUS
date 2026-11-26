import 'dart:convert';

import 'package:http/http.dart' as http;

class ApiError implements Exception {
  const ApiError(this.statusCode, this.code, this.message);

  final int statusCode;
  final String code;
  final String message;

  @override
  String toString() => message;
}

/// Typed REST API client with automatic JWT refresh rotation and normalized error handling.
class ApiClient {
  ApiClient({required this.baseUrl});

  String baseUrl;
  String? accessToken;
  String? refreshToken;
  void Function(String access, String refresh)? onTokensRefreshed;

  String get _cleanBase => baseUrl.endsWith('/')
      ? baseUrl.substring(0, baseUrl.length - 1)
      : baseUrl;

  Uri _uri(String path, [Map<String, String>? query]) {
    final full = '$_cleanBase$path';
    return Uri.parse(full).replace(queryParameters: query);
  }

  Map<String, String> _headers({bool includeAuth = true}) {
    final h = <String, String>{
      'content-type': 'application/json',
      'accept': 'application/json',
    };
    if (includeAuth && accessToken != null && accessToken!.isNotEmpty) {
      h['authorization'] = 'Bearer $accessToken';
    }
    return h;
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? query,
    bool retryAuth = true,
  }) async {
    final res = await _send(
      () => http.get(_uri(path, query), headers: _headers()),
      retryAuth: retryAuth,
    );
    return _parse(res);
  }

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    bool includeAuth = true,
    bool retryAuth = true,
  }) async {
    final res = await _send(
      () => http.post(
        _uri(path),
        headers: _headers(includeAuth: includeAuth),
        body: jsonEncode(body ?? const <String, dynamic>{}),
      ),
      retryAuth: retryAuth && includeAuth,
    );
    return _parse(res);
  }

  Future<Map<String, dynamic>> patch(
    String path, {
    Map<String, dynamic>? body,
    bool retryAuth = true,
  }) async {
    final res = await _send(
      () => http.patch(
        _uri(path),
        headers: _headers(),
        body: jsonEncode(body ?? const <String, dynamic>{}),
      ),
      retryAuth: retryAuth,
    );
    return _parse(res);
  }

  Future<Map<String, dynamic>> delete(
    String path, {
    bool retryAuth = true,
  }) async {
    final res = await _send(
      () => http.delete(_uri(path), headers: _headers()),
      retryAuth: retryAuth,
    );
    return _parse(res);
  }

  Future<http.Response> _send(
    Future<http.Response> Function() execute, {
    required bool retryAuth,
  }) async {
    http.Response res;
    try {
      res = await execute().timeout(const Duration(seconds: 12));
    } catch (_) {
      throw ApiError(
        0,
        'NETWORK_ERROR',
        'No se pudo conectar con el servidor ($baseUrl). Verifica que el backend esté activo.',
      );
    }

    if (res.statusCode == 401 &&
        retryAuth &&
        refreshToken != null &&
        refreshToken!.isNotEmpty) {
      final refreshed = await _tryRefresh();
      if (refreshed) {
        return execute().timeout(const Duration(seconds: 12));
      }
    }
    return res;
  }

  Future<bool> _tryRefresh() async {
    try {
      final res = await http.post(
        _uri('/api/v1/auth/refresh'),
        headers: const {'content-type': 'application/json'},
        body: jsonEncode({'refreshToken': refreshToken}),
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        accessToken = data['accessToken'] as String?;
        refreshToken = data['refreshToken'] as String?;
        if (accessToken != null && refreshToken != null) {
          onTokensRefreshed?.call(accessToken!, refreshToken!);
          return true;
        }
      }
    } catch (_) {}
    return false;
  }

  Map<String, dynamic> _parse(http.Response res) {
    Map<String, dynamic> data;
    try {
      final decoded = jsonDecode(res.body);
      data = decoded is Map<String, dynamic> ? decoded : {'data': decoded};
    } catch (_) {
      data = {'raw': res.body};
    }

    if (res.statusCode >= 200 && res.statusCode < 300) {
      return data;
    }

    final err = data['error'];
    if (err is Map) {
      throw ApiError(
        res.statusCode,
        (err['code'] as String?) ?? 'API_ERROR',
        (err['message'] as String?) ?? 'Error en la solicitud.',
      );
    }
    throw ApiError(
      res.statusCode,
      'HTTP_${res.statusCode}',
      'Error HTTP ${res.statusCode}',
    );
  }
}
