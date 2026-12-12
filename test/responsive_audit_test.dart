// Audit instrumentation: reports observed layout exceptions without changing
// production code. A lack of exceptions is not a visual or accessibility pass.
import 'dart:math' as math;
import 'package:challenge_app/features/challenges/domain/challenge.dart';
import 'package:challenge_app/features/challenges/presentation/widgets/challenge_card.dart';
import 'package:challenge_app/features/challenges/presentation/pages/custom_challenges_page.dart';
import 'package:challenge_app/features/create_game/presentation/pages/create_game_page.dart';
import 'package:challenge_app/features/game_lobby/presentation/pages/game_finished_page.dart';
import 'package:challenge_app/features/game_lobby/presentation/pages/game_lobby_page.dart';
import 'package:challenge_app/features/game_lobby/presentation/pages/gameplay_page.dart';
import 'package:challenge_app/features/game_lobby/presentation/pages/round_selection_page.dart';
import 'package:challenge_app/features/game_lobby/domain/round_voting.dart';
import 'package:challenge_app/features/join_game/presentation/pages/join_game_page.dart';
import 'package:challenge_app/features/main_menu/domain/main_menu_identity.dart';
import 'package:challenge_app/features/main_menu/presentation/pages/main_menu_page.dart';
import 'package:challenge_app/services/game_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const sizes = <Size>[
  Size(280, 480),
  Size(280, 600),
  Size(320, 568),
  Size(320, 640),
  Size(360, 640),
  Size(360, 800),
  Size(375, 667),
  Size(375, 812),
  Size(390, 844),
  Size(393, 852),
  Size(412, 915),
  Size(430, 932),
  Size(440, 956),
  Size(640, 360),
  Size(667, 375),
  Size(844, 390),
  Size(915, 412),
  Size(600, 960),
  Size(768, 1024),
  Size(800, 1280),
  Size(1024, 1366),
  Size(1024, 768),
  Size(1366, 1024),
  Size(640, 480),
  Size(800, 600),
  Size(1280, 720),
  Size(1366, 768),
  Size(1440, 900),
  Size(1536, 864),
  Size(1920, 1080),
  Size(2560, 1440),
  Size(2560, 1080),
  Size(3440, 1440),
  Size(3840, 2160),
  Size(5120, 1440),
  Size(319, 699),
  Size(320, 700),
  Size(390, 649),
  Size(390, 650),
  Size(1200, 300),
];
const lobby = Game(
  id: 'audit',
  code: 'ABCDE',
  status: GameStatus.lobby,
  hostUid: 'host',
  currentRound: 1,
  totalRounds: 5,
  data: {},
);
const active = Game(
  id: 'audit',
  code: 'ABCDE',
  status: GameStatus.inProgress,
  hostUid: 'host',
  currentRound: 1,
  totalRounds: 5,
  selectedChallengeType: ChallengeType.normal,
  selectedPlayerUids: ['host'],
  selectedChallengeId: 'new_challenge_001',
  data: {},
);
const finished = Game(
  id: 'audit',
  code: 'ABCDE',
  status: GameStatus.finished,
  hostUid: 'host',
  currentRound: 5,
  totalRounds: 5,
  data: {},
);
final players = List.generate(
  6,
  (i) => GamePlayer(
    id: i == 0 ? 'host' : 'p$i',
    ownerUid: i == 0 ? 'host' : 'p$i',
    nickname: 'Jugador ${'Largo' * 4} $i',
    avatarId: 'avatar_01',
    score: 123456,
    number: i + 1,
    data: const {},
  ),
);

