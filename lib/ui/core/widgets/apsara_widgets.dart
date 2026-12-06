import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

export 'apsara_mascot.dart';

bool _inWidgetTestBinding() {
  if (Platform.environment.containsKey('FLUTTER_TEST')) return true;
  return WidgetsBinding.instance.runtimeType.toString().contains('Test');
}

class _TrailPoint {
  _TrailPoint(this.position, this.energy);
  Offset position;
  double energy;
}

/// High-craft full-canvas ASCII & Bayer-dithered pixel topography backdrop
/// with adaptive frame-rate ambient flow and an interactive cursor ripple & code wake.
///
/// The animated backdrop is isolated in its own [RepaintBoundary] behind [child]
/// so foreground controls (Composer, TextField, chips) never repaint on backdrop ticks.
class InteractivePixelAsciiCanvas extends StatefulWidget {
  const InteractivePixelAsciiCanvas({super.key, required this.child});

  final Widget child;

  @override
  State<InteractivePixelAsciiCanvas> createState() => _InteractivePixelAsciiCanvasState();
}

class _InteractivePixelAsciiCanvasState extends State<InteractivePixelAsciiCanvas>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<int> _paintTick = ValueNotifier<int>(0);
  final List<_TrailPoint> _trail = [];
  Ticker? _ticker;
  Offset? _targetPointer;
  Offset? _smoothPointer;
  double _pointerPresence = 0;
  Duration _lastElapsed = Duration.zero;
  double _timeSeconds = 0;
  double _idlePaintAccum = 0;

  @override
  void initState() {
    super.initState();
    if (!_inWidgetTestBinding()) {
      _ticker = createTicker(_onTick);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled = !MediaQuery.disableAnimationsOf(context) && TickerMode.valuesOf(context).enabled;
    if (_ticker != null) {
      if (enabled && !_ticker!.isActive) {
        _lastElapsed = Duration.zero;
        _ticker!.start();
      } else if (!enabled && _ticker!.isActive) {
        _ticker!.stop();
      }
    }
  }

  void _onTick(Duration elapsed) {
    final dt = _lastElapsed == Duration.zero
        ? 0.016
        : ((elapsed - _lastElapsed).inMicroseconds / 1e6).clamp(0.001, 0.05);
    _lastElapsed = elapsed;
    _timeSeconds += dt;

    // Silky exponential pointer smoothing & presence fade
    final follow = 1.0 - math.exp(-dt * 18.0);
    if (_targetPointer != null) {
      _smoothPointer = _smoothPointer == null
          ? _targetPointer
          : Offset.lerp(_smoothPointer, _targetPointer, follow);
      _pointerPresence = (_pointerPresence + dt * 5.0).clamp(0.0, 1.0);
    } else {
      _pointerPresence = (_pointerPresence - dt * 2.4).clamp(0.0, 1.0);
      if (_pointerPresence <= 0.005) {
        _smoothPointer = null;
      }
    }

    // Smooth exponential wake decay
    final trailDecay = math.exp(-dt * 2.1);
    for (var i = _trail.length - 1; i >= 0; i--) {
      _trail[i].energy *= trailDecay;
      if (_trail[i].energy <= 0.015) {
        _trail.removeAt(i);
      }
    }

    // Adaptive refresh: full vsync (60/120fps) during pointer interaction/wake,
    // calm 24fps during idle ambient drift to minimize desktop CPU/GPU overhead.
    final interactiveActive = _pointerPresence > 0.01 || _trail.isNotEmpty;
    if (interactiveActive) {
      _idlePaintAccum = 0;
      _paintTick.value++;
    } else {
      _idlePaintAccum += dt;
      if (_idlePaintAccum >= 0.042) {
        _idlePaintAccum = 0;
        _paintTick.value++;
      }
    }
  }

  void _onPointerUpdate(Offset localPos) {
    if (MediaQuery.disableAnimationsOf(context)) return;
    _targetPointer = localPos;
    _smoothPointer ??= localPos;
    if (_trail.isEmpty || (_trail.last.position - localPos).distance >= 10) {
      _trail.add(_TrailPoint(localPos, 1.0));
      if (_trail.length > 18) {
        _trail.removeAt(0);
      }
    } else {
      _trail.last
        ..position = localPos
        ..energy = 1.0;
    }
    if (_ticker != null && !_ticker!.isActive) {
      _lastElapsed = Duration.zero;
      _ticker!.start();
    }
  }

  void _onPointerExit() {
    _targetPointer = null;
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _paintTick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerHover: (e) => _onPointerUpdate(e.localPosition),
      onPointerMove: (e) => _onPointerUpdate(e.localPosition),
      child: MouseRegion(
        onExit: (_) => _onPointerExit(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  isComplex: true,
                  willChange: true,
                  painter: _InteractivePixelAsciiPainter(
                    repaint: _paintTick,
                    pointerGetter: () => _smoothPointer,
                    presenceGetter: () => _pointerPresence,
                    trail: _trail,
                    timeGetter: () => _timeSeconds,
                    baseInkColor: isDark ? t.inkMuted : t.inkFaint,
                    goldColor: t.accent,
                    azureColor: t.thinkingAccent,
                    isDark: isDark,
                  ),
                ),
              ),
            ),
            widget.child,
          ],
        ),
      ),
    );
  }
}

