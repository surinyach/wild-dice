import '../../challenges/domain/challenge.dart';

enum VoteChoice { completed, failed, playerA, playerB, neither }

enum VotingOutcome { completed, failed, noMajority, playerWon }

class ChallengeScores {
  const ChallengeScores._();

  // Keep these values in sync with expectedPoints() in firestore.rules.
  static const normal = 10;
  static const wild = 30;
  static const pvp = 15;

  static int forType(ChallengeType type) => switch (type) {
    ChallengeType.normal => normal,
    ChallengeType.wild => wild,
    ChallengeType.pvp => pvp,
  };
}

class VotingResult {
  const VotingResult({
    required this.outcome,
    required this.points,
    this.winnerUid,
  });

  final VotingOutcome outcome;
  final int points;
  final String? winnerUid;
}

/// The immutable voter snapshot and the latest ballot from each voter.
class RoundVoting {
  const RoundVoting({
    required this.number,
    required this.type,
    required this.selectedPlayerUids,
    required this.eligibleVoterUids,
    required this.votes,
    required this.finalized,
    required this.outcome,
    required this.winnerUid,
    required this.points,
    this.challengeId,
  });

  final int number;
  final ChallengeType type;
  final List<String> selectedPlayerUids;
  final List<String> eligibleVoterUids;
  final Map<String, VoteChoice> votes;
  final bool finalized;
  final VotingOutcome? outcome;
  final String? winnerUid;
  final int points;

  /// Null for rounds created before challenge history was introduced.
  final String? challengeId;

  int get requiredVotes => eligibleVoterUids.length ~/ 2 + 1;
  bool get allVoted => votes.length == eligibleVoterUids.length;

  static Set<VoteChoice> choicesFor(ChallengeType type) =>
      type == ChallengeType.pvp
      ? {VoteChoice.playerA, VoteChoice.playerB, VoteChoice.neither}
      : {VoteChoice.completed, VoteChoice.failed};

  Map<String, int> get counts => {
    for (final choice in VoteChoice.values)
      choice.name: votes.values.where((vote) => vote == choice).length,
  };

  VotingResult calculateResult() {
    final totals = counts;
    if (type != ChallengeType.pvp) {
      if (totals[VoteChoice.completed.name]! >= requiredVotes) {
        return VotingResult(
          outcome: VotingOutcome.completed,
          winnerUid: selectedPlayerUids.first,
          points: ChallengeScores.forType(type),
        );
      }
      return VotingResult(
        outcome: totals[VoteChoice.failed.name]! >= requiredVotes
            ? VotingOutcome.failed
            : VotingOutcome.noMajority,
        points: 0,
      );
    }
    if (totals[VoteChoice.playerA.name]! >= requiredVotes) {
      return VotingResult(
        outcome: VotingOutcome.playerWon,
        winnerUid: selectedPlayerUids[0],
        points: ChallengeScores.pvp,
      );
    }
    if (totals[VoteChoice.playerB.name]! >= requiredVotes) {
      return VotingResult(
        outcome: VotingOutcome.playerWon,
        winnerUid: selectedPlayerUids[1],
        points: ChallengeScores.pvp,
      );
    }
    return VotingResult(
      outcome: totals[VoteChoice.neither.name]! >= requiredVotes
          ? VotingOutcome.failed
          : VotingOutcome.noMajority,
      points: 0,
    );
  }

  static Map<String, dynamic> initialData({
    required int number,
    required ChallengeType type,
    required List<String> selectedPlayerUids,
    required List<String> eligibleVoterUids,
    String? challengeId,
  }) => {
    'number': number,
    'type': type.name,
    'challengeId': ?challengeId,
    'selectedPlayerUids': selectedPlayerUids,
    'eligibleVoterUids': eligibleVoterUids,
    'votes': <String, String>{},
    'counts': {for (final choice in VoteChoice.values) choice.name: 0},
    'status': 'open',
    'outcome': null,
    'winnerUid': null,
    'points': 0,
  };

  factory RoundVoting.fromMap(Map<String, dynamic> data) {
    final number = data['number'];
    final typeValue = data['type'];
    final selected = data['selectedPlayerUids'];
    final eligible = data['eligibleVoterUids'];
    final storedVotes = data['votes'];
    final storedCounts = data['counts'];
    final status = data['status'];
    final outcomeValue = data['outcome'];
    final winner = data['winnerUid'];
    final points = data['points'];
    final challengeId = data['challengeId'];
    if (number is! int ||
        number < 1 ||
        (challengeId != null &&
            (challengeId is! String || challengeId.isEmpty)) ||
        typeValue is! String ||
        selected is! List ||
        selected.any((v) => v is! String) ||
        eligible is! List ||
        eligible.any((v) => v is! String) ||
        storedVotes is! Map ||
        storedCounts is! Map ||
        (status != 'open' && status != 'finalized') ||
        (outcomeValue != null && outcomeValue is! String) ||
        (winner != null && winner is! String) ||
        points is! int ||
        points < 0) {
      throw const FormatException('Invalid round voting data.');
    }
    final type = ChallengeType.fromJson(typeValue);
    final selectedIds = selected.cast<String>();
    final eligibleIds = eligible.cast<String>();
    if (eligibleIds.isEmpty ||
        eligibleIds.toSet().length != eligibleIds.length ||
        selectedIds.length != (type == ChallengeType.pvp ? 2 : 1) ||
        selectedIds.toSet().length != selectedIds.length ||
        !eligibleIds.toSet().containsAll(selectedIds)) {
      throw const FormatException('Invalid round participants.');
    }
    final ballots = <String, VoteChoice>{};
    for (final entry in storedVotes.entries) {
      if (entry.key is! String ||
          entry.value is! String ||
          !eligibleIds.contains(entry.key)) {
        throw const FormatException('Invalid voter.');
      }
      final choices = VoteChoice.values.where((v) => v.name == entry.value);
      if (choices.length != 1 || !choicesFor(type).contains(choices.single)) {
        throw const FormatException('Invalid vote.');
      }
      ballots[entry.key as String] = choices.single;
    }
    final outcome = outcomeValue == null
        ? null
        : VotingOutcome.values.where((v) => v.name == outcomeValue).firstOrNull;
    if ((outcomeValue != null && outcome == null) ||
        (status == 'open' &&
            (outcome != null || winner != null || points != 0)) ||
        (status == 'finalized' && outcome == null)) {
      throw const FormatException('Invalid voting result.');
    }
    final round = RoundVoting(
      number: number,
      type: type,
      selectedPlayerUids: List.unmodifiable(selectedIds),
      eligibleVoterUids: List.unmodifiable(eligibleIds),
      votes: Map.unmodifiable(ballots),
      finalized: status == 'finalized',
      outcome: outcome,
      winnerUid: winner as String?,
      points: points,
      challengeId: challengeId as String?,
    );
    if (storedCounts.length != VoteChoice.values.length ||
        round.counts.entries.any((e) => storedCounts[e.key] != e.value)) {
      throw const FormatException('Vote totals do not match ballots.');
    }
    if (round.finalized) {
      final expected = round.calculateResult();
      if (round.outcome != expected.outcome ||
          round.winnerUid != expected.winnerUid ||
          (round.points != expected.points &&
              !(round.type == ChallengeType.wild &&
                  expected.outcome == VotingOutcome.completed &&
                  round.points == 25))) {
        throw const FormatException('Voting result does not match ballots.');
      }
    }
    return round;
  }
}
