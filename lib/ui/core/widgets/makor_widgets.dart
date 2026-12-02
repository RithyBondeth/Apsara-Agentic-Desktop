import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// Claude's signature starburst emblem:
/// - Plays an organic bloom settle when mounted and gently rotates on hover.
/// - When [spinning] is true (thinking / streaming), performs Claude's rhythmic
///   stepped rotation + ray-breathing animation.
class ApsaraSparkIcon extends StatefulWidget {
  const ApsaraSparkIcon({
    super.key,
    this.size = 24,
    this.color,
    this.spinning = false,
    this.interactive = false,
  });

  final double size;
  final Color? color;
  final bool spinning;
  final bool interactive;

  @override
  State<ApsaraSparkIcon> createState() => _ApsaraSparkIconState();
}

class _ApsaraSparkIconState extends State<ApsaraSparkIcon> with TickerProviderStateMixin {
  late final AnimationController _spinController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  late final AnimationController _bloomController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    unawaited(_bloomController.forward());
    if (widget.spinning) {
      unawaited(_spinController.repeat());
    }
  }

  @override
  void didUpdateWidget(ApsaraSparkIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.spinning && !_spinController.isAnimating) {
      unawaited(_spinController.repeat());
    } else if (!widget.spinning && _spinController.isAnimating) {
      _spinController.stop();
      unawaited(_spinController.animateTo(0, duration: ClaudeMotion.medium, curve: ClaudeMotion.springOut));
    }
  }

  @override
  void dispose() {
    _spinController.dispose();
    _bloomController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.color ?? context.tokens.accent;
    final core = AnimatedBuilder(
      animation: Listenable.merge([_spinController, _bloomController]),
      builder: (context, _) {
        final bloom = ClaudeMotion.springOut.transform(_bloomController.value);
        final t = _spinController.value;
        // Fluid continuous rotation + subtle ray pulse when thinking
        final angle = widget.spinning ? (t * 2 * math.pi) : (_hovered ? math.pi / 7 : 0.0);
        final pulse = widget.spinning ? (0.90 + 0.10 * math.sin(t * 2 * math.pi)) : 1.0;

        return AnimatedRotation(
          turns: widget.spinning ? 0 : (_hovered ? 0.08 : 0),
          duration: ClaudeMotion.medium,
          curve: ClaudeMotion.springOut,
          child: Transform.scale(
            scale: bloom,
            child: SizedBox(
              width: widget.size,
              height: widget.size,
              child: CustomPaint(
                painter: _SparkPainter(
                  color: c,
                  rotation: widget.spinning ? angle : 0,
                  rayPulse: pulse,
                ),
              ),
            ),
          ),
        );
      },
    );

    if (!widget.interactive) return core;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: core,
    );
  }
}

class _SparkPainter extends CustomPainter {
  const _SparkPainter({
    required this.color,
    required this.rotation,
    required this.rayPulse,
  });

  final Color color;
  final double rotation;
  final double rayPulse;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outer = size.width * 0.46 * rayPulse;
    final inner = size.width * 0.12;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = size.width * 0.092;

    const rays = 12;
    for (var i = 0; i < rays; i++) {
      final angle = rotation + (i * 2 * math.pi / rays) - math.pi / 2;
      final variance = switch (i % 3) {
        0 => 1.0,
        1 => 0.76,
        _ => 0.88,
      };
      final r = outer * variance;
      final p1 = Offset(center.dx + math.cos(angle) * inner, center.dy + math.sin(angle) * inner);
      final p2 = Offset(center.dx + math.cos(angle) * r, center.dy + math.sin(angle) * r);
      canvas.drawLine(p1, p2, paint);
    }
    canvas.drawCircle(center, size.width * 0.115, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SparkPainter old) =>
      old.color != color || old.rotation != rotation || old.rayPulse != rayPulse;
}

