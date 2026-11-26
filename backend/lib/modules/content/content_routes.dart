import 'dart:convert';
import 'dart:typed_data';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/bcuis_sanitizer.dart';
import '../../core/cursor.dart';
import '../../core/http_utils.dart';
import '../../core/middleware.dart';
import '../../core/storage_service.dart';
import '../../data/database.dart';

class ContentModule {
  ContentModule(this.db, this.storage);

  final AppDatabase db;
  final StorageService storage;
  final Uuid _uuid = const Uuid();

  Router get router {
    final r = Router();
    r.get('/communities/<cid>/feed', _getFeed);
    r.post('/communities/<cid>/posts', _createPost);
    r.get('/communities/<cid>/posts/<pid>', _getPost);
    r.delete('/communities/<cid>/posts/<pid>', _deletePost);
    r.post('/communities/<cid>/posts/<pid>/like', _toggleLike);
    r.get('/communities/<cid>/posts/<pid>/comments', _getComments);
    r.post('/communities/<cid>/posts/<pid>/comments', _addComment);
    r.post('/communities/<cid>/posts/<pid>/vote', _votePoll);
    r.post('/communities/<cid>/posts/<pid>/submit-wiki', _submitWiki);
    r.get('/communities/<cid>/posts/<pid>/export.md', _exportMarkdown);
    r.post('/media/upload', _uploadMedia);
    return r;
  }

  Map<String, dynamic> enrichPost(
    Map<String, dynamic> post, {
    required String viewerMemberId,
  }) {
    final pid = post['id'] as String;
    final author = db.communityMembers[post['authorMemberId']];
    final likes = db.postLikes[pid] ?? const <String>{};
    final comments = db.postComments[pid] ?? const [];
    final votesMap = db.pollVotes[pid] ?? const <String, String>{};
    final rawOptions = (post['pollOptions'] as List?) ?? const [];

    final enrichedOptions = rawOptions.map((o) {
      final opt = Map<String, dynamic>.from(o as Map);
      final optId = opt['id'] as String;
      final count = votesMap.values.where((v) => v == optId).length;
      return {
        'id': optId,
        'label': opt['label'],
        'votes': count,
      };
    }).toList();

    return {
      'id': pid,
      'communityId': post['communityId'],
      'postType': post['postType'],
      'title': post['title'],
      'bodyBcuis': post['bodyBcuis'],
      'coverImageUrl': post['coverImageUrl'],
      'tags': List<String>.from((post['tags'] as List?) ?? const []),
      'wikiAttributes': Map<String, String>.from(
        (post['wikiAttributes'] as Map?) ?? const {},
      ),
      'wikiStatus': post['wikiStatus'] ?? 'none',
      'pollOptions': enrichedOptions,
      'myVoteOptionId': votesMap[viewerMemberId],
      'totalVotes': votesMap.length,
      'isFeatured': post['isFeatured'] == true,
      'featuredAt': post['featuredAt'],
      'propsTotal': (post['propsTotal'] as num?)?.toInt() ?? 0,
      'likesCount': likes.length,
      'isLiked': likes.contains(viewerMemberId),
      'commentsCount': comments.length,
      'author': author != null ? db.publicMemberJson(author, viewerMemberId: viewerMemberId) : null,
      'createdAt': post['createdAt'],
    };
  }

  Future<Response> _getFeed(Request request, String cid) async {
    final userId = requireUserId(request);
    final viewer = db.requireCommunityMember(cid, userId);
    final viewerId = viewer['id'] as String;

    final tab = (request.url.queryParameters['tab'] ?? 'latest').toLowerCase();
    final cursor = request.url.queryParameters['cursor'];
    final limit = int.tryParse(request.url.queryParameters['limit'] ?? '') ?? 15;
    final followingSet = db.memberFollows[viewerId] ?? const <String>{};

    final filtered = db.posts.values.where((p) {
      if (p['communityId'] != cid) return false;
      final author = db.communityMembers[p['authorMemberId']];
      if (author != null &&
          (author['isHidden'] == true ||
              db.isBlockedEitherWay(userId, author['globalUserId'] as String))) {
        return false;
      }
      switch (tab) {
        case 'featured':
          return p['isFeatured'] == true;
        case 'following':
          return followingSet.contains(p['authorMemberId']) || p['authorMemberId'] == viewerId;
        case 'wikis':
          return p['postType'] == 'wiki';
        case 'polls':
          return p['postType'] == 'poll';
        case 'latest':
        default:
          return true;
      }
    }).toList();

    // Sort descending by (createdAt, id) for strict keyset cursor pagination (ZERO OFFSET!)
    filtered.sort((a, b) {
      final ta = DateTime.parse(a['createdAt'] as String);
      final tb = DateTime.parse(b['createdAt'] as String);
      final cmp = tb.compareTo(ta);
      if (cmp != 0) return cmp;
      return (b['id'] as String).compareTo(a['id'] as String);
    });

    final page = paginateByCursor<Map<String, dynamic>>(
      sortedDescItems: filtered,
      createdAtOf: (p) => DateTime.parse(p['createdAt'] as String),
      idOf: (p) => p['id'] as String,
      cursor: cursor,
      limit: limit,
    );

    return jsonOk({
      'tab': tab,
      'items': page.items.map((p) => enrichPost(p, viewerMemberId: viewerId)).toList(),
      'nextCursor': page.nextCursor,
      'hasMore': page.hasMore,
    });
  }

