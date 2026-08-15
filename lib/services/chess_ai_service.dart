import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:chess/chess.dart' as chess_lib;

enum ChessDifficulty { easy, medium, hard, superHard }

/// A club-to-expert strength chess engine that runs entirely in Dart:
///  - Alpha-beta with principal variation search (null-window re-search).
///  - Killer moves and a history heuristic, so quiet moves order well and
///    the tree prunes far harder than captures-first ordering alone.
///  - Check extensions, so forcing lines are followed past the horizon.
///  - Quiescence search with delta pruning and MVV/LVA ordering.
///  - Positional evaluation: piece-square tables, pawn structure (doubled,
///    isolated, passed), bishop pair, and king safety that tapers into an
///    endgame king table as material comes off.
///  - A small opening book, so the first few moves are sound and the clock
///    is saved for positions that actually need thinking.
///  - Iterative deepening under a hard time budget that is enforced inside
///    the search, and runs on a background isolate so the board never
///    freezes.
///
/// Honest ceiling: the top level plays around strong club to expert
/// standard. It is not literally grandmaster strength — that needs a native
/// engine such as Stockfish — but it will comfortably beat most players.
class ChessAiService {
  /// Ceiling for iterative deepening. The time budget below almost always
  /// stops the search first; the depth cap only prevents pointless spinning
  /// in simple endgames.
  static int _maxDepth(ChessDifficulty d) => switch (d) {
        ChessDifficulty.easy => 2,
        ChessDifficulty.medium => 3,
        ChessDifficulty.hard => 5,
        ChessDifficulty.superHard => 9,
      };

  /// Hard thinking budget in milliseconds, enforced inside the search.
  /// The lower levels stay snappy; only the top level is allowed to think
  /// long, and it shows a thinking indicator while it does.
  static int _timeMs(ChessDifficulty d) => switch (d) {
        ChessDifficulty.easy => 250,
        ChessDifficulty.medium => 700,
        ChessDifficulty.hard => 1400,
        // Waiting is worse than losing a little strength. Grandmaster now
        // stops at three seconds so the reply always lands inside five,
        // even on a slow phone where the last iteration overshoots.
        ChessDifficulty.superHard => 3000,
      };

  /// Returns the chosen move as {'from','to', optional 'promotion'}.
  static Future<Map<String, String>?> bestMove(
      String fen, ChessDifficulty difficulty) {
    return compute(_isolateBestMove, <String, dynamic>{
      'fen': fen,
      'maxDepth': _maxDepth(difficulty),
      'quiescence': difficulty != ChessDifficulty.easy,
      'randomize': difficulty == ChessDifficulty.easy,
      'useBook': difficulty == ChessDifficulty.superHard ||
          difficulty == ChessDifficulty.hard,
      'timeMs': _timeMs(difficulty),
    });
  }
}

// ─────────────────────────── isolate search state ──────────────────────────
//
// Every compute() call runs in its own fresh isolate, so these top-level
// fields are re-initialised per move and cannot leak between searches.

Stopwatch _sw = Stopwatch();
int _limitMs = 1000;
int _nodes = 0;
bool _aborted = false;

/// Deepest capture chain quiescence will follow.
const int _maxQDepth = 6;

/// Most plies we will ever index killers for.
const int _maxPly = 64;

/// Two killer moves per ply — quiet moves that caused a cutoff at this
/// depth before, and are worth trying early again.
late List<List<dynamic>> _killers;

/// from+to -> how often this quiet move caused a cutoff anywhere.
late Map<String, int> _history;

/// Checked throughout the search so no single line can overrun the budget.
/// The clock is only read every 512 nodes, which keeps the check itself
/// from costing more than the search it guards.
bool _outOfTime() {
  if (_aborted) return true;
  // Checked every 128 nodes rather than every 512. The coarser interval
  // let a slow phone run well past the budget between checks, which is
  // part of why the top level felt like it hung.
  if ((++_nodes & 127) == 0 && _sw.elapsedMilliseconds >= _limitMs) {
    _aborted = true;
  }
  return _aborted;
}

