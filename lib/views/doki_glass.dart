import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

/// Shared Liquid Glass surface for Doki's Android interface.
///
/// Uses Prism's app-level LiquidGlassHost and respects the user's global
/// Liquid Glass setting. No additional host or BackdropFilter is created here.
class DokiGlassSurface extends StatelessWidget {
  const DokiGlassSurface({
    super.key,
    required this.child,
    this.radius = 20,
    this.padding = EdgeInsets.zero,
    this.onTap,
    this.selected = false,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final isDark = scheme.brightness == Brightness.dark;
    final borderRadius = BorderRadius.circular(radius);
    final glassEnabled = LiquidGlassScope.of(context);
    final borderColor = selected
        ? scheme.primary.withValues(alpha: 0.86)
        : isDark
            ? const Color(0x55FFFFFF)
            : const Color(0xA6FFFFFF);
    final shadow = BoxShadow(
      color: scheme.shadow.withValues(alpha: isDark ? 0.24 : 0.12),
      blurRadius: 18,
      offset: const Offset(0, 7),
    );

    final content = ClipRRect(
      borderRadius: borderRadius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: glassEnabled
              ? const Color(0x00000000)
              : isDark
                  ? const Color(0xE61B2938)
                  : const Color(0xF2FFFFFF),
          borderRadius: borderRadius,
          border: Border.all(
            color: borderColor,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Padding(padding: padding, child: child),
      ),
    );

    Widget surface = glassEnabled
        ? LiquidGlass(
            style: LiquidGlassStyle.regular(scheme),
            borderRadius: borderRadius,
            shadows: [shadow],
            child: content,
          )
        : DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: borderRadius,
              boxShadow: [shadow],
            ),
            child: content,
          );

    if (onTap != null) {
      surface = Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: surface,
        ),
      );
    }

    return surface;
  }
}
