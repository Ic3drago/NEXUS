import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/bcuis_sanitizer.dart';
import '../../core/cursor.dart';
import '../../core/http_utils.dart';
import '../../core/middleware.dart';
import '../../data/database.dart';

class QuizzesModule {
  QuizzesModule(this.db);

  final AppDatabase db;
  final Uuid _uuid = const Uuid();

  Router get router {
    final r = Router();
    r.get('/communities/<cid>/quizzes', _listQuizzes);
    r.post('/communities/<cid>/quizzes', _createQuiz);
    r.get('/communities/<cid>/quizzes/<qid>', _getQuizForPlay);
    r.post('/communities/<cid>/quizzes/<qid>/submit', _submitQuiz);
    r.get('/communities/<cid>/quizzes/<qid>/leaderboard', _getLeaderboard);
    return r;
  }

  Map<String, dynamic> _quizSummary(Map<String, dynamic> q, String viewerMemberId) {
    final qid = q['id'] as String;
    final author = db.communityMembers[q['authorMemberId']];
    final attempts = db.quizAttempts[qid] ?? const [];
    final myBest = attempts
        .where((a) => a['memberId'] == viewerMemberId)
        .map((a) => (a['score'] as num).toInt())
        .fold<int?>(null, (prev, s) => prev == null || s > prev ? s : prev);
    final topScore = attempts
        .map((a) => (a['score'] as num).toInt())
        .fold<int>(0, (prev, s) => s > prev ? s : prev);

    return {
      'id': qid,
      'communityId': q['communityId'],
      'title': q['title'],
      'description': q['description'] ?? '',
      'coverImageUrl': q['coverImageUrl'],
      'questionCount': ((q['questions'] as List?) ?? const []).length,
      'playsCount': attempts.length,
      'topScore': topScore,
      'myBestScore': myBest,
      'author': author != null ? db.publicMemberJson(author, viewerMemberId: viewerMemberId) : null,
      'createdAt': q['createdAt'],
    };
  }

  Future<Response> _listQuizzes(Request request, String cid) async {
    final userId = requireUserId(request);
    final viewer = db.requireCommunityMember(cid, userId);
    final cursor = request.url.queryParameters['cursor'];
    final limit = int.tryParse(request.url.queryParameters['limit'] ?? '') ?? 15;

    final list = db.quizzes.values.where((q) => q['communityId'] == cid).toList()
      ..sort((a, b) {
        final cmp = (b['createdAt'] as String).compareTo(a['createdAt'] as String);
        if (cmp != 0) return cmp;
        return (b['id'] as String).compareTo(a['id'] as String);
      });

    final page = paginateByCursor<Map<String, dynamic>>(
      sortedDescItems: list,
      createdAtOf: (q) => DateTime.parse(q['createdAt'] as String),
      idOf: (q) => q['id'] as String,
      cursor: cursor,
      limit: limit,
    );

    return jsonOk({
      'items': page.items.map((q) => _quizSummary(q, viewer['id'] as String)).toList(),
      'nextCursor': page.nextCursor,
      'hasMore': page.hasMore,
    });
  }

  Future<Response> _createQuiz(Request request, String cid) async {
    final userId = requireUserId(request);
    final author = db.requireCommunityMember(cid, userId);
    final body = await readJsonBody(request);

    final title = BcuisSanitizer.sanitizePlainText((body['title'] as String?) ?? '', maxLength: 100);
    final description =
        BcuisSanitizer.sanitizePlainText((body['description'] as String?) ?? '', maxLength: 300);
    final rawQuestions = (body['questions'] as List?) ?? const [];

    if (title.length < 3) {
      throw const ApiException(400, 'INVALID_TITLE', 'El título del Quiz requiere al menos 3 caracteres.');
    }
    if (rawQuestions.length < 2 || rawQuestions.length > 20) {
      throw const ApiException(400, 'INVALID_QUESTIONS', 'Un Quiz debe tener entre 2 y 20 preguntas.');
    }

    final cleanQuestions = <Map<String, dynamic>>[];
    for (var i = 0; i < rawQuestions.length; i++) {
      final q = rawQuestions[i] as Map;
      final prompt = BcuisSanitizer.sanitizePlainText((q['prompt'] as String?) ?? '', maxLength: 200);
      final opts = ((q['options'] as List?) ?? const [])
          .map((o) => BcuisSanitizer.sanitizePlainText(o.toString(), maxLength: 80))
          .where((o) => o.isNotEmpty)
          .take(4)
          .toList();
      final correctIdx = (q['correctIndex'] as num?)?.toInt() ?? 0;
      final timeLimitSec = ((q['timeLimitSec'] as num?)?.toInt() ?? 15).clamp(5, 60);

      if (prompt.length < 3 || opts.length < 2 || correctIdx < 0 || correctIdx >= opts.length) {
        throw ApiException(
          400,
          'INVALID_QUESTION',
          'Pregunta #${i + 1} inválida: necesita enunciado, al menos 2 opciones y respuesta válida.',
        );
      }
      cleanQuestions.add({
        'id': 'qq_${i + 1}',
        'prompt': prompt,
        'options': opts,
        'correctIndex': correctIdx,
        'timeLimitSec': timeLimitSec,
      });
    }

    final qid = 'quiz_${_uuid.v4().substring(0, 10)}';
    final now = DateTime.now().toUtc().toIso8601String();

    final created = await db.transaction(() {
      final quiz = {
        'id': qid,
        'communityId': cid,
        'authorMemberId': author['id'],
        'title': title,
        'description': description,
        'coverImageUrl': body['coverImageUrl'],
        'questions': cleanQuestions,
        'createdAt': now,
      };
      db.quizzes[qid] = quiz;
      db.quizAttempts[qid] = [];
      db.awardRep(author, 15);
      return quiz;
    });

    return jsonOk({'quiz': _quizSummary(created, author['id'] as String)}, statusCode: 201);
  }

