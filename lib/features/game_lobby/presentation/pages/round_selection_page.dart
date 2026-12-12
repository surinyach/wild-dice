import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/assets/app_assets.dart';
import '../../../../services/game_service.dart';
import '../../../../shared/widgets/jungle_primary_button.dart';
import '../../../challenges/domain/challenge.dart';
import '../../../challenges/presentation/widgets/challenge_card.dart';
import '../widgets/leaderboard.dart';
import 'game_finished_page.dart';
import 'gameplay_background.dart';

const double _avatarInitialAngleOffset = 0;

double _rouletteSpinProgress(double progress) {
  const brakingPoint = 0.56;
  const distanceAtBraking = 5 * brakingPoint / (3 + 2 * brakingPoint);
  if (progress <= brakingPoint) {
    return distanceAtBraking *
        Curves.easeInCubic.transform(progress / brakingPoint);
  }

  final brakingProgress = (progress - brakingPoint) / (1 - brakingPoint);
  return distanceAtBraking +
      (1 - distanceAtBraking) * Curves.easeOutQuint.transform(brakingProgress);
}

bool hasPublishedRoundSelection(Game game) {
  final type = game.selectedChallengeType;
  final expectedPlayers = switch (type) {
    ChallengeType.normal || ChallengeType.wild => 1,
    ChallengeType.pvp => 2,
    null => 0,
  };
  return game.status == GameStatus.inProgress &&
      game.selectedChallengeId != null &&
      expectedPlayers > 0 &&
      game.selectedPlayerUids.length == expectedPlayers;
}

int _selectedWheelPlayerOrdinal(GamePlayer player, List<String> selectedUids) {
  for (var index = 0; index < selectedUids.length; index++) {
    if (player.id == selectedUids[index] ||
        player.ownerUid == selectedUids[index]) {
      return index;
    }
  }
  return -1;
}

double _wheelSlotAngle(int index, int playerCount) {
  // Keep every player on an evenly spaced slot in all challenge modes.
  return -math.pi / 2 + index * (2 * math.pi / playerCount);
}

enum _SelectionPhase {
  loading,
  spinning,
  slowing,
  highlighting,
  revealing,
  ready,
  invalid,
}

/// Reveals the selection already published in the shared game document.
class RoundSelectionPage extends StatefulWidget {
  const RoundSelectionPage({
    required this.game,
    required this.gameService,
    required this.challengePageBuilder,
    super.key,
  });

  final Game game;
  final GameLobbyReader gameService;
  final Widget Function(Game game) challengePageBuilder;

  @override
  State<RoundSelectionPage> createState() => _RoundSelectionPageState();
}

