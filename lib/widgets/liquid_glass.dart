import 'dart:math' as math;
import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../theme/liquid_glass_theme.dart';

/// Ambient refracting caustic backdrop that sits behind the entire application.
/// Gives Liquid Glass surfaces real optical depth and light dispersion to refract.
class LiquidBackdrop extends StatefulWidget {
  const LiquidBackdrop({
    super.key,
    required this.child,
    this.animate = true,
  });

  final Widget child;
  final bool animate;

  @override
  State<LiquidBackdrop> createState() => _LiquidBackdropState();
}

class _LiquidBackdropState extends State<LiquidBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    );
    if (widget.animate) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant LiquidBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.animate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = LiquidGlassTokens.of(context);
    return ColoredBox(
      color: tokens.canvasBase,
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                return CustomPaint(
                  painter: _CausticBackdropPainter(
                    tokens: tokens,
                    phase: _controller.value * 2 * math.pi,
                  ),
                  size: Size.infinite,
                );
              },
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}

class _CausticBackdropPainter extends CustomPainter {
  _CausticBackdropPainter({required this.tokens, required this.phase});

  final LiquidGlassTokens tokens;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final isDark = tokens.isDark;
    final opacityScale = isDark ? 0.34 : 0.42;

    void drawOrb(Offset center, double radius, Color color, double alpha) {
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: alpha * opacityScale),
            color.withValues(alpha: alpha * opacityScale * 0.35),
            color.withValues(alpha: 0),
          ],
          stops: const [0.0, 0.52, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }

    final w = size.width;
    final h = size.height;

    // Three slowly drifting optical caustic pools
    drawOrb(
      Offset(
        w * (0.18 + 0.08 * math.cos(phase)),
        h * (0.14 + 0.05 * math.sin(phase)),
      ),
      math.max(w, h) * 0.56,
      tokens.causticPrimary,
      1.0,
    );
    drawOrb(
      Offset(
        w * (0.85 + 0.07 * math.sin(phase * 0.8 + 1.2)),
        h * (0.36 + 0.07 * math.cos(phase * 0.8)),
      ),
      math.max(w, h) * 0.50,
      tokens.causticSecondary,
      0.88,
    );
    drawOrb(
      Offset(
        w * (0.36 + 0.10 * math.sin(phase + 2.4)),
        h * (0.84 + 0.05 * math.cos(phase + 1.1)),
      ),
      math.max(w, h) * 0.52,
      tokens.causticTertiary,
      0.85,
    );
  }

  @override
  bool shouldRepaint(covariant _CausticBackdropPainter oldDelegate) {
    return oldDelegate.phase != phase || oldDelegate.tokens != tokens;
  }
}

/// Primary Liquid Glass optical container with frosted BackdropFilter,
/// directional Fresnel specular rim border, top inner lens sheen, and ambient shadow.
class LiquidGlassSurface extends StatelessWidget {
  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = 24,
    this.padding,
    this.margin,
    this.elevated = false,
    this.subtle = false,
    this.blurSigma,
    this.tintColor,
    this.borderWidth = 1.25,
    this.onTap,
    this.onLongPress,
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final bool elevated;
  final bool subtle;
  final double? blurSigma;
  final Color? tintColor;
  final double borderWidth;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final tokens = LiquidGlassTokens.of(context);
    final radius = BorderRadius.circular(borderRadius);
    final sigma = blurSigma ??
        (elevated ? tokens.blurSigmaHeavy : tokens.blurSigma);

    final baseFill = tintColor ??
        (elevated
            ? tokens.glassFillElevated
            : subtle
                ? tokens.glassFillSubtle
                : tokens.glassFill);

