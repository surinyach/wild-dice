import 'package:flutter/material.dart';

import '../../../../shared/widgets/jungle_background.dart';

/// Full-screen, subdued jungle layer for the active round.
class GameplayBackground extends StatelessWidget {
  const GameplayBackground({super.key});

  @override
  Widget build(BuildContext context) => const Stack(
    fit: StackFit.expand,
    children: [
      JungleBackground(),
      ColoredBox(color: Color(0x66061912)),
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x180D321B), Color(0x55101A13), Color(0x99101812)],
          ),
        ),
      ),
    ],
  );
}
