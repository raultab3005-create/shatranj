import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../data/regions.dart';
import '../state/app_state.dart';
import '../theme.dart';

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});
  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  bool fair = false;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final list = app.cityBoard(fair: fair);
    return Scaffold(
      appBar: AppBar(
        title: const Text('India City Ranks'),
        actions: [
          Row(
            children: [
              const Text('Fair',
                  style: TextStyle(color: AppColors.textDim, fontSize: 13)),
              Switch(
                value: fair,
                activeColor: AppColors.green,
                onChanged: (v) => setState(() => fair = v),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          _podium(list),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                fair
                    ? 'Ranked by points per million people'
                    : 'Ranked by total points',
                style: const TextStyle(color: AppColors.textDim, fontSize: 12),
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: list.length,
              itemBuilder: (_, i) {
                final r = list[i];
                final mine = r.id == app.cityId;
                return Container(
                  margin:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                  decoration: BoxDecoration(
                    color: mine
                        ? AppColors.green.withOpacity(0.16)
                        : AppColors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: mine
                        ? Border.all(color: AppColors.green, width: 1)
                        : null,
                  ),
                  child: ListTile(
                    leading: SizedBox(
                      width: 30,
                      child: Text('${i + 1}',
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: _rankColor(i))),
                    ),
                    title: Row(
                      children: [
                        Text(r.flag, style: const TextStyle(fontSize: 20)),
                        const SizedBox(width: 8),
                        Text(r.name,
                            style: TextStyle(
                                fontWeight: mine
                                    ? FontWeight.bold
                                    : FontWeight.w600)),
                        if (mine)
                          const Padding(
                            padding: EdgeInsets.only(left: 6),
                            child: Text('YOU',
                                style: TextStyle(
                                    color: AppColors.green,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold)),
                          ),
                      ],
                    ),
                    trailing: Text(
                      fair ? r.perCapita.toStringAsFixed(1) : '${r.points}',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Color _rankColor(int i) {
    if (i == 0) return AppColors.gold;
    if (i == 1) return AppColors.silver;
    if (i == 2) return AppColors.bronze;
    return AppColors.textDim;
  }

  Widget _podium(List<Region> list) {
    if (list.length < 3) return const SizedBox(height: 8);
    final top = list.take(3).toList();
    final order = [top[1], top[0], top[2]];
    final heights = [70.0, 100.0, 54.0];
    final colors = [AppColors.silver, AppColors.gold, AppColors.bronze];
    final places = ['2', '1', '3'];
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(3, (i) {
          final r = order[i];
          return Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(r.flag, style: const TextStyle(fontSize: 26)),
                Text(r.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 12)),
                Text(fair ? r.perCapita.toStringAsFixed(1) : '${r.points}',
                    style: const TextStyle(
                        color: AppColors.textDim, fontSize: 11)),
                const SizedBox(height: 4),
                Container(
                  height: heights[i],
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: colors[i].withOpacity(0.85),
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(8)),
                  ),
                  alignment: Alignment.topCenter,
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(places[i],
                      style: const TextStyle(
                          color: Color(0xFF1B1A17),
                          fontWeight: FontWeight.bold,
                          fontSize: 20)),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}