/// Crisp GPU-composited fade + micro-glide entrance used on greetings, cards, and new turns.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = ClaudeMotion.entrance,
    this.offsetY = 5,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final double offsetY;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  late final Animation<double> _curved = CurvedAnimation(
    parent: _controller,
    curve: ClaudeMotion.springOut,
  );
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    if (widget.delay == Duration.zero) {
      unawaited(_controller.forward());
    } else {
      _delayTimer = Timer(widget.delay, () {
        if (mounted) unawaited(_controller.forward());
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _curved,
      child: AnimatedBuilder(
        animation: _curved,
        child: widget.child,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, (1 - _curved.value) * widget.offsetY),
          child: child,
        ),
      ),
    );
  }
}

/// Subtle hoverable + press-scaled icon button matching Claude Desktop's window chrome.
class ChromeIconButton extends StatefulWidget {
  const ChromeIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.size = 18,
    this.active = false,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double size;
  final bool active;

  @override
  State<ChromeIconButton> createState() => _ChromeIconButtonState();
}

class _ChromeIconButtonState extends State<ChromeIconButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final enabled = widget.onPressed != null;
    final button = MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTap: widget.onPressed,
        child: AnimatedScale(
          scale: _pressed ? 0.93 : 1.0,
          duration: const Duration(milliseconds: 90),
          curve: ClaudeMotion.springOut,
          child: AnimatedContainer(
            duration: ClaudeMotion.fast,
            curve: ClaudeMotion.smooth,
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: widget.active
                  ? t.subtle
                  : _hovered && enabled
                      ? t.subtle.withValues(alpha: 0.75)
                      : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            alignment: Alignment.center,
            child: Icon(
              widget.icon,
              size: widget.size,
              color: !enabled
                  ? t.inkFaint
                  : (_hovered || widget.active)
                      ? t.ink
                      : t.inkMuted,
            ),
          ),
        ),
      ),
    );
    if (widget.tooltip == null) return button;
    return Tooltip(message: widget.tooltip!, child: button);
  }
}

