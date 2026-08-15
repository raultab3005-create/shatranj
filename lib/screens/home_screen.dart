import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../data/avatars.dart';
import '../services/chess_ai_service.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'play_screen.dart';
import 'online_screen.dart';
import 'leaderboard_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      const _PlayHub(),
      const LeaderboardScreen(),
      const ProfileScreen()
    ];
    return Scaffold(
      body: pages[index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.green.withOpacity(0.25),
        onDestinationSelected: (i) => setState(() => index = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.sports_esports_outlined),
              selectedIcon: Icon(Icons.sports_esports),
              label: 'Play'),
          NavigationDestination(
              icon: Icon(Icons.leaderboard_outlined),
              selectedIcon: Icon(Icons.leaderboard),
              label: 'Ranks'),
          NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profile'),
        ],
      ),
    );
  }
}

class _PlayHub extends StatelessWidget {
  const _PlayHub();

  void _play(BuildContext context, ChessDifficulty d) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlayScreen(mode: GameMode.computer, difficulty: d),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            Row(
              children: [
                AvatarView(avatarId: app.avatarId, radius: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Hi ${app.playerName} 👋',
                          style: const TextStyle(
                              fontSize: 22, fontWeight: FontWeight.bold)),
                      Text(
                          'Playing for ${app.myCity?.flag ?? ''} ${app.myCity?.name ?? ''}',
                          style: const TextStyle(color: AppColors.textDim)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _statStrip(app),
            const SizedBox(height: 20),

            // Headline: Grandmaster
            _grandmasterCard(context),
            const SizedBox(height: 16),

            const Text('More ways to play',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            _card(
              context,
              icon: Icons.tune,
              title: 'Choose a level',
              subtitle: 'Easy · Medium · Hard · Grandmaster',
              onTap: () => _pickLevel(context),
            ),
            const SizedBox(height: 10),
            _card(
              context,
              icon: Icons.people_alt,
              title: 'Pass & Play',
              subtitle: 'Two players, one phone',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) =>
                        const PlayScreen(mode: GameMode.passPlay)),
              ),
            ),
            const SizedBox(height: 10),
            _card(
              context,
              icon: Icons.public,
              title: 'Play Online',
              subtitle: 'Find an opponent and earn points for your city',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const OnlineScreen()),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _grandmasterCard(BuildContext context) {
    return InkWell(
      onTap: () => _play(context, ChessDifficulty.superHard),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.greenDark, AppColors.green],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            const Icon(Icons.emoji_events, color: Colors.white, size: 40),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text('Play Grandmaster',
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.white)),
                  SizedBox(height: 2),
                  Text('Very hard AI — deep search, opening book. Beat it and earn max points.',
                      style: TextStyle(color: Colors.white70, fontSize: 13)),
                ],
              ),
            ),
            const Icon(Icons.play_circle_fill, color: Colors.white, size: 30),
          ],
        ),
      ),
    );
  }

  Widget _statStrip(AppState app) {
    Widget cell(String label, String value) => Expanded(
          child: Column(
            children: [
              Text(value,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold)),
              Text(label,
                  style: const TextStyle(
                      color: AppColors.textDim, fontSize: 12)),
            ],
          ),
        );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          cell('Rating', '${app.rating}'),
          cell('Wins', '${app.wins}'),
          cell('Draws', '${app.draws}'),
          cell('Losses', '${app.losses}'),
        ],
      ),
    );
  }

  Widget _card(BuildContext context,
      {required IconData icon,
      required String title,
      required String subtitle,
      required VoidCallback onTap,
      bool enabled = true}) {
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppColors.green.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: AppColors.green),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                    Text(subtitle,
                        style: const TextStyle(
                            color: AppColors.textDim, fontSize: 13)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.textDim),
            ],
          ),
        ),
      ),
    );
  }

  void _pickLevel(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Choose difficulty',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ),
            for (final lvl in const [
              ['Easy', ChessDifficulty.easy],
              ['Medium', ChessDifficulty.medium],
              ['Hard', ChessDifficulty.hard],
              ['Grandmaster', ChessDifficulty.superHard],
            ])
              ListTile(
                leading: const Icon(Icons.smart_toy, color: AppColors.green),
                title: Text(lvl[0] as String),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.pop(context);
                  _play(context, lvl[1] as ChessDifficulty);
                },
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
