import 'dart:math';
import 'package:challenge_app/features/challenges/domain/challenge.dart';
import 'package:challenge_app/features/game_lobby/domain/round_voting.dart';
import 'package:challenge_app/services/firebase_auth_service.dart';
import 'package:challenge_app/services/game_service.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';

class _CustomRandom implements Random {
  @override
  bool nextBool() => false;
  @override
  double nextDouble() => 0;
  @override
  int nextInt(int max) => 0;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('legacy custom challenges retain the fallback title', () async {
    final db = FakeFirebaseFirestore();
    final auth = FirebaseAuthService(
      auth: MockFirebaseAuth(mockUser: MockUser(uid: 'host'), signedIn: true),
    );
    final service = GameService(
      firestore: db,
      authService: auth,
      random: _CustomRandom(),
    );
    final game = await service.createGame(nickname: 'Host', avatarId: 'a');
    await db
        .collection('games')
        .doc(game.id)
        .collection('customChallenges')
        .doc('custom_old')
        .set({
          'description': 'Anterior',
          'category': 'normal',
          'createdAt': DateTime.now(),
        });
    expect(
      (await service.watchCustomChallenges(game.id).first).single.title,
      'Custom Challenge',
    );
  });
  test(
    'host creates and edits custom challenge, selects it and cleans up after final round',
    () async {
      final db = FakeFirebaseFirestore();
      final auth = FirebaseAuthService(
        auth: MockFirebaseAuth(mockUser: MockUser(uid: 'host'), signedIn: true),
      );
      final service = GameService(
        firestore: db,
        authService: auth,
        random: _CustomRandom(),
      );
      final game = await service.createGame(
        nickname: 'Host',
        avatarId: 'a',
        totalRounds: 1,
      );
      await expectLater(
        service.saveCustomChallenge(
          game.id,
          '   ',
          ChallengeType.normal,
          title: 'Título',
        ),
        throwsA(isA<GameServiceException>()),
      );
      await expectLater(
        service.saveCustomChallenge(
          game.id,
          'Descripción',
          ChallengeType.normal,
          title: '   ',
        ),
        throwsA(isA<GameServiceException>()),
      );
      await expectLater(
        service.saveCustomChallenge(
          game.id,
          'Descripción',
          ChallengeType.normal,
          title: 'x' * 61,
        ),
        throwsA(isA<GameServiceException>()),
      );
      await expectLater(
        service.saveCustomChallenge(
          game.id,
          'x' * 251,
          ChallengeType.normal,
          title: 'Título',
        ),
        throwsA(isA<GameServiceException>()),
      );
      await service.saveCustomChallenge(
        game.id,
        '  Prueba  ',
        ChallengeType.normal,
        title: 'Título',
      );
      final item = (await service.watchCustomChallenges(game.id).first).single;
      expect(item.id, startsWith('custom_'));
      expect(item.text, 'Prueba');
      expect(item.title, 'Título');
      final ref = db
          .collection('games')
          .doc(game.id)
          .collection('customChallenges')
          .doc(item.id);
      final createdAt = (await ref.get()).data()!['createdAt'];
      await service.saveCustomChallenge(
        game.id,
        'Editado',
        ChallengeType.normal,
        title: 'Editado',
        id: item.id,
      );
      expect((await ref.get()).data()!['title'], 'Editado');
      expect((await ref.get()).data()!['createdAt'], createdAt);
      await service.startGame(game.id);
      final current = (await db.collection('games').doc(game.id).get()).data()!;
      expect(current['selectedChallengeId'], item.id);
      expect(
        (await service.watchSelectedCustomChallenge(game.id, item.id).first)!
            .text,
        'Editado',
      );
      await expectLater(
        service.deleteCustomChallenge(game.id, item.id),
        throwsA(isA<GameServiceException>()),
      );
      await service.submitVote(game.id, 1, VoteChoice.completed);
      await service.advanceRound(game.id);
      expect((await ref.get()).exists, isFalse);
    },
  );
}
