import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/bcuis_sanitizer.dart';
import '../../core/http_utils.dart';
import '../../core/middleware.dart';
import '../../core/security.dart';
import '../../data/database.dart';

class AuthModule {
  AuthModule(this.db, this.security);

  final AppDatabase db;
  final SecurityService security;
  final Uuid _uuid = const Uuid();

  Router get router {
    final r = Router();
    r.post('/auth/register', _register);
    r.post('/auth/login', _login);
    r.post('/auth/refresh', _refresh);
    r.post('/auth/logout', _logout);
    r.post('/auth/logout-all', _logoutAll);
    r.get('/auth/me', _me);
    r.patch('/auth/preferences', _updatePreferences);
    r.delete('/auth/me', _deleteAccount);
    r.post('/users/<targetUserId>/block', _blockUser);
    r.delete('/users/<targetUserId>/block', _unblockUser);
    return r;
  }

  String _hashRefresh(String token) =>
      sha256.convert(utf8.encode(token)).toString();

  Future<Map<String, dynamic>> _issueSessionTokens(String userId) async {
    final accessToken = security.signToken(
      userId: userId,
      tokenType: 'access',
      ttl: const Duration(hours: 6),
    );
    final refreshToken = security.signToken(
      userId: userId,
      tokenType: 'refresh',
      ttl: const Duration(days: 30),
    );
    final sid = 'ses_${_uuid.v4().substring(0, 12)}';
    final now = DateTime.now().toUtc();

    await db.transaction(() {
      db.userSessions[sid] = {
        'id': sid,
        'userId': userId,
        'refreshTokenHash': _hashRefresh(refreshToken),
        'revokedAt': null,
        'expiresAt': now.add(const Duration(days: 30)).toIso8601String(),
        'createdAt': now.toIso8601String(),
      };
    });

    return {'accessToken': accessToken, 'refreshToken': refreshToken};
  }

  Future<Response> _register(Request request) async {
    final body = await readJsonBody(request);
    final email = (body['email'] as String?)?.trim().toLowerCase() ?? '';
    final password = (body['password'] as String?) ?? '';
    final globalName = BcuisSanitizer.sanitizePlainText(
      (body['globalName'] as String?) ?? '',
      maxLength: 40,
    );

    if (!email.contains('@') || email.length < 5) {
      throw const ApiException(
        400,
        'INVALID_EMAIL',
        'Ingresa un correo electrónico válido.',
      );
    }
    if (password.length < 6) {
      throw const ApiException(
        400,
        'WEAK_PASSWORD',
        'La contraseña debe tener al menos 6 caracteres.',
      );
    }
    if (globalName.length < 2) {
      throw const ApiException(
        400,
        'INVALID_NAME',
        'El nombre global debe tener al menos 2 caracteres.',
      );
    }
    if (db.findUserByEmail(email) != null) {
      throw const ApiException(
        409,
        'EMAIL_EXISTS',
        'Ya existe una cuenta registrada con este correo.',
      );
    }

    final userId = 'usr_${_uuid.v4().substring(0, 12)}';
    final now = DateTime.now().toUtc().toIso8601String();
    final palette = [
      '#6C5CE7',
      '#00B894',
      '#E17055',
      '#0984E3',
      '#FD79A8',
      '#FDCB6E',
    ];
    final avatarColor = palette[email.hashCode.abs() % palette.length];

    final user = await db.transaction(() {
      final created = {
        'id': userId,
        'email': email,
        'passwordHash': security.hashPassword(password),
        'globalName': globalName,
        'avatarColor': avatarColor,
        'avatarUrl': null,
        'avatarCharacter': 'kitsune',
        'interests': <String>[],
        'city': 'Cochabamba',
        'country': 'Bolivia',
        'region': 'bolivia',
        'onboardingCompleted': false,
        'isPremium': false,
        'coinBalance': 150,
        'isDeleted': false,
        'createdAt': now,
      };
      db.users[userId] = created;
      db.walletTransactions.add({
        'id': 'tx_${_uuid.v4().substring(0, 10)}',
        'fromUserId': null,
        'toUserId': userId,
        'amount': 150,
        'txType': 'welcome_bonus',
        'communityId': null,
        'referenceId': null,
        'note': 'Bono de bienvenida a Nexus',
        'createdAt': now,
      });
      return created;
    });

    final tokens = await _issueSessionTokens(userId);
    return jsonOk({
      ...tokens,
      'user': db.selfGlobalUserJson(user),
    }, statusCode: 201);
  }