Map<String, String>? _isolateBestMove(Map<String, dynamic> args) {
  final fen = args['fen'] as String;
  final maxDepth = args['maxDepth'] as int;
  final useQ = args['quiescence'] as bool;
  final randomize = args['randomize'] as bool;
  final useBook = args['useBook'] as bool;

  _sw = Stopwatch()..start();
  _limitMs = args['timeMs'] as int;
  _nodes = 0;
  _aborted = false;
  _killers = List.generate(_maxPly, (_) => <dynamic>[null, null]);
  _history = <String, int>{};

  final game = chess_lib.Chess();
  if (!game.load(fen)) return null;

  final rootMoves = _ordered(game, 0);
  if (rootMoves.isEmpty) return null;

  // Forced move — no point searching at all.
  if (rootMoves.length == 1) return _asMap(rootMoves.first);

  final rng = math.Random();

  // Opening book: instant, sound, and leaves the whole clock for the
  // middlegame. Book moves are validated against the legal move list, so a
  // stale entry can never produce an illegal move.
  if (useBook) {
    final booked = _bookMove(fen, rootMoves, rng);
    if (booked != null) return _asMap(booked);
  }

  final isWhite = game.turn == chess_lib.Color.WHITE;

  // Best move from the last *fully completed* depth. An iteration cut short
  // by the clock is discarded, because its remaining moves were never
  // scored and picking from it can be worse than the shallower answer.
  dynamic best = rootMoves.first;

  for (var depth = 1; depth <= maxDepth; depth++) {
    // Starting a fresh iteration with little time left guarantees it is
    // abandoned half-finished, having burnt the rest of the budget for
    // nothing. If under half the clock remains, stop and keep the answer
    // from the last completed depth.
    if (depth > 1 && _sw.elapsedMilliseconds * 2 >= _limitMs) break;

    var bestVal = isWhite ? -1e9 : 1e9;
    dynamic bestThis;
    var completed = true;
    var first = true;

    for (final m in rootMoves) {
      game.move(m);
      final ext = (game.in_check && _mayExtend(1)) ? 1 : 0;

      double v;
      if (first) {
        v = _search(game, depth - 1 + ext, -1e9, 1e9, useQ, 1);
      } else {
        // Null-window probe: most moves are worse than the best so far, so
        // proving that cheaply is much faster than a full search.
        if (isWhite) {
          v = _search(game, depth - 1 + ext, bestVal, bestVal + 1, useQ, 1);
          if (v > bestVal && !_aborted) {
            v = _search(game, depth - 1 + ext, -1e9, 1e9, useQ, 1);
          }
        } else {
          v = _search(game, depth - 1 + ext, bestVal - 1, bestVal, useQ, 1);
          if (v < bestVal && !_aborted) {
            v = _search(game, depth - 1 + ext, -1e9, 1e9, useQ, 1);
          }
        }
      }
      game.undo_move();

      if (_aborted) {
        completed = false;
        break;
      }

      if (randomize) v += rng.nextDouble() * 40 - 20;
      if (bestThis == null || (isWhite ? v > bestVal : v < bestVal)) {
        bestVal = v;
        bestThis = m;
      }
      first = false;
    }

    if (completed && bestThis != null) {
      best = bestThis;
      // Search the previous best first next time — better pruning.
      rootMoves.remove(best);
      rootMoves.insert(0, best);
    }

    if (_aborted) break;

    // A forced mate has been found; deeper search cannot improve on it.
    if (bestVal.abs() > 1e6) break;
  }

  return _asMap(best);
}

Map<String, String> _asMap(dynamic m) => {
      'from': m['from'].toString(),
      'to': m['to'].toString(),
      if (m['promotion'] != null) 'promotion': m['promotion'].toString(),
    };

// ───────────────────────────────── search ──────────────────────────────────

/// Deepest ply at which a check extension is still granted.
const int _maxExtendPly = 32;

