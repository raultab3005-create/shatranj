import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../data/avatars.dart';
import '../services/sound_service.dart';
import '../state/app_state.dart';
import '../theme.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final games = app.wins + app.losses + app.draws;
    final winPct = games == 0 ? 0 : (app.wins * 100 / games).round();
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: () => _pickAvatar(context, app),
                child: Stack(
                  children: [
                    AvatarView(avatarId: app.avatarId, radius: 32),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(
                          color: AppColors.surface2,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.edit,
                            size: 13, color: AppColors.text),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(app.playerName,
                      style: const TextStyle(
                          fontSize: 22, fontWeight: FontWeight.bold)),
                  Text(
                      '${app.myCity?.flag ?? ''} ${app.myCity?.name ?? ''}, India',
                      style: const TextStyle(color: AppColors.textDim)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),
          _card(
            child: Column(
              children: [
                _row('Rating', '${app.rating}'),
                _row('Games played', '$games'),
                _row('Wins', '${app.wins}'),
                _row('Draws', '${app.draws}'),
                _row('Losses', '${app.losses}'),
                _row('Win rate', '$winPct%'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Your contribution',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                _row('${app.myCity?.name ?? 'City'} points',
                    '${app.myCity?.points ?? 0}'),
                _row('${app.myCity?.name ?? 'City'} rank',
                    _cityRank(app)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text('How scoring works',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                SizedBox(height: 8),
                Text(
                  'Every win adds 12 points and every draw adds 4 points to '
                  'your city. The India board shows total points, or switch on '
                  '“Fair” to rank by points per million people so smaller '
                  'cities get a real shot at the top 3.',
                  style: TextStyle(color: AppColors.textDim, height: 1.4),
                ),
                SizedBox(height: 10),
                Text(
                  'No entry fees. No cash prizes. Points & pride only — a '
                  'social/esports platform under India’s 2025 gaming law.',
                  style: TextStyle(
                      color: AppColors.textDim,
                      fontSize: 12,
                      fontStyle: FontStyle.italic),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _card(
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeColor: AppColors.green,
              value: app.soundEnabled,
              onChanged: (v) {
                app.setSoundEnabled(v);
                SoundService.instance.enabled = v;
              },
              title: const Text('Sound effects',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('Move, capture, check and game-over sounds',
                  style: TextStyle(color: AppColors.textDim, fontSize: 12)),
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.danger,
              side: const BorderSide(color: AppColors.danger),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            icon: const Icon(Icons.restart_alt),
            label: const Text('Reset my progress'),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (_) => AlertDialog(
                  backgroundColor: AppColors.surface,
                  title: const Text('Reset progress?'),
                  content: const Text(
                      'Clears your stats and regional points back to defaults.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel')),
                    ElevatedButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Reset')),
                  ],
                ),
              );
              if (ok == true) app.resetProgress();
            },
          ),
        ],
      ),
    );
  }

  void _pickAvatar(BuildContext context, AppState app) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Choose your avatar',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 14),
              GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                children: [
                  for (final a in Avatars.list)
                    GestureDetector(
                      onTap: () {
                        app.setAvatar(a.id);
                        Navigator.pop(context);
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: app.avatarId == a.id
                                ? AppColors.green
                                : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: Center(
                          child: AvatarView(avatarId: a.id, radius: 24),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card({required Widget child}) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
        ),
        child: child,
      );

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(color: AppColors.textDim)),
            Text(value,
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      );

  String _cityRank(AppState app) {
    final board = app.cityBoard();
    final i = board.indexWhere((r) => r.id == app.cityId);
    return i < 0 ? '—' : '#${i + 1} of ${board.length}';
  }
}
