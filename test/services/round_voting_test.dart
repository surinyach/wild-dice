import 'dart:math';

import 'package:challenge_app/core/assets/app_assets.dart';
import 'package:challenge_app/features/challenges/data/local_challenge_repository.dart';
import 'package:challenge_app/features/challenges/domain/challenge.dart';
import 'package:challenge_app/features/game_lobby/domain/round_voting.dart';
import 'package:challenge_app/features/game_lobby/presentation/widgets/leaderboard.dart';
import 'package:challenge_app/services/firebase_auth_service.dart';
import 'package:challenge_app/services/game_service.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _FixedRandom implements Random {
  _FixedRandom(this.value);
  final int value;
  @override
  int nextInt(int max) => value % max;
  @override
  bool nextBool() => false;
  @override
  double nextDouble() => 0;
}

class _Bundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async => ByteData.view(
    Uint8List.fromList(
      (key == AppAssets.challenges
              ? '[{"id":"n","text":"normal","type":"normal"},{"id":"w","text":"wild","type":"wild"},{"id":"p","text":"pvp","type":"pvp"}]'
              : '')
          .codeUnits,
    ).buffer,
  );
}

GameService _service(FakeFirebaseFirestore db, String uid, {int type = 0}) =>
    GameService(
      firestore: db,
      authService: FirebaseAuthService(
        auth: MockFirebaseAuth(
          mockUser: MockUser(uid: uid, isAnonymous: true),
          signedIn: true,
        ),
      ),
      random: _FixedRandom(type),
      challengeRepository: LocalChallengeRepository(assetBundle: _Bundle()),
    );

RoundVoting _round(
  ChallengeType type,
  int voters,
  Map<String, VoteChoice> votes,
) => RoundVoting(
  number: 1,
  type: type,
  selectedPlayerUids: type == ChallengeType.pvp
      ? const ['p0', 'p1']
      : const ['p0'],
  eligibleVoterUids: List.generate(voters, (index) => 'p$index'),
  votes: votes,
  finalized: false,
  outcome: null,
  winnerUid: null,
  points: 0,
);