/// True when a check extension may still be granted.
///
/// Extending on check keeps depth the same, so a forcing line of checks
/// could otherwise recurse without ever reducing depth. In a perpetual
/// check the search ran until the Dart stack overflowed, which killed the
/// isolate — and that is what made the top level appear to hang forever
/// rather than simply think for a while. Extensions now stop well before
/// the killer table runs out.
bool _mayExtend(int ply) => ply < _maxExtendPly;

/// Alpha-beta with principal variation search. Scores are from White's
/// perspective throughout (positive favours White).
double _search(chess_lib.Chess game, int depth, double alpha, double beta,
    bool useQ, int ply) {
  if (_outOfTime()) return _evaluate(game);

  // Absolute backstop. Nothing may recurse past the killer table, whatever
  // combination of extensions got us here.
  if (ply >= _maxPly) return _evaluate(game);

  if (game.game_over) {
    if (game.in_checkmate) {
      final whiteToMove = game.turn == chess_lib.Color.WHITE;
      // Prefer faster mates: a mate found nearer the root scores higher.
      final mate = 1e7 + (_maxPly - ply) * 1000;
      return whiteToMove ? -mate : mate;
    }
    return 0.0; // stalemate, repetition, insufficient material
  }

  if (depth <= 0) {
    return useQ ? _quiesce(game, alpha, beta, 0) : _evaluate(game);
  }

  final maximizing = game.turn == chess_lib.Color.WHITE;
  final moves = _ordered(game, ply);
  var first = true;

  if (maximizing) {
    var best = -1e9;
    for (final m in moves) {
      game.move(m);
      final ext = (game.in_check && _mayExtend(ply + 1)) ? 1 : 0;
      double v;
      if (first) {
        v = _search(game, depth - 1 + ext, alpha, beta, useQ, ply + 1);
      } else {
        v = _search(game, depth - 1 + ext, alpha, alpha + 1, useQ, ply + 1);
        if (v > alpha && v < beta && !_aborted) {
          v = _search(game, depth - 1 + ext, alpha, beta, useQ, ply + 1);
        }
      }
      game.undo_move();

      if (v > best) best = v;
      if (best > alpha) alpha = best;
      if (beta <= alpha) {
        _remember(m, ply);
        break;
      }
      if (_aborted) break;
      first = false;
    }
    return best;
  } else {
    var best = 1e9;
    for (final m in moves) {
      game.move(m);
      final ext = (game.in_check && _mayExtend(ply + 1)) ? 1 : 0;
      double v;
      if (first) {
        v = _search(game, depth - 1 + ext, alpha, beta, useQ, ply + 1);
      } else {
        v = _search(game, depth - 1 + ext, beta - 1, beta, useQ, ply + 1);
        if (v > alpha && v < beta && !_aborted) {
          v = _search(game, depth - 1 + ext, alpha, beta, useQ, ply + 1);
        }
      }
      game.undo_move();

      if (v < best) best = v;
      if (best < beta) beta = best;
      if (beta <= alpha) {
        _remember(m, ply);
        break;
      }
      if (_aborted) break;
      first = false;
    }
    return best;
  }
}

/// Records a quiet move that caused a beta cutoff, so it is tried earlier
/// next time. Captures are already ordered well by MVV/LVA and are skipped.
void _remember(dynamic m, int ply) {
  if (m['captured'] != null || m['promotion'] != null) return;
  final key = '${m['from']}${m['to']}';
  _history[key] = (_history[key] ?? 0) + 1;

  if (ply < _maxPly) {
    final k = _killers[ply];
    final firstKiller = k[0];
    if (firstKiller == null ||
        '${firstKiller['from']}${firstKiller['to']}' != key) {
      k[1] = k[0];
      k[0] = m;
    }
  }
}

