import 'package:challenge_app/features/challenges/domain/challenge.dart';
import 'package:challenge_app/features/challenges/presentation/pages/custom_challenges_page.dart';
import 'package:challenge_app/services/game_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _CustomService implements CustomChallengeAccess {
  int saves = 0;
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
  }) async {
    saves++;
  }

  @override
  Future<void> deleteCustomChallenge(String gameId, String id) async {}
  @override
  Future<void> cleanupCustomChallenges(String gameId) async {}
}

void main() {
  testWidgets('fits a small phone with enlarged text and scrolling', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.3)),
          child: child!,
        ),
        home: CustomChallengesPage(
          gameId: 'small',
          hostUid: 'host',
          service: _CustomService(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('TUS DESAFÍOS'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  testWidgets('requires notice acceptance for every new challenge', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = _CustomService();
    await tester.pumpWidget(
      MaterialApp(
        home: CustomChallengesPage(
          gameId: 'room',
          hostUid: 'host',
          service: service,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('custom-title')), 'Título');
    await tester.enterText(
      find.byKey(const Key('custom-description')),
      'Un desafío',
    );
    await tester.pumpAndSettle();
    final add = find.text('AÑADIR DESAFÍO');
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Juega con responsabilidad'), findsOneWidget);
    expect(service.saves, 0);
    await tester.tap(find.text('ENTIENDO Y ACEPTO'));
    await tester.pumpAndSettle();
    expect(service.saves, 1);
    await tester.enterText(
      find.byKey(const Key('custom-title')),
      'Otro título',
    );
    await tester.enterText(
      find.byKey(const Key('custom-description')),
      'Otro desafío',
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Juega con responsabilidad'), findsOneWidget);
    await tester.tap(find.text('CANCELAR'));
    await tester.pumpAndSettle();
    expect(service.saves, 1);
    expect(tester.takeException(), isNull);
  });
}
