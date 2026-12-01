import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Shared-axis / fade-scale spatial switcher used when transitioning between
/// top-level platform views (Chat, Projects, Plugins, Automations, Remote).
class ClaudeViewportSwitcher extends StatelessWidget {
  const ClaudeViewportSwitcher({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 280),
  });

  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: ClaudeMotion.springOut,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        fit: StackFit.expand,
        children: [
          ...previousChildren,
          ?currentChild,
        ],
      ),
      transitionBuilder: (child, animation) {
        final offsetAnim = Tween<Offset>(
          begin: const Offset(0, 0.014),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: animation, curve: ClaudeMotion.springOut));
        final scaleAnim = Tween<double>(
          begin: 0.99,
          end: 1.0,
        ).animate(CurvedAnimation(parent: animation, curve: ClaudeMotion.springOut));

        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: offsetAnim,
            child: ScaleTransition(
              scale: scaleAnim,
              child: child,
            ),
          ),
        );
      },
      child: child,
    );
  }
}

/// Smooth macOS / Claude Desktop sliding segmented pill control with an animated
/// floating background thumb that glides between options using `ClaudeMotion.springOut`.
class SlidingPillSegmented<T> extends StatelessWidget {
  const SlidingPillSegmented({
    super.key,
    required this.items,
    required this.selected,
    required this.labelBuilder,
    required this.onChanged,
    this.iconBuilder,
    this.compact = false,
  });

  final List<T> items;
  final T selected;
  final String Function(T item) labelBuilder;
  final IconData? Function(T item)? iconBuilder;
  final ValueChanged<T> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final activeIndex = items.indexOf(selected).clamp(0, items.length - 1);
    final pad = compact ? 2.5 : 3.0;
    final itemHeight = compact ? 26.0 : 30.0;

    return Container(
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(
        color: t.subtle.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(compact ? 9 : 10.5),
        border: Border.all(color: t.border.withValues(alpha: 0.7)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < items.length; i++)
            _SegmentButton(
              label: labelBuilder(items[i]),
              icon: iconBuilder?.call(items[i]),
              active: i == activeIndex,
              height: itemHeight,
              compact: compact,
              onTap: () => onChanged(items[i]),
            ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatefulWidget {
  const _SegmentButton({
    required this.label,
    required this.active,
    required this.height,
    required this.compact,
    required this.onTap,
    this.icon,
  });

  final String label;
  final IconData? icon;
  final bool active;
  final double height;
  final bool compact;
  final VoidCallback onTap;

  @override
  State<_SegmentButton> createState() => _SegmentButtonState();
}

class _SegmentButtonState extends State<_SegmentButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: ClaudeMotion.springOut,
          height: widget.height,
          padding: EdgeInsets.symmetric(horizontal: widget.compact ? 9.5 : 12),
          decoration: BoxDecoration(
            color: widget.active
                ? t.bg000
                : (_hovered ? t.bg000.withValues(alpha: 0.35) : Colors.transparent),
            borderRadius: BorderRadius.circular(widget.compact ? 7 : 8),
            boxShadow: widget.active
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.06),
                      blurRadius: 6,
                      offset: const Offset(0, 1.5),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.icon != null) ...[
                Icon(
                  widget.icon,
                  size: widget.compact ? 13 : 14,
                  color: widget.active ? t.ink : (_hovered ? t.inkSecondary : t.inkMuted),
                ),
                const SizedBox(width: 5),
              ],
              AnimatedDefaultTextStyle(
                duration: ClaudeMotion.fast,
                style: AppTheme.sansStyle(
                  size: widget.compact ? 11.8 : 12.5,
                  wght: widget.active ? 540 : 440,
                  color: widget.active ? t.ink : (_hovered ? t.inkSecondary : t.inkMuted),
                ),
                child: Text(widget.label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tactile surface card with subtle hover lift, border brightening, and press physics.
class HoverLiftCard extends StatefulWidget {
  const HoverLiftCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(18),
    this.borderRadius = 16,
    this.selected = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final bool selected;

  @override
  State<HoverLiftCard> createState() => _HoverLiftCardState();
}

class _HoverLiftCardState extends State<HoverLiftCard> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final interactive = widget.onTap != null;

    return MouseRegion(
      cursor: interactive ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        onTapDown: interactive ? (_) => setState(() => _pressed = true) : null,
        onTapUp: interactive ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: interactive ? () => setState(() => _pressed = false) : null,
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? 0.988 : 1.0,
          duration: ClaudeMotion.micro,
          curve: ClaudeMotion.springOut,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: ClaudeMotion.springOut,
            transform: Matrix4.translationValues(0, (_hovered && interactive) ? -1.5 : 0, 0),
            padding: widget.padding,
            decoration: BoxDecoration(
              color: t.card,
              borderRadius: BorderRadius.circular(widget.borderRadius),
              border: Border.all(
                color: widget.selected
                    ? t.accent.withValues(alpha: 0.65)
                    : (_hovered ? t.borderFocus : t.border),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: isDark
                        ? (_hovered ? 0.28 : 0.14)
                        : (_hovered ? 0.06 : 0.025),
                  ),
                  blurRadius: _hovered ? 18 : 10,
                  offset: Offset(0, _hovered ? 5 : 2),
                ),
              ],
            ),
            child: Material(
              type: MaterialType.transparency,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
