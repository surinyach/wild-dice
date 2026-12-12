import 'dart:async';

import 'package:challenge_app/features/challenges/domain/challenge.dart';
import 'package:challenge_app/features/game_lobby/domain/round_voting.dart';
import 'package:challenge_app/features/game_lobby/presentation/pages/game_finished_page.dart';
import 'package:challenge_app/features/game_lobby/presentation/pages/gameplay_page.dart';
import 'package:challenge_app/features/game_lobby/presentation/widgets/voting_panel.dart';
import 'package:challenge_app/services/game_service.dart';
import 'package:challenge_app/shared/widgets/jungle_primary_button.dart';
import 'package:challenge_app/shared/widgets/jungle_action_button.dart';
import 'package:challenge_app/shared/widgets/jungle_button_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _VotingFake implements GameLobbyReader, RoundVotingService {
  _VotingFake(this.round);
  RoundVoting round;
  bool longNames = false;
  Completer<void>? pendingVote;
  final changes = StreamController<RoundVoting?>.broadcast();

  @override
  String? get currentUserId => 'a';
  @override
  Stream<RoundVoting?> watchVotingRound(String gameId, int roundNumber) async* {
    yield round;
    yield* changes.stream;
  }

  @override
  Stream<List<GamePlayer>> watchPlayers(String gameId) => Stream.value([
    _player('a', longNames ? 'AlexandriaTheExplorer' : 'Alice'),
    _player('b', longNames ? 'BartholomewTheBrave' : 'Bob'),
    _player('c', 'Casey'),
  ]);
  @override
  Stream<Game?> watchGame(String gameId) => const Stream.empty();
  @override
  Future<void> submitVote(
    String gameId,
    int roundNumber,
    VoteChoice choice,
  ) async {
    if (pendingVote != null) await pendingVote!.future;
    final votes = Map<String, VoteChoice>.of(round.votes)..['a'] = choice;
    round = _copy(votes: votes);
    changes.add(round);
  }

  @override
  Future<void> finalizeVoting(
    String gameId,
    int roundNumber, {
    bool closeEarly = false,
  }) async {
    final result = round.calculateResult();
    round = _copy(finalized: true, result: result);
    changes.add(round);
  }

  @override
  Future<void> reopenVoting(String gameId, int roundNumber) async {
    round = _copy(votes: {});
    changes.add(round);
  }

  RoundVoting _copy({
    Map<String, VoteChoice>? votes,
    bool finalized = false,
    VotingResult? result,
  }) => RoundVoting(
    number: round.number,
    type: round.type,
    selectedPlayerUids: round.selectedPlayerUids,
    eligibleVoterUids: round.eligibleVoterUids,
    votes: votes ?? round.votes,
    finalized: finalized,
    outcome: result?.outcome,
    winnerUid: result?.winnerUid,
    points: result?.points ?? 0,
  );
  @override
  Future<void> ensureVotingRound(String gameId, int roundNumber) async {}
  @override
  Future<void> advanceRound(String gameId) async {}
  @override
  Future<void> leaveGame(String gameId) async {}
  @override
  Future<void> startGame(String gameId) async {}
}

GamePlayer _player(String uid, String nickname) => GamePlayer(
  id: uid,
  ownerUid: uid,
  nickname: nickname,
  avatarId: 'avatar_01',
  score: 0,
  number: 1,
  data: const {},
);

RoundVoting _round(ChallengeType type) => RoundVoting(
  number: 1,
  type: type,
  selectedPlayerUids: type == ChallengeType.pvp
      ? const ['a', 'b']
      : const ['a'],
  eligibleVoterUids: const ['a', 'b', 'c'],
  votes: const {},
  finalized: false,
  outcome: null,
  winnerUid: null,
  points: 0,
);

Game _game(ChallengeType type) => Game(
  id: 'game',
  code: 'ABCDE',
  status: GameStatus.inProgress,
  hostUid: 'a',
  currentRound: 1,
  totalRounds: 5,
  selectedChallengeType: type,
  selectedPlayerUids: type == ChallengeType.pvp
      ? const ['a', 'b']
      : const ['a'],
  selectedChallengeId: type == ChallengeType.pvp
      ? 'challenge_003'
      : 'challenge_001',
  data: const {},
);

