import 'package:challenge_app/app.dart';
import 'package:challenge_app/features/main_menu/domain/main_menu_identity.dart';
import 'package:challenge_app/services/game_service.dart';
import 'package:challenge_app/shared/widgets/jungle_action_button.dart';
import 'package:challenge_app/shared/widgets/jungle_button_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('opens on the main menu with editable identity', (tester) async {
    await tester.pumpWidget(_testApp());
    await tester.pump(const Duration(seconds: 1));

    expect(find.bySemanticsLabel('WILD DICE'), findsOneWidget);
    expect(find.byKey(const Key('nickname-field')), findsOneWidget);
    expect(find.byKey(const Key('avatar-picker')), findsOneWidget);
    expect(find.text('NICKNAME'), findsNothing);
    expect(find.text('Player'), findsNothing);
    expect(find.text('tu nombre'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('nickname-field')))
          .textAlign,
      TextAlign.center,
    );
    expect(find.text('CREAR PARTIDA'), findsOneWidget);
    expect(find.text('UNIRSE A PARTIDA'), findsOneWidget);
    expect(find.byType(JungleActionButton), findsNWidgets(2));
    final buttons = tester
        .widgetList<JungleActionButton>(find.byType(JungleActionButton))
        .toList();
    expect(buttons[0].gradientColors, JungleButtonColors.mainMenuGradient);
    expect(buttons[0].borderColor, JungleButtonColors.primaryBorder);
    expect(buttons[1].gradientColors, JungleButtonPalette.goldGradient);
    expect(buttons[0].fontSize, 25);
    expect(buttons[1].fontSize, 25);
    expect(buttons[0].width, buttons[1].width);
  });

  testWidgets('opens Create Game with logo and round options', (tester) async {
    await tester.pumpWidget(_testApp());
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.text('CREAR PARTIDA'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('create-game-background')), findsOneWidget);
    expect(find.byKey(const Key('nickname-field')), findsNothing);
    expect(find.byKey(const Key('avatar-picker')), findsNothing);
    expect(find.bySemanticsLabel('WILD DICE'), findsOneWidget);
    expect(find.byKey(const Key('round-3')), findsOneWidget);
    expect(find.byKey(const Key('round-5')), findsOneWidget);
    expect(find.byKey(const Key('round-10')), findsOneWidget);
    expect(find.text('3 rondas'), findsOneWidget);
    expect(find.text('5 rondas'), findsOneWidget);
    expect(find.text('10 rondas'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('round-5')),
        matching: find.byIcon(Icons.check_rounded),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('confirm-create-game')), findsOneWidget);
    expect(find.byKey(const Key('create-game-back-button')), findsOneWidget);
    expect(find.text('CREAR PARTIDA'), findsOneWidget);

    await tester.tap(find.byKey(const Key('round-10')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('round-10')),
        matching: find.byIcon(Icons.check_rounded),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('create-game-back-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('nickname-field')), findsOneWidget);
  });

  testWidgets(
    'creates a game with the selected rounds and main-menu identity',
    (tester) async {
      final creator = _FakeGameSession();
      final identity = MainMenuIdentityController(
        nickname: 'Jungle Hero',
        avatarId: 'avatar_03',
      );
      await tester.pumpWidget(
        App(gameService: creator, identityController: identity),
      );
      await tester.pump(const Duration(seconds: 1));

      await tester.tap(find.text('CREAR PARTIDA'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('round-10')));
      await tester.tap(find.byKey(const Key('confirm-create-game')));
      await tester.pumpAndSettle();

      expect(creator.nickname, 'Jungle Hero');
      expect(creator.avatarId, 'avatar_03');
      expect(creator.totalRounds, 10);
      expect(find.text('A7K92'), findsWidgets);
      expect(find.text('GAME LOBBY'), findsNothing);
      expect(find.byKey(const Key('game-lobby-background')), findsOneWidget);
      expect(find.byKey(const Key('game-lobby-back-button')), findsOneWidget);
      expect(find.byKey(const Key('start-game-button')), findsOneWidget);
      expect(find.text('INICIAR PARTIDA'), findsOneWidget);
      expect(
        tester
            .widget<SelectableText>(find.byKey(const Key('game-code')))
            .style
            ?.color,
        Colors.white,
      );
    },
  );

  testWidgets('selects an avatar from the carousel bottom sheet', (
    tester,
  ) async {
    final identity = MainMenuIdentityController(avatarId: 'avatar_01');
    await tester.pumpWidget(
      App(gameService: _FakeGameSession(), identityController: identity),
    );
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.byKey(const Key('avatar-picker')));
    await tester.pumpAndSettle();

    expect(find.text('ELIGE TU AVATAR'), findsOneWidget);
    expect(find.byKey(const Key('avatar-carousel')), findsOneWidget);
    expect(find.text('JAGUAR'), findsOneWidget);
    expect(find.text('AVATAR 01'), findsNothing);

    await tester.tap(find.byIcon(Icons.chevron_right_rounded));
    await tester.pumpAndSettle();

    expect(identity.avatarId, 'avatar_02');
    expect(find.text('PANTERA NEGRA'), findsOneWidget);

    await tester.tap(find.byKey(const Key('confirm-avatar')));
    await tester.pumpAndSettle();
    expect(find.text('ELIGE TU AVATAR'), findsNothing);
  });

  testWidgets('navigates to Join Game and back to the main menu', (
    tester,
  ) async {
    await tester.pumpWidget(_testApp());
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('UNIRSE A PARTIDA'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('game-code-field')), findsOneWidget);
    await tester.tap(find.byTooltip('Volver al menú principal'));
    await tester.pumpAndSettle();
    expect(find.text('CREAR PARTIDA'), findsOneWidget);
  });
}

App _testApp([GameSession? creator]) => App(
  gameService: creator ?? _FakeGameSession(),
  identityController: MainMenuIdentityController(),
);

class _FakeGameSession implements GameSession {
  @override
  Future<void> leaveGame(String gameId) async {}

  @override
  Stream<List<GamePlayer>> watchPlayers(String gameId) => Stream.value([
    GamePlayer(
      id: currentUserId,
      ownerUid: currentUserId,
      nickname: nickname ?? 'Host',
      avatarId: avatarId ?? 'avatar_01',
      score: 0,
      number: 1,
      data: const {},
    ),
  ]);

  @override
  Future<Game?> findGameByJoinCode(String code) async => null;

  @override
  Future<void> joinGame(
    String gameId, {
    required String nickname,
    required String avatarId,
  }) async {}

  @override
  String get currentUserId => 'anonymous-user';

  @override
  Stream<Game?> watchGame(String gameId) => const Stream.empty();

  @override
  Future<void> startGame(String gameId) async {}

  @override
  Future<void> advanceRound(String gameId) async {}

  String? nickname;
  String? avatarId;
  int? totalRounds;

  @override
  Future<Game> createGame({
    required String nickname,
    required String avatarId,
    int totalRounds = 5,
    String? code,
  }) {
    this.nickname = nickname;
    this.avatarId = avatarId;
    this.totalRounds = totalRounds;
    return Future.value(
      Game(
        id: 'game-1',
        code: 'A7K92',
        status: GameStatus.lobby,
        hostUid: 'anonymous-user',
        currentRound: 0,
        totalRounds: totalRounds,
        data: const {},
      ),
    );
  }
}