  Future<Response> _createPost(Request request, String cid) async {
    final userId = requireUserId(request);
    final author = db.requireCommunityMember(cid, userId);
    final body = await readJsonBody(request);

    final postType = ((body['postType'] as String?) ?? 'blog').toLowerCase();
    if (!const {'blog', 'wiki', 'poll'}.contains(postType)) {
      throw const ApiException(400, 'INVALID_POST_TYPE', 'Tipo inválido. Usa: blog, wiki o poll.');
    }

    final title = BcuisSanitizer.sanitizePlainText((body['title'] as String?) ?? '', maxLength: 140);
    final content = BcuisSanitizer.sanitize((body['bodyBcuis'] as String?) ?? '');
    if (title.length < 3) {
      throw const ApiException(400, 'INVALID_TITLE', 'El título requiere al menos 3 caracteres.');
    }
    if (content.isEmpty) {
      throw const ApiException(400, 'EMPTY_CONTENT', 'El contenido de la publicación no puede estar vacío.');
    }

    final rawTags = (body['tags'] as List?) ?? const [];
    final tags = rawTags
        .map((e) => BcuisSanitizer.sanitizePlainText(e.toString(), maxLength: 24))
        .where((e) => e.isNotEmpty)
        .take(6)
        .toList();

    final wikiAttributes = <String, String>{};
    if (postType == 'wiki' && body['wikiAttributes'] is Map) {
      (body['wikiAttributes'] as Map).forEach((k, v) {
        final ck = BcuisSanitizer.sanitizePlainText(k.toString(), maxLength: 40);
        final cv = BcuisSanitizer.sanitizePlainText(v.toString(), maxLength: 120);
        if (ck.isNotEmpty && cv.isNotEmpty) wikiAttributes[ck] = cv;
      });
    }

    final pollOptions = <Map<String, dynamic>>[];
    if (postType == 'poll') {
      final rawOpts = (body['pollOptions'] as List?) ?? const [];
      for (var i = 0; i < rawOpts.length && i < 6; i++) {
        final label = BcuisSanitizer.sanitizePlainText(rawOpts[i].toString(), maxLength: 80);
        if (label.isNotEmpty) {
          pollOptions.add({'id': 'opt_${i + 1}', 'label': label});
        }
      }
      if (pollOptions.length < 2) {
        throw const ApiException(400, 'INVALID_POLL', 'Una encuesta necesita al menos 2 opciones.');
      }
    }

    final pid = 'post_${_uuid.v4().substring(0, 10)}';
    final now = DateTime.now().toUtc().toIso8601String();

    final created = await db.transaction(() {
      final post = {
        'id': pid,
        'communityId': cid,
        'authorMemberId': author['id'],
        'postType': postType,
        'title': title,
        'bodyBcuis': content,
        'coverImageUrl': body['coverImageUrl'],
        'tags': tags,
        'wikiAttributes': wikiAttributes,
        'wikiStatus': postType == 'wiki' ? 'none' : 'none',
        'pollOptions': pollOptions,
        'isFeatured': false,
        'featuredAt': null,
        'propsTotal': 0,
        'createdAt': now,
      };
      db.posts[pid] = post;
      db.awardRep(author, postType == 'wiki' ? 15 : 10);
      return post;
    });

    return jsonOk(
      {'post': enrichPost(created, viewerMemberId: author['id'] as String)},
      statusCode: 201,
    );
  }

  Future<Response> _getPost(Request request, String cid, String pid) async {
    final userId = requireUserId(request);
    final viewer = db.requireCommunityMember(cid, userId);
    final post = db.posts[pid];
    if (post == null || post['communityId'] != cid) {
      throw const ApiException(404, 'POST_NOT_FOUND', 'Publicación no encontrada en esta comunidad.');
    }
    return jsonOk({'post': enrichPost(post, viewerMemberId: viewer['id'] as String)});
  }