class _InteractivePixelAsciiPainter extends CustomPainter {
  _InteractivePixelAsciiPainter({
    required super.repaint,
    required this.pointerGetter,
    required this.presenceGetter,
    required this.trail,
    required this.timeGetter,
    required this.baseInkColor,
    required this.goldColor,
    required this.azureColor,
    required this.isDark,
  });

  final Offset? Function() pointerGetter;
  final double Function() presenceGetter;
  final List<_TrailPoint> trail;
  final double Function() timeGetter;
  final Color baseInkColor;
  final Color goldColor;
  final Color azureColor;
  final bool isDark;

  final Paint _rectPaint = Paint();

  // Rich randomized programming / coding ASCII pools grouped by visual density
  static const _sparseCode = [
    '.', ':', ';', ',', '`', '~', '-', '_', '/', '\\', '|', '^',
  ];
  static const _midCode = [
    '=', '+', '<', '>', '(', ')', '[', ']', '{', '}', '?', '!', '*', '0', '1',
    'a', 'b', 'c', 'd', 'e', 'f', 'x', '/', '\\', ':', ';',
  ];
  static const _denseCode = [
    '@', '%', '#', '&', r'$', '!', '?', '{', '}', '[', ']', '<', '>', '=',
    '0', '1', '7', '9', 'A', 'F', 'X', '~', '^', '*', '/', '\\',
  ];
  static const _hoverCode = [
    '@', '%', '#', '&', r'$', '{', '}', '[', ']', '<', '>', '/', '\\', '=',
    '?', '!', '~', '^', ':', ';', '0', '1', 'a', 'f', 'x', '*', '+', '|',
  ];

  // Classic 4x4 Bayer ordered-dithering matrix normalized [0..15]
  static const _bayer4x4 = [
    [0, 8, 2, 10],
    [12, 4, 14, 6],
    [3, 11, 1, 9],
    [15, 7, 13, 5],
  ];

  static final Map<(String, int), TextPainter> _glyphCache = {};