  Future<Response> _login(Request request) async {
    final body = await readJsonBody(request);
    final email = (body['email'] as String?)?.trim().toLowerCase() ?? '';
    final password = (body['password'] as String?) ?? '';

    final user = db.findUserByEmail(email);
    if (user == null ||
        !security.verifyPassword(password, user['passwordHash'] as String)) {
      throw const ApiException(
        401,
        'INVALID_CREDENTIALS',
        'Correo o contraseña incorrectos.',
      );
    }

    final tokens = await _issueSessionTokens(user['id'] as String);
    return jsonOk({...tokens, 'user': db.selfGlobalUserJson(user)});
  }

  /// Validates refresh token against active `userSessions`, revokes old token, and rotates new pair.
  Future<Response> _refresh(Request request) async {
    final body = await readJsonBody(request);
    final refreshToken = (body['refreshToken'] as String?) ?? '';
    final payload = security.verifyToken(refreshToken, expectedType: 'refresh');
    if (payload == null || payload['sub'] is! String) {
      throw const ApiException(
        401,
        'INVALID_REFRESH',
        'Refresh token inválido o expirado.',
      );
    }
    final userId = payload['sub'] as String;
    final user = db.requireActiveUser(userId);
    final hash = _hashRefresh(refreshToken);

    Map<String, dynamic>? activeSession;
    for (final s in db.userSessions.values) {
      if (s['userId'] == userId &&
          s['refreshTokenHash'] == hash &&
          s['revokedAt'] == null) {
        activeSession = s;
        break;
      }
    }
    if (activeSession == null) {
      throw const ApiException(
        401,
        'SESSION_REVOKED',
        'Sesión revocada. Inicia sesión nuevamente.',
      );
    }

    // Revoke consumed refresh token (token rotation)
    await db.transaction(() {
      activeSession!['revokedAt'] = DateTime.now().toUtc().toIso8601String();
    });

    final tokens = await _issueSessionTokens(userId);
    return jsonOk({...tokens, 'user': db.selfGlobalUserJson(user)});
  }

  Future<Response> _logout(Request request) async {
    final userId = requireUserId(request);
    final body = await readJsonBody(request);
    final refreshToken = (body['refreshToken'] as String?) ?? '';
    final hash = refreshToken.isNotEmpty ? _hashRefresh(refreshToken) : null;

    await db.transaction(() {
      final now = DateTime.now().toUtc().toIso8601String();
      for (final s in db.userSessions.values) {
        if (s['userId'] == userId &&
            s['revokedAt'] == null &&
            (hash == null || s['refreshTokenHash'] == hash)) {
          s['revokedAt'] = now;
        }
      }
    });
    return jsonOk({'loggedOut': true});
  }

  Future<Response> _logoutAll(Request request) async {
    final userId = requireUserId(request);
    var revoked = 0;
    await db.transaction(() {
      final now = DateTime.now().toUtc().toIso8601String();
      for (final s in db.userSessions.values) {
        if (s['userId'] == userId && s['revokedAt'] == null) {
          s['revokedAt'] = now;
          revoked++;
        }
      }
    });
    return jsonOk({'loggedOutAll': true, 'revokedSessions': revoked});
  }

  Future<Response> _me(Request request) async {
    final userId = requireUserId(request);
    final user = db.requireActiveUser(userId);
    return jsonOk({'user': db.selfGlobalUserJson(user)});
  }