void main() {
  testWidgets('does not display a saving message while a vote is pending', (
    tester,
  ) async {
    final service = _VotingFake(_round(ChallengeType.normal))
      ..pendingVote = Completer<void>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VotingPanel(
            game: _game(ChallengeType.normal),
            gameService: service,
            onAdvance: () {},
            advancing: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('vote-completed')));
    await tester.pump();
    expect(find.textContaining('Saving'), findsNothing);
    service.pendingVote!.complete();
    await tester.pumpAndSettle();
    expect(service.round.votes['a'], VoteChoice.completed);
    await tester.pumpWidget(const SizedBox.shrink());
    await service.changes.close();
  });
  testWidgets(
    'votes can change and voting closes automatically when everyone has voted',
    (tester) async {
      final service = _VotingFake(_round(ChallengeType.normal));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: VotingPanel(
                game: _game(ChallengeType.normal),
                gameService: service,
                onAdvance: () {},
                advancing: false,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final greenVote = find.descendant(
        of: find.byKey(const ValueKey('vote-completed')),
        matching: find.byType(JungleActionButton),
      );
      expect(
        tester.widget<JungleActionButton>(greenVote).gradientColors,
        JungleButtonColors.mainMenuGradient,
      );
      expect(
        tester.widget<JungleActionButton>(greenVote).borderColor,
        JungleButtonColors.primaryBorder,
      );
      await tester.tap(find.byKey(const ValueKey('vote-completed')));
      await tester.pumpAndSettle();
      expect(find.text('1 / 3 jugadores han votado'), findsOneWidget);
      expect(
        tester
            .widget<JunglePrimaryButton>(
              find.byKey(const ValueKey('vote-completed')),
            )
            .selected,
        isTrue,
      );
      expect(
        tester
            .widget<JunglePrimaryButton>(
              find.byKey(const ValueKey('vote-failed')),
            )
            .dimmed,
        isTrue,
      );
      expect(find.byKey(const Key('voting-progress')), findsNothing);
      expect(find.text('CLOSE VOTING'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('vote-failed')));
      await tester.pumpAndSettle();
      expect(service.round.votes, {'a': VoteChoice.failed});
      expect(find.text('1 / 3 jugadores han votado'), findsOneWidget);
      service.round = service._copy(
        votes: {
          'a': VoteChoice.failed,
          'b': VoteChoice.failed,
          'c': VoteChoice.completed,
        },
      );
      service.changes.add(service.round);
      await tester.pumpAndSettle();
      expect(service.round.finalized, isTrue);
      expect(find.text('Desafío fallido'), findsOneWidget);
      expect(find.text('+0 puntos'), findsOneWidget);
      expect(find.text('REOPEN VOTING'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await service.changes.close();
    },
  );

  testWidgets('PvP choices show the selected players and neither option', (
    tester,
  ) async {
    final service = _VotingFake(_round(ChallengeType.pvp));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: VotingPanel(
              game: _game(ChallengeType.pvp),
              gameService: service,
              onAdvance: () {},
              advancing: false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Alice'), findsOneWidget);
    expect(find.text('Bob'), findsOneWidget);
    expect(find.text('WINS'), findsNothing);
    expect(find.text('NINGUNO'), findsOneWidget);
    expect(find.text('VS'), findsNothing);
    for (final entry in {'playerA': 'Alice', 'playerB': 'Bob'}.entries) {
      final choice = find.byKey(ValueKey('vote-${entry.key}'));
      expect(
        tester.widget<JunglePrimaryButton>(choice).textColor,
        Colors.white,
      );
      expect(
        find.descendant(of: choice, matching: find.text(entry.value)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: choice, matching: find.byType(CircleAvatar)),
        findsNothing,
      );
    }
    await tester.tap(find.byKey(const ValueKey('vote-playerA')));
    await tester.pumpAndSettle();
    expect(service.round.votes['a'], VoteChoice.playerA);
    await tester.pumpWidget(const SizedBox.shrink());
    await service.changes.close();
  });

  testWidgets('long PvP names scale to fit on a narrow screen', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = _VotingFake(_round(ChallengeType.pvp))..longNames = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: VotingPanel(
              game: _game(ChallengeType.pvp),
              gameService: service,
              onAdvance: () {},
              advancing: false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final entry in {
      'playerA': 'AlexandriaTheExplorer',
      'playerB': 'BartholomewTheBrave',
    }.entries) {
      final button = find.byKey(ValueKey('vote-${entry.key}'));
      final label = find.descendant(
        of: button,
        matching: find.text(entry.value),
      );
      final buttonRect = tester.getRect(button);
      final textRect = tester.getRect(label);
      expect(textRect.left, greaterThanOrEqualTo(buttonRect.left));
      expect(textRect.right, lessThanOrEqualTo(buttonRect.right));
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await service.changes.close();
  });

  testWidgets('leaderboard opens without losing the active vote', (
    tester,
  ) async {
    final service = _VotingFake(_round(ChallengeType.normal));
    await tester.pumpWidget(
      MaterialApp(
        home: GameplayPage(
          game: _game(ChallengeType.normal),
          gameService: service,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Clasificación'));
    await tester.pumpAndSettle();
    expect(find.text('CLASIFICACIÓN'), findsOneWidget);
    expect(find.text('Alice'), findsOneWidget);
    await tester.tap(find.byTooltip('Cerrar clasificación'));
    await tester.pumpAndSettle();
    expect(find.text('0 / 3 jugadores han votado'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await service.changes.close();
  });

  testWidgets('final leaderboard recognizes every tied winner', (tester) async {
    final service = _VotingFake(_round(ChallengeType.normal));
    await tester.pumpWidget(
      MaterialApp(
        home: GameFinishedPage(
          game: _game(ChallengeType.normal),
          gameService: service,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('GANADORES EMPATADOS'), findsOneWidget);
    expect(find.text('1.er puesto'), findsNWidgets(3));
    expect(find.text('NUEVA PARTIDA'), findsOneWidget);
    expect(find.text('MENÚ PRINCIPAL'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await service.changes.close();
  });

  testWidgets('PvP voting remains reachable on a small phone', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = _VotingFake(_round(ChallengeType.pvp));
    await tester.pumpWidget(
      MaterialApp(
        home: GameplayPage(
          game: _game(ChallengeType.pvp),
          gameService: service,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.ensureVisible(find.byKey(const ValueKey('vote-neither')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('vote-neither')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(service.round.votes['a'], VoteChoice.neither);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await service.changes.close();
  });
}