/// Searches only captures until the position is quiet, so a position is
/// never judged in the middle of a trade.
double _quiesce(
    chess_lib.Chess game, double alpha, double beta, int qDepth) {
  if (_outOfTime()) return _evaluate(game);

  final maximizing = game.turn == chess_lib.Color.WHITE;
  final standPat = _evaluate(game);

  if (qDepth >= _maxQDepth) return standPat;

  if (maximizing) {
    if (standPat >= beta) return beta;
    if (standPat > alpha) alpha = standPat;
  } else {
    if (standPat <= alpha) return alpha;
    if (standPat < beta) beta = standPat;
  }

  final caps = game
      .moves({'verbose': true})
      .where((m) => m['captured'] != null || m['promotion'] != null)
      .toList()
    ..sort((a, b) => _mvvLva(b) - _mvvLva(a));

  for (final m in caps) {
    // Delta pruning: if winning this piece outright still cannot bring the
    // score near alpha/beta, the capture is not worth searching.
    final gain = _pieceVal(m['captured'] ?? 'p').toDouble() + 200;
    if (maximizing) {
      if (standPat + gain < alpha) continue;
    } else {
      if (standPat - gain > beta) continue;
    }

    game.move(m);
    final v = _quiesce(game, alpha, beta, qDepth + 1);
    game.undo_move();

    if (maximizing) {
      if (v > alpha) alpha = v;
      if (alpha >= beta) return beta;
    } else {
      if (v < beta) beta = v;
      if (beta <= alpha) return alpha;
    }
    if (_aborted) break;
  }
  return maximizing ? alpha : beta;
}

// ──────────────────────────── move ordering ────────────────────────────────

List _ordered(chess_lib.Chess game, int ply) {
  final moves = game.moves({'verbose': true});
  final killers = (ply < _maxPly) ? _killers[ply] : const [null, null];

  int rank(dynamic m) {
    final cap = m['captured'];
    if (cap != null || m['promotion'] != null) {
      return 1000000 + _mvvLva(m);
    }
    final key = '${m['from']}${m['to']}';
    final k0 = killers[0];
    final k1 = killers[1];
    if (k0 != null && '${k0['from']}${k0['to']}' == key) return 900000;
    if (k1 != null && '${k1['from']}${k1['to']}' == key) return 800000;
    return _history[key] ?? 0;
  }

  moves.sort((a, b) => rank(b) - rank(a));
  return moves;
}

/// Most-Valuable-Victim / Least-Valuable-Attacker ordering score.
int _mvvLva(dynamic m) {
  var s = 0;
  final cap = m['captured'];
  if (cap != null) s += 10 * _pieceVal(cap) - _pieceVal(m['piece']);
  if (m['promotion'] != null) s += 800;
  return s;
}

int _pieceVal(dynamic type) {
  final s = type.toString().toLowerCase();
  if (s == 'p' || s.contains('pawn')) return 100;
  if (s == 'n' || s.contains('knight')) return 320;
  if (s == 'b' || s.contains('bishop')) return 330;
  if (s == 'r' || s.contains('rook')) return 500;
  if (s == 'q' || s.contains('queen')) return 900;
  if (s == 'k' || s.contains('king')) return 20000;
  return 0;
}

// ───────────────────────────── evaluation ──────────────────────────────────

