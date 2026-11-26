import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/bcuis_sanitizer.dart';
import '../../core/cursor.dart';
import '../../core/http_utils.dart';
import '../../core/middleware.dart';
import '../../data/database.dart';

class SharedFolderModule {
  SharedFolderModule(this.db);

  final AppDatabase db;
  final Uuid _uuid = const Uuid();

  Router get router {
    final r = Router();
    r.get('/communities/<cid>/shared-folder', _getSharedFolder);
    r.post('/communities/<cid>/shared-folder/albums', _createAlbum);
    r.post('/communities/<cid>/shared-folder/items', _addMediaItem);
    r.post('/communities/<cid>/shared-folder/items/<itemId>/like', _toggleLike);
    r.delete('/communities/<cid>/shared-folder/items/<itemId>', _deleteItem);
    return r;
  }

  Map<String, dynamic> _enrichItem(Map<String, dynamic> item, String viewerMemberId) {
    final id = item['id'] as String;
    final uploader = db.communityMembers[item['uploaderMemberId']];
    final likes = db.sharedMediaLikes[id] ?? const <String>{};
    final album = item['albumId'] != null ? db.sharedAlbums[item['albumId']] : null;

    return {
      'id': id,
      'communityId': item['communityId'],
      'albumId': item['albumId'],
      'albumTitle': album?['title'],
      'title': item['title'],
      'imageUrl': item['imageUrl'],
      'likesCount': likes.length,
      'isLiked': likes.contains(viewerMemberId),
      'uploader': uploader != null
          ? db.publicMemberJson(uploader, viewerMemberId: viewerMemberId)
          : null,
      'createdAt': item['createdAt'],
    };
  }

  Future<Response> _getSharedFolder(Request request, String cid) async {
    final userId = requireUserId(request);
    final viewer = db.requireCommunityMember(cid, userId);
    final viewerId = viewer['id'] as String;

    final albumId = request.url.queryParameters['albumId'];
    final cursor = request.url.queryParameters['cursor'];
    final limit = int.tryParse(request.url.queryParameters['limit'] ?? '') ?? 20;

    final albums = db.sharedAlbums.values
        .where((a) => a['communityId'] == cid)
        .map((a) {
          final aid = a['id'] as String;
          final count = db.sharedMedia.values
              .where((m) => m['communityId'] == cid && m['albumId'] == aid)
              .length;
          return {
            ...a,
            'itemCount': count,
          };
        })
        .toList()
      ..sort((a, b) => (b['createdAt'] as String).compareTo(a['createdAt'] as String));

    final items = db.sharedMedia.values.where((m) {
      if (m['communityId'] != cid) return false;
      if (albumId != null && albumId.isNotEmpty && m['albumId'] != albumId) return false;
      return true;
    }).toList()
      ..sort((a, b) {
        final cmp = (b['createdAt'] as String).compareTo(a['createdAt'] as String);
        if (cmp != 0) return cmp;
        return (b['id'] as String).compareTo(a['id'] as String);
      });

    final page = paginateByCursor<Map<String, dynamic>>(
      sortedDescItems: items,
      createdAtOf: (m) => DateTime.parse(m['createdAt'] as String),
      idOf: (m) => m['id'] as String,
      cursor: cursor,
      limit: limit,
    );

    return jsonOk({
      'albums': albums,
      'items': page.items.map((m) => _enrichItem(m, viewerId)).toList(),
      'nextCursor': page.nextCursor,
      'hasMore': page.hasMore,
    });
  }

  Future<Response> _createAlbum(Request request, String cid) async {
    final userId = requireUserId(request);
    final creator = db.requireCommunityMember(cid, userId);
    final body = await readJsonBody(request);

    final title = BcuisSanitizer.sanitizePlainText((body['title'] as String?) ?? '', maxLength: 60);
    final desc =
        BcuisSanitizer.sanitizePlainText((body['description'] as String?) ?? '', maxLength: 200);
    if (title.length < 2) {
      throw const ApiException(400, 'INVALID_TITLE', 'El nombre del álbum requiere al menos 2 caracteres.');
    }

    final aid = 'alb_${_uuid.v4().substring(0, 10)}';
    final created = await db.transaction(() {
      final alb = {
        'id': aid,
        'communityId': cid,
        'creatorMemberId': creator['id'],
        'title': title,
        'description': desc,
        'createdAt': DateTime.now().toUtc().toIso8601String(),
      };
      db.sharedAlbums[aid] = alb;
      return alb;
    });

    return jsonOk({'album': {...created, 'itemCount': 0}}, statusCode: 201);
  }

