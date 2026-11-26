import 'package:shelf/shelf.dart';

import 'http_utils.dart';
import 'security.dart';

const String ctxUserIdKey = 'auth.userId';

Middleware corsMiddleware({List<String> allowedOrigins = const []}) {
  final allowList = allowedOrigins.toSet();
  return (Handler innerHandler) {
    return (Request request) async {
      final origin = request.headers['origin'];
      final allowedOrigin = allowList.isEmpty
          ? '*'
          : (origin != null && allowList.contains(origin) ? origin : null);
      final headers = <String, String>{
        'Access-Control-Allow-Methods':
            'GET, POST, PATCH, PUT, DELETE, OPTIONS',
        'Access-Control-Allow-Headers':
            'Origin, Content-Type, Authorization, Accept',
        'X-Content-Type-Options': 'nosniff',
        'X-Frame-Options': 'DENY',
        'Referrer-Policy': 'no-referrer',
        if (allowedOrigin != null) 'Access-Control-Allow-Origin': allowedOrigin,
        if (allowedOrigin != null && allowedOrigin != '*') 'Vary': 'Origin',
      };
      if (origin != null && allowedOrigin == null) {
        return Response.forbidden('Origin not allowed', headers: headers);
      }
      if (request.method == 'OPTIONS') {
        return Response(204, headers: headers);
      }
      final response = await innerHandler(request);
      return response.change(headers: {...response.headers, ...headers});
    };
  };
}

Middleware safeRequestLogMiddleware() {
  return (Handler innerHandler) {
    return (Request request) async {
      final response = await innerHandler(request);
      print(
        '[HTTP] ${request.method} /${request.url.path} ${response.statusCode}',
      );
      return response;
    };
  };
}

Middleware errorHandlerMiddleware() {
  return (Handler innerHandler) {
    return (Request request) async {
      try {
        return await innerHandler(request);
      } on HijackException {
        rethrow;
      } on FormatException catch (e) {
        return jsonError(400, 'INVALID_PAYLOAD', e.message);
      } on ApiException catch (e) {
        return jsonError(e.statusCode, e.code, e.message);
      } catch (e, st) {
        // Log server error cleanly without leaking stack trace to client.
        print('[ERROR] ${request.method} /${request.url.path}: $e\n$st');
        return jsonError(500, 'INTERNAL_ERROR', 'Error interno del servidor.');
      }
    };
  };
}

/// Optional auth extractor: attaches `auth.userId` when a valid Bearer JWT is supplied.
Middleware jwtExtractorMiddleware(SecurityService security) {
  return (Handler innerHandler) {
    return (Request request) async {
      final authHeader = request.headers['authorization'];
      if (authHeader != null && authHeader.startsWith('Bearer ')) {
        final token = authHeader.substring(7).trim();
        final payload = security.verifyToken(token, expectedType: 'access');
        if (payload != null && payload['sub'] is String) {
          final updated = request.change(
            context: {ctxUserIdKey: payload['sub']},
          );
          return innerHandler(updated);
        }
      }
      return innerHandler(request);
    };
  };
}

String requireUserId(Request request) {
  final userId = request.context[ctxUserIdKey] as String?;
  if (userId == null) {
    throw const ApiException(
      401,
      'UNAUTHORIZED',
      'Se requiere iniciar sesión.',
    );
  }
  return userId;
}

class ApiException implements Exception {
  const ApiException(this.statusCode, this.code, this.message);

  final int statusCode;
  final String code;
  final String message;
}