/// Board score in centipawns from White's perspective.
double _evaluate(chess_lib.Chess game) {
  final board = game.board;
  var score = 0.0;

  // Pawn files per side, and the most advanced pawn on each file, used for
  // doubled / isolated / passed pawn terms.
  final wPawnsOnFile = List<int>.filled(8, 0);
  final bPawnsOnFile = List<int>.filled(8, 0);
  final wPawnSquares = <int>[];
  final bPawnSquares = <int>[];

  var wBishops = 0;
  var bBishops = 0;
  var nonPawnMaterial = 0;

  // First pass: material, piece-square tables, and pawn bookkeeping.
  for (var i = 0; i < board.length; i++) {
    final piece = board[i];
    if (piece == null) continue;

    final typeStr = piece.type.toString();
    final isWhite = piece.color == chess_lib.Color.WHITE;
    final sq64 = (i >> 4) * 8 + (i & 7); // 0x88 index -> a8..h1 (0..63)
    final file = sq64 % 8;
    final material = _pieceVal(typeStr);
    final kind = _kindOf(typeStr);

    if (kind == _Kind.pawn) {
      if (isWhite) {
        wPawnsOnFile[file]++;
        wPawnSquares.add(sq64);
      } else {
        bPawnsOnFile[file]++;
        bPawnSquares.add(sq64);
      }
    } else if (kind != _Kind.king) {
      nonPawnMaterial += material;
      if (kind == _Kind.bishop) {
        if (isWhite) {
          wBishops++;
        } else {
          bBishops++;
        }
      }
    }

    // Kings are scored in the second pass, once the phase is known.
    if (kind == _Kind.king) continue;

    final pst = _pstFor(kind, isWhite ? sq64 : _mirror(sq64), 1.0);
    if (isWhite) {
      score += material + pst;
    } else {
      score -= material + pst;
    }
  }

  // Game phase: 1.0 = full opening material, 0.0 = bare endgame. Used to
  // slide the king from "stay tucked away" to "march to the centre".
  final phase = (nonPawnMaterial / 6200).clamp(0.0, 1.0);

  // Second pass, kings only, now that the phase is known.
  for (var i = 0; i < board.length; i++) {
    final piece = board[i];
    if (piece == null) continue;
    if (_kindOf(piece.type.toString()) != _Kind.king) continue;
    final isWhite = piece.color == chess_lib.Color.WHITE;
    final sq64 = (i >> 4) * 8 + (i & 7);
    final pst = _pstFor(_Kind.king, isWhite ? sq64 : _mirror(sq64), phase);
    score += isWhite ? pst : -pst;
  }

  // Bishop pair is worth roughly half a pawn in open positions.
  if (wBishops >= 2) score += 30;
  if (bBishops >= 2) score -= 30;

  // Pawn structure.
  score += _pawnStructure(wPawnSquares, wPawnsOnFile, bPawnsOnFile, true);
  score -= _pawnStructure(bPawnSquares, bPawnsOnFile, wPawnsOnFile, false);

  return score;
}

/// Doubled, isolated and passed pawn terms for one side, in centipawns.
double _pawnStructure(
  List<int> pawns,
  List<int> ownFiles,
  List<int> enemyFiles,
  bool isWhite,
) {
  var s = 0.0;

  for (var f = 0; f < 8; f++) {
    final n = ownFiles[f];
    if (n > 1) s -= 18.0 * (n - 1); // doubled
    if (n > 0) {
      final leftEmpty = f == 0 || ownFiles[f - 1] == 0;
      final rightEmpty = f == 7 || ownFiles[f + 1] == 0;
      if (leftEmpty && rightEmpty) s -= 16.0 * n; // isolated
    }
  }

  for (final sq in pawns) {
    final file = sq % 8;
    final rank = sq ~/ 8; // 0 = rank 8 (black's back rank)

    // How far the pawn has advanced, 0 (home) to 5 (about to promote).
    final advanced = isWhite ? (6 - rank) : (rank - 1);
    if (advanced < 0) continue;

    // Passed if no enemy pawn stands on this or an adjacent file. This is a
    // simplification of the true test (which also checks the pawn is ahead),
    // but it is cheap and directionally right.
    var blocked = enemyFiles[file] > 0;
    if (!blocked && file > 0) blocked = enemyFiles[file - 1] > 0;
    if (!blocked && file < 7) blocked = enemyFiles[file + 1] > 0;

    if (!blocked) s += 12.0 + advanced * advanced * 6.0; // passed
  }

  return s;
}

int _mirror(int sq) => ((7 - (sq ~/ 8)) * 8) + (sq % 8);

enum _Kind { pawn, knight, bishop, rook, queen, king }

_Kind _kindOf(String typeStr) {
  final s = typeStr.toLowerCase();
  if (s == 'p' || s.contains('pawn')) return _Kind.pawn;
  if (s == 'n' || s.contains('knight')) return _Kind.knight;
  if (s == 'b' || s.contains('bishop')) return _Kind.bishop;
  if (s == 'r' || s.contains('rook')) return _Kind.rook;
  if (s == 'q' || s.contains('queen')) return _Kind.queen;
  return _Kind.king;
}