class _RoundSelectionPageState extends State<RoundSelectionPage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late Game game;
  late final AnimationController _spinController;
  late final AnimationController _revealController;
  late final AnimationController _entranceController;
  StreamSubscription<Game?>? _gameSubscription;
  StreamSubscription<List<GamePlayer>>? _playersSubscription;
  Timer? _highlightTimer;
  List<GamePlayer> _players = const [];
  List<GamePlayer> _wheelPlayers = const [];
  _SelectionPhase _phase = _SelectionPhase.loading;
  Object? _playersError;
  Object? _gameError;
  double _avatarOrbitEndAngle = 8 * math.pi;
  bool _playersLoaded = false;
  bool _motionPreferenceLoaded = false;
  bool _reducedMotion = false;
  bool _animationStarted = false;
  bool _navigating = false;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    game = widget.game;
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 8200),
    );
    _spinController.addListener(_handleSpinTick);
    _revealController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _revealController.addListener(_handleRevealTick);
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    if (!hasPublishedRoundSelection(game)) {
      _phase = _SelectionPhase.invalid;
    }
    _listenToGame();
    _listenToPlayers();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    _motionPreferenceLoaded = true;
    if (reduceMotion && !_reducedMotion && _animationStarted) {
      _highlightTimer?.cancel();
      _highlightTimer = null;
      _spinController.value = 1;
      _revealController.value = 1;
      _entranceController.value = 1;
      if (mounted) setState(() => _phase = _SelectionPhase.ready);
    }
    _reducedMotion = reduceMotion;
    _startWhenReady();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _gameSubscription?.cancel();
    _playersSubscription?.cancel();
    _highlightTimer?.cancel();
    _spinController.dispose();
    _revealController.dispose();
    _entranceController.dispose();
    super.dispose();
  }

  void _handleSpinTick() {
    if (_phase == _SelectionPhase.spinning && _spinController.value >= 0.56) {
      setState(() => _phase = _SelectionPhase.slowing);
    }
  }

  void _handleRevealTick() {
    if (_phase == _SelectionPhase.highlighting &&
        _revealController.value >= 0.3) {
      setState(() => _phase = _SelectionPhase.highlighting);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // AnimationController keeps its elapsed value while Flutter suspends
    // frames in the background. Resume therefore continues the same reveal.
  }

  void _listenToGame() {
    _gameSubscription?.cancel();
    _gameSubscription = widget.gameService
        .watchGame(game.id)
        .listen(
          (updated) {
            if (!mounted || updated == null) return;

            if (updated.status == GameStatus.finished) {
              _replaceWithFinished();
              return;
            }
            final selectionChanged =
                updated.currentRound != game.currentRound ||
                updated.selectedChallengeId != game.selectedChallengeId ||
                updated.selectedChallengeType != game.selectedChallengeType ||
                !_samePlayers(
                  updated.selectedPlayerUids,
                  game.selectedPlayerUids,
                );
            if (selectionChanged && hasPublishedRoundSelection(updated)) {
              _replaceWithSelection(updated);
              return;
            }
            setState(() {
              game = updated;
              _gameError = null;
            });
          },
          onError: (Object error) {
            if (mounted) setState(() => _gameError = error);
          },
        );
  }

  void _listenToPlayers() {
    _playersSubscription?.cancel();
    setState(() {
      _playersError = null;
      _playersLoaded = false;
    });
    _playersSubscription = widget.gameService
        .watchPlayers(game.id)
        .listen(
          (players) {
            if (!mounted) return;
            final shouldStart = !_animationStarted;
            setState(() {
              _players = List.unmodifiable(players);
              if (shouldStart) {
                _wheelPlayers = List.unmodifiable(
                  players.where(
                    (player) =>
                        player.active ||
                        game.selectedPlayerUids.contains(player.id),
                  ),
                );
              }
              _playersLoaded = true;
              _playersError = null;
            });
            _startWhenReady();
          },
          onError: (Object error) {
            if (!mounted) return;
            final shouldStart = !_animationStarted;
            setState(() {
              _playersError = error;
              _playersLoaded = true;
              if (shouldStart) _wheelPlayers = const [];
            });
            _startWhenReady();
          },
        );
  }

  void _startWhenReady() {
    if (!_motionPreferenceLoaded ||
        !_playersLoaded ||
        _animationStarted ||
        !hasPublishedRoundSelection(game)) {
      return;
    }
    _animationStarted = true;
    _wheelPlayers = List.unmodifiable(_wheelPlayersWithSelectedPlayersFirst());
    final playerCount = _wheelPlayers.length;
    if (playerCount > 0) {
      final selectedUid = game.selectedPlayerUids.first;
      final selectedIndex = _wheelPlayers.indexWhere(
        (player) => player.id == selectedUid || player.ownerUid == selectedUid,
      );
      if (selectedIndex >= 0) {
        _avatarOrbitEndAngle =
            8 * math.pi -
            selectedIndex * (2 * math.pi / playerCount) -
            _avatarInitialAngleOffset;
      }
    }
    if (_reducedMotion) {
      _spinController.value = 1;
      _revealController.value = 1;
      _entranceController.value = 1;
      setState(() => _phase = _SelectionPhase.ready);
      return;
    }
    setState(() => _phase = _SelectionPhase.spinning);
    _entranceController.forward();
    _spinController.forward().whenCompleteOrCancel(() {
      if (!mounted) return;
      setState(() => _phase = _SelectionPhase.highlighting);
      _highlightTimer = Timer(const Duration(milliseconds: 900), () {
        if (!mounted) return;
        setState(() => _phase = _SelectionPhase.revealing);
        _revealController.forward().whenCompleteOrCancel(() {
          if (mounted) setState(() => _phase = _SelectionPhase.ready);
        });
      });
    });
  }

  List<GamePlayer?> get _selectedPlayers => game.selectedPlayerUids
      .map((uid) {
        for (final player in _players) {
          if (player.id == uid || player.ownerUid == uid) return player;
        }
        return null;
      })
      .toList(growable: false);

  bool get _revealed =>
      _phase == _SelectionPhase.revealing || _phase == _SelectionPhase.ready;

  Future<void> _openChallenge() async {
    if (_phase != _SelectionPhase.ready || _navigating) return;
    _navigating = true;
    await Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/gameplay'),
        builder: (_) => widget.challengePageBuilder(game),
      ),
    );
  }

  Future<void> _leave() async {
    if (_leaving || _navigating) return;
    _leaving = true;
    try {
      await widget.gameService.leaveGame(game.id);
      if (mounted) Navigator.of(context).maybePop();
    } catch (error) {
      _leaving = false;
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

  void _replaceWithFinished() {
    if (_navigating || !mounted) return;
    _navigating = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).pushReplacement<void, void>(
        MaterialPageRoute<void>(
          builder: (_) =>
              GameFinishedPage(game: game, gameService: widget.gameService),
        ),
      );
    });
  }

  void _replaceWithSelection(Game updated) {
    if (_navigating || !mounted) return;
    _navigating = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).pushReplacement<void, void>(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: '/round-selection'),
          builder: (_) => RoundSelectionPage(
            game: updated,
            gameService: widget.gameService,
            challengePageBuilder: widget.challengePageBuilder,
          ),
        ),
      );
    });
  }

  bool _samePlayers(List<String> first, List<String> second) {
    if (first.length != second.length) return false;
    for (var index = 0; index < first.length; index++) {
      if (first[index] != second[index]) return false;
    }
    return true;
  }

  List<GamePlayer> _wheelPlayersWithSelectedPlayersFirst() {
    final selected = <GamePlayer>[];
    for (final uid in game.selectedPlayerUids) {
      for (final player in _wheelPlayers) {
        if ((player.id == uid || player.ownerUid == uid) &&
            !selected.any((entry) => entry.id == player.id)) {
          selected.add(player);
          break;
        }
      }
    }
    final selectedIds = selected.map((player) => player.id).toSet();
    return [
      ...selected,
      ..._wheelPlayers.where((player) => !selectedIds.contains(player.id)),
    ];
  }

  String get _statusText => switch (_phase) {
    _SelectionPhase.loading => 'Eligiendo jugador…',
    _SelectionPhase.spinning => 'La ruleta está girando…',
    _SelectionPhase.slowing => 'Casi se detiene…',
    _SelectionPhase.highlighting => '¡Resultado!',
    _SelectionPhase.revealing || _SelectionPhase.ready =>
      game.selectedChallengeType == ChallengeType.pvp
          ? '¡ENFRENTAMIENTO!'
          : '¡TE HA TOCADO!',
    _SelectionPhase.invalid => 'Selección de ronda no disponible',
  };

  Widget _heading(Color accent, {required bool compact}) {
    final pvpReveal =
        _revealed && game.selectedChallengeType == ChallengeType.pvp;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          pvpReveal ? '¡DUELO!' : '¿A QUIÉN LE TOCA?',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white,
            fontSize: compact ? 20 : 25,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.1,
            shadows: const [Shadow(color: Colors.black54, blurRadius: 9)],
          ),
        ),
        const SizedBox(height: 3),
        Text(
          _statusText,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: accent,
            fontSize: compact ? 12 : 13,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
        ),
      ],
    );
  }

  Widget _challengeButton(double width, double height) => SizedBox(
    height: height,
    child: Center(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(scale: animation, child: child),
        ),
        child: _phase == _SelectionPhase.ready
            ? JunglePrimaryButton(
                key: const Key('view-challenge-button'),
                label: 'VER DESAFÍO',
                icon: Icons.visibility_rounded,
                primary: true,
                width: width,
                height: height,
                semanticsLabel: 'Ver desafío',
                onPressed: _openChallenge,
              )
            : SizedBox(
                key: const ValueKey('view-challenge-placeholder'),
                width: width,
                height: height,
              ),
      ),
    ),
  );

  Widget _wheelWidget(Color accent, double diameter) => AnimatedBuilder(
    animation: _entranceController,
    builder: (context, child) => Opacity(
      opacity: Curves.easeOut.transform(_entranceController.value),
      child: Transform.scale(
        scale:
            0.92 +
            0.08 * Curves.easeOutBack.transform(_entranceController.value),
        child: child,
      ),
    ),
    child: SizedBox.square(
      dimension: diameter,
      child: Semantics(
        key: const Key('round-selection-wheel'),
        label: 'Ruleta con ${_wheelPlayers.length} jugadores',
        child: _PlayerRoulette(
          players: _wheelPlayers,
          selectedUids: game.selectedPlayerUids,
          orbitProgress: _spinController,
          avatarOrbitEndAngle: _avatarOrbitEndAngle,
          accent: accent,
          highlighted: _phase == _SelectionPhase.highlighting,
        ),
      ),
    ),
  );

  Widget _selectionContents(Color accent, double diameter) {
    if (_phase == _SelectionPhase.invalid) {
      return const Center(
        child: Text(
          'La selección de ronda aún no está disponible.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 420),
      switchInCurve: Curves.easeOutBack,
      switchOutCurve: Curves.easeIn,
      child: _revealed
          ? _SelectionReveal(
              key: const ValueKey('selection-reveal'),
              players: _selectedPlayers,
              selectedUids: game.selectedPlayerUids,
              challengeType: game.selectedChallengeType ?? ChallengeType.normal,
              accent: accent,
              animation: _revealController,
              prominent: true,
            )
          : Center(
              key: const ValueKey('selection-wheel'),
              child: _wheelWidget(accent, diameter),
            ),
    );
  }

  Widget _landscapeRouletteLayout(Color accent) {
    return Column(
      key: const ValueKey('landscape-roulette-layout'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(accent, compact: true),
        Expanded(
          child: LayoutBuilder(
            builder: (context, area) {
              final diameter = math
                  .min(math.min(area.maxWidth, area.maxHeight), 540.0)
                  .toDouble();
              if (_phase == _SelectionPhase.invalid) {
                return _selectionContents(accent, diameter);
              }
              return Center(child: _wheelWidget(accent, diameter));
            },
          ),
        ),
        if (_playersError != null)
          TextButton(
            onPressed: _listenToPlayers,
            child: const Text('Reintentar'),
          ),
      ],
    );
  }

  Widget _landscapeRevealLayout(Color accent) => Column(
    key: const ValueKey('landscape-player-reveal'),
    children: [
      _heading(accent, compact: true),
      Expanded(
        child: Center(
          child: _SelectionReveal(
            players: _selectedPlayers,
            selectedUids: game.selectedPlayerUids,
            challengeType: game.selectedChallengeType ?? ChallengeType.normal,
            accent: accent,
            animation: _revealController,
            prominent: true,
          ),
        ),
      ),
    ],
  );

  Widget _landscapeContents(Color accent) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 480),
    switchInCurve: Curves.easeOutCubic,
    switchOutCurve: Curves.easeInCubic,
    transitionBuilder: (child, animation) => FadeTransition(
      opacity: animation,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.96, end: 1).animate(animation),
        child: child,
      ),
    ),
    child: _revealed
        ? _landscapeRevealLayout(accent)
        : _landscapeRouletteLayout(accent),
  );

  @override
  Widget build(BuildContext context) {
    final type = game.selectedChallengeType;
    final accent = type == null
        ? const Color(0xFF78C62C)
        : ChallengeTypePresentation.forType(type).accent;
    final compact = MediaQuery.sizeOf(context).height < 700;
    return Scaffold(
      backgroundColor: const Color(0xFF102318),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const GameplayBackground(),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final horizontal = constraints.maxWidth < 380 ? 18.0 : 24.0;
                final buttonHeight = compact ? 52.0 : 58.0;
                final landscape = constraints.maxWidth > constraints.maxHeight;
                final buttonWidth = landscape
                    ? math.min(constraints.maxWidth * 0.34, 300.0)
                    : constraints.maxWidth.clamp(220, 330).toDouble();
                final topBar = _SelectionTopBar(
                  round: game.currentRound,
                  totalRounds: game.totalRounds,
                  accent: accent,
                  onBack: _leave,
                  onLeaderboard: () =>
                      showGameLeaderboard(context, widget.gameService, game.id),
                );
                return Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontal,
                    landscape
                        ? 4
                        : compact
                        ? 5
                        : 12,
                    horizontal,
                    landscape
                        ? 5
                        : compact
                        ? 10
                        : 18,
                  ),
                  child: landscape
                      ? Column(
                          children: [
                            topBar,
                            Expanded(child: _landscapeContents(accent)),
                            if (_gameError != null && !_revealed)
                              const Padding(
                                padding: EdgeInsets.only(bottom: 4),
                                child: Text(
                                  'Reconectando con la partida…',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white60,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            _challengeButton(buttonWidth, buttonHeight),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            topBar,
                            SizedBox(height: compact ? 6 : 10),
                            _heading(accent, compact: compact),
                            Expanded(
                              child: LayoutBuilder(
                                builder: (context, area) => _selectionContents(
                                  accent,
                                  math
                                      .min(
                                        math.min(area.maxWidth, area.maxHeight),
                                        540.0,
                                      )
                                      .toDouble(),
                                ),
                              ),
                            ),
                            if (_playersError != null && !_revealed)
                              TextButton(
                                onPressed: _listenToPlayers,
                                child: const Text('Reintentar'),
                              ),
                            if (_gameError != null)
                              const Text(
                                'Reconectando con la partida…',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white60,
                                  fontSize: 11,
                                ),
                              ),
                            _challengeButton(buttonWidth, buttonHeight),
                          ],
                        ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SelectionTopBar extends StatelessWidget {
  const _SelectionTopBar({
    required this.round,
    required this.totalRounds,
    required this.accent,
    required this.onBack,
    required this.onLeaderboard,
  });
  final int round;
  final int totalRounds;
  final Color accent;
  final VoidCallback onBack;
  final VoidCallback onLeaderboard;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 46,
    child: Row(
      children: [
        _SelectionBackButton(onPressed: onBack),
        Expanded(
          child: Text(
            'RONDA $round DE $totalRounds',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.1,
            ),
          ),
        ),
        SizedBox(
          width: 44,
          height: 44,
          child: IconButton(
            tooltip: 'Clasificación',
            padding: EdgeInsets.zero,
            onPressed: onLeaderboard,
            icon: const Icon(
              Icons.emoji_events_outlined,
              color: Color(0xFFFFD54F),
            ),
          ),
        ),
      ],
    ),
  );
}

class _SelectionBackButton extends StatelessWidget {
  const _SelectionBackButton({required this.onPressed});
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
          key: const Key('round-selection-back-button'),
          borderRadius: BorderRadius.circular(12),
          onTap: onPressed,
          child: const Tooltip(
            message: 'Salir de la partida',
            child: Icon(
              Icons.arrow_back_rounded,
              color: Colors.white,
              size: 24,
            ),
          ),
        ),
      ),
    ),
  );
}

