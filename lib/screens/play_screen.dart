import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:chess/chess.dart' as chess_lib;
import 'package:chess_vectors_flutter/chess_vectors_flutter.dart';
import 'package:provider/provider.dart';
import '../data/avatars.dart';
import '../data/bots.dart';
import '../services/chess_ai_service.dart';
import '../services/remote_engine_service.dart';
import '../services/sound_service.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/promotion_picker.dart';

enum GameMode { computer, passPlay }

class PlayScreen extends StatefulWidget {
  final GameMode mode;
  final ChessDifficulty difficulty;
  final BotPlayer? bot; // when set, this is an "online" persona game
  const PlayScreen({
    super.key,
    this.mode = GameMode.computer,
    this.difficulty = ChessDifficulty.superHard, // Grandmaster by default
    this.bot,
  });

  @override
  State<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends State<PlayScreen> {
  // Classic wood board.
  static const _lightSquare = Color(0xFFEBECD0);
  static const _darkSquare = Color(0xFF739552);
  static const _boardBorder = Color(0xFF3A5233);
  static const _lastMoveTint = Color(0x99F7D046); // stronger last-move glow
  static const _selectedTint = Color(0x8090C978);

  static const _files = ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'];
  static const _values = {'p': 1, 'n': 3, 'b': 3, 'r': 5, 'q': 9, 'k': 0};
  static const _startCounts = {'p': 8, 'n': 2, 'b': 2, 'r': 2, 'q': 1, 'k': 1};

  late chess_lib.Chess _game;
  late ChessDifficulty _difficulty;
  String? _selectedSquare;
  List<String> _legalTargets = [];
  String? _lastMoveFrom;
  String? _lastMoveTo;
  bool _isThinking = false;
  bool _gameEnded = false;
  bool _resultRecorded = false;
  bool _manualFlip = false; // user tapped the flip-board button

  // Move list (SAN) and the opponent's most recent move for the cue.
  final List<String> _san = [];
  String? _lastOpponentSan;
  final ScrollController _moveScroll = ScrollController();

  bool get _vsComputer => widget.mode == GameMode.computer;
  String get _opponentName => widget.bot?.name ?? 'Grandmaster';

  @override
  void initState() {
    super.initState();
    // A bot persona sets its own strength from its rating.
    _difficulty = widget.bot?.difficulty ?? widget.difficulty;
    _game = chess_lib.Chess();
  }

  @override
  void dispose() {
    _moveScroll.dispose();
    super.dispose();
  }

  // ── Interaction ──────────────────────────────────────────────────────
  void _onSquareTap(String square) {
    if (_gameEnded || _isThinking) return;
    if (_vsComputer && _game.turn != chess_lib.Color.WHITE) return;

    final mover = _game.turn;
    if (_selectedSquare == null) {
      final piece = _game.get(square);
      if (piece == null || piece.color != mover) return;
      _selectPiece(square);
      return;
    }
    if (_legalTargets.contains(square)) {
      _makeHumanMove(_selectedSquare!, square);
    } else {
      final piece = _game.get(square);
      if (piece != null && piece.color == mover) {
        _selectPiece(square);
      } else {
        setState(() {
          _selectedSquare = null;
          _legalTargets = [];
        });
      }
    }
  }

  void _selectPiece(String square) {
    final moves = _game.moves({'square': square, 'verbose': true});
    setState(() {
      _selectedSquare = square;
      _legalTargets = moves.map<String>((m) => m['to'].toString()).toList();
    });
  }

  Future<void> _makeHumanMove(String from, String to) async {
    final isWhite = _game.turn == chess_lib.Color.WHITE;
    final mover = _game.get(from);
    var promotion = 'q';
    final lastRank = isWhite ? '8' : '1';
    if (mover != null &&
        mover.type.toString().toLowerCase() == 'p' &&
        to.endsWith(lastRank)) {
      promotion = await showPromotionPicker(context, isWhite);
      if (!mounted) return;
    }

    final san = _sanFor(from, to, promotion);
    _game.move({'from': from, 'to': to, 'promotion': promotion});
    final full = _withCheckSuffix(san);
    _san.add(full);
    SoundService.instance.forSan(full, gameOver: _game.game_over);
    _scrollMovesToEnd();
    setState(() {
      _lastMoveFrom = from;
      _lastMoveTo = to;
      _selectedSquare = null;
      _legalTargets = [];
      _lastOpponentSan = null; // it's now your move that's latest
    });

    if (_game.game_over) {
      _finish();
      return;
    }
    if (_vsComputer) _triggerAi();
  }

  Future<void> _triggerAi() async {
    setState(() => _isThinking = true);
    await Future.delayed(const Duration(milliseconds: 300));
    if (!mounted || _gameEnded) return;

    Map<String, String>? move;
    try {
      // Grandmaster asks our Stockfish server; falls back to the Dart engine.
      if (_difficulty == ChessDifficulty.superHard) {
        move = await RemoteEngineService.bestMove(_game.fen, movetimeMs: 1500);
      }
      move ??= await ChessAiService.bestMove(_game.fen, _difficulty)
          .timeout(const Duration(seconds: 8));
    } catch (_) {
      move = null;
    }
    if (!mounted || _gameEnded) {
      _isThinking = false;
      return;
    }

    move ??= _fallbackMove();
    if (move != null) {
      final from = move['from'].toString();
      final to = move['to'].toString();
      final promo = move['promotion'];
      final san = _sanFor(from, to, promo);
      _game.move({
        'from': from,
        'to': to,
        if (promo != null) 'promotion': promo,
      });
      final full = _withCheckSuffix(san);
      _san.add(full);
      SoundService.instance.forSan(full, gameOver: _game.game_over);
      _scrollMovesToEnd();
      HapticFeedback.mediumImpact(); // feel the opponent's move land
      if (mounted) {
        setState(() {
          _lastMoveFrom = from;
          _lastMoveTo = to;
          _isThinking = false;
          _lastOpponentSan = full;
        });
      }
    } else if (mounted) {
      setState(() => _isThinking = false);
    }

    if (_game.game_over) _finish();
  }

  Map<String, String>? _fallbackMove() {
    final legal = _game.moves({'verbose': true});
    if (legal.isEmpty) return null;
    final m = legal.first;
    return {
      'from': m['from'].toString(),
      'to': m['to'].toString(),
      if (m['promotion'] != null) 'promotion': m['promotion'].toString(),
    };
  }

  // ── SAN generation ───────────────────────────────────────────────────
  // Built from the position BEFORE the move (call before _game.move).
  String _sanFor(String from, String to, String? promo) {
    final piece = _game.get(from);
    if (piece == null) return '$from$to';
    final type = piece.type.toString().toLowerCase();

    // Castling.
    if (type == 'k') {
      final delta = to.codeUnitAt(0) - from.codeUnitAt(0);
      if (delta == 2) return 'O-O';
      if (delta == -2) return 'O-O-O';
    }

    final target = _game.get(to);
    final isPawn = type == 'p';
    final isCapture = target != null || (isPawn && from[0] != to[0]);

    if (isPawn) {
      final base = isCapture ? '${from[0]}x$to' : to;
      return promo != null ? '$base=${promo.toUpperCase()}' : base;
    }

    // Disambiguation: are there other same-type pieces that can also reach `to`?
    final others = _game
        .moves({'verbose': true})
        .where((m) =>
            m['to'].toString() == to &&
            m['from'].toString() != from &&
            (_game.get(m['from'].toString())?.type.toString().toLowerCase() ==
                type))
        .toList();
    var disamb = '';
    if (others.isNotEmpty) {
      final sameFile = others.any((m) => m['from'].toString()[0] == from[0]);
      disamb = sameFile ? from[1] : from[0];
    }
    return '${type.toUpperCase()}$disamb${isCapture ? 'x' : ''}$to';
  }

  // Appends + / # based on the position AFTER the move.
  String _withCheckSuffix(String san) {
    if (_game.in_checkmate) return '$san#';
    if (_game.in_check) return '$san+';
    return san;
  }

  void _scrollMovesToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_moveScroll.hasClients) {
        _moveScroll.animateTo(
          _moveScroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // ── Takeback ─────────────────────────────────────────────────────────
  void _takeback() {
    if (_isThinking || _gameEnded) return;
    // vs computer: undo the engine reply + your move so it's your turn again.
    final steps = _vsComputer ? 2 : 1;
    var undone = 0;
    for (var i = 0; i < steps; i++) {
      if (_game.undo_move() == null) break;
      if (_san.isNotEmpty) _san.removeLast();
      undone++;
    }
    if (undone == 0) return;
    setState(() {
      _selectedSquare = null;
      _legalTargets = [];
      _lastMoveFrom = null;
      _lastMoveTo = null;
      _lastOpponentSan = null;
      _resultRecorded = false;
      _gameEnded = false;
    });
  }

  // ── End of game ──────────────────────────────────────────────────────
  void _finish() {
    if (_resultRecorded) return;
    _resultRecorded = true;
    _gameEnded = true;
    final app = context.read<AppState>();

    String title;
    String result;
    if (_game.in_checkmate) {
      final whiteToMove = _game.turn == chess_lib.Color.WHITE;
      final whiteWon = !whiteToMove;
      if (_vsComputer) {
        result = whiteWon ? 'win' : 'loss';
        title = whiteWon
            ? 'Checkmate — you win! ♚'
            : 'Checkmate — $_opponentName wins';
      } else {
        result = 'win';
        title = '${whiteWon ? 'White' : 'Black'} wins by checkmate';
      }
    } else if (_game.in_stalemate) {
      result = 'draw';
      title = 'Stalemate — it\'s a draw';
    } else {
      result = 'draw';
      title = 'Draw';
    }

    app.recordResult(result);
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _showResult(title, result));
  }

  void _showResult(String title, String result) {
    final app = context.read<AppState>();
    final city = app.myCity?.name ?? 'your city';
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        content: Text(
          result == 'win'
              ? '+12 points for $city. You\'re pushing your city up the India board!'
              : result == 'draw'
                  ? '+4 points for $city.'
                  : 'No points this time — rematch and take it back.',
          style: const TextStyle(color: AppColors.textDim),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text('Done'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _newGame();
            },
            child: const Text('Rematch'),
          ),
        ],
      ),
    );
  }

  void _newGame() {
    setState(() {
      _game = chess_lib.Chess();
      _selectedSquare = null;
      _legalTargets = [];
      _lastMoveFrom = _lastMoveTo = null;
      _isThinking = false;
      _gameEnded = false;
      _resultRecorded = false;
      _san.clear();
      _lastOpponentSan = null;
    });
  }

  Future<void> _resign() async {
    if (_gameEnded) {
      Navigator.pop(context);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Resign?'),
        content: const Text('This ends the current game.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep playing')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Resign',
                  style: TextStyle(color: AppColors.danger))),
        ],
      ),
    );
    if (ok == true && mounted && !_gameEnded) {
      _resultRecorded = true;
      _gameEnded = true;
      context.read<AppState>().recordResult('loss');
      _showResult('You resigned', 'loss');
    }
  }

  // ── Captured material (derived from the board) ───────────────────────
  Map<String, int> _counts(chess_lib.Color color) {
    final m = <String, int>{'p': 0, 'n': 0, 'b': 0, 'r': 0, 'q': 0, 'k': 0};
    for (final piece in _game.board) {
      if (piece == null || piece.color != color) continue;
      final t = piece.type.toString().toLowerCase();
      if (m.containsKey(t)) m[t] = m[t]! + 1;
    }
    return m;
  }

  // Pieces of [color] that have been captured (missing from the board).
  List<String> _capturedOf(chess_lib.Color color) {
    final have = _counts(color);
    final out = <String>[];
    for (final t in ['q', 'r', 'b', 'n', 'p']) {
      final missing = _startCounts[t]! - (have[t] ?? 0);
      for (var i = 0; i < missing; i++) out.add(t);
    }
    return out;
  }

  int _materialFor(chess_lib.Color color) {
    final c = _counts(color);
    var sum = 0;
    c.forEach((t, n) => sum += _values[t]! * n);
    return sum;
  }

  // ── Rendering ────────────────────────────────────────────────────────
  Widget _pieceWidget(chess_lib.Piece piece, double size) {
    final w = piece.color == chess_lib.Color.WHITE;
    switch (piece.type.toString().toLowerCase()) {
      case 'p':
        return w ? WhitePawn(size: size) : BlackPawn(size: size);
      case 'n':
        return w ? WhiteKnight(size: size) : BlackKnight(size: size);
      case 'b':
        return w ? WhiteBishop(size: size) : BlackBishop(size: size);
      case 'r':
        return w ? WhiteRook(size: size) : BlackRook(size: size);
      case 'q':
        return w ? WhiteQueen(size: size) : BlackQueen(size: size);
      case 'k':
        return w ? WhiteKing(size: size) : BlackKing(size: size);
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _miniPiece(String type, bool white) {
    switch (type) {
      case 'p':
        return white ? WhitePawn(size: 14) : BlackPawn(size: 14);
      case 'n':
        return white ? WhiteKnight(size: 14) : BlackKnight(size: 14);
      case 'b':
        return white ? WhiteBishop(size: 14) : BlackBishop(size: 14);
      case 'r':
        return white ? WhiteRook(size: 14) : BlackRook(size: 14);
      case 'q':
        return white ? WhiteQueen(size: 14) : BlackQueen(size: 14);
      default:
        return const SizedBox.shrink();
    }
  }

  String get _difficultyLabel {
    switch (_difficulty) {
      case ChessDifficulty.easy:
        return 'Easy';
      case ChessDifficulty.medium:
        return 'Medium';
      case ChessDifficulty.hard:
        return 'Hard';
      case ChessDifficulty.superHard:
        return 'Grandmaster';
    }
  }

  @override
  Widget build(BuildContext context) {
    final whiteTurn = _game.turn == chess_lib.Color.WHITE;
    // Pass & play auto-orients to the side on move; the flip button inverts it.
    final autoFlip = !_vsComputer && !whiteTurn;
    final flipped = _manualFlip ? !autoFlip : autoFlip;
    final canTakeback = !_gameEnded && !_isThinking && _san.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.bot?.name ??
            (_vsComputer ? 'vs $_difficultyLabel' : 'Pass & Play')),
        actions: [
          IconButton(
              onPressed: () => setState(() => _manualFlip = !_manualFlip),
              icon: const Icon(Icons.flip_camera_android),
              tooltip: 'Flip board'),
          IconButton(
              onPressed: _newGame,
              icon: const Icon(Icons.refresh),
              tooltip: 'New game'),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            children: [
              _playerBar(top: true),
              const SizedBox(height: 6),
              _moveStrip(),
              const SizedBox(height: 6),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: _buildBoard(flipped),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              _playerBar(top: false),
              const SizedBox(height: 8),
              _statusBar(whiteTurn),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                      child: _actionButton(
                          Icons.refresh, 'New game', _newGame)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _actionButton(
                      Icons.undo,
                      'Takeback',
                      canTakeback ? _takeback : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                      child: _actionButton(Icons.flag, 'Resign', _resign,
                          danger: true)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Horizontal, scrollable notation ticker — always shows what was played.
  Widget _moveStrip() {
    return Container(
      height: 34,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: _san.isEmpty
          ? const Center(
              child: Text('Moves will appear here',
                  style: TextStyle(color: AppColors.textDim, fontSize: 12)))
          : ListView.builder(
              controller: _moveScroll,
              scrollDirection: Axis.horizontal,
              itemCount: _san.length,
              itemBuilder: (_, i) {
                final isWhiteMove = i.isEven;
                final moveNo = (i ~/ 2) + 1;
                final isLast = i == _san.length - 1;
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: isLast
                            ? AppColors.green.withOpacity(0.25)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${isWhiteMove ? '$moveNo. ' : ''}${_san[i]}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight:
                              isLast ? FontWeight.bold : FontWeight.w500,
                          color: isLast ? AppColors.green : AppColors.text,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _statusBar(bool whiteTurn) {
    String text;
    Color color = AppColors.text;
    if (_game.in_checkmate) {
      text = 'Checkmate';
      color = AppColors.gold;
    } else if (_game.in_stalemate) {
      text = 'Stalemate';
    } else if (_isThinking) {
      text = '$_opponentName is thinking…';
      color = AppColors.textDim;
    } else if (_vsComputer && _lastOpponentSan != null) {
      // The key fix: tell the player exactly what the opponent just played.
      text = '$_opponentName played $_lastOpponentSan';
      color = _game.in_check ? AppColors.gold : AppColors.green;
    } else {
      final side = whiteTurn ? 'White' : 'Black';
      text = _game.in_check ? '$side to move — check!' : '$side to move';
      if (_game.in_check) color = AppColors.gold;
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(text,
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.w600, color: color)),
    );
  }

  Widget _playerBar({required bool top}) {
    final app = context.watch<AppState>();
    // top = opponent (Black); bottom = you (White) in vs-computer.
    final capturedColor = top ? chess_lib.Color.WHITE : chess_lib.Color.BLACK;
    final captured = _capturedOf(capturedColor);
    final capturedAreWhite = top;
    // Material advantage for this bar's side.
    final myColor = top ? chess_lib.Color.BLACK : chess_lib.Color.WHITE;
    final oppColor = top ? chess_lib.Color.WHITE : chess_lib.Color.BLACK;
    final edge = _materialFor(myColor) - _materialFor(oppColor);

    String name;
    String sub;
    IconData icon;
    if (_vsComputer) {
      if (top) {
        name = _isThinking ? '$_opponentName — thinking…' : _opponentName;
        sub = widget.bot != null
            ? '${widget.bot!.flag} ${widget.bot!.city} • ${widget.bot!.rating}'
            : 'Difficulty: $_difficultyLabel';
        icon = widget.bot != null ? Icons.person : Icons.smart_toy;
      } else {
        name = app.playerName.isEmpty ? 'You' : app.playerName;
        sub = '${app.myCity?.flag ?? ''} ${app.myCity?.name ?? ''} • ${app.rating}';
        icon = Icons.person;
      }
    } else {
      name = top ? 'Black' : 'White';
      sub = top ? 'Player 2' : 'Player 1';
      icon = Icons.person;
    }

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        children: [
          // Your side shows your chosen avatar; opponent keeps an icon.
          (!top && _vsComputer)
              ? AvatarView(avatarId: app.avatarId, radius: 16)
              : CircleAvatar(
                  radius: 16,
                  backgroundColor: top ? AppColors.surface2 : AppColors.green,
                  child: Icon(icon, size: 17, color: Colors.white),
                ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700)),
                Text(sub,
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.textDim)),
              ],
            ),
          ),
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                for (final t in captured.take(8))
                  _miniPiece(t, capturedAreWhite),
                if (edge > 0)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Text('+$edge',
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textDim)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionButton(IconData icon, String label, VoidCallback? onTap,
      {bool danger = false}) {
    final enabled = onTap != null;
    final color = danger ? AppColors.danger : AppColors.green;
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Column(
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(height: 2),
              Text(label,
                  style: TextStyle(
                      color: color,
                      fontSize: 11,
                      fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBoard(bool flipped) {
    return LayoutBuilder(builder: (context, c) {
      final cell = c.maxWidth / 8;
      return Container(
        decoration: BoxDecoration(
          border: Border.all(color: _boardBorder, width: 3),
          borderRadius: BorderRadius.circular(8),
        ),
        clipBehavior: Clip.antiAlias,
        child: GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate:
              const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 8),
          itemCount: 64,
          itemBuilder: (context, index) {
            final row = index ~/ 8;
            final col = index % 8;
            final rank = flipped ? row + 1 : 8 - row;
            final file = _files[flipped ? 7 - col : col];
            final square = '$file$rank';
            final isDark = (row + col) % 2 == 1;
            final piece = _game.get(square);
            final isSelected = _selectedSquare == square;
            final isTarget = _legalTargets.contains(square);
            final isLast = square == _lastMoveFrom || square == _lastMoveTo;
            final isLastTo = square == _lastMoveTo;

            return GestureDetector(
              onTap: () => _onSquareTap(square),
              child: Container(
                color: isDark ? _darkSquare : _lightSquare,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (isLast)
                      Positioned.fill(child: Container(color: _lastMoveTint)),
                    if (isSelected)
                      Positioned.fill(child: Container(color: _selectedTint)),
                    // Extra ring on the destination square so the opponent's
                    // move is easy to spot at a glance.
                    if (isLastTo)
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border.all(
                                color: const Color(0xFFF2C744), width: 3),
                          ),
                        ),
                      ),
                    if (col == 0)
                      Positioned(
                        top: 2,
                        left: 3,
                        child: Text('$rank',
                            style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                color: isDark ? _lightSquare : _darkSquare)),
                      ),
                    if (row == 7)
                      Positioned(
                        bottom: 1,
                        right: 3,
                        child: Text(file,
                            style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                color: isDark ? _lightSquare : _darkSquare)),
                      ),
                    if (piece != null) _pieceWidget(piece, cell * 0.88),
                    if (isTarget && piece == null)
                      Container(
                        width: cell * 0.28,
                        height: cell * 0.28,
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.22),
                          shape: BoxShape.circle,
                        ),
                      ),
                    if (isTarget && piece != null)
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border.all(
                                color: Colors.black.withOpacity(0.35),
                                width: 3),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    });
  }
}
