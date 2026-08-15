// Region model + seed data for the country and India-city leaderboards.
// `pop` (millions) powers a fair per-capita score so a big country can't
// dominate purely on headcount.

class Region {
  final String id;
  final String name;
  final String flag; // emoji
  final double pop; // population in millions
  int points; // aggregate wins-based points (seeded + live)

  Region(this.id, this.name, this.flag, this.pop, this.points);

  // Fair score: rewards win-density, not just raw volume.
  double get perCapita => points / pop;
}

class RegionData {
  // --- World: country pool ---
  static List<Region> countries() => [
        Region('in', 'India', '\u{1F1EE}\u{1F1F3}', 1428, 5200),
        Region('us', 'United States', '\u{1F1FA}\u{1F1F8}', 340, 4800),
        Region('ru', 'Russia', '\u{1F1F7}\u{1F1FA}', 144, 3100),
        Region('cn', 'China', '\u{1F1E8}\u{1F1F3}', 1412, 2600),
        Region('am', 'Armenia', '\u{1F1E6}\u{1F1F2}', 3, 900),
        Region('no', 'Norway', '\u{1F1F3}\u{1F1F4}', 5.5, 1200),
        Region('uk', 'United Kingdom', '\u{1F1EC}\u{1F1E7}', 67, 1800),
        Region('de', 'Germany', '\u{1F1E9}\u{1F1EA}', 84, 2100),
        Region('fr', 'France', '\u{1F1EB}\u{1F1F7}', 68, 1700),
        Region('es', 'Spain', '\u{1F1EA}\u{1F1F8}', 48, 1500),
        Region('br', 'Brazil', '\u{1F1E7}\u{1F1F7}', 216, 1400),
        Region('ph', 'Philippines', '\u{1F1F5}\u{1F1ED}', 117, 800),
      ];

  // --- India: state / city pool ---
  static List<Region> indiaCities() => [
        Region('chennai', 'Chennai', '\u{1F3D9}', 11.5, 1450),
        Region('mumbai', 'Mumbai', '\u{1F309}', 21.7, 1600),
        Region('delhi', 'Delhi', '\u{1F54C}', 32.9, 1550),
        Region('kolkata', 'Kolkata', '\u{1F309}', 15.1, 1300),
        Region('bengaluru', 'Bengaluru', '\u{1F332}', 13.2, 1400),
        Region('hyderabad', 'Hyderabad', '\u{1F48E}', 10.5, 1100),
        Region('pune', 'Pune', '\u{1F3EF}', 7.4, 900),
        Region('ahmedabad', 'Ahmedabad', '\u{1FA94}', 8.4, 780),
        Region('kochi', 'Kochi', '\u{1F6A2}', 2.3, 620),
        Region('bhubaneswar', 'Bhubaneswar', '\u{1F6D5}', 1.2, 540),
        Region('jaipur', 'Jaipur', '\u{1F3F0}', 4.1, 500),
        Region('lucknow', 'Lucknow', '\u{1F54C}', 3.7, 470),
      ];
}