    Widget content = ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: CustomPaint(
          foregroundPainter: _SpecularRimPainter(
            borderRadius: borderRadius,
            borderWidth: borderWidth,
            topLeft: tokens.specularTopLeft,
            mid: tokens.specularMid,
            bottomRight: tokens.specularBottomRight,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              color: baseFill,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  tokens.innerHighlightTop,
                  baseFill,
                  baseFill.withValues(alpha: (baseFill.a * 0.82).clamp(0, 1)),
                ],
                stops: const [0.0, 0.28, 1.0],
              ),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: padding != null
                  ? Padding(padding: padding!, child: child)
                  : child,
            ),
          ),
        ),
      ),
    );

    if (onTap != null || onLongPress != null) {
      content = Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: radius,
          splashColor: tokens.accent.withValues(alpha: 0.14),
          highlightColor: tokens.specularTopLeft.withValues(alpha: 0.12),
          child: content,
        ),
      );
    }

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: tokens.ambientShadow,
            blurRadius: elevated ? 30 : 20,
            offset: Offset(0, elevated ? 12 : 7),
            spreadRadius: -4,
          ),
        ],
      ),
      child: content,
    );
  }
}

class _SpecularRimPainter extends CustomPainter {
  _SpecularRimPainter({
    required this.borderRadius,
    required this.borderWidth,
    required this.topLeft,
    required this.mid,
    required this.bottomRight,
  });

  final double borderRadius;
  final double borderWidth;
  final Color topLeft;
  final Color mid;
  final Color bottomRight;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(borderWidth / 2),
      Radius.circular(math.max(0, borderRadius - borderWidth / 2)),
    );

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = borderWidth
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [topLeft, mid, bottomRight],
        stops: const [0.0, 0.48, 1.0],
      ).createShader(rect);

    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _SpecularRimPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.borderWidth != borderWidth ||
        oldDelegate.topLeft != topLeft ||
        oldDelegate.mid != mid ||
        oldDelegate.bottomRight != bottomRight;
  }
}

/// Elastic pressable Liquid Glass pill button.
class LiquidGlassButton extends StatefulWidget {
  const LiquidGlassButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.primary = false,
    this.compact = false,
    this.color,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool primary;
  final bool compact;
  final Color? color;

  @override
  State<LiquidGlassButton> createState() => _LiquidGlassButtonState();
}

