import 'package:material_ui/material_ui.dart';

/// High-contrast keyboard focus ring color for dark surfaces (WCAG 1.4.11).
const Color kDarkFocusRingColor = Colors.white;

/// Stroke width for keyboard focus indicators.
const double kFocusRingWidth = 2.0;

/// High-contrast [BorderSide] applied to focused Material buttons and chips on
/// dark surfaces.
const BorderSide kDarkFocusBorderSide = BorderSide(
  color: kDarkFocusRingColor,
  width: kFocusRingWidth,
);

/// Resolves a high-contrast focus ring color (`>= 3.0:1`, WCAG 1.4.11) for the
/// current [ThemeData.brightness].
Color focusRingColorFor(BuildContext context) {
  final theme = Theme.of(context);
  return theme.brightness == Brightness.dark
      ? kDarkFocusRingColor
      : theme.colorScheme.primary;
}

/// Theme-wide [WidgetStateBorderSide] that paints [kDarkFocusBorderSide] only
/// when a chip has keyboard focus.
final BorderSide highContrastFocusChipSide = WidgetStateBorderSide.resolveWith(
  (states) =>
      states.contains(WidgetState.focused) ? kDarkFocusBorderSide : null,
);

/// Builds a [ButtonStyle] that paints a crisp high-contrast focus border only
/// when [WidgetState.focused] is active, without low-contrast focus wash or
/// animation lag.
ButtonStyle highContrastFocusButtonStyle({
  BorderSide? unfocusedSide,
  Color overlayBaseColor = Colors.white,
}) {
  return ButtonStyle(
    animationDuration: Duration.zero,
    side: WidgetStateProperty.resolveWith<BorderSide?>((states) {
      if (states.contains(WidgetState.focused)) {
        return kDarkFocusBorderSide;
      }
      return unfocusedSide;
    }),
    overlayColor: WidgetStateProperty.resolveWith<Color?>((states) {
      if (states.contains(WidgetState.pressed)) {
        return overlayBaseColor.withValues(alpha: 0.16);
      }
      if (states.contains(WidgetState.hovered)) {
        return overlayBaseColor.withValues(alpha: 0.08);
      }
      if (states.contains(WidgetState.focused)) {
        return Colors.transparent;
      }
      return null;
    }),
  );
}

/// Paints a zero-layout-shift high-contrast foreground focus border around
/// [child] whenever any focusable descendant holds focus.
class const FocusOutline({
  super.key,
  required final BorderRadius borderRadius,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<FocusOutline> createState() => _FocusOutlineState();
}

class _FocusOutlineState() extends State<FocusOutline> {
  bool _isFocused = false;

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onFocusChange: (focused) {
        if (_isFocused != focused) {
          setState(() => _isFocused = focused);
        }
      },
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: _isFocused
            ? BoxDecoration(
                borderRadius: widget.borderRadius,
                border: Border.all(
                  color: focusRingColorFor(context),
                  width: kFocusRingWidth,
                ),
              )
            : const BoxDecoration(),
        child: widget.child,
      ),
    );
  }
}
