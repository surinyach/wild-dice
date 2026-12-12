import 'package:challenge_app/features/game_lobby/presentation/widgets/roulette_jungle_decoration.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('artwork layers scale and stay anchored to roulette diameter', (
    tester,
  ) async {
    for (final diameter in [200.0, 400.0]) {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Center(
              child: SizedBox.square(
                dimension: diameter,
                child: RouletteJungleDecoration(
                  diameter: diameter,
                  child: SizedBox.square(
                    key: const Key('roulette-anchor'),
                    dimension: diameter,
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      final wheel = tester.getRect(find.byKey(const Key('roulette-anchor')));
      final toucan = tester.getRect(find.byKey(const Key('jungle-toucan')));
      final jaguar = tester.getRect(find.byKey(const Key('jungle-jaguar')));
      final backLeft = tester.getRect(
        find.byKey(const Key('foliage-back-left')),
      );
      final backRight = tester.getRect(
        find.byKey(const Key('foliage-back-right')),
      );
      final bottom = tester.getRect(find.byKey(const Key('foliage-bottom')));
      final frontLeft = tester.getRect(
        find.byKey(const Key('foliage-front-left')),
      );
      final frontRight = tester.getRect(
        find.byKey(const Key('foliage-front-right')),
      );

      expect(toucan.width, closeTo(diameter * 0.45, 0.1));
      expect(toucan.height, closeTo(diameter * 0.33, 0.1));
      expect(toucan.left - wheel.left, closeTo(-diameter * 0.22, 0.1));
      expect(toucan.top - wheel.top, closeTo(diameter * 0.279, 0.1));
      expect(jaguar.width, closeTo(diameter * 0.58, 0.1));
      expect(jaguar.height, closeTo(diameter * 0.58, 0.1));
      expect(jaguar.left - wheel.left, closeTo(diameter * 0.72, 0.1));
      expect(jaguar.top - wheel.top, closeTo(diameter * 0.091, 0.1));
      expect(backLeft.width, closeTo(diameter * 0.42, 0.1));
      expect(backRight.width, closeTo(diameter * 0.46, 0.1));
      expect(bottom.width, closeTo(diameter * 0.90, 0.1));
      expect(frontLeft.height, closeTo(diameter * 0.672, 0.1));
      expect(frontRight.width, closeTo(diameter * 0.40, 0.1));
    }
  });
}