  static TextPainter _painterFor(String glyph, Color color) {
    final key = (glyph, color.toARGB32());
    return _glyphCache.putIfAbsent(key, () {
      if (_glyphCache.length > 1400) _glyphCache.clear();
      return TextPainter(
        text: TextSpan(
          text: glyph,
          style: AppTheme.monoStyle(
            size: 9.0,
            wght: 500,
            color: color,
            height: 1.0,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    });
  }

  static int _cellHash(int col, int row) {
    var n = (col * 374761393) ^ (row * 668265263);
    n = (n ^ (n >> 13)) * 1274126177;
    return (n ^ (n >> 16)).abs();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    const cellW = 13.0;
    const cellH = 16.0;
    const hoverRadius = 150.0;
    const hoverRadiusSq = hoverRadius * hoverRadius;
    const trailRadius = 104.0;
    const trailRadiusSq = trailRadius * trailRadius;

    final pointer = pointerGetter();
    final presence = presenceGetter();
    final hasPointer = pointer != null && presence > 0.01;
    final hasTrail = trail.isNotEmpty;
    final t = timeGetter();
    final slowPhase = t * 0.26;
    final shimmerStep = (t * 2.4).floor();

    final cols = (size.width / cellW).ceil();
    final rows = (size.height / cellH).ceil();

    final invW = 1.0 / size.width;
    final invH = 1.0 / size.height;
    final centerX = size.width * 0.5;
    final centerY = size.height * 0.50;
    final invSanctuaryRx = 1.0 / math.min(size.width * 0.36, 375.0);
    final invSanctuaryRy = 1.0 / math.min(size.height * 0.25, 165.0);

    for (var r = 0; r < rows; r++) {
      final cy = r * cellH + cellH * 0.5;
      final ny = cy * invH;
      final sy = (cy - centerY) * invSanctuaryRy;
      final sySq = sy * sy;
      final horizonBias = ny * ny * 0.34 + (1.0 - ny) * 0.08;
      final nyW1 = ny * 2.5 + slowPhase;
      final nyW2 = -ny * 4.6 - slowPhase * 0.72;
      final nyW3 = ny * 7.0 + math.cos(ny * 3.3 + slowPhase * 0.5);
      final bayerRow = _bayer4x4[r & 3];

      for (var c = 0; c < cols; c++) {
        final cx = c * cellW + cellW * 0.5;
        final nx = cx * invW;

        // 1. Sculpted organic multi-wave topographic reveal field (0..1)
        final w1 = math.sin(nx * 5.0 + nyW1);
        final w2 = math.cos(nx * 3.0 + nyW2);
        final w3 = math.sin(nx * 4.6 + nyW3);
        final cornerBias = (nx - 0.5).abs() * 0.40;
        final rawField = (w1 * 0.32 + w2 * 0.28 + w3 * 0.20) * 0.5 + 0.40 + horizonBias + cornerBias;

        // 2. Smooth elliptical sanctuary around center greeting & composer
        final sx = (cx - centerX) * invSanctuaryRx;
        final sDistSq = sx * sx + sySq;
        final double smoothSanctuary;
        if (sDistSq <= 0.5184) {
          // 0.72^2
          smoothSanctuary = 0.0;
        } else if (sDistSq >= 1.7956) {
          // 1.34^2
          smoothSanctuary = 1.0;
        } else {
          final sanctuaryMask = ((math.sqrt(sDistSq) - 0.72) / 0.62).clamp(0.0, 1.0);
          smoothSanctuary = sanctuaryMask * sanctuaryMask * (3 - 2 * sanctuaryMask);
        }

        // 3. Silky cursor hover + smoothly decaying wake
        double hover = 0;
        if (hasPointer) {
          final dx = cx - pointer.dx;
          final dy = cy - pointer.dy;
          final d2 = dx * dx + dy * dy;
          if (d2 < hoverRadiusSq) {
            final u = 1.0 - math.sqrt(d2) / hoverRadius;
            hover = u * u * (3 - 2 * u) * presence;
          }
        }
        if (hasTrail) {
          for (var i = 0; i < trail.length; i++) {
            final pt = trail[i];
            final dx = cx - pt.position.dx;
            final dy = cy - pt.position.dy;
            final d2 = dx * dx + dy * dy;
            if (d2 < trailRadiusSq) {
              final u = 1.0 - math.sqrt(d2) / trailRadius;
              final e = u * u * (3 - 2 * u) * pt.energy * 0.72;
              if (e > hover) hover = e;
            }
          }
        }

        // Subtle Bayer 4x4 ordered dithering for high-craft pixel shading
        final bayer = (bayerRow[c & 3] / 16.0 - 0.5) * 0.14;
        final baseDensity = ((rawField + bayer) * smoothSanctuary).clamp(0.0, 1.0);
        final effectiveHover = hover * (0.28 + 0.72 * smoothSanctuary);

        if (baseDensity < 0.24 && effectiveHover < 0.06) continue;

        final hash = _cellHash(c, r);
        final isGoldAccent = (hash % 3) == 0 || rawField > 0.78;
        final isAzureAccent = (hash % 6) == 1;

        if (effectiveHover >= 0.10) {
          final h = effectiveHover.clamp(0.0, 1.0);
          final tint = isAzureAccent ? azureColor : goldColor;

          if (h > 0.28) {
            final tileRect = Rect.fromCenter(center: Offset(cx, cy), width: cellW - 2, height: cellH - 3);
            final fillEase = (h - 0.28) / 0.72;
            _rectPaint.color = tint.withValues(alpha: fillEase * fillEase * (isDark ? 0.19 : 0.13));
            canvas.drawRect(tileRect, _rectPaint);
          }

          // Gentle randomized code-symbol shimmer only near the core of the cursor
          final shift = (h > 0.65 && (hash % 4 == 0)) ? shimmerStep : 0;
          final glyph = _hoverCode[(hash + shift) % _hoverCode.length];
          final band = ((h * 8).round().clamp(1, 8)) / 8.0;
          final alpha = (isDark ? 0.14 + band * 0.66 : 0.12 + band * 0.58).clamp(0.0, 0.86);
          final tp = _painterFor(glyph, tint.withValues(alpha: alpha));
          tp.paint(
            canvas,
            Offset((cx - tp.width / 2).roundToDouble(), (cy - tp.height / 2).roundToDouble()),
          );
        } else {
          // Organic randomized programming symbols matched to wave density
          final norm = ((baseDensity - 0.24) / 0.76).clamp(0.0, 1.0);
          final String glyph;
          if (norm < 0.34) {
            glyph = _sparseCode[hash % _sparseCode.length];
          } else if (norm < 0.68) {
            glyph = _midCode[hash % _midCode.length];
          } else {
            glyph = _denseCode[hash % _denseCode.length];
          }

          if (norm > 0.84) {
            final crestEase = (norm - 0.84) / 0.16;
            _rectPaint.color = (isAzureAccent ? azureColor : goldColor)
                .withValues(alpha: crestEase * (isDark ? 0.09 : 0.075));
            canvas.drawRect(
              Rect.fromCenter(center: Offset(cx, cy), width: cellW - 2, height: cellH - 3),
              _rectPaint,
            );
          }

          final Color colorBase = isAzureAccent
              ? azureColor
              : isGoldAccent
                  ? goldColor
                  : baseInkColor;
          final band = ((norm * 8).round().clamp(1, 8)) / 8.0;
          final alpha = isDark
              ? (isGoldAccent || isAzureAccent ? 0.11 + band * 0.23 : 0.06 + band * 0.17)
              : (isGoldAccent || isAzureAccent ? 0.13 + band * 0.25 : 0.08 + band * 0.19);

          final tp = _painterFor(glyph, colorBase.withValues(alpha: alpha));
          tp.paint(
            canvas,
            Offset((cx - tp.width / 2).roundToDouble(), (cy - tp.height / 2).roundToDouble()),
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_InteractivePixelAsciiPainter oldDelegate) =>
      oldDelegate.goldColor != goldColor ||
      oldDelegate.azureColor != azureColor ||
      oldDelegate.baseInkColor != baseInkColor ||
      oldDelegate.isDark != isDark;
}

/// Crisp 3x3 stepped pixel-diamond status LED (`6x6` logical px) replacing generic round dots.
class PixelStatusLed extends StatelessWidget {
  const PixelStatusLed({
    super.key,
    required this.color,
    this.size = 6,
  });

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _PixelDiamondPainter(color: color)),
    );
  }
}

class _PixelDiamondPainter extends CustomPainter {
  const _PixelDiamondPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 3;
    final p = Paint()..color = color;
    // Stepped 3x3 pixel plus/diamond (top, middle row, bottom)
    canvas.drawRect(Rect.fromLTWH(u, 0, u, u), p);
    canvas.drawRect(Rect.fromLTWH(0, u, u * 3, u), p);
    canvas.drawRect(Rect.fromLTWH(u, u * 2, u, u), p);
  }

  @override
  bool shouldRepaint(_PixelDiamondPainter oldDelegate) => oldDelegate.color != color;
}

/// Minimalist architectural 1px pixel-stippled rule fading softly at both edges.
class PixelDiamondDivider extends StatelessWidget {
  const PixelDiamondDivider({
    super.key,
    this.margin = EdgeInsets.zero,
  });

  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: margin,
      child: SizedBox(
        height: 1,
        width: double.infinity,
        child: CustomPaint(
          painter: _PixelRulePainter(color: t.borderStrong.withValues(alpha: 0.75)),
        ),
      ),
    );
  }
}

class _PixelRulePainter extends CustomPainter {
  const _PixelRulePainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0) return;
    const dot = 2.0;
    const gap = 4.0;
    const step = dot + gap;
    final paint = Paint();
    for (double x = 0; x < size.width; x += step) {
      final norm = (x + dot * 0.5) / size.width;
      final edgeFade = (math.min(norm, 1.0 - norm) * 6.0).clamp(0.18, 1.0);
      paint.color = color.withValues(alpha: color.a * edgeFade);
      canvas.drawRect(Rect.fromLTWH(x, 0, math.min(dot, size.width - x), 1.0), paint);
    }
  }

  @override
  bool shouldRepaint(_PixelRulePainter oldDelegate) => oldDelegate.color != color;
}

