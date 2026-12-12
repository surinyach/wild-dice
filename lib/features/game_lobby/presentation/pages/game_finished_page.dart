import 'package:flutter/material.dart';

import '../../../../core/routing/app_router.dart';
import '../../../../services/game_service.dart';
import '../../../../shared/widgets/jungle_primary_button.dart';
import '../widgets/leaderboard.dart';
import 'gameplay_background.dart';

class GameFinishedPage extends StatefulWidget {
  const GameFinishedPage({
    required this.game,
    required this.gameService,
    super.key,
  });
  final Game game;
  final GameLobbyReader gameService;

  @override
  State<GameFinishedPage> createState() => _GameFinishedPageState();
}

class _GameFinishedPageState extends State<GameFinishedPage> {
  Game get game => widget.game;
  GameLobbyReader get gameService => widget.gameService;

  @override
  void initState() {
    super.initState();
    if (gameService.currentUserId == game.hostUid &&
        gameService is CustomChallengeAccess) {
      (gameService as CustomChallengeAccess)
          .cleanupCustomChallenges(game.id)
          .catchError((Object _) {});
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF102318),
    body: Stack(
      fit: StackFit.expand,
      children: [
        const GameplayBackground(),
        SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.emoji_events_rounded,
                      size: 48,
                      color: Color(0xFFFFD54F),
                    ),
                    const Text(
                      'FIN DE LA PARTIDA • RESULTADOS',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Expanded(
                      child: LeaderboardList(
                        service: gameService,
                        gameId: game.id,
                        showWinners: true,
                      ),
                    ),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.maxWidth.clamp(0.0, 330.0);
                        final navigator = Navigator.of(context);
                        return Column(
                          children: [
                            JunglePrimaryButton(
                              label: 'NUEVA PARTIDA',
                              icon: Icons.add_rounded,
                              width: width,
                              height: 52,
                              onPressed: () {
                                navigator.popUntil((route) => route.isFirst);
                                navigator.pushNamed(AppRouter.createGame);
                              },
                            ),
                            const SizedBox(height: 8),
                            JunglePrimaryButton(
                              label: 'MENÚ PRINCIPAL',
                              icon: Icons.home_rounded,
                              width: width,
                              height: 52,
                              primary: false,
                              onPressed: () =>
                                  navigator.popUntil((route) => route.isFirst),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
