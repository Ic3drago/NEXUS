import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_service.dart';

class CinemaRoomState {
  const CinemaRoomState({
    required this.id,
    required this.title,
    required this.videoUrl,
    required this.sourceType, // 'archive_mp4' | 'youtube'
    required this.isPlaying,
    required this.currentPosition,
    this.hostUserId,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String videoUrl;
  final String sourceType;
  final bool isPlaying;
  final double currentPosition;
  final String? hostUserId;
  final DateTime updatedAt;

  /// Calculates estimated live position accounting for elapsed time since updatedAt
  /// when the room is playing.
  double estimatedLivePosition() {
    if (!isPlaying) return currentPosition;
    final elapsed =
        DateTime.now().toUtc().difference(updatedAt.toUtc()).inMilliseconds /
            1000.0;
    return (currentPosition + elapsed.clamp(0.0, 3600.0)).clamp(0.0, 86400.0);
  }

  factory CinemaRoomState.fromRow(Map<String, dynamic> r) => CinemaRoomState(
        id: (r['id'] as String?) ?? 'sala_principal',
        title: (r['title'] as String?) ?? 'Sala de Cine Comunitaria',
        videoUrl: (r['video_url'] as String?) ?? '',
        sourceType: (r['source_type'] as String?) ?? 'archive_mp4',
        isPlaying: r['is_playing'] == true,
        currentPosition: (r['current_position'] as num?)?.toDouble() ?? 0.0,
        hostUserId: r['host_user_id'] as String?,
        updatedAt: DateTime.tryParse((r['updated_at'] as String?) ?? '') ??
            DateTime.now().toUtc(),
      );
}

class CinemaChatMessage {
  const CinemaChatMessage({
    required this.id,
    required this.roomId,
    required this.senderName,
    required this.content,
    required this.videoTimestamp,
    required this.createdAt,
  });

  final String id;
  final String roomId;
  final String senderName;
  final String content;
  final String videoTimestamp;
  final DateTime createdAt;

  factory CinemaChatMessage.fromRow(Map<String, dynamic> r) =>
      CinemaChatMessage(
        id: (r['id'] ?? '').toString(),
        roomId: (r['room_id'] as String?) ?? 'sala_principal',
        senderName: (r['sender_name'] as String?) ?? 'Invitado',
        content: (r['content'] as String?) ?? '',
        videoTimestamp: (r['video_timestamp'] as String?) ?? '00:00',
        createdAt: DateTime.tryParse((r['created_at'] as String?) ?? '') ??
            DateTime.now(),
      );
}

/// Real-time Watch Party synchronization service powered by Supabase Realtime.
/// Synchronizes video_url, is_playing, current_position, and live room chat.
class CinemaSyncService {
  CinemaSyncService._();
  static final CinemaSyncService instance = CinemaSyncService._();

  SupabaseClient get _client => SupabaseService.instance.client;
  bool get isAvailable => SupabaseService.instance.isReady;

  Future<CinemaRoomState?> fetchRoom(String roomId) async {
    if (!isAvailable) return null;
    final row = await _client
        .from('nexus_cinema_rooms')
        .select()
        .eq('id', roomId)
        .maybeSingle();
    if (row == null) return null;
    return CinemaRoomState.fromRow(row);
  }

  Future<void> updateRoomState({
    required String roomId,
    String? title,
    String? videoUrl,
    String? sourceType,
    bool? isPlaying,
    double? currentPosition,
  }) async {
    if (!isAvailable || SupabaseService.instance.authUser == null) return;
    final payload = <String, dynamic>{
      'id': roomId,
      'host_user_id': SupabaseService.instance.authUser!.id,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    if (title != null) payload['title'] = title;
    if (videoUrl != null) payload['video_url'] = videoUrl;
    if (sourceType != null) payload['source_type'] = sourceType;
    if (isPlaying != null) payload['is_playing'] = isPlaying;
    if (currentPosition != null) payload['current_position'] = currentPosition;

    await _client.from('nexus_cinema_rooms').upsert(payload);
  }

  Future<List<CinemaChatMessage>> fetchMessages(String roomId) async {
    if (!isAvailable) return [];
    final rows = await _client
        .from('nexus_cinema_messages')
        .select()
        .eq('room_id', roomId)
        .order('created_at', ascending: true)
        .limit(100);
    return rows.map<CinemaChatMessage>(CinemaChatMessage.fromRow).toList();
  }

  Future<CinemaChatMessage?> sendMessage({
    required String roomId,
    required String senderName,
    required String content,
    required String videoTimestamp,
  }) async {
    if (!isAvailable || SupabaseService.instance.authUser == null) return null;
    final row = await _client
        .from('nexus_cinema_messages')
        .insert({
          'room_id': roomId,
          'sender_user_id': SupabaseService.instance.authUser!.id,
          'sender_name': senderName,
          'content': content,
          'video_timestamp': videoTimestamp,
        })
        .select()
        .single();
    return CinemaChatMessage.fromRow(row);
  }

  RealtimeChannel? subscribeRoom({
    required String roomId,
    required void Function(CinemaRoomState state) onRoomUpdate,
    required void Function(CinemaChatMessage msg) onNewMessage,
  }) {
    if (!isAvailable) return null;
    final channel = _client.channel('nexus_cinema_$roomId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'nexus_cinema_rooms',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: roomId,
          ),
          callback: (payload) {
            if (payload.newRecord.isNotEmpty) {
              onRoomUpdate(CinemaRoomState.fromRow(payload.newRecord));
            }
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'nexus_cinema_messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'room_id',
            value: roomId,
          ),
          callback: (payload) {
            if (payload.newRecord.isNotEmpty) {
              onNewMessage(CinemaChatMessage.fromRow(payload.newRecord));
            }
          },
        )
        .subscribe();
    return channel;
  }

  void unsubscribe(RealtimeChannel? channel) {
    if (channel != null && isAvailable) {
      _client.removeChannel(channel);
    }
  }
}
