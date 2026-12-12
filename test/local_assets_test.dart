import 'dart:ui' as ui;

import 'package:challenge_app/core/assets/app_assets.dart';
import 'package:challenge_app/features/challenges/data/local_challenge_repository.dart';
import 'package:challenge_app/features/challenges/domain/challenge.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('custom challenge illustration is bundled and square', () async {
    final bytes = await rootBundle.load(AppAssets.customChallengeIllustration);
    final codec = await ui.instantiateImageCodec(bytes.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    expect(frame.image.width, greaterThan(0));
    expect(frame.image.width, frame.image.height);
    frame.image.dispose();
    codec.dispose();
  });

  test('all registered avatar assets can be loaded', () async {
    expect(AppAssets.avatars.keys, [
      'avatar_01',
      'avatar_02',
      'avatar_03',
      'avatar_04',
      'avatar_05',
      'avatar_06',
      'avatar_07',
      'avatar_08',
      'avatar_09',
      'avatar_10',
    ]);

    for (final assetPath in AppAssets.avatars.values) {
      final avatar = await rootBundle.load(assetPath);
      expect(avatar.lengthInBytes, greaterThan(0), reason: assetPath);
    }
  });

  test('roulette artwork layers decode with transparent padding', () async {
    for (final assetPath in AppAssets.rouletteArtwork) {
      final bytes = await rootBundle.load(assetPath);
      expect(bytes.lengthInBytes, greaterThan(0), reason: assetPath);
      final codec = await ui.instantiateImageCodec(bytes.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      expect(frame.image.width, greaterThan(0), reason: assetPath);
      expect(frame.image.height, greaterThan(0), reason: assetPath);
      if (assetPath == AppAssets.rouletteBase) {
        expect(frame.image.width, 1536, reason: assetPath);
        expect(frame.image.height, 1024, reason: assetPath);
      }
      final rgba = await frame.image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      expect(
        rgba!.getUint8(3),
        0,
        reason: '$assetPath needs transparent alpha',
      );
      if (assetPath == AppAssets.rouletteBase) {
        final lastRow = frame.image.height - 1;
        final lastColumn = frame.image.width - 1;
        for (final offset in [
          3,
          (lastColumn * 4) + 3,
          (lastRow * frame.image.width * 4) + 3,
          ((lastRow * frame.image.width + lastColumn) * 4) + 3,
        ]) {
          expect(
            rgba.getUint8(offset),
            0,
            reason: 'Transparent canvas corner: $assetPath',
          );
        }
        final centerAlphaOffset =
            ((frame.image.height ~/ 2) * frame.image.width +
                    frame.image.width ~/ 2) *
                4 +
            3;
        expect(
          rgba.getUint8(centerAlphaOffset),
          greaterThan(0),
          reason: assetPath,
        );
      }
      frame.image.dispose();
      codec.dispose();
    }
  });

  test('bundled challenges can be loaded and parsed', () async {
    final challenges = await LocalChallengeRepository().loadChallenges();

    final active = challenges
        .where((challenge) => challenge.selectable)
        .toList();
    expect(active, hasLength(24));
    expect(active.where((c) => c.type == ChallengeType.normal), hasLength(10));
    expect(active.where((c) => c.type == ChallengeType.wild), hasLength(10));
    expect(active.where((c) => c.type == ChallengeType.pvp), hasLength(4));
    expect(
      active.singleWhere((c) => c.title == 'EL IMITADOR').text,
      'Imita a un personaje conocido sin decir su nombre. ¡Tus compañeros tienen 3 intentos para adivinarlo!',
    );
    expect(
      active.singleWhere((c) => c.title == '¡PEZ!').text,
      'Gritad «¡PEZ!» por turnos, aumentando la intensidad en cada ronda sin llegar a niveles molestos o dañinos. Pierde el primero que se rinda.',
    );
    expect(challenges.map((c) => c.id).toSet(), hasLength(challenges.length));
    for (final challenge in active) {
      expect(challenge.imageAsset, isNotNull, reason: challenge.id);
      final bytes = await rootBundle.load(challenge.imageAsset!);
      final codec = await ui.instantiateImageCodec(bytes.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      expect(frame.image.width, greaterThan(0), reason: challenge.id);
      frame.image.dispose();
      codec.dispose();
    }
    expect(challenges.where((c) => !c.selectable), hasLength(3));
    final cold = active.singleWhere(
      (c) => c.roleAssignmentMode == 'cold_vs_heat',
    );
    expect(cold.rolesForPlayers(['a', 'b']), {'a': 'Frío', 'b': 'Calor'});
    expect(cold.rolesForPlayers(['b', 'a']), {'b': 'Frío', 'a': 'Calor'});
    expect(
      challenges.map((challenge) => challenge.type).toSet(),
      ChallengeType.values.toSet(),
    );
  });

  test('unknown challenge types are rejected', () {
    expect(
      () => Challenge.fromJson({
        'id': 'challenge_999',
        'text': 'Unsupported challenge',
        'type': 'unknown',
      }),
      throwsFormatException,
    );
  });
}
