import 'dart:async';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/assets/app_assets.dart';
import '../features/challenges/domain/challenge.dart';
import '../features/challenges/data/local_challenge_repository.dart';
import '../features/game_lobby/domain/round_voting.dart';
import 'firebase_auth_service.dart';

enum GameServiceErrorCode {
  authentication,
  invalidArgument,
  gameNotFound,
  gameUnavailable,
  membershipMismatch,
  joinCodeUnavailable,
  notHost,
  invalidState,
  firestore,
  unknown,
}

class GameServiceException implements Exception {
  const GameServiceException(this.code, this.message, {this.cause});
  final GameServiceErrorCode code;
  final String message;
  final Object? cause;
  @override
  String toString() => 'GameServiceException($code): $message';
}

class _MembershipChanged implements Exception {
  const _MembershipChanged();
}

enum GameStatus {
  lobby('lobby'),
  inProgress('in_progress'),
  finished('finished'),
  cancelled('cancelled');

  const GameStatus(this.value);
  final String value;

  static GameStatus fromValue(Object? value) {
    return values.firstWhere(
      (status) => status.value == value,
      orElse: () => throw const GameServiceException(
        GameServiceErrorCode.firestore,
        'La partida tiene un estado no compatible.',
      ),
    );
  }
}

class Game {
  const Game({
    required this.id,
    required this.code,
    required this.status,
    required this.hostUid,
    required this.currentRound,
    required this.totalRounds,
    this.selectedChallengeType,
    this.selectedPlayerUids = const [],
    this.selectedChallengeId,
    required this.data,
  });
  factory Game.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final data = snapshot.data();
    if (data == null) {
      throw const GameServiceException(
        GameServiceErrorCode.gameNotFound,
        'La partida ya no existe.',
      );
    }
    final code = data[GameService.codeField];
    final hostUid = data[GameService.hostUidField];
    final currentRound = data[GameService.currentRoundField];
    final totalRounds = data[GameService.totalRoundsField];
    final selectedChallengeTypeValue =
        data[GameService.selectedChallengeTypeField];
    final selectedPlayerUidsValue =
        data[GameService.selectedPlayerUidsField] ?? const <String>[];
    final selectedChallengeId = data[GameService.selectedChallengeIdField];
    if (code is! String ||
        hostUid is! String ||
        currentRound is! int ||
        totalRounds is! int ||
        (selectedChallengeTypeValue != null &&
            selectedChallengeTypeValue is! String) ||
        selectedPlayerUidsValue is! List ||
        selectedPlayerUidsValue.any((uid) => uid is! String) ||
        (selectedChallengeId != null && selectedChallengeId is! String)) {
      throw const GameServiceException(
        GameServiceErrorCode.firestore,
        'Los datos de la partida no son válidos.',
      );
    }
    ChallengeType? selectedChallengeType;
    if (selectedChallengeTypeValue != null) {
      try {
        selectedChallengeType = ChallengeType.fromJson(
          selectedChallengeTypeValue as String,
        );
      } on FormatException {
        throw const GameServiceException(
          GameServiceErrorCode.firestore,
          'La partida contiene un tipo de desafío no compatible.',
        );
      }
    }
    final selectedPlayerUids = selectedPlayerUidsValue.cast<String>();
    _validateSelection(selectedChallengeType, selectedPlayerUids);
    return Game(
      id: snapshot.id,
      code: code,
      status: GameStatus.fromValue(data[GameService.statusField]),
      hostUid: hostUid,
      currentRound: currentRound,
      totalRounds: totalRounds,
      selectedChallengeType: selectedChallengeType,
      selectedPlayerUids: List.unmodifiable(selectedPlayerUids),
      selectedChallengeId: selectedChallengeId as String?,
      data: Map.unmodifiable(data),
    );
  }
  final String id;
  final String code;
  final GameStatus status;
  final String hostUid;
  final int currentRound;
  final int totalRounds;

  final ChallengeType? selectedChallengeType;
  final List<String> selectedPlayerUids;
  final String? selectedChallengeId;
  final Map<String, dynamic> data;

  static void _validateSelection(
    ChallengeType? type,
    List<String> selectedPlayerUids,
  ) {
    final validCount = switch (type) {
      null => selectedPlayerUids.isEmpty,
      ChallengeType.normal ||
      ChallengeType.wild => selectedPlayerUids.length == 1,
      ChallengeType.pvp =>
        selectedPlayerUids.length == 2 &&
            selectedPlayerUids[0] != selectedPlayerUids[1],
    };
    if (!validCount) {
      throw const GameServiceException(
        GameServiceErrorCode.firestore,
        'La partida contiene una selección de jugadores no válida.',
      );
    }
  }
}

class GamePlayer {
  const GamePlayer({
    required this.id,
    required this.ownerUid,
    required this.nickname,
    required this.avatarId,
    required this.score,
    required this.number,
    required this.data,
    this.active = true,
  });
  factory GamePlayer.fromSnapshot(
    QueryDocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data();
    final ownerUid = data[GameService.ownerUidField];
    final nickname = data[GameService.nicknameField];
    final avatarId = data[GameService.avatarIdField];
    final score = data[GameService.scoreField];
    final number = data[GameService.numberField];
    final active = data[GameService.activeField];
    if (ownerUid is! String ||
        nickname is! String ||
        avatarId is! String ||
        score is! int ||
        number is! int ||
        number < 1 ||
        (active != null && active is! bool)) {
      throw const GameServiceException(
        GameServiceErrorCode.firestore,
        'Los datos del jugador no son válidos.',
      );
    }
    return GamePlayer(
      id: snapshot.id,
      ownerUid: ownerUid,
      nickname: nickname,
      avatarId: avatarId,
      score: score,
      number: number,
      active: active != false,
      data: Map.unmodifiable(data),
    );
  }
  final String id;
  final String ownerUid;
  final String nickname;
  final String avatarId;
  final int score;

  /// The current, one-based position of this player in the game.
  final int number;
  final bool active;
  final Map<String, dynamic> data;
}

