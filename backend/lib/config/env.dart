import 'dart:io';

class EnvConfig {
  EnvConfig({
    required this.host,
    required this.port,
    required this.jwtSecret,
    required this.dataDir,
    this.databaseUrl,
    this.supabaseUrl,
    this.supabaseServiceRoleKey,
    this.supabaseStorageBucket = 'reamino-media',
    this.rateLimitPerMinute = 120,
    this.authRateLimitPerMinute = 10,
    this.environment = 'development',
    this.allowedOrigins = const [],
    this.trustedProxyIps = const [],
  });

  final String host;
  final int port;
  final String jwtSecret;
  final String dataDir;
  final String? databaseUrl;
  final String? supabaseUrl;
  final String? supabaseServiceRoleKey;
  final String supabaseStorageBucket;
  final int rateLimitPerMinute;
  final int authRateLimitPerMinute;
  final String environment;
  final List<String> allowedOrigins;
  final List<String> trustedProxyIps;

  bool get hasPostgres => databaseUrl != null && databaseUrl!.trim().isNotEmpty;
  bool get isProduction => environment.toLowerCase() == 'production';
  bool get hasSupabaseStorage =>
      supabaseUrl != null &&
      supabaseUrl!.trim().isNotEmpty &&
      supabaseServiceRoleKey != null &&
      supabaseServiceRoleKey!.trim().isNotEmpty;

  void validate() {
    if (rateLimitPerMinute < 1 || authRateLimitPerMinute < 1) {
      throw StateError('Rate limits must be positive.');
    }
    if (!isProduction) return;
    if (jwtSecret.length < 64 ||
        jwtSecret.contains('change_in_prod') ||
        jwtSecret.contains('dev_super_secret')) {
      throw StateError(
        'Production requires a unique REAMINO_JWT_SECRET of at least 64 characters.',
      );
    }
    if (!hasPostgres) {
      throw StateError(
        'Production requires DATABASE_URL; local JSON storage is not supported.',
      );
    }
    if (allowedOrigins.isEmpty || allowedOrigins.contains('*')) {
      throw StateError(
        'Production requires explicit CORS_ALLOWED_ORIGINS; wildcard CORS is disabled.',
      );
    }
  }

  factory EnvConfig.fromEnvironment({
    String? overrideDataDir,
    int? overridePort,
    String envFilePath = '.env',
  }) {
    final fileVars = _loadDotEnv(envFilePath);
    String? readVar(String key) {
      final sys = Platform.environment[key];
      if (sys != null && sys.trim().isNotEmpty) return sys.trim();
      final f = fileVars[key];
      if (f != null && f.trim().isNotEmpty) return f.trim();
      return null;
    }

    return EnvConfig(
      host: readVar('REAMINO_HOST') ?? '0.0.0.0',
      port:
          overridePort ??
          int.tryParse(readVar('REAMINO_PORT') ?? readVar('PORT') ?? '') ??
          8080,
      jwtSecret:
          readVar('REAMINO_JWT_SECRET') ??
          'reamino_dev_super_secret_change_in_prod_2026_cleanroom',
      dataDir: overrideDataDir ?? readVar('REAMINO_DATA_DIR') ?? 'data',
      databaseUrl: readVar('DATABASE_URL'),
      supabaseUrl: readVar('SUPABASE_URL'),
      supabaseServiceRoleKey: readVar('SUPABASE_SERVICE_ROLE_KEY'),
      supabaseStorageBucket:
          readVar('SUPABASE_STORAGE_BUCKET') ?? 'reamino-media',
      rateLimitPerMinute:
          int.tryParse(readVar('RATE_LIMIT_PER_MIN') ?? '') ?? 120,
      authRateLimitPerMinute:
          int.tryParse(readVar('AUTH_RATE_LIMIT_PER_MIN') ?? '') ?? 10,
      environment: readVar('REAMINO_ENV') ?? 'development',
      allowedOrigins: (readVar('CORS_ALLOWED_ORIGINS') ?? '')
          .split(',')
          .map((origin) => origin.trim())
          .where((origin) => origin.isNotEmpty)
          .toSet()
          .toList(),
      trustedProxyIps: (readVar('TRUSTED_PROXY_IPS') ?? '')
          .split(',')
          .map((ip) => ip.trim())
          .where((ip) => ip.isNotEmpty)
          .toSet()
          .toList(),
    );
  }

  static Map<String, String> _loadDotEnv(String path) {
    final file = File(path);
    if (!file.existsSync()) return const {};
    final map = <String, String>{};
    for (final rawLine in file.readAsLinesSync()) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final idx = line.indexOf('=');
      if (idx <= 0) continue;
      final key = line.substring(0, idx).trim();
      var value = line.substring(idx + 1).trim();
      if ((value.startsWith('"') && value.endsWith('"')) ||
          (value.startsWith("'") && value.endsWith("'"))) {
        value = value.substring(1, value.length - 1);
      }
      map[key] = value;
    }
    return map;
  }
}
