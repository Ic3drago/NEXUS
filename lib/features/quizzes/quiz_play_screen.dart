import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';

class QuizPlayScreen extends StatefulWidget {
  const QuizPlayScreen({
    super.key,
    required this.appState,
    required this.community,
    required this.quizSummary,
  });

  final AppState appState;
  final Community community;
  final QuizSummary quizSummary;

  @override
  State<QuizPlayScreen> createState() => _QuizPlayScreenState();
}

class _QuizPlayScreenState extends State<QuizPlayScreen> {
  bool _loading = true;
  bool _playing = false;
  bool _finished = false;

  List<QuizQuestion> _questions = [];
  List<QuizLeaderboardEntry> _leaderboard = [];

  int _currentIndex = 0;
  int _secondsLeft = 15;
  final List<int> _answers = [];
  final Stopwatch _stopwatch = Stopwatch();
  Timer? _countdownTimer;

  int _lastScore = 0;
  int _lastCorrect = 0;
  int _lastRep = 0;

  @override
  void initState() {
    super.initState();
    _loadQuizAndBoard();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadQuizAndBoard() async {
    try {
      final results = await Future.wait([
        widget.appState.api
            .get('/api/v1/communities/${widget.community.id}/quizzes/${widget.quizSummary.id}'),
        widget.appState.api.get(
          '/api/v1/communities/${widget.community.id}/quizzes/${widget.quizSummary.id}/leaderboard',
        ),
      ]);
      final quizMap = Map<String, dynamic>.from(results[0]['quiz'] as Map);
      final qs = ((quizMap['questions'] as List?) ?? const [])
          .map((e) => QuizQuestion.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      final lb = ((results[1]['leaderboard'] as List?) ?? const [])
          .map((e) => QuizLeaderboardEntry.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();

      if (mounted) {
        setState(() {
          _questions = qs;
          _leaderboard = lb;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  void _startQuiz() {
    if (_questions.isEmpty) return;
    _answers.clear();
    _stopwatch
      ..reset()
      ..start();
    setState(() {
      _playing = true;
      _finished = false;
      _currentIndex = 0;
      _secondsLeft = _questions.first.timeLimitSec;
    });
    _startQuestionTimer();
  }

  void _startQuestionTimer() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        _selectAnswer(-1); // Time expired
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  Future<void> _selectAnswer(int optionIndex) async {
    _countdownTimer?.cancel();
    _answers.add(optionIndex);

    if (_currentIndex + 1 < _questions.length) {
      setState(() {
        _currentIndex++;
        _secondsLeft = _questions[_currentIndex].timeLimitSec;
      });
      _startQuestionTimer();
    } else {
      _stopwatch.stop();
      setState(() {
        _playing = false;
        _loading = true;
      });
      try {
        final res = await widget.appState.api.post(
          '/api/v1/communities/${widget.community.id}/quizzes/${widget.quizSummary.id}/submit',
          body: {
            'answers': _answers,
            'elapsedMs': _stopwatch.elapsedMilliseconds,
          },
        );
        final att = Map<String, dynamic>.from(res['attempt'] as Map);
        final lb = ((res['leaderboard'] as List?) ?? const [])
            .map((e) => QuizLeaderboardEntry.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        if (mounted) {
          setState(() {
            _lastScore = (att['score'] as num).toInt();
            _lastCorrect = (att['correctCount'] as num).toInt();
            _lastRep = (res['repAwarded'] as num?)?.toInt() ?? 0;
            _leaderboard = lb;
            _finished = true;
            _loading = false;
          });
        }
      } catch (e) {
        if (mounted) {
          setState(() => _loading = false);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = parseHexColor(widget.community.primaryColor);
    final accent = parseHexColor(widget.community.accentColor);

    return Scaffold(
      appBar: AppBar(title: const Text('Quiz Interactivo')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _playing
              ? _buildQuestionView(primary)
              : _buildOverviewOrResults(primary, accent),
    );
  }

  Widget _buildQuestionView(Color primary) {
    final q = _questions[_currentIndex];
    final progress = _secondsLeft / q.timeLimitSec;

    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Pregunta ${_currentIndex + 1} de ${_questions.length}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              Chip(
                avatar: Icon(
                  Icons.timer_rounded,
                  size: 16,
                  color: _secondsLeft <= 5 ? Colors.redAccent : primary,
                ),
                label: Text(
                  '${_secondsLeft}s',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: _secondsLeft <= 5 ? Colors.redAccent : null,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              minHeight: 8,
              color: _secondsLeft <= 5 ? Colors.redAccent : primary,
            ),
          ),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Text(
                q.prompt,
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w900),
              ),
            ),
          ),
          const SizedBox(height: 20),
          for (var i = 0; i < q.options.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: FilledButton.tonal(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 18),
                  alignment: Alignment.centerLeft,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () => _selectAnswer(i),
                child: Text(
                  '${String.fromCharCode(65 + i)}.  ${q.options[i]}',
                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildOverviewOrResults(Color primary, Color accent) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [primary, accent]),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _finished ? 'QUIZ COMPLETADO' : 'DESAFÍO QUIZ',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                widget.quizSummary.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              if (_finished)
                Text(
                  'Puntaje: $_lastScore pts • Aciertos: $_lastCorrect/${_questions.length} • +$_lastRep REP',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                )
              else
                Text(
                  widget.quizSummary.description.isEmpty
                      ? '${_questions.length} preguntas contrarreloj. ¡Responde rápido para ganar bono de velocidad!'
                      : widget.quizSummary.description,
                  style: const TextStyle(color: Colors.white70),
                ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: primary,
                ),
                onPressed: _startQuiz,
                icon: Icon(_finished ? Icons.replay_rounded : Icons.play_arrow_rounded),
                label: Text(_finished ? 'Volver a Jugar' : 'Empezar Quiz (${_questions.length} preguntas)'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Ranking de la Comunidad (Top Mejores)',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        if (_leaderboard.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('Sé el primero en marcar récord en este Quiz.'),
            ),
          )
        else
          ..._leaderboard.map(
            (e) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: e.rank == 1
                      ? const Color(0xFFD4AF37)
                      : e.rank == 2
                          ? Colors.blueGrey
                          : e.rank == 3
                              ? Colors.brown
                              : primary.withValues(alpha: 0.2),
                  child: Text(
                    '#${e.rank}',
                    style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white),
                  ),
                ),
                title: Text(
                  e.member?.nickname ?? 'Jugador',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  '${e.correctCount}/${e.totalQuestions} aciertos • ${(e.elapsedMs / 1000).toStringAsFixed(1)}s',
                ),
                trailing: Text(
                  '${e.score} pts',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: primary),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
