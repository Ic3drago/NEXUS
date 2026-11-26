import 'dart:io';

import 'package:shelf/shelf.dart';

import 'http_utils.dart';

class _WindowCounter {
  _WindowCounter(this.windowStartMs, this.count);
  int windowStartMs;
  int count;
}

/// Sliding-window rate-limiting middleware with separate stricter limits for auth endpoints.
/// Emits standard `X-RateLimit-Limit`, `X-RateLimit-Remaining`, and `Retry-After` headers.
Middleware rateLimitMiddleware({
  int generalLimitPerMinute = 180,
  int authLimitPerMinute = 30,
  bool enabled = true,
  Set<String> trustedProxyIps = const {},
}) {
  final buckets = <String, _WindowCounter>{};

  return (Handler innerHandler) {
    if (!enabled) return innerHandler;

    return (Request request) async {
      // Never block CORS preflight or WebSocket upgrades
      if (request.method == 'OPTIONS' ||
          request.url.path == 'ws' ||
          request.url.path == 'health') {
        return innerHandler(request);
      }

      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final ip = _extractClientIp(request, trustedProxyIps);
      final isAuthEndpoint = request.url.path.startsWith('api/v1/auth/');
      final limit = isAuthEndpoint ? authLimitPerMinute : generalLimitPerMinute;
      final bucketKey = '${isAuthEndpoint ? 'auth' : 'api'}:$ip';

      // Periodic memory cleanup to prevent unbounded growth
      if (buckets.length > 5000) {
        buckets.removeWhere((_, v) => nowMs - v.windowStartMs > 120000);
      }

      var entry = buckets[bucketKey];
      if (entry == null || nowMs - entry.windowStartMs >= 60000) {
        entry = _WindowCounter(nowMs, 1);
        buckets[bucketKey] = entry;
      } else {
        entry.count++;
      }

      final remaining = (limit - entry.count).clamp(0, limit);
      if (entry.count > limit) {
        final retryAfterSec = ((60000 - (nowMs - entry.windowStartMs)) / 1000)
            .ceil()
            .clamp(1, 60);
        final response = jsonError(
          429,
          'RATE_LIMIT_EXCEEDED',
          'Demasiadas solicitudes. Intenta de nuevo en $retryAfterSec segundos.',
        );
        return response.change(
          headers: {
            ...response.headers,
            'X-RateLimit-Limit': '$limit',
            'X-RateLimit-Remaining': '0',
            'Retry-After': '$retryAfterSec',
          },
        );
      }

      final response = await innerHandler(request);
      return response.change(
        headers: {
          ...response.headers,
          'X-RateLimit-Limit': '$limit',
          'X-RateLimit-Remaining': '$remaining',
        },
      );
    };
  };
}

String _extractClientIp(Request request, Set<String> trustedProxyIps) {
  final connInfo = request.context['shelf.io.connection_info'];
  final remoteIp = connInfo is HttpConnectionInfo
      ? connInfo.remoteAddress.address
      : 'local';
  if (!trustedProxyIps.contains(remoteIp)) return remoteIp;

  final forwarded = request.headers['x-forwarded-for'];
  if (forwarded != null && forwarded.trim().isNotEmpty) {
    final chain = forwarded
        .split(',')
        .map((ip) => ip.trim())
        .where((ip) => ip.isNotEmpty);
    for (final ip in chain.toList().reversed) {
      if (!trustedProxyIps.contains(ip)) return ip;
    }
  }
  return remoteIp;
}
