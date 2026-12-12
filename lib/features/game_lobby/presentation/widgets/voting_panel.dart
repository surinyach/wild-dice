import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/assets/app_assets.dart';
import '../../../../services/game_service.dart';
import '../../../../shared/widgets/jungle_primary_button.dart';
import '../../../challenges/domain/challenge.dart';
import '../../../challenges/presentation/widgets/challenge_card.dart';
import '../../domain/round_voting.dart';

class VotingPanel extends StatefulWidget {
  const VotingPanel({
    required this.game,
    required this.gameService,
    required this.onAdvance,
    required this.advancing,
    this.onRoundState,
    this.resolutionReady = true,
    this.showResult = true,
    super.key,
  });
  final Game game;
  final GameLobbyReader gameService;
  final VoidCallback onAdvance;
  final bool advancing;
  final void Function(RoundVoting, List<GamePlayer>)? onRoundState;
  final bool resolutionReady;
  final bool showResult;

  @override
  State<VotingPanel> createState() => _VotingPanelState();
}

class _VotingPanelState extends State<VotingPanel> {
  Stream<RoundVoting?>? _round;
  late Stream<List<GamePlayer>> _players;
  bool _busy = false;
  bool _autoFinalizing = false;
  bool _initializationAttempted = false;

  RoundVotingService? get _service => widget.gameService is RoundVotingService
      ? widget.gameService as RoundVotingService
      : null;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(covariant VotingPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.game.id != widget.game.id ||
        oldWidget.game.currentRound != widget.game.currentRound ||
        oldWidget.gameService != widget.gameService) {
      _subscribe();
    }
  }

  void _subscribe() {
    _initializationAttempted = false;
    _round = _service?.watchVotingRound(
      widget.game.id,
      widget.game.currentRound,
    );
    _players = widget.gameService.watchPlayers(widget.game.id);
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is GameServiceException
                  ? error.message
                  : 'No se ha podido actualizar la votación. Inténtalo de nuevo.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _finalizeWhenReady(RoundVoting round) {
    if (!round.allVoted ||
        round.finalized ||
        _autoFinalizing ||
        _service == null) {
      return;
    }
    _autoFinalizing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      try {
        await _service!.finalizeVoting(widget.game.id, round.number);
      } catch (_) {
        // Another client may have finalized or reopened the round first.
      } finally {
        _autoFinalizing = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final service = _service;
    if (service == null || _round == null) {
      return const Text(
        'La votación no está disponible.',
        textAlign: TextAlign.center,
        style: TextStyle(color: Colors.white70),
      );
    }
    return StreamBuilder<List<GamePlayer>>(
      stream: _players,
      builder: (context, playersSnapshot) => StreamBuilder<RoundVoting?>(
        stream: _round,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Text(
              'No se ha podido cargar la votación.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70),
            );
          }
          final round = snapshot.data;
          if (round == null) {
            final isHost =
                widget.gameService.currentUserId == widget.game.hostUid;
            if (isHost &&
                snapshot.connectionState != ConnectionState.waiting &&
                !_initializationAttempted) {
              _initializationAttempted = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  _run(
                    () => service.ensureVotingRound(
                      widget.game.id,
                      widget.game.currentRound,
                    ),
                  );
                }
              });
            }
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Esperando a que se prepare la votación.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70),
                ),
                if (isHost)
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => _run(
                            () => service.ensureVotingRound(
                              widget.game.id,
                              widget.game.currentRound,
                            ),
                          ),
                    child: const Text('PREPARAR VOTACIÓN'),
                  ),
              ],
            );
          }
          _finalizeWhenReady(round);
          final players = playersSnapshot.data ?? const <GamePlayer>[];
          if (playersSnapshot.hasData && widget.onRoundState != null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) widget.onRoundState?.call(round, players);
            });
          }
          GamePlayer? playerFor(String uid) {
            for (final player in players) {
              if (player.id == uid || player.ownerUid == uid) return player;
            }
            return null;
          }

          final isHost =
              widget.gameService.currentUserId == widget.game.hostUid;
          final accent = ChallengeTypePresentation.forType(round.type).accent;
          if (round.finalized) {
            final winner = round.winnerUid == null
                ? null
                : playerFor(round.winnerUid!);
            final title = switch (round.outcome) {
              VotingOutcome.completed => '¡Desafío completado!',
              VotingOutcome.playerWon =>
                '¡Gana ${winner?.nickname ?? 'Jugador'}!',
              VotingOutcome.failed =>
                round.type == ChallengeType.pvp
                    ? 'Sin ganador'
                    : 'Desafío fallido',
              _ =>
                round.type == ChallengeType.pvp
                    ? 'Sin ganador'
                    : 'No se ha alcanzado la mayoría',
            };
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.onRoundState == null &&
                    round.outcome == VotingOutcome.playerWon &&
                    winner != null)
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: accent,
                    backgroundImage: AppAssets.avatars[winner.avatarId] == null
                        ? null
                        : AssetImage(AppAssets.avatars[winner.avatarId]!),
                  )
                else if (widget.onRoundState == null && round.points > 0)
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.8, end: 1),
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeOutBack,
                    builder: (context, value, child) =>
                        Transform.scale(scale: value, child: child),
                    child: Icon(
                      Icons.stars_rounded,
                      color: accent,
                      size: round.points == ChallengeScores.wild ? 36 : 28,
                    ),
                  ),
                if (widget.showResult)
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                if (widget.onRoundState == null)
                  TweenAnimationBuilder<double>(
                    key: ValueKey(
                      '${round.number}-${round.outcome}-${round.winnerUid}-${round.points}',
                    ),
                    tween: Tween(begin: 0, end: round.points.toDouble()),
                    duration: const Duration(milliseconds: 800),
                    builder: (context, value, _) => Text(
                      '+${value.round()} puntos',
                      style: TextStyle(
                        color: accent,
                        fontSize: round.points == ChallengeScores.wild
                            ? 27
                            : 24,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                if (isHost) ...[
                  const SizedBox(height: 6),
                  LayoutBuilder(
                    builder: (context, constraints) => Center(
                      child: JunglePrimaryButton(
                        key: const Key('complete-round-button'),
                        label: widget.advancing
                            ? 'ACTUALIZANDO…'
                            : widget.game.currentRound ==
                                  widget.game.totalRounds
                            ? 'RESULTADOS FINALES'
                            : 'SIGUIENTE RONDA',
                        icon: Icons.check_rounded,
                        textOnly: true,
                        width: math.min(330.0, constraints.maxWidth),
                        height: 52,
                        loading: widget.advancing,
                        onPressed:
                            widget.advancing || _busy || !widget.resolutionReady
                            ? null
                            : widget.onAdvance,
                      ),
                    ),
                  ),
                ] else
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text(
                      'Esperando al anfitrión',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
              ],
            );
          }
          final uid = widget.gameService.currentUserId;
          final eligible = uid != null && round.eligibleVoterUids.contains(uid);
          final selected = uid == null ? null : round.votes[uid];
          Widget button(
            String label,
            VoteChoice choice,
            IconData icon,
            double width, {
            bool red = false,
            String? semanticsLabel,
            double height = 48,
            Color textColor = const Color(0xFFF7F4E8),
            double horizontalContentPadding = 0,
          }) => JunglePrimaryButton(
            key: ValueKey('vote-${choice.name}'),
            label: label,
            icon: icon,
            semanticsLabel: semanticsLabel,
            textOnly: true,
            textColor: textColor,
            horizontalContentPadding: horizontalContentPadding,
            selected: selected == choice,
            dimmed: selected != null && selected != choice,
            destructive: red,
            width: width,
            height: height,
            onPressed: !eligible || _busy
                ? null
                : () => _run(
                    () => service.submitVote(
                      widget.game.id,
                      round.number,
                      choice,
                    ),
                  ),
          );
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${round.votes.length} / ${round.eligibleVoterUids.length} jugadores han votado',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white70,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final width = math.min(330.0, constraints.maxWidth);
                  if (round.type != ChallengeType.pvp) {
                    final half = math.max(0.0, (width - 8) / 2);
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        button(
                          'COMPLETADO',
                          VoteChoice.completed,
                          Icons.check_rounded,
                          half,
                        ),
                        const SizedBox(width: 8),
                        button(
                          'FALLIDO',
                          VoteChoice.failed,
                          Icons.close_rounded,
                          half,
                          red: true,
                        ),
                      ],
                    );
                  }
                  final a = playerFor(round.selectedPlayerUids[0]);
                  final b = playerFor(round.selectedPlayerUids[1]);
                  final pvpWidth = math.min(414.0, constraints.maxWidth);
                  final third = math.max(0.0, (pvpWidth - 12) / 3);
                  return Center(
                    child: SizedBox(
                      width: pvpWidth,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          button(
                            a?.nickname ?? 'Jugador A',
                            VoteChoice.playerA,
                            Icons.person,
                            third,
                            semanticsLabel:
                                'Gana ${a?.nickname ?? 'Jugador A'}',
                            height: 60,
                            textColor: Colors.white,
                            horizontalContentPadding: 7,
                          ),
                          const SizedBox(width: 6),
                          button(
                            'NINGUNO',
                            VoteChoice.neither,
                            Icons.close,
                            third,
                            red: true,
                            height: 60,
                          ),
                          const SizedBox(width: 6),
                          button(
                            b?.nickname ?? 'Jugador B',
                            VoteChoice.playerB,
                            Icons.person,
                            third,
                            semanticsLabel:
                                'Gana ${b?.nickname ?? 'Jugador B'}',
                            height: 60,
                            textColor: Colors.white,
                            horizontalContentPadding: 7,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              if (!eligible)
                const Text(
                  'No puedes votar en esta ronda.',
                  style: TextStyle(color: Colors.white70),
                ),
            ],
          );
        },
      ),
    );
  }
}
