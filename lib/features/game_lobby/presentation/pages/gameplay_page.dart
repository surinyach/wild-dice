import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../challenges/data/local_challenge_repository.dart';
import '../../../challenges/domain/challenge.dart';
import '../../../challenges/presentation/widgets/challenge_card.dart';
import '../../../../services/game_service.dart';
import '../widgets/leaderboard.dart';
import '../widgets/voting_panel.dart';
import '../widgets/round_leaderboard.dart';
import '../../domain/round_voting.dart';
import 'gameplay_background.dart';
import 'game_finished_page.dart';
import 'round_selection_page.dart';

class GameplayPage extends StatefulWidget {
  const GameplayPage({
    required this.game,
    required this.gameService,
    super.key,
  });
  final Game game;
  final GameLobbyReader gameService;

  @override
  State<GameplayPage> createState() => _GameplayPageState();
}

class _GameplayPageState extends State<GameplayPage> {
  late Game game;
  late Future<List<Challenge>> challengesFuture;
  late Stream<List<GamePlayer>> challengePlayers;
  StreamSubscription<Game?>? subscription;
  bool advancing = false;
  bool finishedRoute = false;
  bool selectionRoute = false;
  RoundVoting? _voting;
  List<GamePlayer> _roundPlayers = const [];
  Map<String, int> _beforeScores = {};
  bool _sawOpen = false;
  bool _showLeaderboard = false;
  bool _resolutionReady = true;
  int _resolutionGeneration = 0;
  String _snapshotKey = '';

  void _roundStateChanged(RoundVoting round, List<GamePlayer> players) {
    final key =
        '${round.finalized}-${round.outcome}-${round.winnerUid}-${round.points}-'
        '${players.map((p) => '${p.id}:${p.score}:${p.nickname}').join('|')}';
    if (_snapshotKey == key) return;
    _snapshotKey = key;
    final previous = _voting;
    if (!round.finalized) {
      if (!_sawOpen || previous?.finalized == true) {
        _beforeScores = {for (final p in players) p.id: p.score};
        if (previous?.finalized == true && previous!.points > 0) {
          for (final p in players) {
            if (p.id == previous.winnerUid ||
                p.ownerUid == previous.winnerUid) {
              final old = _roundPlayers
                  .where((old) => old.id == p.id)
                  .firstOrNull;
              if (old != null && p.score == old.score) {
                _beforeScores[p.id] = p.score - previous.points;
              }
            }
          }
        }
      }
      _sawOpen = true;
      _resolutionGeneration++;
      setState(() {
        _voting = round;
        _roundPlayers = players;
        _showLeaderboard = false;
        _resolutionReady = true;
      });
      return;
    }
    final firstFinalized = previous?.finalized != true;
    setState(() {
      _voting = round;
      _roundPlayers = players;
      if (firstFinalized) {
        _showLeaderboard = !_sawOpen;
        _resolutionReady = !_sawOpen;
      }
    });
    if (firstFinalized && _sawOpen) {
      final generation = ++_resolutionGeneration;
      final reducedMotion = MediaQuery.disableAnimationsOf(context);
      Future.delayed(Duration(milliseconds: reducedMotion ? 0 : 400), () {
        if (!mounted || generation != _resolutionGeneration) return;
        setState(() => _showLeaderboard = true);
      });
    }
  }

