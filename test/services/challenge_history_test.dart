import 'dart:math';
import 'package:challenge_app/core/assets/app_assets.dart';
import 'package:challenge_app/features/challenges/data/local_challenge_repository.dart';
import 'package:challenge_app/features/challenges/domain/challenge.dart';
import 'package:challenge_app/features/game_lobby/domain/round_voting.dart';
import 'package:challenge_app/services/firebase_auth_service.dart';
import 'package:challenge_app/services/game_service.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _Random implements Random {
  _Random(this.sourceDraw);
  final double sourceDraw;
  @override
  bool nextBool() => false;
  @override
  double nextDouble() => sourceDraw;
  @override
  int nextInt(int max) => 0;
}

class _Bundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async => ByteData.view(
    Uint8List.fromList(
      (key == AppAssets.challenges
              ? '[{"id":"official_a","text":"A","type":"normal"},{"id":"official_b","text":"B","type":"normal"}]'
              : '')
          .codeUnits,
    ).buffer,
  );
}

GameService _service(FakeFirebaseFirestore db, String uid, double draw) =>
    GameService(
      firestore: db,
      authService: FirebaseAuthService(
        auth: MockFirebaseAuth(mockUser: MockUser(uid: uid), signedIn: true),
      ),
      random: _Random(draw),
      challengeRepository: LocalChallengeRepository(assetBundle: _Bundle()),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'persists history across clients and exhausts both sources before repeating',
    () async {
      final db = FakeFirebaseFirestore();
      var host = _service(db, 'host', 0);
      final game = await host.createGame(
        nickname: 'Host',
        avatarId: 'a',
        totalRounds: 5,
      );
      await host.saveCustomChallenge(
        game.id,
        'Uno',
        ChallengeType.normal,
        title: 'Uno',
      );
      await host.saveCustomChallenge(
        game.id,
        'Dos',
        ChallengeType.normal,
        title: 'Dos',
      );
      await host.startGame(game.id);
      final seen = <String>[];
      for (var round = 1; round <= 5; round++) {
        final snap = await db
            .collection('games')
            .doc(game.id)
            .collection('rounds')
            .doc('$round')
            .get();
        final id = snap.data()!['challengeId'] as String;
        seen.add(id);
        expect(
          id,
          (await db.collection('games').doc(game.id).get())
              .data()!['selectedChallengeId'],
        );
        await host.submitVote(game.id, round, VoteChoice.failed);
        if (round < 5) {
          host = _service(
            db,
            'host',
            0,
          ); // A fresh client must read Firestore history.
          await host.advanceRound(game.id);
        }
      }
      expect(seen.take(4).toSet(), hasLength(4));
      expect(seen.take(2).every((id) => id.startsWith('custom_')), isTrue);
      expect(seen.skip(2).take(2), ['official_a', 'official_b']);
      expect(seen.take(4), contains(seen.last));
    },
  );
  test(
    'source probability boundary and game histories are independent',
    () async {
      final db = FakeFirebaseFirestore();
      for (final draw in [0.299, 0.30]) {
        final host = _service(db, 'host', draw);
        final game = await host.createGame(
          nickname: 'Host',
          avatarId: 'a',
          code: draw < 0.30 ? 'AAAAA' : 'BBBBB',
        );
        await host.saveCustomChallenge(
          game.id,
          'Propio',
          ChallengeType.normal,
          title: 'Propio',
        );
        await host.startGame(game.id);
        final data =
            (await db
                    .collection('games')
                    .doc(game.id)
                    .collection('rounds')
                    .doc('1')
                    .get())
                .data()!;
        expect(
          (data['challengeId'] as String).startsWith('custom_'),
          draw < 0.30,
        );
      }
    },
  );
  test('legacy round without challengeId remains readable', () {
    final data = RoundVoting.initialData(
      number: 1,
      type: ChallengeType.normal,
      selectedPlayerUids: ['a'],
      eligibleVoterUids: ['a'],
    );
    expect(RoundVoting.fromMap(data).challengeId, isNull);
  });
  test('new host uses the prior host’s persisted round history', () async {
    final db = FakeFirebaseFirestore();
    final host = _service(db, 'host', 0.9);
    final guest = _service(db, 'guest', 0.9);
    final game = await host.createGame(nickname: 'Host', avatarId: 'a');
    await guest.joinGame(game.id, nickname: 'Guest', avatarId: 'b');
    await host.startGame(game.id);
    final roundRef = db
        .collection('games')
        .doc(game.id)
        .collection('rounds')
        .doc('1');
    final first = (await roundRef.get()).data()!['challengeId'];
    await host.submitVote(game.id, 1, VoteChoice.failed);
    await host.leaveGame(game.id);
    await guest.finalizeVoting(game.id, 1, closeEarly: true);
    await guest.reopenVoting(game.id, 1);
    expect((await roundRef.get()).data()!['challengeId'], first);
    await guest.finalizeVoting(game.id, 1, closeEarly: true);
    await guest.advanceRound(game.id);
    final next =
        (await db
                .collection('games')
                .doc(game.id)
                .collection('rounds')
                .doc('2')
                .get())
            .data()!['challengeId'];
    expect(next, isNot(first));
  });
}