  Future<Response> _addMediaItem(Request request, String cid) async {
    final userId = requireUserId(request);
    final uploader = db.requireCommunityMember(cid, userId);
    final body = await readJsonBody(request);

    final title = BcuisSanitizer.sanitizePlainText((body['title'] as String?) ?? '', maxLength: 80);
    final imageUrl = (body['imageUrl'] as String?)?.trim() ?? '';
    final albumId = (body['albumId'] as String?)?.trim();

    if (imageUrl.isEmpty || (!imageUrl.startsWith('http') && !imageUrl.startsWith('/media/'))) {
      throw const ApiException(400, 'INVALID_IMAGE_URL', 'Proporciona una URL válida o sube una foto.');
    }
    if (albumId != null && albumId.isNotEmpty) {
      final alb = db.sharedAlbums[albumId];
      if (alb == null || alb['communityId'] != cid) {
        throw const ApiException(404, 'ALBUM_NOT_FOUND', 'Álbum no encontrado en esta comunidad.');
      }
    }

    final itemId = 'smed_${_uuid.v4().substring(0, 10)}';
    final created = await db.transaction(() {
      final item = {
        'id': itemId,
        'communityId': cid,
        'albumId': (albumId == null || albumId.isEmpty) ? null : albumId,
        'uploaderMemberId': uploader['id'],
        'title': title.isEmpty ? 'Aporte a la Carpeta Compartida' : title,
        'imageUrl': imageUrl,
        'createdAt': DateTime.now().toUtc().toIso8601String(),
      };
      db.sharedMedia[itemId] = item;
      db.awardRep(uploader, 4);
      return item;
    });

    return jsonOk(
      {'item': _enrichItem(created, uploader['id'] as String)},
      statusCode: 201,
    );
  }

  Future<Response> _toggleLike(Request request, String cid, String itemId) async {
    final userId = requireUserId(request);
    final viewer = db.requireCommunityMember(cid, userId);
    final item = db.sharedMedia[itemId];
    if (item == null || item['communityId'] != cid) {
      throw const ApiException(404, 'ITEM_NOT_FOUND', 'Imagen no encontrada.');
    }

    final viewerId = viewer['id'] as String;
    final liked = await db.transaction(() {
      final set = db.sharedMediaLikes.putIfAbsent(itemId, () => <String>{});
      if (set.contains(viewerId)) {
        set.remove(viewerId);
        return false;
      } else {
        set.add(viewerId);
        final uploader = db.communityMembers[item['uploaderMemberId']];
        if (uploader != null && uploader['id'] != viewerId) {
          db.awardRep(uploader, 2);
        }
        return true;
      }
    });

    return jsonOk({
      'isLiked': liked,
      'likesCount': db.sharedMediaLikes[itemId]?.length ?? 0,
    });
  }

  Future<Response> _deleteItem(Request request, String cid, String itemId) async {
    final userId = requireUserId(request);
    final viewer = db.requireCommunityMember(cid, userId);
    final item = db.sharedMedia[itemId];
    if (item == null || item['communityId'] != cid) {
      throw const ApiException(404, 'ITEM_NOT_FOUND', 'Imagen no encontrada.');
    }
    if (item['uploaderMemberId'] != viewer['id'] && !isStaffRole(viewer['role'] as String)) {
      throw const ApiException(403, 'FORBIDDEN', 'Solo el autor o staff pueden eliminar esta imagen.');
    }
    await db.transaction(() {
      db.sharedMedia.remove(itemId);
      db.sharedMediaLikes.remove(itemId);
    });
    return jsonOk({'deleted': true});
  }
}