class GeneratedRound {
  const GeneratedRound({
    required this.currentRound,
    required this.selectedChallengeType,
    required this.selectedPlayerUids,
    required this.selectedChallengeId,
  });

  final int currentRound;
  final ChallengeType selectedChallengeType;
  final List<String> selectedPlayerUids;
  final String selectedChallengeId;
}

/// Centralizes Firestore access for games and their player subcollections.
abstract interface class GameCreator {
  Future<Game> createGame({
    required String nickname,
    required String avatarId,
    int totalRounds = 5,
    String? code,
  });
}

abstract interface class GameJoiner {
  Future<Game?> findGameByJoinCode(String code);
  Future<void> joinGame(
    String gameId, {
    required String nickname,
    required String avatarId,
  });
}

abstract interface class GameLobbyReader {
  String? get currentUserId;
  Stream<List<GamePlayer>> watchPlayers(String gameId);
  Stream<Game?> watchGame(String gameId);
  Future<void> leaveGame(String gameId);
  Future<void> startGame(String gameId);
  Future<void> advanceRound(String gameId);
}

abstract interface class RoundVotingService {
  Stream<RoundVoting?> watchVotingRound(String gameId, int roundNumber);
  Future<void> ensureVotingRound(String gameId, int roundNumber);
  Future<void> submitVote(String gameId, int roundNumber, VoteChoice choice);
  Future<void> finalizeVoting(
    String gameId,
    int roundNumber, {
    bool closeEarly = false,
  });
  Future<void> reopenVoting(String gameId, int roundNumber);
}

abstract interface class CustomChallengeAccess {
  Stream<List<Challenge>> watchCustomChallenges(String gameId);
  Stream<Challenge?> watchSelectedCustomChallenge(
    String gameId,
    String challengeId,
  );
  Future<void> saveCustomChallenge(
    String gameId,
    String description,
    ChallengeType type, {
    required String title,
    String? id,
  });
  Future<void> deleteCustomChallenge(String gameId, String id);
  Future<void> cleanupCustomChallenges(String gameId);
}

abstract interface class GameSession
    implements GameCreator, GameJoiner, GameLobbyReader {}

abstract interface class GameClient implements GameSession {}

