import 'package:flutter/material.dart';

import '../../../../core/assets/app_assets.dart';
import '../../../../services/game_service.dart';

class RankedPlayer {
  const RankedPlayer(this.player, this.rank);
  final GamePlayer player;
  final int rank;
}

List<RankedPlayer> rankPlayers(List<GamePlayer> players) {
  final sorted = List<GamePlayer>.of(players)
    ..sort((a, b) {
      final scoreOrder = b.score.compareTo(a.score);
      if (scoreOrder != 0) return scoreOrder;
      final nameOrder = a.nickname.toLowerCase().compareTo(
        b.nickname.toLowerCase(),
      );
      return nameOrder != 0 ? nameOrder : a.id.compareTo(b.id);
    });
  var rank = 0;
  return List.generate(sorted.length, (index) {
    if (index == 0 || sorted[index].score != sorted[index - 1].score) {
      rank = index + 1;
    }
    return RankedPlayer(sorted[index], rank);
  });
}

void showGameLeaderboard(
  BuildContext context,
  GameLobbyReader service,
  String gameId,
) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => FractionallySizedBox(
      heightFactor: 0.76,
      child: Container(
        decoration: const BoxDecoration(
          color: Color(0xFF153623),
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              ListTile(
                leading: const Icon(
                  Icons.emoji_events_rounded,
                  color: Color(0xFFFFD54F),
                ),
                title: const Text(
                  'CLASIFICACIÓN',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                trailing: IconButton(
                  tooltip: 'Cerrar clasificación',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ),
              Expanded(
                child: LeaderboardList(service: service, gameId: gameId),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class LeaderboardList extends StatelessWidget {
  const LeaderboardList({
    required this.service,
    required this.gameId,
    this.showWinners = false,
    super.key,
  });
  final GameLobbyReader service;
  final String gameId;
  final bool showWinners;

  @override
  Widget build(BuildContext context) => StreamBuilder<List<GamePlayer>>(
    stream: service.watchPlayers(gameId),
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Center(
          child: Text(
            'Las puntuaciones no están disponibles.',
            style: TextStyle(color: Colors.white70),
          ),
        );
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final ranked = rankPlayers(snapshot.data!);
      if (ranked.isEmpty) {
        return const Center(
          child: Text(
            'Todavía no hay jugadores.',
            style: TextStyle(color: Colors.white70),
          ),
        );
      }
      final winnerCount = ranked.where((entry) => entry.rank == 1).length;
      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        itemCount: ranked.length + (showWinners ? 1 : 0),
        itemBuilder: (context, index) {
          if (showWinners && index == 0) {
            final podium = ranked.take(3).toList();
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    winnerCount > 1 ? 'GANADORES EMPATADOS' : 'GANADOR',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFFFFD54F),
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final entry in podium)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: Column(
                            children: [
                              CircleAvatar(
                                radius: entry.rank == 1 ? 27 : 23,
                                backgroundColor: entry.rank == 1
                                    ? const Color(0xFFFFD54F)
                                    : const Color(0xFF91A59A),
                                child: CircleAvatar(
                                  radius: entry.rank == 1 ? 24 : 20,
                                  backgroundColor: const Color(0xFF355B40),
                                  backgroundImage:
                                      AppAssets.avatars[entry
                                              .player
                                              .avatarId] ==
                                          null
                                      ? null
                                      : AssetImage(
                                          AppAssets.avatars[entry
                                              .player
                                              .avatarId]!,
                                        ),
                                  child:
                                      AppAssets.avatars[entry
                                              .player
                                              .avatarId] ==
                                          null
                                      ? const Icon(
                                          Icons.person,
                                          color: Colors.white,
                                        )
                                      : null,
                                ),
                              ),
                              Text(
                                entry.player.nickname,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Container(
                                height: entry.rank == 1 ? 40 : 30,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF355B40),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '#${entry.rank} • ${entry.player.score}',
                                  style: const TextStyle(
                                    color: Color(0xFFFFD54F),
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
            );
          }
          final entry = ranked[index - (showWinners ? 1 : 0)];
          final color = switch (entry.rank) {
            1 => const Color(0xFFFFD54F),
            2 => const Color(0xFFC6CED2),
            3 => const Color(0xFFCD8A50),
            _ => const Color(0xFF9EAA8B),
          };
          final asset = AppAssets.avatars[entry.player.avatarId];
          return Card(
            color: const Color(0xFF204631),
            margin: const EdgeInsets.symmetric(vertical: 4),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: color,
                child: CircleAvatar(
                  radius: 18,
                  backgroundColor: const Color(0xFF355B40),
                  backgroundImage: asset == null ? null : AssetImage(asset),
                  child: asset == null
                      ? const Icon(Icons.person, color: Colors.white)
                      : null,
                ),
              ),
              title: Text(
                entry.player.nickname,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              subtitle: Text(
                entry.rank == 1 ? '1.er puesto' : '#${entry.rank}',
                style: TextStyle(color: color, fontWeight: FontWeight.w700),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (entry.rank <= 3) ...[
                    Icon(Icons.emoji_events_rounded, color: color, size: 18),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    '${entry.player.score} pts',
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}