/// High-craft tactile rectangular hardware toggle switch with a gliding pixel thumb.
class ApsaraSwitch extends StatefulWidget {
  const ApsaraSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  State<ApsaraSwitch> createState() => _ApsaraSwitchState();
}

class _ApsaraSwitchState extends State<ApsaraSwitch> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final enabled = widget.onChanged != null;
    final on = widget.value;

    final trackColor = on
        ? (enabled ? t.accent : t.accent.withValues(alpha: 0.45))
        : (_hovered && enabled ? t.subtleStrong.withValues(alpha: 0.85) : t.subtle);
    final borderColor = on
        ? t.accent
        : (_hovered && enabled ? t.borderFocus.withValues(alpha: 0.7) : t.borderStrong);
    final thumbColor = on ? t.accentInk : t.bg000;
    final gripColor = on
        ? t.accent.withValues(alpha: 0.65)
        : t.borderStrong.withValues(alpha: 0.85);

    return Semantics(
      toggled: on,
      enabled: enabled,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() {
          _hovered = false;
          _pressed = false;
        }),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
          onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
          onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
          onTap: enabled ? () => widget.onChanged!(!on) : null,
          child: AnimatedContainer(
            duration: ClaudeMotion.fast,
            curve: ClaudeMotion.springOut,
            width: 38,
            height: 20,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: trackColor,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: borderColor),
            ),
            child: Stack(
              children: [
                // Subtle micro-pixel state indicator inside track
                Positioned(
                  left: 5,
                  top: 5,
                  child: AnimatedOpacity(
                    duration: ClaudeMotion.fast,
                    opacity: on ? 0.8 : 0.0,
                    child: Container(width: 2, height: 4, color: t.accentInk),
                  ),
                ),
                Positioned(
                  right: 4.5,
                  top: 5.5,
                  child: AnimatedOpacity(
                    duration: ClaudeMotion.fast,
                    opacity: on ? 0.0 : 0.55,
                    child: Container(
                      width: 3,
                      height: 3,
                      decoration: BoxDecoration(
                        border: Border.all(color: t.inkMuted, width: 1),
                      ),
                    ),
                  ),
                ),
                AnimatedAlign(
                  duration: ClaudeMotion.medium,
                  curve: ClaudeMotion.springOut,
                  alignment: on ? Alignment.centerRight : Alignment.centerLeft,
                  child: AnimatedContainer(
                    duration: ClaudeMotion.micro,
                    width: _pressed ? 16 : 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: thumbColor,
                      borderRadius: BorderRadius.circular(2.5),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.14),
                          blurRadius: 2,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: Container(
                      width: 2,
                      height: 6,
                      color: gripColor,
                    ),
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

/// Clean row combining a label, optional subtitle, and [ApsaraSwitch].
class ApsaraSwitchRow extends StatelessWidget {
  const ApsaraSwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.dense = false,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: dense ? 6 : 9),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTheme.sansStyle(
                        size: dense ? 13 : 13.5,
                        wght: dense ? 490 : 510,
                        color: t.ink,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: AppTheme.sansStyle(size: 12, color: t.inkFaint),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ApsaraSwitch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }
}

/// Calm 3-pixel wave activity indicator shown beside active assistant phases.
class PixelActivityWave extends StatefulWidget {
  const PixelActivityWave({super.key, this.color});

  final Color? color;

  @override
  State<PixelActivityWave> createState() => _PixelActivityWaveState();
}

class _PixelActivityWaveState extends State<PixelActivityWave> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_inWidgetTestBinding() && !MediaQuery.disableAnimationsOf(context)) {
      if (!_controller.isAnimating) unawaited(_controller.repeat());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = widget.color ?? context.tokens.accent;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final phase = (_controller.value * math.pi * 2) - i * 0.85;
            final pulse = _controller.isAnimating ? (math.sin(phase) + 1) * 0.5 : (i == 1 ? 0.9 : 0.45);
            return Padding(
              padding: EdgeInsets.only(right: i < 2 ? 3 : 0),
              child: Transform.translate(
                offset: Offset(0, -pulse * 1.6),
                child: Container(
                  width: 3,
                  height: 3,
                  color: base.withValues(alpha: 0.32 + pulse * 0.68),
                ),
              ),
            );
          }),
        );
      },
    );
  }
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
                      ? t.subtle.withValues(alpha: 0.78)
                      : Colors.transparent,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                color: widget.active
                    ? t.accent.withValues(alpha: 0.42)
                    : (_hovered && enabled ? t.border : Colors.transparent),
              ),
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
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7.5),
            decoration: BoxDecoration(
              color: _hovered && enabled ? t.card : t.card.withValues(alpha: 0.78),
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                color: _hovered && enabled ? t.accent.withValues(alpha: 0.75) : t.borderStrong.withValues(alpha: 0.7),
              ),
              boxShadow: [
                if (_hovered && enabled)
                  BoxShadow(
                    color: t.accent.withValues(alpha: 0.18),
                    blurRadius: 0,
                    offset: const Offset(2, 2),
                  ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(widget.icon, size: 14.5, color: _hovered ? t.accent : t.inkMuted),
                const SizedBox(width: 7),
                Text(
                  widget.label,
                  style: AppTheme.sansStyle(
                    size: 12.8,
                    wght: 470,
                    color: _hovered ? t.ink : t.inkSecondary,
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
                  color: isDark ? const Color(0xFF1A2030) : const Color(0xFF141824),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: isError
                        ? t.danger.withValues(alpha: 0.55)
                        : t.accent.withValues(alpha: 0.45),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.24),
                      blurRadius: 0,
                      offset: const Offset(3, 3),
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
