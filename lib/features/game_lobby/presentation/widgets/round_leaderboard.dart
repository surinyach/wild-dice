import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/assets/app_assets.dart';
import '../../../../services/game_service.dart';
import '../../domain/round_voting.dart';

/// Presents score changes locally; the round and player documents remain the
/// sole source of truth. A pre-round score is never written back to Firestore.
class RoundLeaderboard extends StatefulWidget {
  const RoundLeaderboard({
    super.key,
    required this.round,
    required this.players,
    required this.beforeScores,
    required this.animate,
    required this.onReady,
  });

  final RoundVoting round;
  final List<GamePlayer> players;
  final Map<String, int> beforeScores;
  final bool animate;
  final VoidCallback onReady;

  @override
  State<RoundLeaderboard> createState() => _RoundLeaderboardState();
}

class _RoundLeaderboardState extends State<RoundLeaderboard> {
  bool _started = false;
  bool _counting = false;
  bool _reordered = false;
  bool _fallback = false;
  Timer? _timer;
  Timer? _waitTimer;

  GamePlayer? get _winner => widget.players
      .where(
        (p) =>
            p.id == widget.round.winnerUid ||
            p.ownerUid == widget.round.winnerUid,
      )
      .firstOrNull;

  void _startIfReady() {
    if (_started) return;
    final winner = _winner;
    final before = winner == null ? null : widget.beforeScores[winner.id];
    // Player and round snapshots can arrive in either order. Wait for the
    // transaction's score update before attempting a visual score increase.
    if (widget.animate &&
        !_fallback &&
        widget.round.points > 0 &&
        (winner == null ||
            before == null ||
            winner.score != before + widget.round.points)) {
      _waitTimer ??= Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => _fallback = true);
      });
      return;
    }
    _waitTimer?.cancel();
    _started = true;
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (!widget.animate || _fallback || reduced || widget.round.points == 0) {
      _counting = true;
      _reordered = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onReady();
      });
      return;
    }
    _timer = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() => _counting = true);
      _timer = Timer(const Duration(milliseconds: 800), () {
        if (!mounted) return;
        setState(() => _reordered = true);
        _timer = Timer(const Duration(milliseconds: 500), () {
          if (mounted) widget.onReady();
        });
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _waitTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _startIfReady();
    int oldScore(GamePlayer p) => widget.beforeScores[p.id] ?? p.score;
    List<GamePlayer> ordered(bool current) =>
        List.of(widget.players)..sort((a, b) {
          final comparison = (current ? b.score : oldScore(b)).compareTo(
            current ? a.score : oldScore(a),
          );
          if (comparison != 0) return comparison;
          final names = a.nickname.toLowerCase().compareTo(
            b.nickname.toLowerCase(),
          );
          return names != 0 ? names : a.id.compareTo(b.id);
        });
    final initial = ordered(!widget.animate || _fallback);
    final current = ordered(true);
    final visible = _reordered ? current : initial;
    const rowHeight = 64.0;
    return Column(
      children: [
        const Text(
          '🏆  CLASIFICACIÓN',
          style: TextStyle(
            color: Color(0xFFFFD54F),
            fontSize: 21,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xEE153623),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFF477846)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: SingleChildScrollView(
                child: SizedBox(
                  height: rowHeight * visible.length,
                  child: Stack(
                    children: [
                      for (final player in widget.players)
                        AnimatedPositioned(
                          key: ValueKey('ranking-${player.id}'),
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 500),
                          curve: Curves.easeInOut,
                          top: visible.indexOf(player) * rowHeight,
                          left: 0,
                          right: 0,
                          height: rowHeight,
                          child: Builder(
                            builder: (context) {
                              final index = visible.indexOf(player);
                              final score = _reordered
                                  ? player.score
                                  : oldScore(player);
                              final rank =
                                  visible
                                      .where(
                                        (p) =>
                                            (_reordered
                                                ? p.score
                                                : oldScore(p)) >
                                            score,
                                      )
                                      .length +
                                  1;
                              final award =
                                  widget.round.points > 0 &&
                                  (player.id == widget.round.winnerUid ||
                                      player.ownerUid ==
                                          widget.round.winnerUid);
                              final asset = AppAssets.avatars[player.avatarId];
                              return Container(
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: award
                                      ? const Color(0xFF315E35)
                                      : rank == 1
                                      ? const Color(0xFF3C4D2A)
                                      : const Color(0xFF204631),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 38,
                                      child: Text(
                                        '$rank',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: rank == 1
                                              ? const Color(0xFFFFD54F)
                                              : Colors.white70,
                                          fontSize: 18,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                    CircleAvatar(
                                      radius: 19,
                                      backgroundColor: const Color(0xFF537B45),
                                      backgroundImage: asset == null
                                          ? null
                                          : AssetImage(asset),
                                      child: asset == null
                                          ? const Icon(
                                              Icons.person,
                                              color: Colors.white,
                                            )
                                          : null,
                                    ),
                                    const SizedBox(width: 9),
                                    Expanded(
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            player.nickname,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          if (award)
                                            Text(
                                              '+${widget.round.points} puntos',
                                              style: const TextStyle(
                                                color: Color(0xFFAEEC66),
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    if (_reordered &&
                                        initial.indexOf(player) != index)
                                      Text(
                                        initial.indexOf(player) > index
                                            ? '↑${initial.indexOf(player) - index}'
                                            : '↓${index - initial.indexOf(player)}',
                                        style: const TextStyle(
                                          color: Colors.white70,
                                        ),
                                      ),
                                    const SizedBox(width: 8),
                                    TweenAnimationBuilder<double>(
                                      tween: Tween(
                                        begin: widget.animate && !_fallback
                                            ? oldScore(player).toDouble()
                                            : player.score.toDouble(),
                                        end:
                                            (_counting
                                                    ? player.score
                                                    : oldScore(player))
                                                .toDouble(),
                                      ),
                                      duration:
                                          _fallback ||
                                              MediaQuery.disableAnimationsOf(
                                                context,
                                              )
                                          ? Duration.zero
                                          : const Duration(milliseconds: 800),
                                      curve: Curves.easeOut,
                                      builder: (_, value, _) => Text(
                                        '${value.round()}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 17,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