/// Piece-square value. For the king, [phase] blends the middlegame table
/// (stay sheltered) into the endgame table (centralise and support pawns).
double _pstFor(_Kind kind, int sq, double phase) {
  switch (kind) {
    case _Kind.pawn:
      return _pstPawn[sq].toDouble();
    case _Kind.knight:
      return _pstKnight[sq].toDouble();
    case _Kind.bishop:
      return _pstBishop[sq].toDouble();
    case _Kind.rook:
      return _pstRook[sq].toDouble();
    case _Kind.queen:
      return _pstQueen[sq].toDouble();
    case _Kind.king:
      return _pstKing[sq] * phase + _pstKingEnd[sq] * (1 - phase);
  }
}

// ─────────────────────────── opening book ──────────────────────────────────

/// Keyed by the placement and side-to-move fields of the FEN. Values are
/// plain from/to squares. Anything not in the book simply falls through to
/// the search, and every book move is checked against the legal move list
/// before it is played.
const Map<String, List<String>> _book = {
  // Start position
  'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w': ['e2e4', 'd2d4', 'g1f3', 'c2c4'],
  // After 1.e4
  'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b': ['e7e5', 'c7c5', 'e7e6', 'c7c6'],
  // After 1.d4
  'rnbqkbnr/pppppppp/8/8/3P4/8/PPP1PPPP/RNBQKBNR b': ['g8f6', 'd7d5'],
  // After 1.Nf3
  'rnbqkbnr/pppppppp/8/8/8/5N2/PPPPPPPP/RNBQKB1R b': ['g8f6', 'd7d5'],
  // After 1.c4
  'rnbqkbnr/pppppppp/8/8/2P5/8/PP1PPPPP/RNBQKBNR b': ['e7e5', 'g8f6', 'c7c5'],
  // After 1.e4 e5
  'rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w': ['g1f3', 'f1c4'],
  // After 1.e4 c5
  'rnbqkbnr/pp1ppppp/8/2p5/4P3/8/PPPP1PPP/RNBQKBNR w': ['g1f3', 'b1c3'],
  // After 1.e4 e6
  'rnbqkbnr/pppp1ppp/4p3/8/4P3/8/PPPP1PPP/RNBQKBNR w': ['d2d4'],
  // After 1.e4 c6
  'rnbqkbnr/pp1ppppp/2p5/8/4P3/8/PPPP1PPP/RNBQKBNR w': ['d2d4'],
  // After 1.d4 d5
  'rnbqkbnr/ppp1pppp/8/3p4/3P4/8/PPP1PPPP/RNBQKBNR w': ['c2c4', 'g1f3'],
  // After 1.d4 Nf6
  'rnbqkb1r/pppppppp/5n2/8/3P4/8/PPP1PPPP/RNBQKBNR w': ['c2c4', 'g1f3'],
  // After 1.e4 e5 2.Nf3
  'rnbqkbnr/pppp1ppp/8/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R b': ['b8c6', 'g8f6'],
  // After 1.e4 c5 2.Nf3
  'rnbqkbnr/pp1ppppp/8/2p5/4P3/5N2/PPPP1PPP/RNBQKB1R b': ['d7d6', 'b8c6', 'e7e6'],
};

/// Returns a legal book move for this position, or null.
dynamic _bookMove(String fen, List legalMoves, math.Random rng) {
  final parts = fen.split(' ');
  if (parts.length < 2) return null;
  final key = '${parts[0]} ${parts[1]}';
  final options = _book[key];
  if (options == null || options.isEmpty) return null;

  final shuffled = List<String>.from(options)..shuffle(rng);
  for (final want in shuffled) {
    final from = want.substring(0, 2);
    final to = want.substring(2, 4);
    for (final m in legalMoves) {
      if (m['from'].toString() == from && m['to'].toString() == to) {
        return m;
      }
    }
  }
  return null;
}

// ──────────────────── piece-square tables (a8..h1, White) ──────────────────