class AuditService
    implements GameSession, RoundVotingService, CustomChallengeAccess {
  @override
  String get currentUserId => 'host';
  @override
  Stream<Game?> watchGame(String gameId) => const Stream.empty();
  @override
  Stream<List<GamePlayer>> watchPlayers(String gameId) => Stream.value(players);
  @override
  Future<void> startGame(String gameId) async {}
  @override
  Future<void> advanceRound(String gameId) async {}
  @override
  Future<void> leaveGame(String gameId) async {}
  @override
  Future<Game> createGame({
    required String nickname,
    required String avatarId,
    int totalRounds = 5,
    String? code,
  }) async => lobby;
  @override
  Future<Game?> findGameByJoinCode(String code) async => null;
  @override
  Future<void> joinGame(
    String gameId, {
    required String nickname,
    required String avatarId,
  }) async {}
  @override
  Stream<RoundVoting?> watchVotingRound(String gameId, int roundNumber) =>
      const Stream.empty();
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
  Stream<List<Challenge>> watchCustomChallenges(String gameId) =>
      Stream.value([]);
  @override
  Stream<Challenge?> watchSelectedCustomChallenge(
    String gameId,
    String challengeId,
  ) => Stream.value(null);
  @override
  Future<void> saveCustomChallenge(
    String gameId,
    String description,
    ChallengeType type, {
    required String title,
    String? id,
  }) async {}
  @override
  Future<void> deleteCustomChallenge(String gameId, String id) async {}
  @override
  Future<void> cleanupCustomChallenges(String gameId) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final service = AuditService();
  final identity = MainMenuIdentityController(
    nickname: 'Jugador con nombre largo',
    avatarId: 'avatar_01',
  );
  final screens = <String, Widget Function()>{
    'menu': () => MainMenuPage(identityController: identity),
    'create': () =>
        CreateGamePage(identityController: identity, gameService: service),
    'join': () =>
        JoinGamePage(identityController: identity, gameService: service),
    'lobby': () => GameLobbyPage(game: lobby, gameService: service),
    'custom': () => CustomChallengesPage(
      gameId: 'audit',
      hostUid: 'host',
      service: service,
    ),
    'roulette': () => RoundSelectionPage(
      game: active,
      gameService: service,
      challengePageBuilder: (_) => const Scaffold(),
    ),
    'gameplay': () => GameplayPage(game: active, gameService: service),
    'results': () => GameFinishedPage(game: finished, gameService: service),
  };
  for (final entry in screens.entries) {
    testWidgets('audit viewport matrix: ${entry.key}', (tester) async {
      final previous = FlutterError.onError;
      final errors = <String>[];
      FlutterError.onError = (details) =>
          errors.add(details.exceptionAsString().replaceAll('\n', ' '));
      addTearDown(() {
        FlutterError.onError = previous;
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      for (final size in sizes) {
        errors.clear();
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        await tester.pumpWidget(MaterialApp(home: entry.value()));
        await tester.pump(const Duration(milliseconds: 200));
        final unexpected = tester.takeException();
        if (unexpected != null) errors.add(unexpected.toString());
        // The printed records are audit evidence, not assertions of quality.
        if (errors.isNotEmpty) {
          debugPrint(
            'AUDIT|${entry.key}|${size.width.toInt()}x${size.height.toInt()}|${errors.join(' || ')}',
            wrapWidth: 10000,
          );
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }
      for (final variant in <(Size, double, double, double)>[
        (const Size(320, 568), 2, 1, 0),
        (const Size(390, 844), 3, 1.5, 0),
        (const Size(320, 568), 1, 2, 0),
        (const Size(390, 844), 1, 1, 300),
        (const Size(844, 390), 1, 1.5, 200),
      ]) {
        errors.clear();
        final (size, dpr, scale, keyboard) = variant;
        tester.view.devicePixelRatio = dpr;
        tester.view.physicalSize = size * dpr;
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scale),
                viewInsets: EdgeInsets.only(bottom: keyboard),
                padding: const EdgeInsets.only(top: 24, bottom: 20),
              ),
              child: child!,
            ),
            home: entry.value(),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));
        final unexpected = tester.takeException();
        if (unexpected != null) errors.add(unexpected.toString());
        if (errors.isNotEmpty) {
          debugPrint(
            'AUDIT_VARIANT|${entry.key}|${size.width.toInt()}x${size.height.toInt()}|dpr=$dpr scale=$scale keyboard=$keyboard|${errors.join(' || ')}',
            wrapWidth: 10000,
          );
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }
      expect(sizes.length, greaterThanOrEqualTo(35));
    });
  }
  testWidgets('audit challenge description rendered scale', (tester) async {
    final text =
        'Una descripción extensa con varias palabras para comprobar la legibilidad. ' *
        3;
    for (final size in [
      const Size(320, 568),
      const Size(390, 844),
      const Size(844, 390),
    ]) {
      for (final scale in [1.0, 1.7]) {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              body: Center(
                child: ChallengeCard(
                  challenge: Challenge(
                    id: 'audit',
                    title: 'Un título de desafío bastante largo',
                    text: text,
                    type: ChallengeType.normal,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        final render = tester.renderObject<RenderBox>(find.text(text));
        final matrix = render.getTransformTo(null);
        debugPrint(
          'AUDIT_METRIC|card|${size.width.toInt()}x${size.height.toInt()}|textScale=$scale|effectiveTransform=${math.sqrt(matrix.storage[0] * matrix.storage[0] + matrix.storage[1] * matrix.storage[1]).toStringAsFixed(3)}',
        );
      }
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
