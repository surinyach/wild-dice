import 'dart:async';

import 'package:challenge_app/features/challenges/domain/challenge.dart';
import 'package:challenge_app/features/game_lobby/presentation/pages/round_selection_page.dart';
import 'package:challenge_app/services/game_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _GameServiceFake implements GameLobbyReader {
  _GameServiceFake(this.game, this.players);

  final Game game;
  final List<GamePlayer> players;
  final _gameController = StreamController<Game?>.broadcast();

  @override
  String? get currentUserId => game.hostUid;

  @override
  Stream<List<GamePlayer>> watchPlayers(String gameId) => Stream.value(players);

  @override
  Stream<Game?> watchGame(String gameId) async* {
    yield game;
    yield* _gameController.stream;
  }

  @override
  Future<void> leaveGame(String gameId) async {}

  @override
  Future<void> startGame(String gameId) async {}

  @override
  Future<void> advanceRound(String gameId) async {}

  Future<void> close() => _gameController.close();
}

Game _game({required ChallengeType type, required List<String> selected}) =>
    Game(
      id: 'game-id',
      code: 'ABCDE',
      status: GameStatus.inProgress,
      hostUid: 'host',
      currentRound: 2,
      totalRounds: 5,
      selectedChallengeType: type,
      selectedPlayerUids: selected,
      selectedChallengeId: 'challenge-id',
      data: const {},
    );

GamePlayer _player(String uid, String nickname, int number) => GamePlayer(
  id: uid,
  ownerUid: uid,
  nickname: nickname,
  avatarId: 'avatar_01',
  score: 0,
  number: number,
  data: const {},
);

Future<void> _advanceAnimation(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 8200));
  await tester.pump(const Duration(milliseconds: 1000));
  await tester.pump(const Duration(milliseconds: 700));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('normal selection reveals stored player before navigation', (
    tester,
  ) async {
    final game = _game(type: ChallengeType.normal, selected: ['guest']);
    final service = _GameServiceFake(game, [
      _player('host', 'Host', 1),
      _player('guest', 'Selected Player', 2),
    ]);
    await tester.pumpWidget(
      MaterialApp(
        home: RoundSelectionPage(
          game: game,
          gameService: service,
          challengePageBuilder: (_) =>
              const Scaffold(body: Text('challenge-screen')),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('VER DESAFÍO'), findsNothing);
    final wheelFinder = find.byKey(const Key('round-selection-wheel'));
    final wheelSize = tester.getSize(wheelFinder);
    expect(wheelSize.shortestSide, greaterThan(200));
    expect(find.byKey(const Key('roulette-die')), findsNothing);
    expect(
      tester.widget<Semantics>(wheelFinder).properties.label,
      'Ruleta con 2 jugadores',
    );
    await _advanceAnimation(tester);
    expect(find.text('Selected Player'), findsOneWidget);
    expect(find.text('¡TE HA TOCADO!'), findsOneWidget);
    expect(find.text('VER DESAFÍO'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('¿A QUIÉN LE TOCA?')).textAlign,
      TextAlign.center,
    );
    expect(
      tester.widget<Text>(find.text('¡TE HA TOCADO!')).textAlign,
      TextAlign.center,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: RoundSelectionPage(
          game: game,
          gameService: service,
          challengePageBuilder: (_) =>
              const Scaffold(body: Text('challenge-screen')),
        ),
      ),
    );
    await _advanceAnimation(tester);
    expect(find.text('Selected Player'), findsOneWidget);
    expect(find.text('VER DESAFÍO'), findsOneWidget);

    await tester.tap(find.byKey(const Key('view-challenge-button')));
    await tester.pumpAndSettle();
    expect(find.text('challenge-screen'), findsOneWidget);
    await service.close();
  });

  testWidgets('pvp selection reveals players in stored order', (tester) async {
    final game = _game(type: ChallengeType.pvp, selected: ['second', 'first']);
    final service = _GameServiceFake(game, [
      _player('first', 'First Player', 1),
      _player('second', 'Second Player', 2),
    ]);
    await tester.pumpWidget(
      MaterialApp(
        home: RoundSelectionPage(
          game: game,
          gameService: service,
          challengePageBuilder: (_) =>
              const Scaffold(body: Text('challenge-screen')),
        ),
      ),
    );
    await tester.pump();
    await _advanceAnimation(tester);

    expect(find.text('Second Player'), findsOneWidget);
    expect(find.text('First Player'), findsOneWidget);
    expect(find.text('VS'), findsOneWidget);
    expect(find.text('¡DUELO!'), findsOneWidget);
    expect(find.text('VER DESAFÍO'), findsOneWidget);
    for (final uid in ['second', 'first']) {
      final avatar = tester.widget<Container>(
        find.byKey(Key('revealed-player-avatar-$uid')),
      );
      final decoration = avatar.decoration! as BoxDecoration;
      expect(decoration.border!.top.color, const Color(0xFFE6150E));
    }
    await service.close();
  });
}
