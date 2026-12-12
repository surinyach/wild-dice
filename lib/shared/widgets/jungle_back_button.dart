import 'package:flutter/material.dart';

class JungleBackButton extends StatelessWidget {
  const JungleBackButton({
    super.key,
    required this.onPressed,
    this.tooltip = 'Volver',
  });
  final VoidCallback? onPressed;
  final String tooltip;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 46,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xE61D254A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xCC8BCB2A), width: 2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x61000000),
            blurRadius: 12,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const Key('game-lobby-back-button'),
          onTap: onPressed,
          borderRadius: BorderRadius.circular(12),
          child: Tooltip(
            message: tooltip,
            child: const Icon(
              Icons.arrow_back_rounded,
              color: Colors.white,
              size: 25,
            ),
          ),
        ),
      ),
    ),
  );
}