/// Soft pill chip used for prompt suggestions below the home composer, with tactile lift & press.
class SuggestionChipPill extends StatefulWidget {
  const SuggestionChipPill({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  State<SuggestionChipPill> createState() => _SuggestionChipPillState();
}

class _SuggestionChipPillState extends State<SuggestionChipPill> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final enabled = widget.onTap != null;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? 0.96 : (_hovered && enabled ? 1.015 : 1.0),
          duration: ClaudeMotion.fast,
          curve: ClaudeMotion.springOut,
          child: AnimatedContainer(
            duration: ClaudeMotion.fast,
            curve: ClaudeMotion.smooth,
            padding: const EdgeInsets.symmetric(horizontal: 13.5, vertical: 8),
            decoration: BoxDecoration(
              color: _hovered && enabled ? t.card : t.card.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: _hovered && enabled ? t.borderStrong : t.border),
              boxShadow: [
                if (_hovered && enabled)
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(widget.icon, size: 15, color: _hovered ? t.ink : t.inkMuted),
                const SizedBox(width: 7),
                Text(
                  widget.label,
                  style: AppTheme.sansStyle(
                    size: 13,
                    wght: 450,
                    color: _hovered ? t.ink : t.inkMuted,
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

/// Circular monogram badge synchronized with the user's Profile initials and swatch color.
class UserAvatarBadge extends StatelessWidget {
  const UserAvatarBadge({
    super.key,
    required this.initials,
    required this.backgroundColor,
    this.size = 28,
  });

  final String initials;
  final Color backgroundColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: ClaudeMotion.fast,
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: AppTheme.sansStyle(
          size: size * 0.43,
          wght: 620,
          color: const Color(0xFFFAF9F5),
          height: 1.0,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

/// Reusable animated Copy button that morphs to a checkmark for 1.6s when clicked.
class CopyIconButton extends StatefulWidget {
  const CopyIconButton({
    super.key,
    required this.textToCopy,
    this.label,
    this.size = 15,
  });

  final String textToCopy;
  final String? label;
  final double size;

  @override
  State<CopyIconButton> createState() => _CopyIconButtonState();
}

class _CopyIconButtonState extends State<CopyIconButton> {
  bool _copied = false;
  bool _hovered = false;
  Timer? _timer;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.textToCopy));
    if (!mounted) return;
    setState(() => _copied = true);
    ApsaraToast.show(context, 'Copied to clipboard', icon: Icons.check_rounded);
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final fg = _copied
        ? t.success
        : _hovered
            ? t.ink
            : t.inkMuted;

    return Tooltip(
      message: _copied ? 'Copied' : 'Copy',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: _copy,
          child: AnimatedContainer(
            duration: ClaudeMotion.fast,
            padding: EdgeInsets.symmetric(horizontal: widget.label != null ? 8 : 6, vertical: 5),
            decoration: BoxDecoration(
              color: _hovered ? t.subtle.withValues(alpha: 0.7) : Colors.transparent,
              borderRadius: BorderRadius.circular(7),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedSwitcher(
                  duration: ClaudeMotion.fast,
                  transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
                  child: Icon(
                    _copied ? Icons.check_rounded : Icons.content_copy_rounded,
                    key: ValueKey(_copied),
                    size: widget.size,
                    color: fg,
                  ),
                ),
                if (widget.label != null) ...[
                  const SizedBox(width: 5),
                  Text(
                    _copied ? 'Copied' : widget.label!,
                    style: AppTheme.sansStyle(size: 11.5, wght: 480, color: fg),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Native macOS draggable titlebar region for seamless full-bleed windows.
/// Dragging moves the window; double-clicking zooms/restores it.
class WindowDragArea extends StatelessWidget {
  const WindowDragArea({super.key, required this.child});

  final Widget child;

  static const _channel = MethodChannel('dev.apsara/window');

  static bool get _enabled {
    if (!Platform.isMacOS) return false;
    return !Platform.environment.containsKey('FLUTTER_TEST');
  }

  void _startDrag() {
    if (!_enabled) return;
    unawaited(_channel.invokeMethod<void>('startDrag').catchError((_) {}));
  }

  void _toggleZoom() {
    if (!_enabled) return;
    unawaited(_channel.invokeMethod<void>('toggleZoom').catchError((_) {}));
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onPanStart: (_) => _startDrag(),
            onDoubleTap: _toggleZoom,
          ),
        ),
        child,
      ],
    );
  }
}

/// Calm, non-blocking floating editorial toast notification.
abstract final class ApsaraToast {
  static OverlayEntry? _activeEntry;
  static Timer? _dismissTimer;

  static void show(
    BuildContext context,
    String message, {
    IconData icon = Icons.check_circle_outline_rounded,
    bool isError = false,
    Duration duration = const Duration(milliseconds: 2200),
  }) {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;

    _dismissTimer?.cancel();
    _activeEntry?.remove();
    _activeEntry = null;

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) => _FloatingToastOverlay(
        message: message,
        icon: icon,
        isError: isError,
      ),
    );
    _activeEntry = entry;
    overlay.insert(entry);

    _dismissTimer = Timer(duration, () {
      if (_activeEntry == entry) {
        entry.remove();
        _activeEntry = null;
      }
    });
  }
}

class _FloatingToastOverlay extends StatelessWidget {
  const _FloatingToastOverlay({
    required this.message,
    required this.icon,
    required this.isError,
  });

  final String message;
  final IconData icon;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Positioned(
      left: 0,
      right: 0,
      bottom: 24,
      child: IgnorePointer(
        child: Center(
          child: FadeSlideIn(
            duration: ClaudeMotion.fast,
            offsetY: 10,
            child: Material(
              color: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF33322E) : const Color(0xFF1F1E1C),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: isError
                        ? t.danger.withValues(alpha: 0.45)
                        : Colors.white.withValues(alpha: 0.1),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.22),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon,
                      size: 15,
                      color: isError ? t.danger : t.accent,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      message,
                      style: AppTheme.sansStyle(
                        size: 12.5,
                        wght: 500,
                        color: const Color(0xFFF5F4EF),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
