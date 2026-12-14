import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

/// Shared motion for every collapsible in the app, so they all feel the same.
class CollapsibleMotion {
  const CollapsibleMotion._();

  static const Duration open = Duration(milliseconds: 340);
  static const Duration close = Duration(milliseconds: 260);

  /// Quick start, soft landing.
  static const Curve openCurve = Curves.easeOutCubic;

  /// Mirror image of [openCurve], so closing reacts the instant you tap
  /// instead of starting slowly.
  static final Curve closeCurve = Curves.easeOutCubic.flipped;
}

/// The animated body of a collapsible: height + fade, driven by [expanded].
///
/// Why this is smoother than a stock `ExpansionTile` body:
///
/// * **Warm-up frame.** When it opens for the first time the content is built,
///   laid out and painted once at zero height. The animation only starts on
///   the next frame, so heavy children (charts, tables) never compete with
///   the animation for frame time.
/// * **RepaintBoundary.** The content is rasterised once and the animation just
///   reveals that cached layer. Without this, every animation frame repaints
///   every chart in the card.
/// * **Content changes animate too.** If the children change size while open
///   (a spinner turning into a chart), the body glides to the new height.
/// * **One controller, no per-frame rebuilds.** The children subtree is passed
///   as a prebuilt `child`; only the clip and opacity change per frame.
class SmoothReveal extends StatefulWidget {
  const SmoothReveal({
    super.key,
    required this.expanded,
    required this.child,
    this.keepAlive = true,
    this.animateContentChanges = true,
    this.onOpening,
  });

  final bool expanded;

  /// Called after layout on every frame while the body is opening (and once
  /// when it finishes). Used to keep the growing body scrolled into view.
  final VoidCallback? onOpening;
  final Widget child;

  /// Keep the built content (and its cached raster) after closing, so the next
  /// open is instant. Set to false to free memory for very large bodies.
  final bool keepAlive;

  /// Animate height changes that happen while the body is open.
  final bool animateContentChanges;

  @override
  State<SmoothReveal> createState() => _SmoothRevealState();
}

class _SmoothRevealState extends State<SmoothReveal> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _size;
  late final CurvedAnimation _fade;

  /// Whether the content has ever been built (it is built lazily).
  late bool _built;

  @override
  void initState() {
    super.initState();
    _built = widget.expanded;
    _controller = AnimationController(
      vsync: this,
      duration: CollapsibleMotion.open,
      reverseDuration: CollapsibleMotion.close,
      value: widget.expanded ? 1 : 0,
    )
      ..addStatusListener(_onStatus)
      ..addListener(_onTick);

    _size = CurvedAnimation(
      parent: _controller,
      curve: CollapsibleMotion.openCurve,
      reverseCurve: CollapsibleMotion.closeCurve,
    );
    // Text fades in slightly after the space opens and leaves slightly before
    // it fully closes; this hides the clipped edge of the content.
    _fade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.2, 1.0, curve: Curves.easeOut),
      reverseCurve: const Interval(0.0, 0.8, curve: Curves.easeIn),
    );
  }

  @override
  void didUpdateWidget(SmoothReveal old) {
    super.didUpdateWidget(old);
    if (widget.expanded == old.expanded) return;

    if (widget.expanded) {
      _built = true; // build() runs right after this
      // Wait one frame so the content is built + painted before we animate.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.expanded) _controller.forward();
      });
    } else {
      _controller.reverse();
    }
  }

  void _notifyOpening() {
    // After this frame's layout, so the callback sees the current height.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onOpening?.call();
    });
  }

  void _onTick() {
    if (widget.onOpening != null && _controller.status == AnimationStatus.forward) {
      _notifyOpening();
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && widget.onOpening != null) {
      _notifyOpening();
    }
    if (status == AnimationStatus.dismissed && mounted) {
      // Fully closed: stop painting, and optionally drop the content.
      setState(() {
        if (!widget.keepAlive) _built = false;
      });
    }
  }

  @override
  void dispose() {
    _size.dispose();
    _fade.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_built) return const SizedBox(width: double.infinity);

    Widget content = RepaintBoundary(child: widget.child);
    if (widget.animateContentChanges) {
      content = AnimatedSize(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: content,
      );
    }

    Widget body = SizeTransition(
      sizeFactor: _size,
      axisAlignment: -1.0,
      child: FadeTransition(opacity: _fade, child: content),
    );

    // Closed but kept: no painting, no tickers, no semantics, state preserved.
    final active = widget.expanded || !_controller.isDismissed;
    body = Visibility(visible: active, maintainState: true, child: body);

    return SizedBox(width: double.infinity, child: body);
  }
}

/// A drop-in replacement for [ExpansionTile] with a much smoother body
/// animation (see [SmoothReveal]) and visible tap feedback.
///
/// It draws no card of its own: wrap it in whatever container the screen uses.
/// The header paints its ripple on its own transparent [Material], so the ink
/// stays visible even inside a decorated `Container` (with a stock
/// `ExpansionTile` the ripple is hidden behind the container's colour).
class SmoothCollapsible extends StatefulWidget {
  const SmoothCollapsible({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.leading,
    this.tilePadding = const EdgeInsets.symmetric(horizontal: 16),
    this.childrenPadding = EdgeInsets.zero,
    this.initiallyExpanded = false,
    this.onExpansionChanged,
    this.expandedCrossAxisAlignment,
    this.iconColor,
    this.collapsedIconColor,
    this.backgroundColor,
    this.collapsedBackgroundColor,
    this.borderRadius,
    this.keepAlive = true,
    this.haptics = true,
    this.scrollIntoView = true,
  });

