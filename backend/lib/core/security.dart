import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

class SecurityService {
  SecurityService(this._jwtSecret);

  final String _jwtSecret;
  final Random _secureRandom = Random.secure();

  /// Hashes passwords using PBKDF2-HMAC-SHA256 (10,000 iterations) with a random 16-byte salt.
  String hashPassword(String password) {
    final salt = Uint8List.fromList(
      List<int>.generate(16, (_) => _secureRandom.nextInt(256)),
    );
    final hash = _pbkdf2(utf8.encode(password), salt, 10000, 32);
    return 'pbkdf2_sha256\$10000\$${base64Url.encode(salt)}\$${base64Url.encode(hash)}';
  }

  bool verifyPassword(String password, String storedHash) {
    final parts = storedHash.split('\$');
    if (parts.length != 4 || parts[0] != 'pbkdf2_sha256') return false;
    final iterations = int.tryParse(parts[1]);
    if (iterations == null || iterations < 1000) return false;
    final salt = base64Url.decode(parts[2]);
    final expected = base64Url.decode(parts[3]);
    final actual = _pbkdf2(utf8.encode(password), salt, iterations, expected.length);
    return _constantTimeEquals(actual, expected);
  }

  String signToken({
    required String userId,
    required String tokenType, // 'access' | 'refresh'
    required Duration ttl,
  }) {
    final nowSec = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
    final jtiBytes = List<int>.generate(12, (_) => _secureRandom.nextInt(256));
    final header = _b64UrlNoPad(utf8.encode(jsonEncode({'alg': 'HS256', 'typ': 'JWT'})));
    final payload = _b64UrlNoPad(
      utf8.encode(
        jsonEncode({
          'sub': userId,
          'type': tokenType,
          'jti': _b64UrlNoPad(jtiBytes),
          'iat': nowSec,
          'exp': nowSec + ttl.inSeconds,
        }),
      ),
    );
    final signingInput = '$header.$payload';
    final sig = Hmac(sha256, utf8.encode(_jwtSecret)).convert(utf8.encode(signingInput)).bytes;
    return '$signingInput.${_b64UrlNoPad(sig)}';
  }

  Map<String, dynamic>? verifyToken(String token, {String expectedType = 'access'}) {
    final parts = token.split('.');
    if (parts.length != 3) return null;
    final signingInput = '${parts[0]}.${parts[1]}';
    final expectedSig = Hmac(sha256, utf8.encode(_jwtSecret))
        .convert(utf8.encode(signingInput))
        .bytes;
    final actualSig = _decodeB64Url(parts[2]);
    if (actualSig == null || !_constantTimeEquals(actualSig, expectedSig)) {
      return null;
    }

    try {
      final payloadBytes = _decodeB64Url(parts[1]);
      if (payloadBytes == null) return null;
      final payload = jsonDecode(utf8.decode(payloadBytes)) as Map<String, dynamic>;
      if (payload['type'] != expectedType) return null;
      final exp = payload['exp'] as int?;
      final nowSec = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
      if (exp == null || nowSec >= exp) return null;
      return payload;
    } catch (_) {
      return null;
    }
  }

  Uint8List _pbkdf2(List<int> password, List<int> salt, int iterations, int dkLen) {
    final hmac = Hmac(sha256, password);
    final out = Uint8List(dkLen);
    var offset = 0;
    var blockIndex = 1;

    while (offset < dkLen) {
      final blockBytes = Uint8List(4);
      ByteData.view(blockBytes.buffer).setUint32(0, blockIndex, Endian.big);
      var u = hmac.convert([...salt, ...blockBytes]).bytes;
      final t = List<int>.from(u);
      for (var i = 1; i < iterations; i++) {
        u = hmac.convert(u).bytes;
        for (var j = 0; j < t.length; j++) {
          t[j] ^= u[j];
        }
      }
      final take = min(t.length, dkLen - offset);
      out.setRange(offset, offset + take, t);
      offset += take;
      blockIndex++;
    }
    return out;
  }

  bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  String _b64UrlNoPad(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');

  List<int>? _decodeB64Url(String input) {
    try {
      final normalized = base64Url.normalize(input);
      return base64Url.decode(normalized);
    } catch (_) {
      return null;
    }
  }
}