class _PlayerRoulette extends StatelessWidget {
  const _PlayerRoulette({
    required this.players,
    required this.selectedUids,
    required this.orbitProgress,
    required this.avatarOrbitEndAngle,
    required this.accent,
    required this.highlighted,
  });

  final List<GamePlayer> players;
  final List<String> selectedUids;
  final Animation<double> orbitProgress;
  final double avatarOrbitEndAngle;
  final Color accent;
  final bool highlighted;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final side = math.min(constraints.maxWidth, constraints.maxHeight);
      final viewportWidth = MediaQuery.sizeOf(context).width;
      final artworkScale = (viewportWidth / (side * 0.88))
          .clamp(1.0, 1.65)
          .toDouble();
      final artworkScaleRatio = artworkScale / 1.65;
      // Bring the orbit slightly inward while keeping it centered on the disc.
      final radius = side * 0.265 * artworkScaleRatio;
      final availableAvatarSize =
          2 * math.pi * radius / math.max(players.length, 1) * 0.53;
      final minimumAvatarSize = players.length > 12 ? 17.0 : 23.0;
      final maximumAvatarSize = math.max(minimumAvatarSize, side * 0.11);
      final avatarSize = players.isEmpty
          ? 23.0
          : availableAvatarSize
                .clamp(minimumAvatarSize, maximumAvatarSize)
                .toDouble();
      return AnimatedBuilder(
        animation: orbitProgress,
        builder: (context, _) {
          final orbitAngle =
              avatarOrbitEndAngle * _rouletteSpinProgress(orbitProgress.value);
          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Container(
                width: side * 0.88 * artworkScaleRatio,
                height: side * 0.88 * artworkScaleRatio,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.42),
                      blurRadius: side * 0.12,
                      spreadRadius: side * 0.02,
                    ),
                    BoxShadow(
                      color: accent.withValues(alpha: 0.24),
                      blurRadius: side * 0.2,
                      spreadRadius: side * 0.045,
                    ),
                  ],
                ),
              ),
              RepaintBoundary(
                child: Stack(
                  fit: StackFit.expand,
                  clipBehavior: Clip.none,
                  children: [
                    Transform.translate(
                      // The roulette disc sits slightly above the artwork
                      // center; offset the image to align it with the orbit.
                      offset: Offset(0, side * 0.023 * artworkScale),
                      child: Transform.scale(
                        scale: artworkScale,
                        child: Image.asset(
                          AppAssets.rouletteBase,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.high,
                        ),
                      ),
                    ),
                    for (var index = 0; index < players.length; index++)
                      _positionAvatar(
                        player: players[index],
                        index: index,
                        radius: radius,
                        centerX: side / 2 + side * 0.005,
                        centerY: side / 2,
                        size: avatarSize,
                        orbitAngle: orbitAngle,
                        selected:
                            highlighted &&
                            _selectedWheelPlayerOrdinal(
                                  players[index],
                                  selectedUids,
                                ) >=
                                0,
                        dimmed:
                            highlighted &&
                            _selectedWheelPlayerOrdinal(
                                  players[index],
                                  selectedUids,
                                ) <
                                0,
                        accent: accent,
                      ),
                    if (players.isEmpty)
                      const Center(
                        child: Text(
                          'Jugadores',
                          style: TextStyle(
                            color: Colors.white70,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      );
    },
  );

  Widget _positionAvatar({
    required GamePlayer player,
    required int index,
    required double radius,
    required double centerX,
    required double centerY,
    required double size,
    required double orbitAngle,
    required bool selected,
    required bool dimmed,
    required Color accent,
  }) {
    final angle =
        _wheelSlotAngle(index, players.length) +
        _avatarInitialAngleOffset +
        orbitAngle;
    final avatarAccent = selected ? accent : const Color(0xFF9EAA8B);
    return Positioned(
      left: centerX + radius * math.cos(angle) - size / 2,
      top: centerY + radius * math.sin(angle) - size / 2,
      width: size,
      height: size,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 320),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            const BoxShadow(
              color: Color(0xCC080E0B),
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
            if (selected)
              BoxShadow(
                color: avatarAccent.withValues(alpha: 0.5),
                blurRadius: size * 0.42,
                spreadRadius: size * 0.025,
              ),
          ],
        ),
        child: AnimatedOpacity(
          opacity: dimmed ? 0.72 : 1,
          duration: const Duration(milliseconds: 320),
          child: AnimatedScale(
            scale: selected ? 1.04 : 1,
            duration: const Duration(milliseconds: 320),
            child: _PlayerAvatar(
              player: player,
              size: size,
              accent: avatarAccent,
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayerAvatar extends StatelessWidget {
  const _PlayerAvatar({
    required this.player,
    required this.size,
    required this.accent,
  });
  final GamePlayer player;
  final double size;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final asset = AppAssets.avatars[player.avatarId];
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF102318),
        border: Border.all(color: accent, width: 2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x88000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: CircleAvatar(
        backgroundColor: const Color(0xFF355B40),
        backgroundImage: asset == null ? null : AssetImage(asset),
        child: asset == null
            ? Icon(Icons.person_rounded, color: Colors.white, size: size * 0.48)
            : null,
      ),
    );
  }
}

class _SelectionReveal extends StatelessWidget {
  const _SelectionReveal({
    required this.players,
    required this.selectedUids,
    required this.challengeType,
    required this.accent,
    required this.animation,
    this.prominent = false,
    super.key,
  });

  final List<GamePlayer?> players;
  final List<String> selectedUids;
  final ChallengeType challengeType;
  final Color accent;
  final Animation<double> animation;
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    final isPvp = challengeType == ChallengeType.pvp;
    final count = isPvp ? 2 : 1;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) => Opacity(
        opacity: animation.value,
        child: Transform.translate(
          offset: Offset(0, 10 * (1 - animation.value)),
          child: Transform.scale(
            scale: 0.92 + 0.08 * Curves.easeOutBack.transform(animation.value),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var index = 0; index < count; index++) ...[
                  if (index == 1)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        'VS',
                        style: TextStyle(
                          color: accent,
                          fontSize: prominent ? 28 : 15,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.3,
                          shadows: const [
                            Shadow(color: Color(0xAA000000), blurRadius: 8),
                          ],
                        ),
                      ),
                    ),
                  _RevealPlayer(
                    player: index < players.length ? players[index] : null,
                    uid: index < selectedUids.length ? selectedUids[index] : '',
                    accent: accent,
                    compact: isPvp,
                    prominent: prominent,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RevealPlayer extends StatelessWidget {
  const _RevealPlayer({
    required this.player,
    required this.uid,
    required this.accent,
    required this.compact,
    required this.prominent,
  });
  final GamePlayer? player;
  final String uid;
  final Color accent;
  final bool compact;
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    final name = player?.nickname ?? 'Jugador no disponible';
    final avatarAsset = player == null
        ? null
        : AppAssets.avatars[player!.avatarId];
    final avatarSize = prominent
        ? (compact ? 94.0 : 132.0)
        : compact
        ? 48.0
        : 56.0;
    return Flexible(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            key: Key('revealed-player-avatar-$uid'),
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: accent, width: prominent ? 3.5 : 2.4),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.25),
                  blurRadius: 12,
                ),
              ],
            ),
            child: CircleAvatar(
              radius: avatarSize / 2,
              backgroundColor: const Color(0xFF355B40),
              backgroundImage: avatarAsset == null
                  ? null
                  : AssetImage(avatarAsset),
              child: avatarAsset == null
                  ? const Icon(
                      Icons.person_rounded,
                      color: Colors.white,
                      size: 28,
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: prominent
                  ? (compact ? 16 : 22)
                  : compact
                  ? 12
                  : 15,
              fontWeight: FontWeight.w800,
              shadows: const [Shadow(color: Color(0xCC000000), blurRadius: 5)],
            ),
          ),
        ],
      ),
    );
  }
}
