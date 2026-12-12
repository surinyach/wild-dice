import 'package:challenge_app/features/challenges/domain/challenge.dart';
import 'package:challenge_app/features/challenges/presentation/widgets/challenge_card.dart';
import 'package:challenge_app/features/game_lobby/presentation/pages/gameplay_page.dart';
import 'package:challenge_app/features/game_lobby/presentation/pages/round_selection_page.dart';
import 'package:challenge_app/features/game_lobby/domain/round_voting.dart';
import 'package:challenge_app/services/game_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _viewports = [
  Size(320, 568),
  Size(360, 800),
  Size(412, 915),
  Size(568, 320),
  Size(1280, 800),
];

class _ResponsiveGameService implements GameLobbyReader, RoundVotingService {
  const _ResponsiveGameService(this.game, this.players);

  final Game game;
  final List<GamePlayer> players;

  @override
  String? get currentUserId => game.hostUid;

  @override
  Future<void> advanceRound(String gameId) async {}

  @override
  Future<void> ensureVotingRound(String gameId, int roundNumber) async {}

  @override
  Future<void> finalizeVoting(
    String gameId,
    int roundNumber, {
    bool closeEarly = false,
  }) async {}

  @override
  Future<void> reopenVoting(String gameId, int roundNumber) async {}

  @override
  Future<void> submitVote(
    String gameId,
    int roundNumber,
    VoteChoice choice,
  ) async {}

  @override
  Stream<RoundVoting?> watchVotingRound(String gameId, int roundNumber) =>
      Stream.value(
        RoundVoting(
          number: roundNumber,
          type: ChallengeType.normal,
          selectedPlayerUids: const ['player-1'],
          eligibleVoterUids: players.map((player) => player.id).toList(),
          votes: {
            for (final player in players) player.id: VoteChoice.completed,
          },
          finalized: true,
          outcome: VotingOutcome.completed,
          winnerUid: 'player-1',
          points: 10,
        ),
      );

  @override
  Future<void> leaveGame(String gameId) async {}

  @override
  Future<void> startGame(String gameId) async {}

  @override
  Stream<Game?> watchGame(String gameId) => Stream.value(game);

  @override
  Stream<List<GamePlayer>> watchPlayers(String gameId) => Stream.value(players);
}

Game _activeGame() => const Game(
  id: 'responsive-game',
  code: 'ABCDE',
  status: GameStatus.inProgress,
  hostUid: 'player-1',
  currentRound: 2,
  totalRounds: 5,
  selectedChallengeType: ChallengeType.normal,
  selectedPlayerUids: ['player-1'],
  selectedChallengeId: 'challenge_001',
  data: {},
);

List<GamePlayer> _players() => List.generate(
  6,
  (index) => GamePlayer(
    id: 'player-${index + 1}',
    ownerUid: 'player-${index + 1}',
    nickname: 'Player ${index + 1}',
    avatarId: 'avatar_01',
    score: 0,
    number: index + 1,
    data: const {},
  ),
);

void _setViewport(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('roulette phase fits mobile and desktop viewports', (
    tester,
  ) async {
    final game = _activeGame();
    final service = _ResponsiveGameService(game, _players());

    for (final viewport in _viewports) {
      _setViewport(tester, viewport);
      await tester.pumpWidget(
        MaterialApp(
          home: RoundSelectionPage(
            game: game,
            gameService: service,
            challengePageBuilder: (_) => const Scaffold(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const Key('round-selection-wheel')), findsOneWidget);
      final exception = tester.takeException();
      expect(
        exception,
        isNull,
        reason: 'viewport $viewport: ${exception?.toStringDeep()}',
      );
    }

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('challenge phase fits mobile and desktop viewports', (
    tester,
  ) async {
    final game = _activeGame();
    final service = _ResponsiveGameService(game, _players());

    for (final viewport in _viewports) {
      _setViewport(tester, viewport);
      await tester.pumpWidget(
        MaterialApp(
          home: GameplayPage(game: game, gameService: service),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('RONDA 2 DE 5'), findsOneWidget);
      expect(find.byKey(const Key('complete-round-button')), findsOneWidget);
      expect(find.textContaining('CLASIFICACIÓN'), findsOneWidget);
      expect(find.text('¡Desafío completado!'), findsNothing);
      expect(find.text('REOPEN VOTING'), findsNothing);
      final exception = tester.takeException();
      expect(
        exception,
        isNull,
        reason: 'viewport $viewport: ${exception?.toStringDeep()}',
      );
    }

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets(
    'long challenge text fits without scrolling at small size and scale',
    (tester) async {
      _setViewport(tester, const Size(320, 568));
      final challenge = Challenge(
        id: 'long-challenge',
        title: 'A long challenge title that wraps across several lines',
        text: List.filled(
          30,
          'Complete this challenge while the other players watch and keep the '
          'instructions readable on a small phone display.',
        ).join(' '),
        type: ChallengeType.wild,
      );

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.7)),
            child: child!,
          ),
          home: Scaffold(
            body: SafeArea(
              child: Center(child: ChallengeCard(challenge: challenge)),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(challenge.displayTitle), findsOneWidget);
      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(find.text(challenge.text), findsOneWidget);
      final textRect = tester.getRect(find.text(challenge.text));
      expect(textRect.bottom, lessThanOrEqualTo(568));
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets('challenge illustration is fully visible', (tester) async {
    const challenge = Challenge(
      id: 'image',
      title: 'Test',
      text: 'Description',
      type: ChallengeType.normal,
      imageAsset: 'assets/images/challenges/normal/challenge_001.png',
    );
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: ChallengeCard(challenge: challenge)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<Image>(find.byType(Image)).fit, BoxFit.contain);
    final imageSize = tester.getSize(find.byType(Image));
    expect(imageSize.width, closeTo(imageSize.height, 0.01));
    expect(
      tester.getSize(find.byKey(const Key('challenge-illustration'))).width,
      closeTo(
        tester.getSize(find.byKey(const Key('challenge-description'))).width,
        0.01,
      ),
    );
    expect(find.text('Description'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'PvP challenge card shows both players and their assigned roles',
    (tester) async {
      const challenge = Challenge(
        id: 'cold-heat',
        title: 'COLD VS HEAT',
        text: 'Act it out.',
        type: ChallengeType.pvp,
        specialMode: 'asymmetric_roles',
        roles: ['Cold', 'Heat'],
        safetyNotice: 'Keep it safe.',
      );
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: ChallengeCard(
                challenge: challenge,
                participants: {'a': 'Alice', 'b': 'Bob'},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Alice — Cold'), findsOneWidget);
      expect(find.text('Bob — Heat'), findsOneWidget);
      expect(find.text('Keep it safe.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
