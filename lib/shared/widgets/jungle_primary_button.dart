import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'jungle_action_button.dart';
import 'jungle_button_colors.dart';

/// Shared Wild Dice action button used by the main menu and active rounds.
class JunglePrimaryButton extends StatefulWidget {
  const JunglePrimaryButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.primary = true,
    this.destructive = false,
    this.leading,
    this.content,
    this.loading = false,
    this.width,
    this.maxWidth,
    this.height,
    this.semanticsLabel,
    this.textOnly = false,
    this.selected = false,
    this.dimmed = false,
    this.textColor = const Color(0xFFF7F4E8),
    this.horizontalContentPadding = 0,
    super.key,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool primary;
  final bool destructive;
  final Widget? leading;
  final Widget? content;
  final bool loading;
  final double? width;
  final double? maxWidth;
  final double? height;
  final String? semanticsLabel;
  final bool textOnly;
  final bool selected;
  final bool dimmed;
  final Color textColor;
  final double horizontalContentPadding;

  @override
  State<JunglePrimaryButton> createState() => _JunglePrimaryButtonState();
}

class _JunglePrimaryButtonState extends State<JunglePrimaryButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final palette = widget.destructive
        ? const _ButtonPalette(
            gradient: [Color(0xFFE64A3E), Color(0xFFC92520), Color(0xFF9E1715)],
            border: Color(0xFF76110F),
            shadowGlow: Color(0xFFE6150E),
          )
        : widget.primary
        ? const _ButtonPalette(
            gradient: JungleButtonColors.primaryGradient,
            border: JungleButtonColors.primaryBorder,
            shadowGlow: JungleButtonColors.primaryGlow,
          )
        : const _ButtonPalette(
            gradient: [Color(0xFFF2B129), Color(0xFFE08B13), Color(0xFFC36D08)],
            border: Color(0xFF8C5208),
            shadowGlow: Color(0xFFF2B129),
          );
    final screenSize = MediaQuery.sizeOf(context);
    final height =
        widget.height ??
        (screenSize.height < 650
            ? 62.0
            : screenSize.height < 700
            ? 80.0
            : 86.0);

    if (widget.primary && !widget.destructive) {
      return AnimatedOpacity(
        opacity: widget.dimmed ? 0.6 : 1,
        duration: const Duration(milliseconds: 200),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final available = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : screenSize.width;
            final width =
                widget.width ??
                math.min(available, widget.maxWidth ?? screenSize.width) * 0.9;
            return JungleActionButton(
              label: widget.label,
              semanticsLabel: widget.semanticsLabel,
              width: width,
              height: height,
              loading: widget.loading,
              onPressed: widget.loading ? null : widget.onPressed,
              borderColor: JungleButtonColors.primaryBorder,
              gradientColors: JungleButtonColors.mainMenuGradient,
              glowColor: JungleButtonColors.primaryGlow.withValues(
                alpha: widget.selected ? 0.8 : 0.18,
              ),
              content:
                  widget.content ??
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: widget.horizontalContentPadding,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.leading != null)
                            widget.leading!
                          else if (!widget.textOnly)
                            Icon(widget.icon, color: Colors.white, size: 23),
                          if (!widget.textOnly || widget.leading != null)
                            const SizedBox(width: 8),
                          Text(
                            widget.label,
                            style: GoogleFonts.baloo2(
                              color: Colors.white,
                              fontSize: 25,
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
                        ],
                      ),
                    ),
                  ),
            );
          },
        ),
      );
    }

    return Semantics(
      button: true,
      enabled: widget.onPressed != null && !widget.loading,
      label: widget.semanticsLabel ?? widget.label,
      child: AnimatedOpacity(
        opacity: widget.dimmed ? 0.6 : 1,
        duration: const Duration(milliseconds: 200),
        child: Listener(
          onPointerDown: widget.onPressed == null
              ? null
              : (_) => setState(() => _pressed = true),
          onPointerUp: (_) => setState(() => _pressed = false),
          onPointerCancel: (_) => setState(() => _pressed = false),
          child: AnimatedScale(
            scale: _pressed ? 0.96 : 1,
            duration: const Duration(milliseconds: 90),
            curve: Curves.easeOut,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final availableWidth = constraints.maxWidth.isFinite
                    ? constraints.maxWidth
                    : screenSize.width;
                final buttonWidth =
                    widget.width ??
                    math.min(
                          availableWidth,
                          widget.maxWidth ?? screenSize.width,
                        ) *
                        0.9;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.loading ? null : widget.onPressed,
                  child: SizedBox(
                    width: buttonWidth,
                    height: height,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          top: 8,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0x99061109),
                                  blurRadius: 14,
                                  offset: const Offset(0, 7),
                                ),
                                BoxShadow(
                                  color: palette.shadowGlow.withValues(
                                    alpha: widget.selected ? 0.8 : 0.18,
                                  ),
                                  blurRadius: 18,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: palette.border,
                                width: 3,
                              ),
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: palette.gradient,
                                stops: const [0, 0.5, 1],
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 10,
                          right: 10,
                          top: 6,
                          height: 3,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                        Center(
                          child: Transform.translate(
                            offset: const Offset(0, -1),
                            child: !widget.loading && widget.content != null
                                ? widget.content!
                                : Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal:
                                          widget.horizontalContentPadding,
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (widget.loading)
                                            const SizedBox.square(
                                              dimension: 22,
                                              child: CircularProgressIndicator(
                                                color: Color(0xFFF5EFD8),
                                                strokeWidth: 2.4,
                                              ),
                                            )
                                          else if (widget.leading != null)
                                            widget.leading!
                                          else if (!widget.textOnly)
                                            Stack(
                                              alignment: Alignment.center,
                                              children: [
                                                Transform.translate(
                                                  offset: const Offset(0, 2),
                                                  child: Icon(
                                                    widget.icon,
                                                    color: Colors.black
                                                        .withValues(
                                                          alpha: 0.22,
                                                        ),
                                                    size: 23,
                                                  ),
                                                ),
                                                Icon(
                                                  widget.icon,
                                                  color: const Color(
                                                    0xFFF5EFD8,
                                                  ),
                                                  size: 23,
                                                ),
                                              ],
                                            ),
                                          if (!widget.textOnly ||
                                              widget.loading)
                                            const SizedBox(width: 10),
                                          Text(
                                            widget.label,
                                            style: GoogleFonts.baloo2(
                                              fontSize: 25,
                                              height: 1,
                                              fontWeight: FontWeight.w800,
                                              color: widget.textColor,
                                              shadows: const [
                                                Shadow(
                                                  color: Colors.black45,
                                                  offset: Offset(0, 2),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _ButtonPalette {
  const _ButtonPalette({
    required this.gradient,
    required this.border,
    required this.shadowGlow,
  });
  final List<Color> gradient;
  final Color border;
  final Color shadowGlow;
}
