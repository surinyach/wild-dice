enum ChallengeType {
  normal,
  wild,
  pvp;

  static ChallengeType fromJson(String value) {
    return ChallengeType.values.firstWhere(
      (type) => type.name == value,
      orElse: () => throw FormatException('Unsupported challenge type: $value'),
    );
  }
}

class Challenge {
  const Challenge({
    required this.id,
    required this.text,
    required this.type,
    this.title,
    this.imageAsset,
    this.safetyNotice,
    this.durationSeconds,
    this.guessAttempts,
    this.maxQuestions,
    this.minActionSeconds,
    this.specialMode,
    this.roleAssignmentMode,
    this.roles = const [],
    this.selectable = true,
  });

  final String id;
  final String text;
  final ChallengeType type;
  final String? title;
  final String? imageAsset;
  final String? safetyNotice;
  final int? durationSeconds;
  final int? guessAttempts;
  final int? maxQuestions;
  final int? minActionSeconds;
  final String? specialMode;
  final String? roleAssignmentMode;
  final List<String> roles;
  final bool selectable;

  /// The persisted selection order is the stable role assignment order.
  Map<String, String> rolesForPlayers(List<String> selectedPlayerUids) {
    if (specialMode != 'asymmetric_roles' ||
        roles.length != selectedPlayerUids.length ||
        roles.isEmpty) {
      return const {};
    }
    return Map.unmodifiable({
      for (var index = 0; index < roles.length; index++)
        selectedPlayerUids[index]: roles[index],
    });
  }

  String get displayTitle => title ?? 'Tu desafío';

  factory Challenge.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final text = json['text'];
    final type = json['type'];
    final title = json['title'];
    final roles = json['roles'];

    if (id is! String ||
        text is! String ||
        type is! String ||
        (title != null && title is! String) ||
        (json['selectable'] != null && json['selectable'] is! bool) ||
        [
          'imageAsset',
          'safetyNotice',
          'specialMode',
          'roleAssignmentMode',
        ].any((key) => json[key] != null && json[key] is! String) ||
        [
          'durationSeconds',
          'guessAttempts',
          'maxQuestions',
          'minActionSeconds',
        ].any(
          (key) =>
              json[key] != null &&
              (json[key] is! int || (json[key] as int) <= 0),
        ) ||
        (roles != null &&
            (roles is! List ||
                roles.any((role) => role is! String || role.isEmpty)))) {
      throw const FormatException(
        'A challenge must contain string id, text, and type fields.',
      );
    }

    return Challenge(
      id: id,
      text: text,
      type: ChallengeType.fromJson(type),
      title: title as String?,
      imageAsset: json['imageAsset'] as String?,
      safetyNotice: json['safetyNotice'] as String?,
      durationSeconds: json['durationSeconds'] as int?,
      guessAttempts: json['guessAttempts'] as int?,
      maxQuestions: json['maxQuestions'] as int?,
      minActionSeconds: json['minActionSeconds'] as int?,
      specialMode: json['specialMode'] as String?,
      roleAssignmentMode: json['roleAssignmentMode'] as String?,
      roles: roles == null
          ? const []
          : List<String>.unmodifiable(roles as List),
      selectable: json['selectable'] as bool? ?? true,
    );
  }
}