  final Widget title;
  final Widget? subtitle;
  final Widget? leading;
  final List<Widget> children;

  final EdgeInsetsGeometry tilePadding;
  final EdgeInsetsGeometry childrenPadding;
  final bool initiallyExpanded;
  final ValueChanged<bool>? onExpansionChanged;

  /// Defaults to centred, like [ExpansionTile].
  final CrossAxisAlignment? expandedCrossAxisAlignment;

  final Color? iconColor;
  final Color? collapsedIconColor;

  /// Optional tint behind the whole tile; cross-fades between the two states.
  final Color? backgroundColor;
  final Color? collapsedBackgroundColor;

  /// Clips the ripple. Only needed when the surrounding card does not clip.
  final BorderRadius? borderRadius;

  /// See [SmoothReveal.keepAlive].
  final bool keepAlive;

  /// Light tick on toggle.
  final bool haptics;

  /// When opening, scroll the enclosing list so the whole body is visible,
  /// following the animation frame by frame. If the tile is taller than the
  /// screen it stops once the header reaches the top.
  final bool scrollIntoView;

  @override
  State<SmoothCollapsible> createState() => _SmoothCollapsibleState();
}

class _SmoothCollapsibleState extends State<SmoothCollapsible> {
  late bool _open = widget.initiallyExpanded;

  void _toggle() {
    if (widget.haptics) HapticFeedback.selectionClick();
    setState(() => _open = !_open);
    widget.onExpansionChanged?.call(_open);
  }

  /// Nudges the enclosing scrollable forward just enough to keep the tile's
  /// bottom edge on screen while it grows. Never scrolls backwards.
  void _keepInView() {
    if (!mounted || !_open) return;
    final scrollable = Scrollable.maybeOf(context);
    final box = context.findRenderObject();
    if (scrollable == null || box is! RenderBox || !box.attached) return;
    final viewport = RenderAbstractViewport.maybeOf(box);
    if (viewport == null) return;

    final position = scrollable.position;
    final bottomAligned = viewport.getOffsetToReveal(box, 1.0).offset;
    final topAligned = viewport.getOffsetToReveal(box, 0.0).offset;
    // Taller than the viewport? Settle with the header at the top instead.
    final target = (bottomAligned < topAligned ? bottomAligned : topAligned)
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    if (target > position.pixels + 0.5) position.jumpTo(target);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasSubtitle = widget.subtitle != null;

    final openColor = widget.iconColor ?? scheme.primary;
    final closedColor = widget.collapsedIconColor ?? scheme.onSurfaceVariant;

    final header = Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: _toggle,
        borderRadius: widget.borderRadius,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: hasSubtitle ? 72 : 56),
          child: Padding(
            padding: widget.tilePadding,
            child: Row(
              children: [
                if (widget.leading != null) ...[
                  widget.leading!,
                  const SizedBox(width: 16),
                ],
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DefaultTextStyle(
                        style: (theme.textTheme.bodyLarge ?? const TextStyle())
                            .copyWith(color: scheme.onSurface),
                        child: widget.title,
                      ),
                      if (hasSubtitle)
                        DefaultTextStyle(
                          style: (theme.textTheme.bodyMedium ?? const TextStyle())
                              .copyWith(color: scheme.onSurfaceVariant),
                          child: widget.subtitle!,
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // Same duration + curve family as the body, so they move as one.
                TweenAnimationBuilder<Color?>(
                  tween: ColorTween(end: _open ? openColor : closedColor),
                  duration: _open ? CollapsibleMotion.open : CollapsibleMotion.close,
                  curve: Curves.easeOut,
                  builder: (context, color, _) => AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: _open ? CollapsibleMotion.open : CollapsibleMotion.close,
                    curve: _open ? CollapsibleMotion.openCurve : CollapsibleMotion.closeCurve,
                    child: Icon(Icons.expand_more_rounded, color: color),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    Widget tile = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: _open,
          child: header,
        ),
        SmoothReveal(
          expanded: _open,
          keepAlive: widget.keepAlive,
          onOpening: widget.scrollIntoView ? _keepInView : null,
          child: Padding(
            padding: widget.childrenPadding,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: widget.expandedCrossAxisAlignment ?? CrossAxisAlignment.center,
              children: widget.children,
            ),
          ),
        ),
      ],
    );

    if (widget.backgroundColor != null || widget.collapsedBackgroundColor != null) {
      tile = AnimatedContainer(
        duration: _open ? CollapsibleMotion.open : CollapsibleMotion.close,
        curve: Curves.easeOut,
        color: _open ? widget.backgroundColor : widget.collapsedBackgroundColor,
        child: tile,
      );
    }
    return tile;
  }
}
