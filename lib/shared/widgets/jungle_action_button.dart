import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class JungleButtonPalette {
  const JungleButtonPalette._();

  static const greenGradient = [
    Color(0xFF5C8F2B),
    Color(0xFF3D6C1D),
    Color(0xFF294C16),
  ];
  static const greenBorder = Color(0xFFA7D943);
  static const greenGlow = Color(0x669DDB2F);
  static const roundGradient = [
    Color(0xFF28583A),
    Color(0xFF1A432B),
    Color(0xFF102E1D),
  ];
  static const roundBorder = Color(0xFF477354);
  static const goldGradient = [
    Color(0xFFAE831C),
    Color(0xFF88620F),
    Color(0xFF5F4309),
  ];
  static const goldBorder = Color(0xFFD2A42B);
  static const goldGlow = Color(0x668D6815);
}

class JungleActionButton extends StatelessWidget {
  const JungleActionButton({
    required this.label,
    required this.width,
    required this.height,
    required this.onPressed,
    this.loading = false,
    this.semanticsLabel,
    this.borderColor = JungleButtonPalette.goldBorder,
    this.gradientColors = JungleButtonPalette.goldGradient,
    this.glowColor = JungleButtonPalette.goldGlow,
    this.fontSize = 25,
    this.highlightOpacity = 0.2,
    this.content,
    super.key,
  });

  final String label;
  final double width;
  final double height;
  final VoidCallback? onPressed;
  final bool loading;
  final String? semanticsLabel;
  final Color borderColor;
  final List<Color> gradientColors;
  final Color glowColor;
  final double fontSize;
  final double highlightOpacity;
  final Widget? content;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: semanticsLabel ?? label,
      child: SizedBox(
        width: width,
        height: height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor, width: 3),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: gradientColors,
              stops: const [0, 0.5, 1],
            ),
            boxShadow: [
              const BoxShadow(
                color: Color(0x99061109),
                blurRadius: 14,
                offset: Offset(0, 7),
              ),
              BoxShadow(color: glowColor, blurRadius: 14),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(15),
              onTap: onPressed,
              child: Stack(
                children: [
                  Positioned(
                    left: 10,
                    right: 10,
                    top: 6,
                    height: 3,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: highlightOpacity),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  Center(
                    child: loading
                        ? const SizedBox.square(
                            dimension: 24,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          )
                        : content ??
                              Text(
                                label,
                                style: GoogleFonts.baloo2(
                                  color: Colors.white,
                                  fontSize: fontSize,
                                  height: 1,
                                  fontWeight: FontWeight.w800,
                                  shadows: const [
                                    Shadow(
                                      color: Colors.black45,
                                      offset: Offset(0, 2),
                                    ),
                                  ],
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
  }
}