  Future<Response> _deletePost(Request request, String cid, String pid) async {
    final userId = requireUserId(request);
    final viewer = db.requireCommunityMember(cid, userId);
    final post = db.posts[pid];
    if (post == null || post['communityId'] != cid) {
      throw const ApiException(404, 'POST_NOT_FOUND', 'Publicación no encontrada.');
    }
    final isAuthor = post['authorMemberId'] == viewer['id'];
    if (!isAuthor && !isStaffRole(viewer['role'] as String)) {
      throw const ApiException(403, 'FORBIDDEN', 'Solo el autor o el staff pueden eliminar esta publicación.');
    }
    await db.transaction(() {
      db.posts.remove(pid);
      db.postLikes.remove(pid);
      db.postComments.remove(pid);
      db.pollVotes.remove(pid);
    });
    return jsonOk({'deleted': true});
  }

  Future<Response> _toggleLike(Request request, String cid, String pid) async {
    final userId = requireUserId(request);
    final viewer = db.requireCommunityMember(cid, userId);
    final post = db.posts[pid];
    if (post == null || post['communityId'] != cid) {
      throw const ApiException(404, 'POST_NOT_FOUND', 'Publicación no encontrada.');
    }

    final viewerId = viewer['id'] as String;
    final liked = await db.transaction(() {
      final set = db.postLikes.putIfAbsent(pid, () => <String>{});
      final author = db.communityMembers[post['authorMemberId']];
      if (set.contains(viewerId)) {
        set.remove(viewerId);
        return false;
      } else {
        set.add(viewerId);
        if (author != null && author['id'] != viewerId) {
          db.awardRep(author, 2);
        }
        return true;
      }
    });

    return jsonOk({
      'isLiked': liked,
      'likesCount': db.postLikes[pid]?.length ?? 0,
    });
  }

  Future<Response> _getComments(Request request, String cid, String pid) async {
    final userId = requireUserId(request);
    final viewer = db.requireCommunityMember(cid, userId);
    final post = db.posts[pid];
    if (post == null || post['communityId'] != cid) {
      throw const ApiException(404, 'POST_NOT_FOUND', 'Publicación no encontrada.');
    }

    final cursor = request.url.queryParameters['cursor'];
    final limit = int.tryParse(request.url.queryParameters['limit'] ?? '') ?? 20;
    final all = List<Map<String, dynamic>>.from(db.postComments[pid] ?? const [])
      ..sort((a, b) {
        final cmp = (b['createdAt'] as String).compareTo(a['createdAt'] as String);
        if (cmp != 0) return cmp;
        return (b['id'] as String).compareTo(a['id'] as String);
      });

    final page = paginateByCursor<Map<String, dynamic>>(
      sortedDescItems: all,
      createdAtOf: (c) => DateTime.parse(c['createdAt'] as String),
      idOf: (c) => c['id'] as String,
      cursor: cursor,
      limit: limit,
    );

    return jsonOk({
      'items': page.items.map((c) {
        final author = db.communityMembers[c['authorMemberId']];
        return {
          'id': c['id'],
          'body': c['body'],
          'createdAt': c['createdAt'],
          'author': author != null
              ? db.publicMemberJson(author, viewerMemberId: viewer['id'] as String)
              : null,
        };
      }).toList(),
      'nextCursor': page.nextCursor,
      'hasMore': page.hasMore,
    });
  }

  Future<Response> _addComment(Request request, String cid, String pid) async {
    final userId = requireUserId(request);
    final viewer = db.requireCommunityMember(cid, userId);
    final post = db.posts[pid];
    if (post == null || post['communityId'] != cid) {
      throw const ApiException(404, 'POST_NOT_FOUND', 'Publicación no encontrada.');
    }

    final body = await readJsonBody(request);
    final text = BcuisSanitizer.sanitizePlainText((body['body'] as String?) ?? '', maxLength: 600);
    if (text.isEmpty) {
      throw const ApiException(400, 'EMPTY_COMMENT', 'Escribe un comentario.');
    }

    final comment = await db.transaction(() {
      final created = {
        'id': 'cmt_${_uuid.v4().substring(0, 10)}',
        'authorMemberId': viewer['id'],
        'body': text,
        'createdAt': DateTime.now().toUtc().toIso8601String(),
      };
      db.postComments.putIfAbsent(pid, () => []).add(created);
      db.awardRep(viewer, 2);
      return created;
    });

    return jsonOk({
      'comment': {
        ...comment,
        'author': db.publicMemberJson(viewer),
      },
    }, statusCode: 201);
  }

