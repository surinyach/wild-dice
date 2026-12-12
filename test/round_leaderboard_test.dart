import 'package:challenge_app/features/challenges/domain/challenge.dart';
import 'package:challenge_app/features/game_lobby/domain/round_voting.dart';
import 'package:challenge_app/features/game_lobby/presentation/widgets/round_leaderboard.dart';
import 'package:challenge_app/services/game_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

GamePlayer player(String id, int score) => GamePlayer(
  id: id,
  ownerUid: id,
  nickname: id,
  avatarId: '',
  score: score,
  number: 1,
  data: const {},
);

const resolved = RoundVoting(
  number: 1,
  type: ChallengeType.normal,
  selectedPlayerUids: ['Alex'],
  eligibleVoterUids: ['Alex', 'Marc', 'Laura'],
  votes: {'Alex': VoteChoice.completed, 'Marc': VoteChoice.completed},
  finalized: true,
  outcome: VotingOutcome.completed,
  winnerUid: 'Alex',
  points: 10,
);

void main() {
  testWidgets('score counts up before the winner moves into first place', (
    tester,
  ) async {
    var ready = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 400,
            child: RoundLeaderboard(
              round: resolved,
              players: [player('Marc', 25), player('Alex', 30)],
              beforeScores: const {'Marc': 25, 'Alex': 20},
              animate: true,
              onReady: () => ready = true,
            ),
          ),
        ),
      ),
    );
    expect(find.text('20'), findsOneWidget);
    final alex = find.byKey(const ValueKey('ranking-Alex'));
    final marc = find.byKey(const ValueKey('ranking-Marc'));
    expect(tester.getTopLeft(alex).dy, greaterThan(tester.getTopLeft(marc).dy));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.getTopLeft(alex).dy, lessThan(tester.getTopLeft(marc).dy));
    await tester.pump(const Duration(milliseconds: 500));
    expect(ready, isTrue);
  });

  testWidgets('reconnecting to a resolved round displays current scores', (
    tester,
  ) async {
    var ready = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 400,
            child: RoundLeaderboard(
              round: resolved,
              players: [player('Alex', 30)],
              beforeScores: const {},
              animate: false,
              onReady: () => ready = true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('30'), findsOneWidget);
    expect(ready, isTrue);
  });
}
