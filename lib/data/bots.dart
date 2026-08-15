import 'dart:math';
import '../services/chess_ai_service.dart';

/// Seed opponents so the app feels populated before there are real users.
/// They're computer players shown with a city + rating. Strength varies by
/// rating so newcomers can actually win some games (retention!) while strong
/// players still get a wall at the top.
///
/// Honesty toggle: when true, the lobby shows a small "BOT" tag so you're not
/// passing computers off as humans (safer for trust + app-store review).
/// Flip to false only if you really want them fully disguised.
const bool kLabelBotsHonestly = true;

class BotPlayer {
  final String name;
  final String city;
  final String flag;
  final int rating;
  const BotPlayer(this.name, this.city, this.flag, this.rating);

  /// Map a human-ish rating onto our four engine tiers. 2000+ routes to
  /// Grandmaster (Stockfish on the server) — genuinely hard to beat.
  ChessDifficulty get difficulty {
    if (rating >= 2000) return ChessDifficulty.superHard;
    if (rating >= 1650) return ChessDifficulty.hard;
    if (rating >= 1250) return ChessDifficulty.medium;
    return ChessDifficulty.easy;
  }

  String get initial => name.isNotEmpty ? name[0].toUpperCase() : '?';
}

class BotRoster {
  // A spread of strengths — mostly beatable, a few brutal.
  static const List<BotPlayer> all = [
    BotPlayer('Aarav', 'Mumbai', '\u{1F309}', 980),
    BotPlayer('Diya', 'Pune', '\u{1F3EF}', 1075),
    BotPlayer('Rohan', 'Delhi', '\u{1F54C}', 1140),
    BotPlayer('Ananya', 'Bengaluru', '\u{1F332}', 1220),
    BotPlayer('Vikram', 'Chennai', '\u{1F3D9}', 1290),
    BotPlayer('Sara', 'Kochi', '\u{1F6A2}', 1355),
    BotPlayer('Kabir', 'Hyderabad', '\u{1F48E}', 1410),
    BotPlayer('Meera', 'Kolkata', '\u{1F309}', 1480),
    BotPlayer('Arjun', 'Ahmedabad', '\u{1FA94}', 1540),
    BotPlayer('Ishaan', 'Jaipur', '\u{1F3F0}', 1610),
    BotPlayer('Priya', 'Lucknow', '\u{1F54C}', 1685),
    BotPlayer('Nikhil', 'Bhubaneswar', '\u{1F6D5}', 1740),
    BotPlayer('Tara', 'Bengaluru', '\u{1F332}', 1815),
    BotPlayer('Aditya', 'Delhi', '\u{1F54C}', 1880),
    BotPlayer('Zoya', 'Mumbai', '\u{1F309}', 1950),
    BotPlayer('Karthik', 'Chennai', '\u{1F3D9}', 2040),
    BotPlayer('Rhea', 'Hyderabad', '\u{1F48E}', 2130),
    BotPlayer('Dev', 'Pune', '\u{1F3EF}', 2210),
  ];

  /// A rotating subset shown as "online" this session, with a status.
  static List<OnlineBot> onlineNow({int count = 12, int? seed}) {
    final rng = Random(seed);
    final pool = List<BotPlayer>.of(all)..shuffle(rng);
    final picked = pool.take(count.clamp(1, all.length)).toList();
    return [
      for (final b in picked)
        OnlineBot(b, inGame: rng.nextInt(5) == 0), // ~1 in 5 "in a game"
    ]..sort((a, b) => b.bot.rating.compareTo(a.bot.rating));
  }

  static BotPlayer randomOnline({int? seed}) {
    final list = onlineNow(seed: seed).where((o) => !o.inGame).toList();
    final rng = Random(seed);
    return (list.isEmpty ? onlineNow(seed: seed) : list)[
            rng.nextInt(list.isEmpty ? 1 : list.length)]
        .bot;
  }
}

class OnlineBot {
  final BotPlayer bot;
  final bool inGame; // shown as busy, not challengeable
  const OnlineBot(this.bot, {this.inGame = false});
}