  Future<Response> _votePoll(Request request, String cid, String pid) async {
    final userId = requireUserId(request);
    final viewer = db.requireCommunityMember(cid, userId);
    final post = db.posts[pid];
    if (post == null || post['communityId'] != cid || post['postType'] != 'poll') {
      throw const ApiException(404, 'POLL_NOT_FOUND', 'Encuesta no encontrada.');
    }

    final body = await readJsonBody(request);
    final optionId = (body['optionId'] as String?) ?? '';
    final options = (post['pollOptions'] as List?) ?? const [];
    final exists = options.any((o) => (o as Map)['id'] == optionId);
    if (!exists) {
      throw const ApiException(400, 'INVALID_OPTION', 'Opción de encuesta inválida.');
    }

    await db.transaction(() {
      db.pollVotes.putIfAbsent(pid, () => <String, String>{})[viewer['id'] as String] = optionId;
      db.awardRep(viewer, 1);
    });

    return jsonOk({'post': enrichPost(post, viewerMemberId: viewer['id'] as String)});
  }

  Future<Response> _submitWiki(Request request, String cid, String pid) async {
    final userId = requireUserId(request);
    final viewer = db.requireCommunityMember(cid, userId);
    final post = db.posts[pid];
    if (post == null || post['communityId'] != cid || post['postType'] != 'wiki') {
      throw const ApiException(404, 'WIKI_NOT_FOUND', 'Entrada Wiki no encontrada.');
    }
    if (post['authorMemberId'] != viewer['id'] && !isStaffRole(viewer['role'] as String)) {
      throw const ApiException(403, 'FORBIDDEN', 'Solo el autor puede enviar esta Wiki al Catálogo.');
    }
    if (post['wikiStatus'] == 'approved') {
      return jsonOk({'post': enrichPost(post, viewerMemberId: viewer['id'] as String)});
    }

    await db.transaction(() {
      post['wikiStatus'] = 'submitted';
      final rid = 'rep_${_uuid.v4().substring(0, 10)}';
      db.moderationReports[rid] = {
        'id': rid,
        'communityId': cid,
        'reporterMemberId': viewer['id'],
        'targetType': 'post',
        'targetId': pid,
        'reason': 'Envío de Wiki al Catálogo Dorado: "${post['title']}"',
        'status': 'open',
        'createdAt': DateTime.now().toUtc().toIso8601String(),
      };
    });

    return jsonOk({'post': enrichPost(post, viewerMemberId: viewer['id'] as String)});
  }

  Future<Response> _exportMarkdown(Request request, String cid, String pid) async {
    final userId = requireUserId(request);
    db.requireCommunityMember(cid, userId);
    final comm = db.requireCommunity(cid);
    final post = db.posts[pid];
    if (post == null || post['communityId'] != cid) {
      throw const ApiException(404, 'POST_NOT_FOUND', 'Publicación no encontrada.');
    }
    final author = db.communityMembers[post['authorMemberId']];

    final md = BcuisSanitizer.exportToMarkdown(
      title: post['title'] as String,
      postType: post['postType'] as String,
      authorNickname: (author?['nickname'] as String?) ?? 'Anónimo',
      communityName: comm['name'] as String,
      createdAt: DateTime.parse(post['createdAt'] as String),
      bodyBcuis: post['bodyBcuis'] as String,
      wikiAttributes: Map<String, String>.from(
        (post['wikiAttributes'] as Map?) ?? const {},
      ),
      tags: List<String>.from((post['tags'] as List?) ?? const []),
      wikiStatus: post['wikiStatus'] as String?,
    );

    final accept = request.headers['accept'] ?? '';
    if (accept.contains('text/markdown')) {
      return Response.ok(
        md,
        headers: const {'content-type': 'text/markdown; charset=utf-8'},
      );
    }
    return jsonOk({
      'filename': '${post['id']}.md',
      'markdown': md,
    });
  }

  Future<Response> _uploadMedia(Request request) async {
    requireUserId(request);
    final body = await readJsonBody(request);
    final b64 = (body['base64Data'] as String?) ?? '';
    final ext = ((body['extension'] as String?) ?? 'png')
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]'), '');

    if (b64.isEmpty) {
      throw const ApiException(400, 'EMPTY_MEDIA', 'Adjunta el archivo en base64.');
    }
    final bytes = base64Decode(b64);
    if (bytes.length > 5 * 1024 * 1024) {
      throw const ApiException(413, 'FILE_TOO_LARGE', 'El archivo excede el límite de 5 MB.');
    }

    final safeExt = const {'png', 'jpg', 'jpeg', 'webp', 'gif'}.contains(ext) ? ext : 'png';
    final mime = switch (safeExt) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      _ => 'image/png',
    };
    final fileName = 'med_${_uuid.v4().substring(0, 12)}.$safeExt';
    final uploaded = await storage.uploadBytes(
      fileName: fileName,
      bytes: Uint8List.fromList(bytes),
      contentType: mime,
    );

    return jsonOk({
      'mediaId': uploaded.mediaId,
      'url': uploaded.url,
      'sizeBytes': uploaded.sizeBytes,
      'provider': uploaded.provider,
    }, statusCode: 201);
  }
}