  /// Updates onboarding & personalization preferences: character avatar, interests, and location.
  Future<Response> _updatePreferences(Request request) async {
    final userId = requireUserId(request);
    final user = db.requireActiveUser(userId);
    final body = await readJsonBody(request);

    const validCharacters = {
      'kitsune',
      'samurai',
      'mage',
      'mecha',
      'neko',
      'dragon',
      'dj',
      'explorer',
      'lunar_guardian',
      'crimson_blade',
      'star_mechanic',
    };

    await db.transaction(() {
      if (body['avatarCharacter'] is String) {
        final ch = (body['avatarCharacter'] as String).trim().toLowerCase();
        if (validCharacters.contains(ch)) {
          user['avatarCharacter'] = ch;
        }
      }
      if (body['avatarColor'] is String &&
          (body['avatarColor'] as String).startsWith('#')) {
        user['avatarColor'] = (body['avatarColor'] as String).trim();
      }
      if (body['interests'] is List) {
        final cleaned = (body['interests'] as List)
            .map(
              (e) =>
                  BcuisSanitizer.sanitizePlainText(e.toString(), maxLength: 32),
            )
            .where((e) => e.isNotEmpty)
            .toSet()
            .take(10)
            .toList();
        user['interests'] = cleaned;
      }
      if (body['city'] is String) {
        final c = BcuisSanitizer.sanitizePlainText(
          body['city'] as String,
          maxLength: 50,
        );
        if (c.isNotEmpty) user['city'] = c;
      }
      if (body['country'] is String) {
        final co = BcuisSanitizer.sanitizePlainText(
          body['country'] as String,
          maxLength: 50,
        );
        if (co.isNotEmpty) user['country'] = co;
      }
      if (body['region'] is String) {
        final r = (body['region'] as String).trim().toLowerCase();
        if (const {'bolivia', 'latam', 'global'}.contains(r)) {
          user['region'] = r;
        }
      }
      if (body['onboardingCompleted'] is bool) {
        user['onboardingCompleted'] = body['onboardingCompleted'] == true;
      }
    });

    return jsonOk({'user': db.selfGlobalUserJson(user)});
  }

  /// UGC Compliance: Mandatory self-service account deletion + instant session revocation.
  Future<Response> _deleteAccount(Request request) async {
    final userId = requireUserId(request);
    db.requireActiveUser(userId);
    await db.transaction(() {
      final now = DateTime.now().toUtc().toIso8601String();
      final user = db.users[userId]!;
      user['isDeleted'] = true;
      user['email'] = 'deleted_$userId@removed.local';
      user['globalName'] = 'Usuario Eliminado';
      for (final s in db.userSessions.values) {
        if (s['userId'] == userId && s['revokedAt'] == null) {
          s['revokedAt'] = now;
        }
      }
      for (final m in db.communityMembers.values) {
        if (m['globalUserId'] == userId) {
          m['leftAt'] = now;
          m['nickname'] = 'Miembro Eliminado';
          m['bio'] = '';
        }
      }
    });
    return jsonOk({'deleted': true});
  }

  Future<Response> _blockUser(Request request, String targetUserId) async {
    final userId = requireUserId(request);
    db.requireActiveUser(userId);
    if (userId == targetUserId) {
      throw const ApiException(
        400,
        'CANNOT_BLOCK_SELF',
        'No puedes bloquearte a ti mismo.',
      );
    }
    await db.transaction(() {
      db.userBlocks.putIfAbsent(userId, () => <String>{}).add(targetUserId);
    });
    return jsonOk({
      'blocked': true,
      'blockedUserIds': db.userBlocks[userId]!.toList(),
    });
  }

  Future<Response> _unblockUser(Request request, String targetUserId) async {
    final userId = requireUserId(request);
    db.requireActiveUser(userId);
    await db.transaction(() {
      db.userBlocks[userId]?.remove(targetUserId);
    });
    return jsonOk({
      'blocked': false,
      'blockedUserIds': (db.userBlocks[userId] ?? const <String>{}).toList(),
    });
  }
}