class GameService
    implements GameClient, RoundVotingService, CustomChallengeAccess {
  GameService({
    FirebaseFirestore? firestore,
    FirebaseAuthService? authService,
    Random? random,
    LocalChallengeRepository? challengeRepository,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _auth = authService ?? FirebaseAuthService(),
       _random = random ?? Random.secure(),
       _challengeRepository = challengeRepository ?? LocalChallengeRepository();

  static const gamesCollection = 'games';
  static const customChallengeProbability = 0.30;
  static const playersCollection = 'players';
  static const roundsCollection = 'rounds';
  static const codeField = 'code';
  static const statusField = 'status';
  static const hostUidField = 'hostUid';
  static const playerCountField = 'playerCount';
  static const activePlayerUidsField = 'activePlayerUids';
  static const currentRoundField = 'currentRound';
  static const currentRoundIdField = 'currentRoundId';
  static const totalRoundsField = 'totalRounds';
  static const selectedChallengeTypeField = 'selectedChallengeType';
  static const selectedPlayerUidsField = 'selectedPlayerUids';
  static const selectedChallengeIdField = 'selectedChallengeId';
  static const ownerUidField = 'ownerUid';
  static const nicknameField = 'nickname';
  static const avatarIdField = 'avatarId';
  static const scoreField = 'score';
  static const numberField = 'number';
  static const activeField = 'active';
  static const createdAtField = 'createdAt';
  static const updatedAtField = 'updatedAt';
  static const _characters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final FirebaseFirestore _firestore;
  final FirebaseAuthService _auth;
  final Random _random;
  final LocalChallengeRepository _challengeRepository;
  @override
  String? get currentUserId => _auth.currentUserId;
  CollectionReference<Map<String, dynamic>> get _games =>
      _firestore.collection(gamesCollection);

  CollectionReference<Map<String, dynamic>> _custom(String gameId) =>
      _games.doc(gameId).collection('customChallenges');
  static Challenge _customFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return Challenge(
      id: doc.id,
      title:
          data['title'] is String && (data['title'] as String).trim().isNotEmpty
          ? data['title'] as String
          : 'Custom Challenge',
      text: data['description'] as String,
      type: ChallengeType.fromJson(data['category'] as String),
      imageAsset: AppAssets.customChallengeIllustration,
    );
  }

  @override
  Stream<List<Challenge>> watchCustomChallenges(String gameId) =>
      _custom(gameId).snapshots().map(
        (snapshot) => List.unmodifiable(snapshot.docs.map(_customFromDoc)),
      );
  @override
  Stream<Challenge?> watchSelectedCustomChallenge(
    String gameId,
    String challengeId,
  ) => _custom(gameId)
      .doc(challengeId)
      .snapshots()
      .map((snapshot) => snapshot.exists ? _customFromDoc(snapshot) : null);
  @override
  Future<void> saveCustomChallenge(
    String gameId,
    String description,
    ChallengeType type, {
    required String title,
    String? id,
  }) => _guard(() async {
    _validateId(gameId);
    final user = await _auth.ensureAnonymousUser();
    final text = description.trim();
    final trimmedTitle = title.trim();
    if (text.isEmpty ||
        text.runes.length > 250 ||
        trimmedTitle.isEmpty ||
        trimmedTitle.runes.length > 60 ||
        (id != null && !id.startsWith('custom_'))) {
      throw const GameServiceException(
        GameServiceErrorCode.invalidArgument,
        'La descripción no es válida.',
      );
    }
    final gameRef = _games.doc(gameId);
    final item = id == null
        ? _custom(gameId).doc('custom_${_custom(gameId).doc().id}')
        : _custom(gameId).doc(id);
    await _firestore.runTransaction((tx) async {
      final game = Game.fromSnapshot(await tx.get(gameRef));
      final old = await tx.get(item);
      if (game.hostUid != user.uid || game.status != GameStatus.lobby) {
        throw const GameServiceException(
          GameServiceErrorCode.invalidState,
          'Solo el anfitrión puede editar desafíos en la sala.',
        );
      }
      if (id != null && !old.exists) {
        throw const GameServiceException(
          GameServiceErrorCode.invalidState,
          'El desafío ya no existe.',
        );
      }
      if (id == null) {
        tx.set(item, {
          'title': trimmedTitle,
          'description': text,
          'category': type.name,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        tx.update(item, {
          'title': trimmedTitle,
          'description': text,
          'category': type.name,
        });
      }
    });
  });
  @override
  Future<void> deleteCustomChallenge(String gameId, String id) =>
      _guard(() async {
        _validateId(gameId);
        _validateId(id);
        final user = await _auth.ensureAnonymousUser();
        final gameRef = _games.doc(gameId);
        await _firestore.runTransaction((tx) async {
          final game = Game.fromSnapshot(await tx.get(gameRef));
          if (game.hostUid != user.uid || game.status != GameStatus.lobby) {
            throw const GameServiceException(
              GameServiceErrorCode.invalidState,
              'No se puede eliminar el desafío.',
            );
          }
          tx.delete(_custom(gameId).doc(id));
        });
      });

  @override
  Future<void> cleanupCustomChallenges(String gameId) => _guard(() async {
    final user = await _auth.ensureAnonymousUser();
    final game = Game.fromSnapshot(await _games.doc(gameId).get());
    if (game.hostUid != user.uid ||
        (game.status != GameStatus.finished &&
            game.status != GameStatus.cancelled)) {
      throw const GameServiceException(
        GameServiceErrorCode.invalidState,
        'La partida no está terminada.',
      );
    }
    while (true) {
      final page = await _custom(gameId).limit(400).get();
      if (page.docs.isEmpty) return;
      final batch = _firestore.batch();
      for (final doc in page.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }
  });

  @override
  Future<Game> createGame({
    required String nickname,
    required String avatarId,
    int totalRounds = 5,
    String? code,
  }) => _guard(() async {
    _validatePlayer(nickname, avatarId);
    if (totalRounds <= 0) {
      throw const GameServiceException(
        GameServiceErrorCode.invalidArgument,
        'El número de rondas debe ser mayor que cero.',
      );
    }
    final owner = await _auth.ensureAnonymousUser();
    final normalizedCode = code == null
        ? await _availableCode()
        : _normalizeCode(code);
    if (code != null && await findGameByJoinCode(normalizedCode) != null) {
      throw const GameServiceException(
        GameServiceErrorCode.joinCodeUnavailable,
        'Ese código ya está en uso.',
      );
    }
    final game = _games.doc();
    final batch = _firestore.batch();
    batch.set(game, {
      codeField: normalizedCode,
      statusField: GameStatus.lobby.value,
      hostUidField: owner.uid,
      playerCountField: 1,
      activePlayerUidsField: [owner.uid],
      currentRoundField: 1,
      currentRoundIdField: null,
      totalRoundsField: totalRounds,
      selectedChallengeTypeField: null,
      selectedPlayerUidsField: <String>[],
      selectedChallengeIdField: null,
      createdAtField: FieldValue.serverTimestamp(),
      updatedAtField: FieldValue.serverTimestamp(),
    });
    batch.set(game.collection(playersCollection).doc(owner.uid), {
      ownerUidField: owner.uid,
      nicknameField: nickname.trim(),
      avatarIdField: avatarId.trim(),
      scoreField: 0,
      numberField: 1,
      activeField: true,
    });
    await batch.commit();
    return Game.fromSnapshot(await game.get());
  });

  @override
  Future<Game?> findGameByJoinCode(String code) => _guard(() async {
    final result = await _games
        .where(codeField, isEqualTo: _normalizeCode(code))
        .limit(1)
        .get();
    return result.docs.isEmpty ? null : Game.fromSnapshot(result.docs.first);
  });

  @override
  Future<void> joinGame(
    String gameId, {
    required String nickname,
    required String avatarId,
  }) => _guard(() async {
    _validateId(gameId);
    _validatePlayer(nickname, avatarId);
    final user = await _auth.ensureAnonymousUser();
    final game = _games.doc(gameId);
    await _firestore.runTransaction((transaction) async {
      final player = game.collection(playersCollection).doc(user.uid);
      final gameSnapshot = await transaction.get(game);
      if (!gameSnapshot.exists) {
        throw const GameServiceException(
          GameServiceErrorCode.gameNotFound,
          'La partida no existe.',
        );
      }
      final storedGame = Game.fromSnapshot(gameSnapshot);
      final playerSnapshot = await transaction.get(player);
      if (storedGame.status != GameStatus.lobby) {
        if ((storedGame.status == GameStatus.inProgress ||
                storedGame.status == GameStatus.finished) &&
            playerSnapshot.exists &&
            playerSnapshot.data()?[ownerUidField] == user.uid &&
            (storedGame.status == GameStatus.finished ||
                playerSnapshot.data()?[activeField] != false)) {
          return;
        }
        throw const GameServiceException(
          GameServiceErrorCode.gameUnavailable,
          'Ya no es posible unirse a esta partida.',
        );
      }
      final existingNumber = playerSnapshot.data()?[numberField];
      final isExistingPlayer = existingNumber is int && existingNumber >= 1;
      final playerCount = _playerCount(storedGame);
      final playerNumber = isExistingPlayer ? existingNumber : playerCount + 1;
      final storedIds = storedGame.data[activePlayerUidsField];
      final activeIds =
          storedIds is List && storedIds.every((id) => id is String)
          ? storedIds.cast<String>().toList()
          : playerCount == 1
          ? <String>[storedGame.hostUid]
          : <String>[];
      if (activeIds.length != playerCount ||
          activeIds.toSet().length != playerCount) {
        throw const GameServiceException(
          GameServiceErrorCode.invalidState,
          'Hay que volver a crear esta sala antes de añadir jugadores.',
        );
      }
      transaction.set(player, {
        ownerUidField: user.uid,
        nicknameField: nickname.trim(),
        avatarIdField: avatarId.trim(),
        scoreField: playerSnapshot.data()?[scoreField] is int
            ? playerSnapshot.data()![scoreField]
            : 0,
        numberField: playerNumber,
        activeField: true,
      }, SetOptions(merge: true));
      transaction.update(game, {
        if (!isExistingPlayer) playerCountField: playerNumber,
        activePlayerUidsField: isExistingPlayer
            ? activeIds
            : [...activeIds, user.uid],
        updatedAtField: FieldValue.serverTimestamp(),
      });
    });
  });

  /// Starts the lobby and publishes round one in the same game update.
  @override
  Future<void> startGame(String gameId) => _guard(() async {
    _validateId(gameId);
    final user = await _auth.ensureAnonymousUser();
    final reference = _games.doc(gameId);
    final initialSnapshot = await reference.get();
    if (!initialSnapshot.exists) {
      throw const GameServiceException(
        GameServiceErrorCode.gameNotFound,
        'La partida no existe.',
      );
    }
    final initialGame = Game.fromSnapshot(initialSnapshot);
    if (initialGame.hostUid != user.uid) {
      throw const GameServiceException(
        GameServiceErrorCode.notHost,
        'Solo el anfitrión puede iniciar la partida.',
      );
    }
    if (initialGame.status == GameStatus.inProgress &&
        initialGame.selectedChallengeId != null) {
      return;
    }
    final canStart = initialGame.status == GameStatus.lobby;
    final canRecoverRoundOne =
        initialGame.status == GameStatus.inProgress &&
        initialGame.currentRound == 1 &&
        initialGame.selectedChallengeId == null;
    if (!canStart && !canRecoverRoundOne) {
      throw const GameServiceException(
        GameServiceErrorCode.invalidState,
        'Esta partida ya no se puede iniciar.',
      );
    }

    final playerSnapshot = await reference.collection(playersCollection).get();
    final activePlayers = playerSnapshot.docs
        .where((player) => player.data()[activeField] != false)
        .toList();
    final players = activePlayers.map(GamePlayer.fromSnapshot).toList();
    if (players.isEmpty ||
        players.length != initialGame.data[playerCountField]) {
      throw const GameServiceException(
        GameServiceErrorCode.invalidState,
        'La lista de jugadores ha cambiado al iniciar. Inténtalo de nuevo.',
      );
    }
    final round = await _generateRoundSelection(
      players,
      gameId: gameId,
      roundNumber: 1,
    );

    await _firestore.runTransaction((transaction) async {
      final game = Game.fromSnapshot(await transaction.get(reference));
      if (game.hostUid != user.uid) {
        throw const GameServiceException(
          GameServiceErrorCode.notHost,
          'Solo el anfitrión puede iniciar la partida.',
        );
      }
      if (game.status == GameStatus.inProgress &&
          game.selectedChallengeId != null) {
        return;
      }
      final stillLobby = game.status == GameStatus.lobby;
      final recoverable =
          game.status == GameStatus.inProgress &&
          game.currentRound == 1 &&
          game.selectedChallengeId == null;
      if ((!stillLobby && !recoverable) ||
          game.data[playerCountField] != players.length) {
        throw const GameServiceException(
          GameServiceErrorCode.invalidState,
          'La partida ha cambiado al iniciarse. Inténtalo de nuevo.',
        );
      }
      for (final playerSnapshot in activePlayers) {
        final currentPlayer = await transaction.get(playerSnapshot.reference);
        if (!currentPlayer.exists ||
            currentPlayer.data()?[ownerUidField] != playerSnapshot.id ||
            currentPlayer.data()?[activeField] == false) {
          throw const GameServiceException(
            GameServiceErrorCode.invalidState,
            'La lista de jugadores ha cambiado al iniciar. Inténtalo de nuevo.',
          );
        }
      }
      if (round.selectedChallengeId.startsWith('custom_')) {
        final challenge = await transaction.get(
          _custom(gameId).doc(round.selectedChallengeId),
        );
        if (!challenge.exists ||
            challenge.data()?['category'] != round.selectedChallengeType.name) {
          throw const GameServiceException(
            GameServiceErrorCode.invalidState,
            'El desafío ha cambiado. Inténtalo de nuevo.',
          );
        }
      }
      transaction.update(reference, {
        if (stillLobby) statusField: GameStatus.inProgress.value,
        activePlayerUidsField: players.map((player) => player.id).toList(),
        currentRoundField: round.currentRound,
        currentRoundIdField: '${round.currentRound}',
        selectedChallengeTypeField: round.selectedChallengeType.name,
        selectedPlayerUidsField: round.selectedPlayerUids,
        selectedChallengeIdField: round.selectedChallengeId,
        updatedAtField: FieldValue.serverTimestamp(),
      });
      transaction.set(
        reference.collection(roundsCollection).doc('${round.currentRound}'),
        RoundVoting.initialData(
          number: round.currentRound,
          challengeId: round.selectedChallengeId,
          type: round.selectedChallengeType,
          selectedPlayerUids: round.selectedPlayerUids,
          eligibleVoterUids: players.map((player) => player.id).toList(),
        ),
      );
    });
  });

  /// Host-driven completion: publish the next round atomically or finish.
  @override
  Future<void> advanceRound(String gameId) => _guard(() async {
    _validateId(gameId);
    final user = await _auth.ensureAnonymousUser();
    final reference = _games.doc(gameId);
    final gameSnapshot = await reference.get();
    if (!gameSnapshot.exists) {
      throw const GameServiceException(
        GameServiceErrorCode.gameNotFound,
        'La partida no existe.',
      );
    }
    final game = Game.fromSnapshot(gameSnapshot);
    if (game.hostUid != user.uid) {
      throw const GameServiceException(
        GameServiceErrorCode.notHost,
        'Solo el anfitrión puede avanzar la partida.',
      );
    }
    if (game.status != GameStatus.inProgress) {
      throw const GameServiceException(
        GameServiceErrorCode.invalidState,
        'Solo se puede generar una ronda en una partida en curso.',
      );
    }
    if (game.currentRound == game.totalRounds) {
      await _firestore.runTransaction((transaction) async {
        final current = Game.fromSnapshot(await transaction.get(reference));
        if (current.hostUid != user.uid) {
          throw const GameServiceException(
            GameServiceErrorCode.notHost,
            'Solo el anfitrión puede avanzar la partida.',
          );
        }
        if (current.status != GameStatus.inProgress ||
            current.currentRound != game.currentRound) {
          throw const GameServiceException(
            GameServiceErrorCode.invalidState,
            'Esta ronda ya se ha completado.',
          );
        }
        final votingSnapshot = await transaction.get(
          reference.collection(roundsCollection).doc('${current.currentRound}'),
        );
        if (!votingSnapshot.exists ||
            !RoundVoting.fromMap(votingSnapshot.data()!).finalized) {
          throw const GameServiceException(
            GameServiceErrorCode.invalidState,
            'Termina la votación antes de avanzar de ronda.',
          );
        }
        transaction.update(reference, {
          statusField: GameStatus.finished.value,
          updatedAtField: FieldValue.serverTimestamp(),
        });
      });
      try {
        await cleanupCustomChallenges(gameId);
      } catch (_) {
        /* A later retry can finish cleanup. */
      }
      return;
    }
    if (game.currentRound < 1 || game.currentRound > game.totalRounds) {
      throw const GameServiceException(
        GameServiceErrorCode.invalidState,
        'La ronda actual está fuera de los límites de la partida.',
      );
    }
    final playerSnapshot = await reference.collection(playersCollection).get();
    final activePlayers = playerSnapshot.docs
        .where((player) => player.data()[activeField] != false)
        .toList();
    final players = activePlayers.map(GamePlayer.fromSnapshot).toList();
    if (players.length != _playerCount(game)) {
      throw const GameServiceException(
        GameServiceErrorCode.invalidState,
        'La lista de jugadores ha cambiado al avanzar. Inténtalo de nuevo.',
      );
    }
    final round = await _generateRoundSelection(
      players,
      gameId: gameId,
      roundNumber: game.currentRound + 1,
    );
    await _firestore.runTransaction((transaction) async {
      final current = Game.fromSnapshot(await transaction.get(reference));
      if (current.hostUid != user.uid) {
        throw const GameServiceException(
          GameServiceErrorCode.notHost,
          'Solo el anfitrión puede avanzar la partida.',
        );
      }
      if (current.status != GameStatus.inProgress ||
          current.currentRound != game.currentRound ||
          current.currentRound >= current.totalRounds) {
        throw const GameServiceException(
          GameServiceErrorCode.invalidState,
          'Esta ronda ya se ha completado.',
        );
      }
      final votingSnapshot = await transaction.get(
        reference.collection(roundsCollection).doc('${current.currentRound}'),
      );
      if (!votingSnapshot.exists ||
          !RoundVoting.fromMap(votingSnapshot.data()!).finalized ||
          _playerCount(current) != players.length) {
        throw const GameServiceException(
          GameServiceErrorCode.invalidState,
          'Termina la votación y actualiza la lista de jugadores antes de avanzar.',
        );
      }
      for (final player in activePlayers) {
        final snapshot = await transaction.get(player.reference);
        if (!snapshot.exists ||
            snapshot.data()?[ownerUidField] != player.id ||
            snapshot.data()?[activeField] == false) {
          throw const GameServiceException(
            GameServiceErrorCode.invalidState,
            'La lista de jugadores ha cambiado al avanzar. Inténtalo de nuevo.',
          );
        }
      }
      transaction.update(reference, {
        currentRoundField: round.currentRound,
        currentRoundIdField: '${round.currentRound}',
        selectedChallengeTypeField: round.selectedChallengeType.name,
        selectedPlayerUidsField: round.selectedPlayerUids,
        selectedChallengeIdField: round.selectedChallengeId,
        updatedAtField: FieldValue.serverTimestamp(),
      });
      transaction.set(
        reference.collection(roundsCollection).doc('${round.currentRound}'),
        RoundVoting.initialData(
          number: round.currentRound,
          challengeId: round.selectedChallengeId,
          type: round.selectedChallengeType,
          selectedPlayerUids: round.selectedPlayerUids,
          eligibleVoterUids: players.map((player) => player.id).toList(),
        ),
      );
    });
  });

  @Deprecated('Use advanceRound for host-driven progression.')
  Future<GeneratedRound> generateRound(String gameId) async {
    await advanceRound(gameId);
    final game = Game.fromSnapshot(await _games.doc(gameId).get());
    final type = game.selectedChallengeType;
    if (type == null || game.status != GameStatus.inProgress) {
      throw const GameServiceException(
        GameServiceErrorCode.invalidState,
        'No se ha publicado la siguiente ronda.',
      );
    }
    return GeneratedRound(
      currentRound: game.currentRound,
      selectedChallengeType: type,
      selectedPlayerUids: game.selectedPlayerUids,
      selectedChallengeId: game.selectedChallengeId!,
    );
  }

  @override
  Stream<Game?> watchGame(String gameId) {
    try {
      _validateId(gameId);
      return _mapStream(
        _games.doc(gameId).snapshots(),
        (snapshot) => snapshot.exists ? Game.fromSnapshot(snapshot) : null,
      );
    } catch (error, stackTrace) {
      return Stream.error(error, stackTrace);
    }
  }

  @override
  Stream<List<GamePlayer>> watchPlayers(String gameId) {
    try {
      _validateId(gameId);
      return _mapStream(
        _games
            .doc(gameId)
            .collection(playersCollection)
            .orderBy(numberField)
            .snapshots(),
        (snapshot) =>
            List.unmodifiable(snapshot.docs.map(GamePlayer.fromSnapshot)),
      );
    } catch (error, stackTrace) {
      return Stream.error(error, stackTrace);
    }
  }

  @override
  Stream<RoundVoting?> watchVotingRound(String gameId, int roundNumber) {
    try {
      _validateId(gameId);
      if (roundNumber < 1) throw const FormatException('Invalid round.');
      return _mapStream(
        _games
            .doc(gameId)
            .collection(roundsCollection)
            .doc('$roundNumber')
            .snapshots(),
        (snapshot) =>
            snapshot.exists ? RoundVoting.fromMap(snapshot.data()!) : null,
      );
    } catch (error, stackTrace) {
      return Stream.error(error, stackTrace);
    }
  }

  @override
  Future<void> ensureVotingRound(String gameId, int roundNumber) => _guard(
    () async {
      _validateId(gameId);
      final user = await _auth.ensureAnonymousUser();
      final gameRef = _games.doc(gameId);
      final roundRef = gameRef.collection(roundsCollection).doc('$roundNumber');
      final playerQuery = await gameRef.collection(playersCollection).get();
      final activePlayers = playerQuery.docs
          .where((player) => player.data()[activeField] != false)
          .toList();
      await _firestore.runTransaction((transaction) async {
        final game = Game.fromSnapshot(await transaction.get(gameRef));
        final existing = await transaction.get(roundRef);
        if (existing.exists) return;
        if (game.hostUid != user.uid) {
          throw const GameServiceException(
            GameServiceErrorCode.notHost,
            'Solo el anfitrión puede preparar la votación.',
          );
        }
        final type = game.selectedChallengeType;
        if (game.status != GameStatus.inProgress ||
            game.currentRound != roundNumber ||
            type == null ||
            game.selectedChallengeId == null ||
            activePlayers.length != _playerCount(game) ||
            (game.data[currentRoundIdField] != null &&
                game.data[currentRoundIdField] != '$roundNumber')) {
          throw const GameServiceException(
            GameServiceErrorCode.invalidState,
            'No se puede preparar esta ronda.',
          );
        }
        for (final player in activePlayers) {
          final snapshot = await transaction.get(player.reference);
          if (!snapshot.exists ||
              snapshot.data()?[activeField] == false ||
              snapshot.data()?[ownerUidField] != player.id) {
            throw const GameServiceException(
              GameServiceErrorCode.invalidState,
              'La lista de jugadores ha cambiado. Inténtalo de nuevo.',
            );
          }
        }
        final ids = activePlayers.map((player) => player.id).toList();
        transaction.update(gameRef, {
          currentRoundIdField: '$roundNumber',
          activePlayerUidsField: ids,
          updatedAtField: FieldValue.serverTimestamp(),
        });
        transaction.set(
          roundRef,
          RoundVoting.initialData(
            number: roundNumber,
            challengeId: game.selectedChallengeId,
            type: type,
            selectedPlayerUids: game.selectedPlayerUids,
            eligibleVoterUids: ids,
          ),
        );
      });
    },
  );

  @override
  Future<void> submitVote(
    String gameId,
    int roundNumber,
    VoteChoice choice,
  ) => _guard(() async {
    _validateId(gameId);
    final user = await _auth.ensureAnonymousUser();
    final gameRef = _games.doc(gameId);
    final roundRef = gameRef.collection(roundsCollection).doc('$roundNumber');
    final playerRef = gameRef.collection(playersCollection).doc(user.uid);
    var shouldFinalize = false;
    await _firestore.runTransaction((transaction) async {
      final game = Game.fromSnapshot(await transaction.get(gameRef));
      final snapshot = await transaction.get(roundRef);
      final player = await transaction.get(playerRef);
      if (!snapshot.exists ||
          !player.exists ||
          player.data()?[ownerUidField] != user.uid ||
          player.data()?[activeField] == false ||
          game.status != GameStatus.inProgress ||
          game.currentRound != roundNumber) {
        throw const GameServiceException(
          GameServiceErrorCode.invalidState,
          'La votación ya no está disponible.',
        );
      }
      final round = RoundVoting.fromMap(snapshot.data()!);
      if (round.finalized ||
          !round.eligibleVoterUids.contains(user.uid) ||
          !RoundVoting.choicesFor(round.type).contains(choice)) {
        throw const GameServiceException(
          GameServiceErrorCode.invalidState,
          'No puedes emitir este voto.',
        );
      }
      final votes = round.votes.map((key, value) => MapEntry(key, value.name));
      votes[user.uid] = choice.name;
      shouldFinalize = votes.length == round.eligibleVoterUids.length;
      if (round.votes[user.uid] != choice) {
        transaction.update(roundRef, {
          'votes': votes,
          'counts': {
            for (final option in VoteChoice.values)
              option.name: votes.values
                  .where((value) => value == option.name)
                  .length,
          },
        });
      }
    });
    if (shouldFinalize) {
      try {
        await finalizeVoting(gameId, roundNumber);
      } on GameServiceException catch (error) {
        if (error.code != GameServiceErrorCode.invalidState) rethrow;
      }
    }
  });

  @override
  Future<void> finalizeVoting(
    String gameId,
    int roundNumber, {
    bool closeEarly = false,
  }) => _guard(() async {
    _validateId(gameId);
    final user = await _auth.ensureAnonymousUser();
    final gameRef = _games.doc(gameId);
    final roundRef = gameRef.collection(roundsCollection).doc('$roundNumber');
    await _firestore.runTransaction((transaction) async {
      final game = Game.fromSnapshot(await transaction.get(gameRef));
      final snapshot = await transaction.get(roundRef);
      if (!snapshot.exists ||
          game.status != GameStatus.inProgress ||
          game.currentRound != roundNumber) {
        throw const GameServiceException(
          GameServiceErrorCode.invalidState,
          'Esta ronda ya no está activa.',
        );
      }
      final round = RoundVoting.fromMap(snapshot.data()!);
      if (!round.eligibleVoterUids.contains(user.uid) &&
          game.hostUid != user.uid) {
        throw const GameServiceException(
          GameServiceErrorCode.membershipMismatch,
          'Solo los participantes pueden finalizar la votación.',
        );
      }
      if (round.finalized) return;
      if (!round.allVoted && (!closeEarly || game.hostUid != user.uid)) {
        throw const GameServiceException(
          GameServiceErrorCode.invalidState,
          'La votación sigue abierta.',
        );
      }
      final result = round.calculateResult();
      DocumentReference<Map<String, dynamic>>? winnerRef;
      int? previousScore;
      if (result.winnerUid != null) {
        winnerRef = gameRef.collection(playersCollection).doc(result.winnerUid);
        final winner = await transaction.get(winnerRef);
        final score = winner.data()?[scoreField];
        if (!winner.exists || score is! int) {
          throw const GameServiceException(
            GameServiceErrorCode.invalidState,
            'El jugador seleccionado no está disponible.',
          );
        }
        previousScore = score;
      }
      if (winnerRef != null) {
        transaction.update(winnerRef, {
          scoreField: previousScore! + result.points,
        });
      }
      transaction.update(roundRef, {
        'status': 'finalized',
        'outcome': result.outcome.name,
        'winnerUid': result.winnerUid,
        'points': result.points,
      });
    });
  });

  @override
  Future<void> reopenVoting(String gameId, int roundNumber) => _guard(() async {
    _validateId(gameId);
    final user = await _auth.ensureAnonymousUser();
    final gameRef = _games.doc(gameId);
    final roundRef = gameRef.collection(roundsCollection).doc('$roundNumber');
    await _firestore.runTransaction((transaction) async {
      final game = Game.fromSnapshot(await transaction.get(gameRef));
      final snapshot = await transaction.get(roundRef);
      if (game.hostUid != user.uid) {
        throw const GameServiceException(
          GameServiceErrorCode.notHost,
          'Solo el anfitrión puede reabrir la votación.',
        );
      }
      if (!snapshot.exists ||
          game.status != GameStatus.inProgress ||
          game.currentRound != roundNumber) {
        throw const GameServiceException(
          GameServiceErrorCode.invalidState,
          'Esta ronda ya no se puede reabrir.',
        );
      }
      final round = RoundVoting.fromMap(snapshot.data()!);
      if (!round.finalized) return;
      DocumentReference<Map<String, dynamic>>? winnerRef;
      int? previousScore;
      if (round.winnerUid != null) {
        winnerRef = gameRef.collection(playersCollection).doc(round.winnerUid);
        final winner = await transaction.get(winnerRef);
        final score = winner.data()?[scoreField];
        if (!winner.exists || score is! int || score < round.points) {
          throw const GameServiceException(
            GameServiceErrorCode.invalidState,
            'No se puede revertir la puntuación anterior.',
          );
        }
        previousScore = score;
      }
      if (winnerRef != null) {
        transaction.update(winnerRef, {
          scoreField: previousScore! - round.points,
        });
      }
      transaction.set(
        roundRef,
        RoundVoting.initialData(
          number: round.number,
          challengeId: round.challengeId,
          type: round.type,
          selectedPlayerUids: round.selectedPlayerUids,
          eligibleVoterUids: round.eligibleVoterUids,
        ),
      );
    });
  });

  /// Uses the established random selection flow for either first or later rounds.
  Future<GeneratedRound> _generateRoundSelection(
    List<GamePlayer> sourcePlayers, {
    required String gameId,
    required int roundNumber,
  }) async {
    if (sourcePlayers.isEmpty) {
      throw const GameServiceException(
        GameServiceErrorCode.invalidState,
        'No se puede generar una ronda sin jugadores.',
      );
    }
    final players = List<GamePlayer>.of(sourcePlayers);
    final type =
        ChallengeType.values[_random.nextInt(ChallengeType.values.length)];
    final requiredCount = type == ChallengeType.pvp ? 2 : 1;
    if (players.length < requiredCount) {
      throw const GameServiceException(
        GameServiceErrorCode.invalidState,
        'Una ronda PvP necesita al menos dos jugadores.',
      );
    }
    // Partial Fisher-Yates gives every eligible player an equal chance.
    for (var i = 0; i < requiredCount; i++) {
      final swapIndex = i + _random.nextInt(players.length - i);
      final player = players[i];
      players[i] = players[swapIndex];
      players[swapIndex] = player;
    }
    final selectedPlayers = players
        .take(requiredCount)
        .map((p) => p.id)
        .toList();
    final official = (await _challengeRepository.loadChallenges())
        .where((challenge) => challenge.type == type && challenge.selectable)
        .toList();
    final custom = (await _custom(
      gameId,
    ).where('category', isEqualTo: type.name).get()).docs;
    if (official.isEmpty && custom.isEmpty) {
      throw GameServiceException(
        GameServiceErrorCode.invalidState,
        'No hay desafíos disponibles para ${type.name}.',
      );
    }
    final history = await _games.doc(gameId).collection(roundsCollection).get();
    final used = history.docs
        .map((doc) => doc.data()['challengeId'])
        .whereType<String>()
        .toSet();
    // Older rounds have no history field, but the current game's selection
    // still identifies the most recent challenge when advancing.
    if (roundNumber > 1) {
      final current = (await _games.doc(gameId).get()).data();
      final selected = current?[selectedChallengeIdField];
      if (selected is String) used.add(selected);
    }
    var availableOfficial = official
        .where((challenge) => !used.contains(challenge.id))
        .toList();
    var availableCustom = custom
        .where((challenge) => !used.contains(challenge.id))
        .toList();
    if (availableOfficial.isEmpty && availableCustom.isEmpty) {
      availableOfficial = official;
      availableCustom = custom;
    }
    final useCustom =
        availableCustom.isNotEmpty &&
        (availableOfficial.isEmpty ||
            _random.nextDouble() < customChallengeProbability);
    final challengeId = useCustom
        ? availableCustom[_random.nextInt(availableCustom.length)].id
        : availableOfficial[_random.nextInt(availableOfficial.length)].id;
    return GeneratedRound(
      currentRound: roundNumber,
      selectedChallengeType: type,
      selectedPlayerUids: List.unmodifiable(selectedPlayers),
      selectedChallengeId: challengeId,
    );
  }

  @override
  Future<void> leaveGame(String gameId) => _guard(() async {
    _validateId(gameId);
    final user = await _auth.ensureAnonymousUser();
    final game = _games.doc(gameId);
    for (var attempt = 0; attempt < 3; attempt++) {
      final players = await game
          .collection(playersCollection)
          .orderBy(numberField)
          .get();
      if (players.docs.every(
        (player) =>
            player.id != user.uid || player.data()[activeField] == false,
      )) {
        throw const GameServiceException(
          GameServiceErrorCode.membershipMismatch,
          'Tus datos de participación no coinciden. Vuelve a unirte a la partida '
          'e inténtalo de nuevo.',
        );
      }
      try {
        await _firestore.runTransaction((transaction) async {
          final storedGame = Game.fromSnapshot(await transaction.get(game));
          if (storedGame.status == GameStatus.finished ||
              storedGame.status == GameStatus.cancelled) {
            return;
          }
          final playerSnapshots = <DocumentSnapshot<Map<String, dynamic>>>[];
          for (final player in players.docs) {
            playerSnapshots.add(await transaction.get(player.reference));
          }
          final activeSnapshots = playerSnapshots
              .where((snapshot) => snapshot.data()?[activeField] != false)
              .toList();
          if (_playerCount(storedGame) != activeSnapshots.length) {
            throw const _MembershipChanged();
          }
          final currentPlayer = activeSnapshots.where(
            (snapshot) => snapshot.id == user.uid,
          );
          if (currentPlayer.isEmpty ||
              currentPlayer.single.data()?[ownerUidField] != user.uid) {
            throw const GameServiceException(
              GameServiceErrorCode.membershipMismatch,
              'Tus datos de participación no coinciden. Vuelve a unirte a la partida '
              'e inténtalo de nuevo.',
            );
          }
          final remaining = activeSnapshots
              .where((snapshot) => snapshot.id != user.uid)
              .toList();
          if (storedGame.status == GameStatus.lobby) {
            transaction.delete(currentPlayer.single.reference);
          } else {
            transaction.update(currentPlayer.single.reference, {
              activeField: false,
            });
          }
          for (var index = 0; index < remaining.length; index++) {
            transaction.update(remaining[index].reference, {
              numberField: index + 1,
            });
          }
          transaction.update(game, {
            playerCountField: remaining.length,
            activePlayerUidsField: remaining
                .map((player) => player.id)
                .toList(),
            hostUidField: remaining.isEmpty
                ? storedGame.hostUid
                : remaining.first.id,
            statusField: remaining.isEmpty
                ? GameStatus.cancelled.value
                : storedGame.status.value,
            updatedAtField: FieldValue.serverTimestamp(),
          });
        });
        try {
          await cleanupCustomChallenges(gameId);
        } catch (_) {
          /* Active rooms and transient failures require no immediate retry. */
        }
        return;
      } on _MembershipChanged {
        if (attempt == 2) {
          throw const GameServiceException(
            GameServiceErrorCode.firestore,
            'La lista de jugadores ha cambiado al salir. Inténtalo de nuevo.',
          );
        }
      }
    }
  });

  static int _playerCount(Game game) {
    final count = game.data[playerCountField];
    if (count is! int || count < 0) {
      throw const GameServiceException(
        GameServiceErrorCode.firestore,
        'El número de jugadores no es válido. Crea una nueva partida.',
      );
    }
    return count;
  }

  Future<String> _availableCode() async {
    for (var attempt = 0; attempt < 8; attempt++) {
      final code = List.generate(
        5,
        (_) => _characters[_random.nextInt(_characters.length)],
      ).join();
      if (await findGameByJoinCode(code) == null) return code;
    }
    throw const GameServiceException(
      GameServiceErrorCode.joinCodeUnavailable,
      'No se ha podido asignar un código. Inténtalo de nuevo.',
    );
  }

  static String _normalizeCode(String value) {
    final code = value.trim().toUpperCase();
    if (code.isEmpty) {
      throw const GameServiceException(
        GameServiceErrorCode.invalidArgument,
        'El código no puede estar vacío.',
      );
    }
    return code;
  }

  static void _validateId(String id) {
    if (id.trim().isEmpty || id.contains('/')) {
      throw const GameServiceException(
        GameServiceErrorCode.invalidArgument,
        'Se necesita un identificador de partida válido.',
      );
    }
  }

  static void _validatePlayer(String nickname, String avatarId) {
    if (nickname.trim().isEmpty || avatarId.trim().isEmpty) {
      throw const GameServiceException(
        GameServiceErrorCode.invalidArgument,
        'Se necesitan un nombre y un avatar.',
      );
    }
  }

  Future<T> _guard<T>(Future<T> Function() operation) async {
    try {
      return await operation();
    } on GameServiceException {
      rethrow;
    } on FirebaseException catch (error) {
      throw GameServiceException(
        error.plugin == 'firebase_auth'
            ? GameServiceErrorCode.authentication
            : GameServiceErrorCode.firestore,
        'Ha fallado una operación de la partida. Inténtalo de nuevo.',
        cause: error,
      );
    } catch (error) {
      throw GameServiceException(
        GameServiceErrorCode.unknown,
        'Se ha producido un error inesperado en la partida.',
        cause: error,
      );
    }
  }

  Stream<R> _mapStream<T, R>(
    Stream<T> source,
    R Function(T value) convert,
  ) async* {
    try {
      await for (final value in source) {
        yield convert(value);
      }
    } on GameServiceException {
      rethrow;
    } on FirebaseException catch (error) {
      throw GameServiceException(
        GameServiceErrorCode.firestore,
        'Ha fallado una actualización de la partida. Inténtalo de nuevo.',
        cause: error,
      );
    } catch (error) {
      throw GameServiceException(
        GameServiceErrorCode.unknown,
        'Ha fallado una actualización de la partida.',
        cause: error,
      );
    }
  }
}
