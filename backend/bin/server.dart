import 'package:shelf/shelf_io.dart' as shelf_io;

import 'package:reamino_backend/app.dart';
import 'package:reamino_backend/config/env.dart';

Future<void> main(List<String> args) async {
  final config = EnvConfig.fromEnvironment();
  final app = await ReAminoBackendApp.bootstrap(config);
  final handler = app.buildHandler();

  final server = await shelf_io.serve(handler, config.host, config.port);
  server.autoCompress = true;

  print('=======================================================');
  print(' NEXUS Modular Backend v1.1 ONLINE');
  print(' REST API : http://localhost:${server.port}/api/v1');
  print(' WebSocket: ws://localhost:${server.port}/ws');
  print(' Health   : http://localhost:${server.port}/health');
  print(
    ' Database : ${app.db.usesPostgres ? 'Supabase PostgreSQL 17' : 'Local Atomic JSON (configure DATABASE_URL in .env)'}',
  );
  print(
    ' Storage  : ${app.storage.usesSupabaseStorage ? 'Supabase Storage CDN (${config.supabaseStorageBucket})' : 'Local Disk (/media)'}',
  );
  print('=======================================================');
}
