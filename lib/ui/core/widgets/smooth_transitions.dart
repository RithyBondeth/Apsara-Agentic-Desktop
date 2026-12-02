import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Crisp, zero-mud spatial switcher for top-level views (Chat, Browser, Projects, Plugins, Settings).
class ClaudeViewportSwitcher extends StatelessWidget {
  const ClaudeViewportSwitcher({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 125),
  });

  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: duration,
      reverseDuration: const Duration(milliseconds: 65),
      switchInCurve: ClaudeMotion.springOut,
      switchOutCurve: Curves.easeOut,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        fit: StackFit.expand,
        children: [
          ...previousChildren,
          ?currentChild,
        ],
      ),
      transitionBuilder: (child, animation) {
        final isIncoming = animation.status != AnimationStatus.reverse;
        final slide = Tween<Offset>(
          begin: isIncoming ? const Offset(0, 0.008) : Offset.zero,
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: animation, curve: ClaudeMotion.springOut));

        return FadeTransition(
          opacity: animation,
          child: SlideTransition(position: slide, child: child),
        );
      },
      child: child,
    );
  }
}

/// Snappy macOS segmented pill control with a real physically gliding background thumb
/// that slides smoothly between variable-width segments.
class SlidingPillSegmented<T> extends StatefulWidget {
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
  State<SlidingPillSegmented<T>> createState() => _SlidingPillSegmentedState<T>();
}

class _SlidingPillSegmentedState<T> extends State<SlidingPillSegmented<T>> {
  final _trackKey = GlobalKey();
  late List<GlobalKey> _itemKeys = _buildKeys(widget.items.length);
  double? _thumbLeft;
  double? _thumbWidth;
  bool _hasMeasured = false;

  static List<GlobalKey> _buildKeys(int count) => List<GlobalKey>.generate(count, (_) => GlobalKey());

  @override
  void initState() {
    super.initState();
    _scheduleMeasure();
  }

  @override
  void didUpdateWidget(SlidingPillSegmented<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.length != widget.items.length) {
      _itemKeys = _buildKeys(widget.items.length);
      _hasMeasured = false;
    }
    _scheduleMeasure();
  }

  void _scheduleMeasure() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final index = widget.items.indexOf(widget.selected).clamp(0, widget.items.length - 1);
      final trackBox = _trackKey.currentContext?.findRenderObject() as RenderBox?;
      final itemBox = _itemKeys[index].currentContext?.findRenderObject() as RenderBox?;
      if (trackBox == null || itemBox == null || !trackBox.hasSize || !itemBox.hasSize) return;

      final localOffset = itemBox.localToGlobal(Offset.zero, ancestor: trackBox);
      final nextLeft = localOffset.dx;
      final nextWidth = itemBox.size.width;
      if (_thumbLeft != nextLeft || _thumbWidth != nextWidth) {
        setState(() {
          _thumbLeft = nextLeft;
          _thumbWidth = nextWidth;
          _hasMeasured = true;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeIndex = widget.items.indexOf(widget.selected).clamp(0, widget.items.length - 1);
    final pad = widget.compact ? 2.5 : 3.0;
    final itemHeight = widget.compact ? 26.0 : 30.0;
    final thumbRadius = widget.compact ? 3.5 : 4.0;

    return Container(
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(
        color: t.subtle.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(widget.compact ? 5.0 : 6.0),
        border: Border.all(color: t.border),
      ),
      child: Stack(
        key: _trackKey,
        children: [
          if (_thumbLeft != null && _thumbWidth != null)
            AnimatedPositioned(
              duration: _hasMeasured ? ClaudeMotion.medium : Duration.zero,
              curve: ClaudeMotion.springOut,
              left: _thumbLeft!,
              top: 0,
              width: _thumbWidth!,
              height: itemHeight,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: t.bg000,
                  borderRadius: BorderRadius.circular(thumbRadius),
                  border: Border.all(color: t.borderStrong.withValues(alpha: 0.7)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.24 : 0.05),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    width: widget.compact ? 12 : 16,
                    height: 2,
                    margin: const EdgeInsets.only(bottom: 1),
                    color: t.accent,
                  ),
                ),
              ),
            ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < widget.items.length; i++)
                _SegmentButton(
                  key: _itemKeys[i],
                  label: widget.labelBuilder(widget.items[i]),
                  icon: widget.iconBuilder?.call(widget.items[i]),
                  active: i == activeIndex,
                  showFallbackBg: _thumbLeft == null && i == activeIndex,
                  height: itemHeight,
                  compact: widget.compact,
                  onTap: () => widget.onChanged(widget.items[i]),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatefulWidget {
  const _SegmentButton({
    super.key,
    required this.label,
    required this.active,
    required this.showFallbackBg,
    required this.height,
    required this.compact,
    required this.onTap,
    this.icon,
  });

  final String label;
  final IconData? icon;
  final bool active;
  final bool showFallbackBg;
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

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: ClaudeMotion.fast,
          curve: ClaudeMotion.springOut,
          height: widget.height,
          padding: EdgeInsets.symmetric(horizontal: widget.compact ? 9.5 : 12),
          decoration: BoxDecoration(
            color: widget.showFallbackBg
                ? t.bg000
                : (!widget.active && _hovered ? t.bg000.withValues(alpha: 0.32) : Colors.transparent),
            borderRadius: BorderRadius.circular(widget.compact ? 3.5 : 4.0),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.icon != null) ...[
                Icon(
                  widget.icon,
                  size: widget.compact ? 13 : 14,
                  color: widget.active ? t.accent : (_hovered ? t.inkSecondary : t.inkMuted),
                ),
                const SizedBox(width: 5),
              ],
              AnimatedDefaultTextStyle(
                duration: ClaudeMotion.fast,
                style: AppTheme.sansStyle(
                  size: widget.compact ? 11.8 : 12.5,
                  wght: widget.active ? 560 : 440,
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

/// Tactile surface card with crisp hover border highlight and instant press physics.
class HoverLiftCard extends StatefulWidget {
  const HoverLiftCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(18),
    this.borderRadius = 6,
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
            duration: ClaudeMotion.fast,
            curve: ClaudeMotion.springOut,
            transform: Matrix4.translationValues(0, (_hovered && interactive) ? -1.0 : 0, 0),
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
                if (_hovered && interactive)
                  BoxShadow(
                    color: t.accent.withValues(alpha: isDark ? 0.24 : 0.16),
                    blurRadius: 0,
                    offset: const Offset(2.5, 2.5),
                  )
                else
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.14 : 0.025),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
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
