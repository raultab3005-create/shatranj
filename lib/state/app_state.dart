import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/regions.dart';

// Central app state. Holds the player's identity (name + country + city),
// personal stats, and the live regional leaderboards. Persists to disk.
//
// IMPORTANT (legal): this app never handles paid entry fees or cash prizes.
// Under India's Promotion and Regulation of Online Gaming Act, 2025, all
// online *money* games are banned regardless of skill. We operate purely as a
// social / esports platform: points and pride only, no stakes.
class AppState extends ChangeNotifier {
  String playerName = '';
  String countryId = '';
  String cityId = '';
  bool onboarded = false;

  int wins = 0;
  int losses = 0;
  int draws = 0;
  int rating = 800; // simple local Elo-like number
  bool soundEnabled = true;
  int avatarId = 0;

  final List<Region> countries = RegionData.countries();
  final List<Region> cities = RegionData.indiaCities();

  static const _pointsPerWin = 12;
  static const _pointsPerDraw = 4;

  Region? get myCountry =>
      countries.where((c) => c.id == countryId).cast<Region?>().firstWhere(
            (c) => true,
            orElse: () => null,
          );
  Region? get myCity =>
      cities.where((c) => c.id == cityId).cast<Region?>().firstWhere(
            (c) => true,
            orElse: () => null,
          );

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    playerName = p.getString('playerName') ?? '';
    countryId = p.getString('countryId') ?? '';
    cityId = p.getString('cityId') ?? '';
    onboarded = p.getBool('onboarded') ?? false;
    wins = p.getInt('wins') ?? 0;
    losses = p.getInt('losses') ?? 0;
    draws = p.getInt('draws') ?? 0;
    rating = p.getInt('rating') ?? 800;
    soundEnabled = p.getBool('soundEnabled') ?? true;
    avatarId = p.getInt('avatarId') ?? 0;
    for (final r in [...countries, ...cities]) {
      r.points = p.getInt('pts_${r.id}') ?? r.points;
    }
    notifyListeners();
  }

  Future<void> setSoundEnabled(bool value) async {
    soundEnabled = value;
    final p = await SharedPreferences.getInstance();
    await p.setBool('soundEnabled', value);
    notifyListeners();
  }

  Future<void> setAvatar(int id) async {
    avatarId = id;
    final p = await SharedPreferences.getInstance();
    await p.setInt('avatarId', id);
    notifyListeners();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('playerName', playerName);
    await p.setString('countryId', countryId);
    await p.setString('cityId', cityId);
    await p.setBool('onboarded', onboarded);
    await p.setInt('wins', wins);
    await p.setInt('losses', losses);
    await p.setInt('draws', draws);
    await p.setInt('rating', rating);
    for (final r in [...countries, ...cities]) {
      await p.setInt('pts_${r.id}', r.points);
    }
  }

  Future<void> completeOnboarding(String name, String cId, String cityId) async {
    playerName = name.trim().isEmpty ? 'Player' : name.trim();
    countryId = cId;
    this.cityId = cityId;
    onboarded = true;
    await _save();
    notifyListeners();
  }

  // Record a finished game. result: 'win' | 'loss' | 'draw' (from player POV).
  Future<void> recordResult(String result) async {
    if (result == 'win') {
      wins++;
      rating += 15;
      _addPoints(_pointsPerWin);
    } else if (result == 'loss') {
      losses++;
      rating = (rating - 10).clamp(100, 4000);
    } else {
      draws++;
      rating += 2;
      _addPoints(_pointsPerDraw);
    }
    await _save();
    notifyListeners();
  }

  void _addPoints(int pts) {
    final c = myCountry;
    final city = myCity;
    if (c != null) c.points += pts;
    if (city != null) city.points += pts;
  }

  // Leaderboards. `fair` = sort by per-capita rather than raw points.
  List<Region> countryBoard({bool fair = false}) {
    final list = List<Region>.of(countries);
    list.sort((a, b) => fair
        ? b.perCapita.compareTo(a.perCapita)
        : b.points.compareTo(a.points));
    return list;
  }

  List<Region> cityBoard({bool fair = false}) {
    final list = List<Region>.of(cities);
    list.sort((a, b) => fair
        ? b.perCapita.compareTo(a.perCapita)
        : b.points.compareTo(a.points));
    return list;
  }

  Future<void> resetProgress() async {
    wins = losses = draws = 0;
    rating = 800;
    final fresh = [...RegionData.countries(), ...RegionData.indiaCities()];
    for (final r in [...countries, ...cities]) {
      r.points = fresh.firstWhere((x) => x.id == r.id).points;
    }
    await _save();
    notifyListeners();
  }
}