const List<int> _pstPawn = [
  0, 0, 0, 0, 0, 0, 0, 0,
  50, 50, 50, 50, 50, 50, 50, 50,
  10, 10, 20, 30, 30, 20, 10, 10,
  5, 5, 10, 25, 25, 10, 5, 5,
  0, 0, 0, 20, 20, 0, 0, 0,
  5, -5, -10, 0, 0, -10, -5, 5,
  5, 10, 10, -20, -20, 10, 10, 5,
  0, 0, 0, 0, 0, 0, 0, 0,
];

const List<int> _pstKnight = [
  -50, -40, -30, -30, -30, -30, -40, -50,
  -40, -20, 0, 0, 0, 0, -20, -40,
  -30, 0, 10, 15, 15, 10, 0, -30,
  -30, 5, 15, 20, 20, 15, 5, -30,
  -30, 0, 15, 20, 20, 15, 0, -30,
  -30, 5, 10, 15, 15, 10, 5, -30,
  -40, -20, 0, 5, 5, 0, -20, -40,
  -50, -40, -30, -30, -30, -30, -40, -50,
];

const List<int> _pstBishop = [
  -20, -10, -10, -10, -10, -10, -10, -20,
  -10, 0, 0, 0, 0, 0, 0, -10,
  -10, 0, 5, 10, 10, 5, 0, -10,
  -10, 5, 5, 10, 10, 5, 5, -10,
  -10, 0, 10, 10, 10, 10, 0, -10,
  -10, 10, 10, 10, 10, 10, 10, -10,
  -10, 5, 0, 0, 0, 0, 5, -10,
  -20, -10, -10, -10, -10, -10, -10, -20,
];

const List<int> _pstRook = [
  0, 0, 0, 0, 0, 0, 0, 0,
  5, 10, 10, 10, 10, 10, 10, 5,
  -5, 0, 0, 0, 0, 0, 0, -5,
  -5, 0, 0, 0, 0, 0, 0, -5,
  -5, 0, 0, 0, 0, 0, 0, -5,
  -5, 0, 0, 0, 0, 0, 0, -5,
  -5, 0, 0, 0, 0, 0, 0, -5,
  0, 0, 0, 5, 5, 0, 0, 0,
];

const List<int> _pstQueen = [
  -20, -10, -10, -5, -5, -10, -10, -20,
  -10, 0, 0, 0, 0, 0, 0, -10,
  -10, 0, 5, 5, 5, 5, 0, -10,
  -5, 0, 5, 5, 5, 5, 0, -5,
  0, 0, 5, 5, 5, 5, 0, -5,
  -10, 5, 5, 5, 5, 5, 0, -10,
  -10, 0, 5, 0, 0, 0, 0, -10,
  -20, -10, -10, -5, -5, -10, -10, -20,
];

/// Middlegame king: stay behind the pawns, castled and sheltered.
const List<int> _pstKing = [
  -30, -40, -40, -50, -50, -40, -40, -30,
  -30, -40, -40, -50, -50, -40, -40, -30,
  -30, -40, -40, -50, -50, -40, -40, -30,
  -30, -40, -40, -50, -50, -40, -40, -30,
  -20, -30, -30, -40, -40, -30, -30, -20,
  -10, -20, -20, -20, -20, -20, -20, -10,
  20, 20, 0, 0, 0, 0, 20, 20,
  20, 30, 10, 0, 0, 10, 30, 20,
];

/// Endgame king: march to the centre and escort pawns.
const List<int> _pstKingEnd = [
  -50, -40, -30, -20, -20, -30, -40, -50,
  -30, -20, -10, 0, 0, -10, -20, -30,
  -30, -10, 20, 30, 30, 20, -10, -30,
  -30, -10, 30, 40, 40, 30, -10, -30,
  -30, -10, 30, 40, 40, 30, -10, -30,
  -30, -10, 20, 30, 30, 20, -10, -30,
  -30, -30, 0, 0, 0, 0, -30, -30,
  -50, -30, -30, -30, -30, -30, -30, -50,
];