  /// Anti-cheat projection: returns questions WITHOUT `correctIndex`!
  Future<Response> _getQuizForPlay(Request request, String cid, String qid) async {
    final userId = requireUserId(request);
    final viewer = db.requireCommunityMember(cid, userId);
    final quiz = db.quizzes[qid];
    if (quiz == null || quiz['communityId'] != cid) {
      throw const ApiException(404, 'QUIZ_NOT_FOUND', 'Quiz no encontrado en esta comunidad.');
    }

    final safeQuestions = ((quiz['questions'] as List?) ?? const []).map((raw) {
      final q = raw as Map;
      return {
        'id': q['id'],
        'prompt': q['prompt'],
        'options': List<String>.from(q['options'] as List),
        'timeLimitSec': q['timeLimitSec'] ?? 15,
      };
    }).toList();

    return jsonOk({
      'quiz': {
        ..._quizSummary(quiz, viewer['id'] as String),
        'questions': safeQuestions,
      },
    });
  }

  Future<Response> _submitQuiz(Request request, String cid, String qid) async {
    final userId = requireUserId(request);
    final player = db.requireCommunityMember(cid, userId);
    final quiz = db.quizzes[qid];
    if (quiz == null || quiz['communityId'] != cid) {
      throw const ApiException(404, 'QUIZ_NOT_FOUND', 'Quiz no encontrado.');
    }

    final body = await readJsonBody(request);
    final answers = (body['answers'] as List?) ?? const [];
    final elapsedMs = ((body['elapsedMs'] as num?)?.toInt() ?? 10000).clamp(500, 600000);
    final questions = (quiz['questions'] as List?) ?? const [];

    var correctCount = 0;
    final breakdown = <Map<String, dynamic>>[];

    for (var i = 0; i < questions.length; i++) {
      final q = questions[i] as Map;
      final expected = (q['correctIndex'] as num).toInt();
      final given = i < answers.length && answers[i] is num ? (answers[i] as num).toInt() : -1;
      final isCorrect = given == expected;
      if (isCorrect) correctCount++;
      breakdown.add({
        'questionId': q['id'],
        'selectedIndex': given,
        'correctIndex': expected,
        'isCorrect': isCorrect,
      });
    }

    // Score formula: 100 pts per correct answer + speed bonus up to 40 pts per correct answer
    final maxExpectedMs = questions.length * 15000;
    final speedRatio = ((maxExpectedMs - elapsedMs) / maxExpectedMs).clamp(0.0, 1.0);
    final score = correctCount * 100 + (correctCount * 40 * speedRatio).round();
    final repAwarded = (correctCount * 3).clamp(2, 30);

    final attempt = await db.transaction(() {
      final created = {
        'id': 'att_${_uuid.v4().substring(0, 10)}',
        'quizId': qid,
        'communityId': cid,
        'memberId': player['id'],
        'correctCount': correctCount,
        'totalQuestions': questions.length,
        'score': score,
        'elapsedMs': elapsedMs,
        'createdAt': DateTime.now().toUtc().toIso8601String(),
      };
      db.quizAttempts.putIfAbsent(qid, () => []).add(created);
      db.awardRep(player, repAwarded);
      return created;
    });

    return jsonOk({
      'attempt': attempt,
      'repAwarded': repAwarded,
      'breakdown': breakdown,
      'leaderboard': _buildLeaderboard(qid, player['id'] as String),
    });
  }

  List<Map<String, dynamic>> _buildLeaderboard(String qid, String viewerMemberId) {
    final all = db.quizAttempts[qid] ?? const [];
    // Keep highest score per member
    final bestByMember = <String, Map<String, dynamic>>{};
    for (final a in all) {
      final mid = a['memberId'] as String;
      final cur = bestByMember[mid];
      if (cur == null ||
          (a['score'] as num) > (cur['score'] as num) ||
          ((a['score'] as num) == (cur['score'] as num) &&
              (a['elapsedMs'] as num) < (cur['elapsedMs'] as num))) {
        bestByMember[mid] = a;
      }
    }

    final sorted = bestByMember.values.toList()
      ..sort((a, b) {
        final cmp = (b['score'] as num).compareTo(a['score'] as num);
        if (cmp != 0) return cmp;
        return (a['elapsedMs'] as num).compareTo(b['elapsedMs'] as num);
      });

    return sorted.take(20).toList().asMap().entries.map((entry) {
      final rank = entry.key + 1;
      final a = entry.value;
      final member = db.communityMembers[a['memberId']];
      return {
        'rank': rank,
        'score': a['score'],
        'correctCount': a['correctCount'],
        'totalQuestions': a['totalQuestions'],
        'elapsedMs': a['elapsedMs'],
        'member': member != null
            ? db.publicMemberJson(member, viewerMemberId: viewerMemberId)
            : null,
      };
    }).toList();
  }

  Future<Response> _getLeaderboard(Request request, String cid, String qid) async {
    final userId = requireUserId(request);
    final viewer = db.requireCommunityMember(cid, userId);
    final quiz = db.quizzes[qid];
    if (quiz == null || quiz['communityId'] != cid) {
      throw const ApiException(404, 'QUIZ_NOT_FOUND', 'Quiz no encontrado.');
    }
    return jsonOk({'leaderboard': _buildLeaderboard(qid, viewer['id'] as String)});
  }
}