  @override
  void initState() {
    super.initState();
    game = widget.game;
    challengesFuture = _loadChallenges(game);
    challengePlayers = widget.gameService.watchPlayers(game.id);
    subscription = widget.gameService.watchGame(game.id).listen((updated) {
      if (!mounted || updated == null) return;

      final shouldShowSelection =
          !selectionRoute &&
          hasPublishedRoundSelection(updated) &&
          (updated.currentRound != game.currentRound ||
              !hasPublishedRoundSelection(game));
      setState(() => game = updated);
      if (updated.status == GameStatus.finished && !finishedRoute) {
        finishedRoute = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => GameFinishedPage(
                  game: updated,
                  gameService: widget.gameService,
                ),
              ),
            );
          }
        });
      } else if (shouldShowSelection) {
        selectionRoute = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(
              settings: const RouteSettings(name: '/round-selection'),
              builder: (_) => RoundSelectionPage(
                game: updated,
                gameService: widget.gameService,
                challengePageBuilder: (selectedGame) => GameplayPage(
                  game: selectedGame,
                  gameService: widget.gameService,
                ),
              ),
            ),
          );
        });
      }
    });
  }

  Future<List<Challenge>> _loadChallenges(Game selectedGame) async {
    final id = selectedGame.selectedChallengeId;
    if (id != null &&
        id.startsWith('custom_') &&
        widget.gameService is CustomChallengeAccess) {
      final challenge = await (widget.gameService as CustomChallengeAccess)
          .watchSelectedCustomChallenge(selectedGame.id, id)
          .first;
      return challenge == null ? [] : [challenge];
    }
    return LocalChallengeRepository().loadChallenges();
  }

  @override
  void dispose() {
    subscription?.cancel();
    super.dispose();
  }

  Future<void> _completeRound() async {
    if (advancing || widget.gameService.currentUserId != game.hostUid) return;
    setState(() => advancing = true);
    try {
      await widget.gameService.advanceRound(game.id);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is GameServiceException
                ? error.message
                : 'No se ha podido avanzar de ronda.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => advancing = false);
    }
  }

  Future<void> _leave() async {
    try {
      await widget.gameService.leaveGame(game.id);
      if (mounted) Navigator.of(context).maybePop();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is GameServiceException
                  ? error.message
                  : 'No se ha podido abandonar la partida.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF102318),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const GameplayBackground(),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxHeight < 650;
                final horizontalPadding = constraints.maxWidth < 380
                    ? 18.0
                    : 24.0;
                final contentWidth = math.max(
                  0.0,
                  constraints.maxWidth - horizontalPadding * 2,
                );
                final shortViewport =
                    constraints.maxHeight < 440 ||
                    MediaQuery.textScalerOf(context).scale(1) > 1.4;
                final challengePanel = FutureBuilder<List<Challenge>>(
                  future: challengesFuture,
                  builder: (context, snapshot) {
                    final challengeId = game.selectedChallengeId;
                    if (challengeId == null) {
                      return const _ChallengeCardMessage(
                        message: 'Tu desafío aparecerá aquí.',
                      );
                    }
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(
                        child: CircularProgressIndicator(color: Colors.white70),
                      );
                    }
                    if (snapshot.hasError || !snapshot.hasData) {
                      return const _ChallengeCardMessage(
                        message:
                            'Los detalles del desafío no están disponibles.',
                      );
                    }
                    final matches = snapshot.data!.where(
                      (challenge) => challenge.id == challengeId,
                    );
                    if (matches.isEmpty) {
                      return const _ChallengeCardMessage(
                        message:
                            'Los detalles del desafío no están disponibles.',
                      );
                    }
                    final challenge = matches.first;
                    if (challenge.type != ChallengeType.pvp) {
                      return ChallengeCard(challenge: challenge);
                    }
                    return StreamBuilder<List<GamePlayer>>(
                      stream: challengePlayers,
                      builder: (context, playersSnapshot) {
                        final players = playersSnapshot.data ?? _roundPlayers;
                        return ChallengeCard(
                          challenge: challenge,
                          participants: {
                            for (
                              var i = 0;
                              i < game.selectedPlayerUids.length;
                              i++
                            )
                              game.selectedPlayerUids[i]:
                                  players
                                      .where(
                                        (player) =>
                                            player.id ==
                                                game.selectedPlayerUids[i] ||
                                            player.ownerUid ==
                                                game.selectedPlayerUids[i],
                                      )
                                      .map((player) => player.nickname)
                                      .firstOrNull ??
                                  'Jugador ${i + 1}',
                          },
                        );
                      },
                    );
                  },
                );
                final action = VotingPanel(
                  game: game,
                  gameService: widget.gameService,
                  advancing: advancing,
                  onAdvance: _completeRound,
                  onRoundState: _roundStateChanged,
                  resolutionReady: _resolutionReady,
                  showResult: !_showLeaderboard,
                );
                final resolutionGeneration = _resolutionGeneration;
                final content = _showLeaderboard && _voting != null
                    ? RoundLeaderboard(
                        key: ValueKey('resolution-$_resolutionGeneration'),
                        round: _voting!,
                        players: _roundPlayers,
                        beforeScores: _beforeScores,
                        animate: _sawOpen,
                        onReady: () {
                          if (mounted &&
                              resolutionGeneration == _resolutionGeneration &&
                              !_resolutionReady) {
                            setState(() => _resolutionReady = true);
                          }
                        },
                      )
                    : challengePanel;
                final shortCardHeight = math.min(440.0, contentWidth / 0.78);
                final pageContent = Column(
                  mainAxisSize: shortViewport
                      ? MainAxisSize.min
                      : MainAxisSize.max,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _RoundNavigation(
                      round: game.currentRound,
                      totalRounds: game.totalRounds,
                      onBack: _leave,
                      onLeave: _leave,
                      onLeaderboard: () => showGameLeaderboard(
                        context,
                        widget.gameService,
                        game.id,
                      ),
                    ),
                    SizedBox(height: compact ? 8 : 12),
                    shortViewport
                        ? SizedBox(height: shortCardHeight, child: content)
                        : Expanded(
                            child: AnimatedSwitcher(
                              duration: MediaQuery.disableAnimationsOf(context)
                                  ? Duration.zero
                                  : const Duration(milliseconds: 300),
                              transitionBuilder: (child, animation) =>
                                  FadeTransition(
                                    opacity: animation,
                                    child: SlideTransition(
                                      position: Tween(
                                        begin: const Offset(0, 0.03),
                                        end: Offset.zero,
                                      ).animate(animation),
                                      child: child,
                                    ),
                                  ),
                              child: content,
                            ),
                          ),
                    SizedBox(height: compact ? 8 : 12),
                    action,
                  ],
                );
                return Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    compact ? 6 : 12,
                    horizontalPadding,
                    compact ? 12 : 20,
                  ),
                  child: shortViewport
                      ? SingleChildScrollView(child: pageContent)
                      : pageContent,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundNavigation extends StatelessWidget {
  const _RoundNavigation({
    required this.round,
    required this.totalRounds,
    required this.onBack,
    required this.onLeave,
    required this.onLeaderboard,
  });
  final int round;
  final int totalRounds;
  final VoidCallback onBack;
  final VoidCallback onLeave;
  final VoidCallback onLeaderboard;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 48,
    child: Row(
      children: [
        SizedBox(
          width: 96,
          child: Align(
            alignment: Alignment.centerLeft,
            child: _RoundIconButton(
              tooltip: 'Volver al menú principal',
              icon: Icons.arrow_back_rounded,
              onPressed: onBack,
            ),
          ),
        ),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'RONDA $round DE $totalRounds',
              key: const Key('current-round'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
                shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Clasificación',
          onPressed: onLeaderboard,
          icon: const Icon(
            Icons.emoji_events_outlined,
            color: Color(0xFFFFD54F),
          ),
        ),
        PopupMenuButton<String>(
          tooltip: 'Opciones de la ronda',
          color: const Color(0xFF173D29),
          icon: const Icon(
            Icons.more_horiz_rounded,
            color: Colors.white,
            size: 28,
          ),
          onSelected: (value) {
            if (value == 'leave') onLeave();
          },
          itemBuilder: (_) => const [
            PopupMenuItem(
              value: 'leave',
              child: Text(
                'Salir de la partida',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 44,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xE61D254A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xCC8BCB2A), width: 2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x61000000),
            blurRadius: 12,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onPressed,
          child: Tooltip(
            message: tooltip,
            child: Icon(icon, color: Colors.white, size: 24),
          ),
        ),
      ),
    ),
  );
}

class _ChallengeCardMessage extends StatelessWidget {
  const _ChallengeCardMessage({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final maxWidth = math.min(
        460.0,
        constraints.hasBoundedWidth ? constraints.maxWidth : 460.0,
      );
      final maxHeight = math.min(
        440.0,
        constraints.hasBoundedHeight ? constraints.maxHeight : 440.0,
      );
      final compact = maxWidth < 340 || maxHeight < 390;
      return Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
          child: AspectRatio(
            aspectRatio: compact ? 0.78 : 0.93,
            child: Container(
              alignment: Alignment.center,
              padding: EdgeInsets.all(compact ? 16 : 28),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                color: const Color(0xF1173324),
                border: Border.all(color: const Color(0xFF78C62C), width: 1.5),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x70000000),
                    blurRadius: 22,
                    offset: Offset(0, 12),
                  ),
                ],
              ),
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: compact ? 18 : 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
