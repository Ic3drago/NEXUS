import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'config/env.dart';
import 'core/http_utils.dart';
import 'core/middleware.dart';
import 'core/rate_limiter.dart';
import 'core/security.dart';
import 'core/storage_service.dart';
import 'data/database.dart';
import 'data/postgres_adapter.dart';
import 'data/seed.dart';
import 'modules/auth/auth_routes.dart';
import 'modules/billing/billing_routes.dart';
import 'modules/communities/community_routes.dart';
import 'modules/content/content_routes.dart';
import 'modules/events/events_routes.dart';
import 'modules/gamification/economy_routes.dart';
import 'modules/moderation/acm_routes.dart';
import 'modules/quizzes/quiz_routes.dart';
import 'modules/realtime/chat_routes.dart';
import 'modules/realtime/chat_message_limiter.dart';
import 'modules/realtime/ws_hub.dart';
import 'modules/shared_folder/shared_folder_routes.dart';
import 'modules/store/store_routes.dart';

class ReAminoBackendApp {
  ReAminoBackendApp({
    required this.config,
    required this.db,
    required this.security,
    required this.storage,
    required this.wsHub,
    required this.chatMessageLimiter,
  });

  final EnvConfig config;
  final AppDatabase db;
  final SecurityService security;
  final StorageService storage;
  final WsHub wsHub;
  final ChatMessageLimiter chatMessageLimiter;

  static Future<ReAminoBackendApp> bootstrap(EnvConfig config) async {
    config.validate();
    PostgresAdapter? pg;
    if (config.hasPostgres) {
      try {
        pg = await PostgresAdapter.connect(config.databaseUrl);
        print('[DB] Connected to Supabase PostgreSQL 17 pool successfully.');
      } catch (e) {
        if (config.isProduction) rethrow;
        print(
          '[WARN] Could not connect to PostgreSQL ($e). Falling back to local atomic storage.',
        );
      }
    }

    final db = AppDatabase(dataDir: config.dataDir, postgres: pg);
    await db.init();
    final security = SecurityService(config.jwtSecret);
    final storage = StorageService(config: config, localMediaDir: db.mediaDir);
    if (!config.isProduction) {
      await seedDatabaseIfEmpty(db, security);
      await ensureExtendedCatalogSeeded(db);
      await ensureGlobalRichContentSeeded(db);
    }
    final chatMessageLimiter = ChatMessageLimiter();
    final wsHub = WsHub(db, security, chatMessageLimiter);

    return ReAminoBackendApp(
      config: config,
      db: db,
      security: security,
      storage: storage,
      wsHub: wsHub,
      chatMessageLimiter: chatMessageLimiter,
    );
  }

  Handler buildHandler({
    bool enableRequestLogs = true,
    bool enableRateLimit = true,
  }) {
    final apiRouter = Router()
      ..mount('/', AuthModule(db, security).router.call)
      ..mount('/', CommunitiesModule(db).router.call)
      ..mount('/', ContentModule(db, storage).router.call)
      ..mount('/', EconomyModule(db).router.call)
      ..mount('/', ChatModule(db, wsHub, chatMessageLimiter).router.call)
      ..mount('/', AcmModerationModule(db, wsHub).router.call)
      ..mount('/', QuizzesModule(db).router.call)
      ..mount('/', SharedFolderModule(db).router.call)
      ..mount('/', StoreModule(db).router.call)
      ..mount('/', EventsModule(db).router.call)
      ..mount('/', BillingModule(db).router.call);

    final rootRouter = Router()
      ..get('/health', (Request req) {
        return jsonOk({
          'status': 'ok',
          'service': 'nexus-backend',
          'version': '1.1.0',
          'databaseMode': db.usesPostgres
              ? 'supabase_postgres_17'
              : 'local_atomic_json',
          'storageMode': storage.usesSupabaseStorage
              ? 'supabase_storage_cdn'
              : 'local_disk',
          'communitiesCount': db.communities.length,
          'serverTime': DateTime.now().toUtc().toIso8601String(),
        });
      })
      ..get('/ws', wsHub.handler)
      ..get('/media/<fileName>', (Request req, String fileName) async {
        final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '');
        final file = File(
          '${db.mediaDir.path}${Platform.pathSeparator}$safeName',
        );
        if (!file.existsSync()) {
          return jsonError(
            404,
            'MEDIA_NOT_FOUND',
            'Archivo multimedia no encontrado.',
          );
        }
        final ext = safeName.split('.').last.toLowerCase();
        final mime = switch (ext) {
          'jpg' || 'jpeg' => 'image/jpeg',
          'webp' => 'image/webp',
          'gif' => 'image/gif',
          _ => 'image/png',
        };
        return Response.ok(file.openRead(), headers: {'content-type': mime});
      })
      ..mount('/api/v1/', apiRouter.call);

    var pipeline = const Pipeline()
        .addMiddleware(corsMiddleware(allowedOrigins: config.allowedOrigins))
        .addMiddleware(
          rateLimitMiddleware(
            generalLimitPerMinute: config.rateLimitPerMinute,
            authLimitPerMinute: config.authRateLimitPerMinute,
            enabled: enableRateLimit,
            trustedProxyIps: config.trustedProxyIps.toSet(),
          ),
        )
        .addMiddleware(errorHandlerMiddleware())
        .addMiddleware(jwtExtractorMiddleware(security));

    if (enableRequestLogs) {
      pipeline = pipeline.addMiddleware(safeRequestLogMiddleware());
    }

    return pipeline.addHandler(rootRouter.call);
  }
}
