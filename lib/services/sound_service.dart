import 'package:audioplayers/audioplayers.dart';

/// Plays short UI sounds for moves. Each effect gets its own preloaded player
/// for low latency. All playback is best-effort — failures are swallowed so a
/// missing codec or muted device never affects gameplay.
class SoundService {
  SoundService._();
  static final SoundService instance = SoundService._();

  static const _names = ['move', 'capture', 'check', 'gameover'];
  final Map<String, AudioPlayer> _players = {};
  bool enabled = true;
  bool _ready = false;

  Future<void> init() async {
    if (_ready) return;
    try {
      for (final name in _names) {
        final p = AudioPlayer();
        await p.setReleaseMode(ReleaseMode.stop);
        await p.setPlayerMode(PlayerMode.lowLatency);
        await p.setSource(AssetSource('sounds/$name.wav'));
        _players[name] = p;
      }
      _ready = true;
    } catch (_) {
      _ready = false; // audio unavailable; play() becomes a no-op
    }
  }

  Future<void> play(String name) async {
    if (!enabled || !_ready) return;
    final p = _players[name];
    if (p == null) return;
    try {
      await p.seek(Duration.zero);
      await p.resume();
    } catch (_) {}
  }

  /// Picks the right sound from a SAN string (which already encodes capture 'x',
  /// check '+', and mate '#').
  Future<void> forSan(String san, {bool gameOver = false}) {
    if (gameOver || san.contains('#')) return play('gameover');
    if (san.contains('+')) return play('check');
    if (san.contains('x')) return play('capture');
    return play('move');
  }
}