class _LiquidGlassButtonState extends State<LiquidGlassButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tokens = LiquidGlassTokens.of(context);
    final accent = widget.color ?? tokens.accent;
    final isEnabled = widget.onPressed != null;

    return GestureDetector(
      onTapDown: isEnabled ? (_) => setState(() => _pressed = true) : null,
      onTapUp: isEnabled ? (_) => setState(() => _pressed = false) : null,
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onPressed,
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: Opacity(
          opacity: isEnabled ? 1.0 : 0.48,
          child: widget.primary
              ? Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: widget.compact ? 14 : 20,
                    vertical: widget.compact ? 9 : 13,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        accent,
                        Color.lerp(accent, tokens.accentCyan, 0.35)!,
                      ],
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.42),
                      width: 1.1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.36),
                        blurRadius: 18,
                        offset: const Offset(0, 7),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (widget.icon != null) ...[
                        Icon(
                          widget.icon,
                          size: widget.compact ? 16 : 18,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 7),
                      ],
                      Text(
                        widget.label,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: widget.compact ? 13 : 14,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.1,
                        ),
                      ),
                    ],
                  ),
                )
              : LiquidGlassSurface(
                  borderRadius: 999,
                  elevated: true,
                  padding: EdgeInsets.symmetric(
                    horizontal: widget.compact ? 14 : 18,
                    vertical: widget.compact ? 8 : 12,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (widget.icon != null) ...[
                        Icon(
                          widget.icon,
                          size: widget.compact ? 16 : 18,
                          color: widget.color ?? tokens.textPrimary,
                        ),
                        const SizedBox(width: 7),
                      ],
                      Text(
                        widget.label,
                        style: TextStyle(
                          color: widget.color ?? tokens.textPrimary,
                          fontSize: widget.compact ? 13 : 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

/// Circular Liquid Glass icon button.
class LiquidGlassIconButton extends StatelessWidget {
  const LiquidGlassIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.size = 42,
    this.iconSize = 20,
    this.color,
    this.badgeCount = 0,
    this.accentFill = false,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double size;
  final double iconSize;
  final Color? color;
  final int badgeCount;
  final bool accentFill;

  @override
  Widget build(BuildContext context) {
    final tokens = LiquidGlassTokens.of(context);
    final btn = Stack(
      clipBehavior: Clip.none,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: LiquidGlassSurface(
            borderRadius: size / 2,
            elevated: true,
            tintColor: accentFill
                ? tokens.accent.withValues(alpha: tokens.isDark ? 0.75 : 0.90)
                : null,
            onTap: onPressed,
            child: Center(
              child: Icon(
                icon,
                size: iconSize,
                color: accentFill ? Colors.white : (color ?? tokens.textPrimary),
              ),
            ),
          ),
        ),
        if (badgeCount > 0)
          Positioned(
            right: -3,
            top: -3,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
              decoration: BoxDecoration(
                color: tokens.danger,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.75),
                  width: 1,
                ),
              ),
              child: Text(
                badgeCount > 99 ? '99+' : '$badgeCount',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );

    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: btn);
    }
    return btn;
  }
}

/// Signature iOS 26 floating Liquid Glass Pill Navigation Bar + detached circular FAB.
class LiquidGlassPillNavItem {
  const LiquidGlassPillNavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    this.badgeCount = 0,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final int badgeCount;
}

class LiquidGlassPillNavBar extends StatelessWidget {
  const LiquidGlassPillNavBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    this.onFabPressed,
    this.fabIcon = Icons.add_rounded,
    this.fabTooltip = 'New Download',
  });

  final List<LiquidGlassPillNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final VoidCallback? onFabPressed;
  final IconData fabIcon;
  final String fabTooltip;

  @override
  Widget build(BuildContext context) {
    final tokens = LiquidGlassTokens.of(context);
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(14, 0, 14, math.max(12, bottomPadding + 8)),
      child: Row(
        children: [
          Expanded(
            child: LiquidGlassSurface(
              borderRadius: 32,
              elevated: true,
              tintColor: tokens.glassPillFill,
              padding: const EdgeInsets.all(5),
              child: SizedBox(
                height: 54,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final itemWidth = constraints.maxWidth / items.length;
                    return Stack(
                      children: [
                        // Morphing liquid glass lens under the active tab
                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutCubic,
                          left: currentIndex * itemWidth,
                          top: 0,
                          bottom: 0,
                          width: itemWidth,
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(26),
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  tokens.accent.withValues(
                                    alpha: tokens.isDark ? 0.34 : 0.20,
                                  ),
                                  tokens.accentCyan.withValues(
                                    alpha: tokens.isDark ? 0.22 : 0.12,
                                  ),
                                ],
                              ),
                              border: Border.all(
                                color: tokens.specularTopLeft.withValues(
                                  alpha: tokens.isDark ? 0.38 : 0.85,
                                ),
                                width: 1,
                              ),
                            ),
                          ),
                        ),
                        Row(
                          children: List.generate(items.length, (i) {
                            final item = items[i];
                            final selected = i == currentIndex;
                            final fg = selected
                                ? tokens.accent
                                : tokens.textSecondary;
                            return Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => onTap(i),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        AnimatedScale(
                                          scale: selected ? 1.08 : 0.98,
                                          duration:
                                              const Duration(milliseconds: 220),
                                          child: Icon(
                                            selected
                                                ? item.activeIcon
                                                : item.icon,
                                            size: 21,
                                            color: fg,
                                          ),
                                        ),
                                        if (item.badgeCount > 0)
                                          Positioned(
                                            right: -8,
                                            top: -4,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 4.5,
                                                vertical: 1,
                                              ),
                                              decoration: BoxDecoration(
                                                color: tokens.accent,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                '${item.badgeCount}',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      item.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: selected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: fg,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          if (onFabPressed != null) ...[
            const SizedBox(width: 10),
            Tooltip(
              message: fabTooltip,
              child: GestureDetector(
                onTap: onFabPressed,
                child: Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [tokens.accent, tokens.accentCyan],
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.52),
                      width: 1.4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: tokens.accent.withValues(alpha: 0.42),
                        blurRadius: 22,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Icon(fabIcon, color: Colors.white, size: 28),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Fluid Liquid Glass segmented filter pill bar.
class LiquidSegmentedControl<T> extends StatelessWidget {
  const LiquidSegmentedControl({
    super.key,
    required this.values,
    required this.selected,
    required this.labelBuilder,
    required this.onChanged,
  });

  final List<T> values;
  final T selected;
  final String Function(T) labelBuilder;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = LiquidGlassTokens.of(context);
    return LiquidGlassSurface(
      borderRadius: 999,
      subtle: true,
      padding: const EdgeInsets.all(4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: values.map((val) {
            final isSelected = val == selected;
            return GestureDetector(
              onTap: () => onChanged(val),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: isSelected
                      ? (tokens.isDark
                          ? Colors.white.withValues(alpha: 0.20)
                          : Colors.white.withValues(alpha: 0.92))
                      : Colors.transparent,
                  border: isSelected
                      ? Border.all(
                          color: tokens.specularTopLeft.withValues(alpha: 0.6),
                          width: 1,
                        )
                      : null,
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: tokens.ambientShadow,
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Text(
                  labelBuilder(val),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected
                        ? tokens.textPrimary
                        : tokens.textSecondary,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

/// Multi-segment optical progress visualizer (signature 1DM+ parallel thread bar).
class LiquidSegmentProgressBar extends StatelessWidget {
  const LiquidSegmentProgressBar({
    super.key,
    required this.segmentFractions,
    required this.overallProgress,
    this.height = 8,
    this.color,
  });

  final List<double> segmentFractions;
  final double overallProgress;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tokens = LiquidGlassTokens.of(context);
    final activeColor = color ?? tokens.accent;

    if (segmentFractions.length <= 1) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(height / 2),
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: ColoredBox(
            color: tokens.divider,
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: overallProgress.clamp(0.0, 1.0),
              heightFactor: 1.0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [activeColor, tokens.accentCyan],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: height,
      width: double.infinity,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: List.generate(segmentFractions.length, (i) {
          final frac = segmentFractions[i].clamp(0.0, 1.0);
          final segColor = Color.lerp(
            activeColor,
            tokens.accentCyan,
            i / math.max(1, segmentFractions.length - 1),
          )!;
          return Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                right: i < segmentFractions.length - 1 ? 2.5 : 0,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(height / 2),
                child: ColoredBox(
                  color: tokens.divider,
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: frac,
                    heightFactor: 1.0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: segColor,
                        boxShadow: [
                          BoxShadow(
                            color: segColor.withValues(alpha: 0.45),
                            blurRadius: 4,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Small translucent status chip/pill.
class LiquidBadge extends StatelessWidget {
  const LiquidBadge({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final tokens = LiquidGlassTokens.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: color.withValues(alpha: tokens.isDark ? 0.22 : 0.14),
        border: Border.all(
          color: color.withValues(alpha: tokens.isDark ? 0.45 : 0.32),
          width: 0.9,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}

/// Shows a Liquid Glass modal bottom sheet with optical blur and specular handle.
Future<T?> showLiquidGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
}) {
  final tokens = LiquidGlassTokens.of(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: tokens.isDark ? 0.56 : 0.30),
    builder: (ctx) {
      final viewInsets = MediaQuery.viewInsetsOf(ctx).bottom;
      return Padding(
        padding: EdgeInsets.fromLTRB(10, 0, 10, 10 + viewInsets),
        child: LiquidGlassSurface(
          borderRadius: 30,
          elevated: true,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 4.5,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: tokens.textTertiary.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Flexible(child: builder(ctx)),
            ],
          ),
        ),
      );
    },
  );
}
