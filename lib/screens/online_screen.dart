import 'dart:math';
import 'package:flutter/material.dart';
import '../data/bots.dart';
import '../theme.dart';
import 'play_screen.dart';

class OnlineScreen extends StatefulWidget {
  const OnlineScreen({super.key});
  @override
  State<OnlineScreen> createState() => _OnlineScreenState();
}

class _OnlineScreenState extends State<OnlineScreen> {
  late List<OnlineBot> _online;
  late int _seed;

  @override
  void initState() {
    super.initState();
    _seed = DateTime.now().millisecondsSinceEpoch % 100000;
    _online = BotRoster.onlineNow(seed: _seed);
  }

  Future<void> _startMatch(BotPlayer bot) async {
    // Realistic "searching / connecting" beat before the board opens.
    final rng = Random();
    final waitMs = 900 + rng.nextInt(1600);
    var cancelled = false;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.surface,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            const CircularProgressIndicator(color: AppColors.green),
            const SizedBox(height: 18),
            Text('Connecting to ${bot.name}…',
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('${bot.flag} ${bot.city} • ${bot.rating}',
                style: const TextStyle(
                    color: AppColors.textDim, fontSize: 12)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              cancelled = true;
              Navigator.pop(context);
            },
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    await Future.delayed(Duration(milliseconds: waitMs));
    if (!mounted || cancelled) return;
    Navigator.pop(context); // close the dialog
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PlayScreen(bot: bot)),
    );
  }

  void _quickMatch() {
    final available = _online.where((o) => !o.inGame).toList();
    if (available.isEmpty) return;
    final pick = available[Random().nextInt(available.length)];
    _startMatch(pick.bot);
  }

  @override
  Widget build(BuildContext context) {
    final onlineCount = _online.where((o) => !o.inGame).length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Play Online'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () => setState(() {
              _seed = DateTime.now().millisecondsSinceEpoch % 100000;
              _online = BotRoster.onlineNow(seed: _seed);
            }),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: const BoxDecoration(
                      color: Color(0xFF4CD07D), shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                Text('$onlineCount players online',
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 13)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _quickMatch,
                icon: const Icon(Icons.bolt),
                label: const Text('Quick match'),
              ),
            ),
          ),
          if (kLabelBotsHonestly)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Practice opponents while the community grows. Win to earn '
                'points for your city.',
                style: TextStyle(color: AppColors.textDim, fontSize: 11),
              ),
            ),
          Expanded(
            child: ListView.builder(
              itemCount: _online.length,
              itemBuilder: (_, i) => _row(_online[i]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(OnlineBot o) {
    final b = o.bot;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: ListTile(
        leading: Stack(
          clipBehavior: Clip.none,
          children: [
            CircleAvatar(
              backgroundColor: AppColors.surface2,
              child: Text(b.initial,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, color: AppColors.text)),
            ),
            Positioned(
              right: -1,
              bottom: -1,
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: o.inGame ? AppColors.textDim : const Color(0xFF4CD07D),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.surface, width: 2),
                ),
              ),
            ),
          ],
        ),
        title: Row(
          children: [
            Text(b.name,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            if (kLabelBotsHonestly)
              Container(
                margin: const EdgeInsets.only(left: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColors.surface2,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text('BOT',
                    style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textDim)),
              ),
          ],
        ),
        subtitle: Text('${b.flag} ${b.city} • ${b.rating}',
            style: const TextStyle(color: AppColors.textDim, fontSize: 12)),
        trailing: o.inGame
            ? const Text('in game',
                style: TextStyle(color: AppColors.textDim, fontSize: 12))
            : ElevatedButton(
                onPressed: () => _startMatch(b),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 8),
                ),
                child: const Text('Play'),
              ),
      ),
    );
  }
}
