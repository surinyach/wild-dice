import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/challenge.dart';

class ChallengeTypePresentation {
  const ChallengeTypePresentation({
    required this.label,
    required this.accent,
    required this.icon,
  });

  final String label;
  final Color accent;
  final IconData icon;

  static ChallengeTypePresentation forType(ChallengeType type) =>
      switch (type) {
        ChallengeType.normal => const ChallengeTypePresentation(
          label: 'NORMAL',
          accent: Color(0xFF78C62C),
          icon: Icons.sports_esports_rounded,
        ),
        ChallengeType.wild => const ChallengeTypePresentation(
          label: 'SALVAJE',
          accent: Color(0xFFFFBA19),
          icon: Icons.local_fire_department_rounded,
        ),
        ChallengeType.pvp => const ChallengeTypePresentation(
          label: 'PVP',
          accent: Color(0xFFE6150E),
          icon: Icons.flash_on_rounded,
        ),
      };
}

/// Reusable, data-driven active-round challenge card.
class ChallengeCard extends StatelessWidget {
  const ChallengeCard({
    required this.challenge,
    this.participants = const {},
    super.key,
  });

  final Challenge challenge;

  /// Player IDs in selection order, mapped to their display names.
  final Map<String, String> participants;

  @override
  Widget build(BuildContext context) {
    final presentation = ChallengeTypePresentation.forType(challenge.type);
    final illustration = challenge.imageAsset;
    final roles = challenge.rolesForPlayers(participants.keys.toList());

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : 460.0;
        final availableHeight = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : 440.0;
        final maxWidth = math.min(460.0, availableWidth);
        final maxHeight = math.min(440.0, availableHeight);
        final compact = maxWidth < 340 || maxHeight < 390;

        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: maxWidth,
              maxHeight: maxHeight,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: maxWidth,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xF1264932), Color(0xF0142B20)],
                    ),
                    border: Border.all(color: presentation.accent, width: 1.5),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x70000000),
                        blurRadius: 22,
                        offset: Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Padding(
                        padding: compact
                            ? const EdgeInsets.fromLTRB(11, 21, 11, 11)
                            : const EdgeInsets.fromLTRB(14, 24, 14, 14),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AspectRatio(
                              aspectRatio: 1,
                              child: _ChallengeIllustration(
                                assetPath: illustration,
                                accent: presentation.accent,
                              ),
                            ),
                            SizedBox(height: compact ? 8 : 12),
                            Container(
                              key: const Key('challenge-description'),
                              width: double.infinity,
                              padding: compact
                                  ? const EdgeInsets.fromLTRB(12, 10, 12, 8)
                                  : const EdgeInsets.fromLTRB(16, 12, 16, 10),
                              decoration: BoxDecoration(
                                color: const Color(0xF20D2118),
                                borderRadius: BorderRadius.circular(17),
                                border: Border.all(
                                  color: presentation.accent.withValues(
                                    alpha: 0.3,
                                  ),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 32,
                                    height: 3,
                                    decoration: BoxDecoration(
                                      color: presentation.accent,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                  const SizedBox(height: 7),
                                  Text(
                                    challenge.displayTitle,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: compact ? 20 : 22,
                                      height: 1.08,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (challenge.type == ChallengeType.pvp)
                                        for (final entry
                                            in participants.entries)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 4,
                                            ),
                                            child: Text(
                                              roles[entry.key] == null
                                                  ? entry.value
                                                  : '${entry.value} — ${roles[entry.key]}',
                                              style: TextStyle(
                                                color: presentation.accent,
                                                fontSize: compact ? 13 : 14,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                      Text(
                                        challenge.text,
                                        style: TextStyle(
                                          color: const Color(0xFFE0E9E1),
                                          fontSize: compact ? 14 : 15,
                                          height: 1.38,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      if (challenge.safetyNotice != null) ...[
                                        const SizedBox(height: 8),
                                        Text(
                                          challenge.safetyNotice!,
                                          style: const TextStyle(
                                            color: Color(0xFFD1DCCF),
                                            fontSize: 12,
                                            height: 1.3,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        top: -13,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10291D),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: presentation.accent,
                                width: 1.4,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x55000000),
                                  blurRadius: 8,
                                  offset: Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  presentation.icon,
                                  color: presentation.accent,
                                  size: 14,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  presentation.label,
                                  style: TextStyle(
                                    color: presentation.accent,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ChallengeIllustration extends StatelessWidget {
  const _ChallengeIllustration({required this.assetPath, required this.accent});

  final String? assetPath;
  final Color accent;

  @override
  Widget build(BuildContext context) => ClipRRect(
    key: const Key('challenge-illustration'),
    borderRadius: BorderRadius.circular(18),
    child: ColoredBox(
      color: const Color(0xFF12291F),
      child: SizedBox.expand(
        child: assetPath == null
            ? _IllustrationFallback(accent: accent)
            : Image.asset(
                assetPath!,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) =>
                    _IllustrationFallback(accent: accent),
              ),
      ),
    ),
  );
}

class _IllustrationFallback extends StatelessWidget {
  const _IllustrationFallback({required this.accent});
  final Color accent;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF203E2C), Color(0xFF12291F)],
      ),
    ),
    child: Center(
      child: Icon(
        Icons.casino_rounded,
        size: 58,
        color: accent.withValues(alpha: 0.88),
      ),
    ),
  );
}