Future<RoundVoting> _readRound(
  FakeFirebaseFirestore db,
  String gameId,
  int number,
) async => RoundVoting.fromMap(
  (await db
          .collection('games')
          .doc(gameId)
          .collection('rounds')
          .doc('$number')
          .get())
      .data()!,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('previously resolved Wild rounds retain their 25 point result', () {
    final data = RoundVoting.initialData(
      number: 1,
      type: ChallengeType.wild,
      selectedPlayerUids: const ['p0'],
      eligibleVoterUids: const ['p0', 'p1', 'p2'],
    );
    data['votes'] = {'p0': 'completed', 'p1': 'completed'};
    data['counts'] = {
      for (final choice in VoteChoice.values)
        choice.name: choice == VoteChoice.completed ? 2 : 0,
    };
    data['status'] = 'finalized';
    data['outcome'] = 'completed';
    data['winnerUid'] = 'p0';
    data['points'] = 25;
    expect(RoundVoting.fromMap(data).points, 25);
    data['points'] = 29;
    expect(() => RoundVoting.fromMap(data), throwsFormatException);
  });

  test(
    'absolute majorities use all eligible voters for every challenge type',
    () {
      expect(
        _round(ChallengeType.normal, 2, {
          'p0': VoteChoice.completed,
        }).calculateResult().points,
        0,
      );
      expect(
        _round(ChallengeType.normal, 2, {
          'p0': VoteChoice.completed,
          'p1': VoteChoice.completed,
        }).calculateResult().points,
        10,
      );
      expect(
        _round(ChallengeType.normal, 3, {
          'p0': VoteChoice.completed,
          'p1': VoteChoice.completed,
        }).calculateResult().points,
        10,
      );
      expect(
        _round(ChallengeType.normal, 4, {
          'p0': VoteChoice.completed,
          'p1': VoteChoice.completed,
          'p2': VoteChoice.failed,
          'p3': VoteChoice.failed,
        }).calculateResult().points,
        0,
      );
      expect(
        _round(ChallengeType.normal, 4, {
          'p0': VoteChoice.completed,
          'p1': VoteChoice.completed,
          'p2': VoteChoice.completed,
        }).calculateResult().points,
        10,
      );
      expect(
        _round(ChallengeType.wild, 3, {
          'p0': VoteChoice.completed,
          'p1': VoteChoice.completed,
        }).calculateResult().points,
        30,
      );
      final split = _round(ChallengeType.pvp, 4, {
        'p0': VoteChoice.playerA,
        'p1': VoteChoice.playerA,
        'p2': VoteChoice.playerB,
        'p3': VoteChoice.neither,
      }).calculateResult();
      expect(split.outcome, VotingOutcome.noMajority);
      expect(split.points, 0);
      final winner = _round(ChallengeType.pvp, 4, {
        'p0': VoteChoice.playerB,
        'p1': VoteChoice.playerB,
        'p2': VoteChoice.playerB,
      }).calculateResult();
      expect(winner.winnerUid, 'p1');
      expect(winner.points, 15);
      expect(
        _round(ChallengeType.pvp, 3, {
          'p0': VoteChoice.neither,
          'p1': VoteChoice.neither,
        }).calculateResult().points,
        0,
      );
    },
  );

  test('competition ranking keeps tied winners tied', () {
    GamePlayer player(String id, int score) => GamePlayer(
      id: id,
      ownerUid: id,
      nickname: id,
      avatarId: '',
      score: score,
      number: 1,
      data: const {},
    );
    expect(
      rankPlayers([
        player('c', 5),
        player('b', 10),
        player('a', 10),
      ]).map((entry) => entry.rank),
      [1, 1, 3],
    );
  });

  test('simultaneous host finalization attempts award only once', () async {
    final db = FakeFirebaseFirestore();
    final host = _service(db, 'host');
    final secondHostClient = _service(db, 'host');
    final guest = _service(db, 'guest');
    final third = _service(db, 'third');
    final game = await host.createGame(
      nickname: 'Host',
      avatarId: 'avatar_01',
      code: 'ABCDE',
    );
    await guest.joinGame(game.id, nickname: 'Guest', avatarId: 'avatar_01');
    await third.joinGame(game.id, nickname: 'Third', avatarId: 'avatar_01');
    await host.startGame(game.id);
    await host.submitVote(game.id, 1, VoteChoice.completed);
    await guest.submitVote(game.id, 1, VoteChoice.completed);
    await Future.wait([
      host.finalizeVoting(game.id, 1, closeEarly: true),
      secondHostClient.finalizeVoting(game.id, 1, closeEarly: true),
    ]);
    final round = await _readRound(db, game.id, 1);
    final winner = await db
        .collection('games')
        .doc(game.id)
        .collection('players')
        .doc(round.winnerUid)
        .get();
    expect(round.points, 10);
    expect(winner.data()!['score'], 10);
  });

  test('Wild and PvP awards go only to the majority winner', () async {
    for (final type in [ChallengeType.wild, ChallengeType.pvp]) {
      final db = FakeFirebaseFirestore();
      final host = _service(db, 'host', type: type.index);
      final guest = _service(db, 'guest', type: type.index);
      final third = _service(db, 'third', type: type.index);
      final game = await host.createGame(
        nickname: 'Host',
        avatarId: 'avatar_01',
        code: 'ABCDE',
      );
      await guest.joinGame(game.id, nickname: 'Guest', avatarId: 'avatar_01');
      await third.joinGame(game.id, nickname: 'Third', avatarId: 'avatar_01');
      await host.startGame(game.id);
      final initial = await _readRound(db, game.id, 1);
      final players = db.collection('games').doc(game.id).collection('players');
      if (type == ChallengeType.wild) {
        await host.submitVote(game.id, 1, VoteChoice.completed);
        await guest.submitVote(game.id, 1, VoteChoice.completed);
        await host.finalizeVoting(game.id, 1, closeEarly: true);
        expect(
          (await players.doc(initial.selectedPlayerUids.single).get())
              .data()!['score'],
          30,
        );
      } else {
        await host.submitVote(game.id, 1, VoteChoice.playerA);
        await guest.submitVote(game.id, 1, VoteChoice.playerB);
        await third.submitVote(game.id, 1, VoteChoice.playerB);
        expect(
          (await players.doc(initial.selectedPlayerUids[0]).get())
              .data()!['score'],
          0,
        );
        expect(
          (await players.doc(initial.selectedPlayerUids[1]).get())
              .data()!['score'],
          15,
        );
        await host.finalizeVoting(game.id, 1);
        expect(
          (await players.doc(initial.selectedPlayerUids[1]).get())
              .data()!['score'],
          15,
        );
        await host.reopenVoting(game.id, 1);
        expect(
          (await players.doc(initial.selectedPlayerUids[1]).get())
              .data()!['score'],
          0,
        );
        await host.submitVote(game.id, 1, VoteChoice.playerA);
        await guest.submitVote(game.id, 1, VoteChoice.playerA);
        await third.submitVote(game.id, 1, VoteChoice.neither);
        expect(
          (await players.doc(initial.selectedPlayerUids[0]).get())
              .data()!['score'],
          15,
        );
        expect(
          (await players.doc(initial.selectedPlayerUids[1]).get())
              .data()!['score'],
          0,
        );
      }
    }
  });

  test(
    'votes, finalization, reopening and progression are atomic and idempotent',
    () async {
      final db = FakeFirebaseFirestore();
      final host = _service(db, 'host');
      final guest = _service(db, 'guest');
      final outsider = _service(db, 'outsider');
      final game = await host.createGame(
        nickname: 'Host',
        avatarId: 'avatar_01',
        totalRounds: 2,
        code: 'ABCDE',
      );
      await guest.joinGame(game.id, nickname: 'Guest', avatarId: 'avatar_01');
      await host.startGame(game.id);

      await expectLater(
        host.advanceRound(game.id),
        throwsA(isA<GameServiceException>()),
      );
      await expectLater(
        outsider.submitVote(game.id, 1, VoteChoice.completed),
        throwsA(isA<GameServiceException>()),
      );
      await host.submitVote(game.id, 1, VoteChoice.completed);
      await host.submitVote(game.id, 1, VoteChoice.completed);
      var round = await _readRound(db, game.id, 1);
      expect(round.votes.length, 1);
      expect(round.eligibleVoterUids.length, 2);
      await expectLater(
        guest.finalizeVoting(game.id, 1, closeEarly: true),
        throwsA(isA<GameServiceException>()),
      );
      await host.finalizeVoting(game.id, 1, closeEarly: true);
      round = await _readRound(db, game.id, 1);
      expect(round.finalized, isTrue);
      expect(round.points, 0);

      await host.reopenVoting(game.id, 1);
      await host.submitVote(game.id, 1, VoteChoice.completed);
      await guest.submitVote(game.id, 1, VoteChoice.completed);
      round = await _readRound(db, game.id, 1);
      expect(round.points, 10);
      await expectLater(
        host.submitVote(game.id, 1, VoteChoice.failed),
        throwsA(isA<GameServiceException>()),
      );
      await host.finalizeVoting(game.id, 1);
      final playerRef = db
          .collection('games')
          .doc(game.id)
          .collection('players')
          .doc('host');
      expect((await playerRef.get()).data()!['score'], 10);
      await host.reopenVoting(game.id, 1);
      expect((await playerRef.get()).data()!['score'], 0);
      await host.submitVote(game.id, 1, VoteChoice.failed);
      await guest.submitVote(game.id, 1, VoteChoice.failed);
      expect((await playerRef.get()).data()!['score'], 0);
      await host.advanceRound(game.id);
      expect(
        (await db.collection('games').doc(game.id).get())
            .data()!['currentRound'],
        2,
      );
      await host.submitVote(game.id, 2, VoteChoice.completed);
      await guest.submitVote(game.id, 2, VoteChoice.completed);
      await host.advanceRound(game.id);
      expect(
        (await db.collection('games').doc(game.id).get()).data()!['status'],
        GameStatus.finished.value,
      );
      expect((await playerRef.get()).data()!['score'], 10);
      expect((await _readRound(db, game.id, 1)).finalized, isTrue);
      expect((await _readRound(db, game.id, 2)).finalized, isTrue);
      await guest.joinGame(game.id, nickname: 'Guest', avatarId: 'avatar_01');
    },
  );

  test(
    'a departing voter stays in the frozen threshold and their score is retained',
    () async {
      final db = FakeFirebaseFirestore();
      final host = _service(db, 'host');
      final guest = _service(db, 'guest');
      final game = await host.createGame(
        nickname: 'Host',
        avatarId: 'avatar_01',
        code: 'ABCDE',
      );
      await guest.joinGame(game.id, nickname: 'Guest', avatarId: 'avatar_01');
      await host.startGame(game.id);
      await guest.leaveGame(game.id);
      await host.submitVote(game.id, 1, VoteChoice.completed);
      await host.finalizeVoting(game.id, 1, closeEarly: true);
      final round = await _readRound(db, game.id, 1);
      expect(round.eligibleVoterUids.length, 2);
      expect(round.points, 0);
      expect(
        (await db
                .collection('games')
                .doc(game.id)
                .collection('players')
                .doc('guest')
                .get())
            .data()!['active'],
        false,
      );
    },
  );

  test(
    'configured 3, 5 and 10 round games finish without an extra round',
    () async {
      for (final total in [3, 5, 10]) {
        final db = FakeFirebaseFirestore();
        final host = _service(db, 'host');
        final guest = _service(db, 'guest');
        final game = await host.createGame(
          nickname: 'Host',
          avatarId: 'avatar_01',
          totalRounds: total,
          code: 'ABCDE',
        );
        await guest.joinGame(game.id, nickname: 'Guest', avatarId: 'avatar_01');
        await host.startGame(game.id);
        for (var round = 1; round <= total; round++) {
          await host.submitVote(game.id, round, VoteChoice.failed);
          await guest.submitVote(game.id, round, VoteChoice.failed);
          await host.advanceRound(game.id);
        }
        final stored = (await db.collection('games').doc(game.id).get())
            .data()!;
        expect(stored['status'], GameStatus.finished.value);
        expect(stored['currentRound'], total);
        final rounds = await db
            .collection('games')
            .doc(game.id)
            .collection('rounds')
            .get();
        expect(rounds.docs.length, total);
        expect(
          rounds.docs.every((round) => round.data()['status'] == 'finalized'),
          isTrue,
        );
      }
    },
  );
}
