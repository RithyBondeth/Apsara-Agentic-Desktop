import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme/app_theme.dart';

/// Expressive states for the Apsara mascot sprite.
enum ApsaraMascotState {
  idle('idle'),
  thinking('thinking'),
  tools('tools'),
  verifying('verifying'),
  approval('approval'),
  success('success'),
  error('error');

  const ApsaraMascotState(this.fileStem);
  final String fileStem;
  String get assetPath => 'assets/brand/states/$fileStem.png';
}

bool _inWidgetTestBinding() {
  if (Platform.environment.containsKey('FLUTTER_TEST')) return true;
  return WidgetsBinding.instance.runtimeType.toString().contains('Test');
}

/// Precaches all 7 Apsara mascot state sprites so mode and phase transitions
/// (`idle` -> `thinking` -> `tools` -> `verifying` -> `success`) happen with
/// zero decode stutter.
class ApsaraMascotAssetCache {
  static bool _precached = false;

  static void warmUp(BuildContext context) {
    if (_precached || _inWidgetTestBinding()) return;
    _precached = true;
    for (final state in ApsaraMascotState.values) {
      unawaited(precacheImage(AssetImage(state.assetPath), context));
    }
    unawaited(precacheImage(const AssetImage('assets/brand/logo-mark.png'), context));
  }
}

/// A lightweight procedural sparkle / dust particle rendered around the mascot.
class _MascotParticle {
  _MascotParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.life,
    required this.maxLife,
    required this.size,
    required this.isGold,
    required this.isDiamond,
  });

  double x;
  double y;
  double vx;
  double vy;
  double life;
  double maxLife;
  double size;
  bool isGold;
  bool isDiamond;

  double get progress => (life / maxLife).clamp(0.0, 1.0);
}

/// High-craft, physics-driven Apsara mascot with silky 60/120fps animations:
/// - Critically-damped spring physics for hover lift, tap bounce, and state transitions
/// - Interactive 3D perspective cursor gaze/tilt parallax when hovered
/// - Dynamic levitation contact shadow beneath the lotus that reacts to float height
/// - State-matched celestial aura & procedural pixel-craft micro-particles:
///   - `idle`: serene figure-8 celestial levitation with soft golden dust motes
///   - `thinking`: contemplative float with orbiting azure/gold thought motes
///   - `tools`: crisp rhythmic two-beat working cadence with energetic hand sparks
///   - `verifying`: smooth inspection sweep with subtle golden-azure scan shimmer
///   - `approval`: respectful Sampeah breathing lift with expanding golden ripple rings
///   - `success`: celebratory double-hop with radial pixel starburst confetti
///   - `error`: crisp damped shake with brief crimson-amber pulse ring
class ApsaraMascot extends StatefulWidget {
  const ApsaraMascot({
    super.key,
    this.state = ApsaraMascotState.idle,
    this.height = 52,
    this.interactive = true,
    this.animate = true,
    this.allowRepeatInTest = false,
    this.showAura = true,
    this.onTap,
  });

  final ApsaraMascotState state;
  final double height;
  final bool interactive;
  final bool animate;
  final bool allowRepeatInTest;
  final bool showAura;
  final VoidCallback? onTap;

  @override
  State<ApsaraMascot> createState() => _ApsaraMascotState();
}

class _ApsaraMascotState extends State<ApsaraMascot> with SingleTickerProviderStateMixin {
  final ValueNotifier<int> _frameTick = ValueNotifier<int>(0);
  final math.Random _rng = math.Random(42);
  final List<_MascotParticle> _particles = [];

  Ticker? _ticker;
  Duration _lastElapsed = Duration.zero;
  double _time = 0;
  double _stateTime = 0;

  // Smooth spring-driven interactive state
  bool _hovered = false;
  double _hoverProgress = 0;
  Offset _targetLook = Offset.zero; // normalized [-1..1]
  Offset _smoothLook = Offset.zero;

  // Tap spring physics (vertical impulse + squash/stretch)
  double _tapOffset = 0;
  double _tapVelocity = 0;

  // Smoothly blended physical transforms
  double _dx = 0;
  double _dy = 0;
  double _rotZ = 0;
  double _scaleX = 1.0;
  double _scaleY = 1.0;
  double _auraIntensity = 0.35;
  double _scanPhase = 0;
  double _oneShotProgress = 0;
  double _ambientSpawnAccum = 0;
  bool _oneShotDone = false;

  static bool _isOneShot(ApsaraMascotState state) =>
      state == ApsaraMascotState.success || state == ApsaraMascotState.error;

  static double _oneShotDuration(ApsaraMascotState state) => switch (state) {
        ApsaraMascotState.success => 1.05,
        ApsaraMascotState.error => 0.58,
        _ => 1.0,
      };

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    ApsaraMascotAssetCache.warmUp(context);
    _syncTicker(restartState: false);
  }

  @override
  void didUpdateWidget(ApsaraMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      _stateTime = 0;
      _oneShotProgress = 0;
      _oneShotDone = false;
      if (widget.state == ApsaraMascotState.success) {
        _emitBurst(count: 10, celebratory: true);
      } else if (widget.state == ApsaraMascotState.tools) {
        _emitBurst(count: 4, celebratory: false);
      }
      _syncTicker(restartState: true);
    } else if (oldWidget.animate != widget.animate ||
        oldWidget.allowRepeatInTest != widget.allowRepeatInTest) {
      _syncTicker(restartState: false);
    }
  }

  bool get _animationsDisabled =>
      !widget.animate || MediaQuery.disableAnimationsOf(context);

  bool get _blockedInTest => _inWidgetTestBinding() && !widget.allowRepeatInTest;

  void _syncTicker({required bool restartState}) {
    if (_animationsDisabled || _blockedInTest) {
      _ticker?.stop();
      _dx = 0;
      _dy = 0;
      _rotZ = 0;
      _scaleX = 1.0;
      _scaleY = 1.0;
      _tapOffset = 0;
      _tapVelocity = 0;
      _particles.clear();
      if (_isOneShot(widget.state)) {
        _oneShotProgress = 1.0;
        _oneShotDone = true;
      }
      _frameTick.value++;
      return;
    }

    if (restartState) {
      _stateTime = 0;
      _oneShotProgress = 0;
      _oneShotDone = false;
    }

    if (_ticker != null && !_ticker!.isActive) {
      _lastElapsed = Duration.zero;
      _ticker!.start();
    }
  }

  void _ensureTickerRunning() {
    if (_animationsDisabled || _blockedInTest) return;
    if (_ticker != null && !_ticker!.isActive) {
      _lastElapsed = Duration.zero;
      _ticker!.start();
    }
  }

  void _onTap() {
    if (!_animationsDisabled && !_blockedInTest) {
      // Crisp upward spring impulse
      _tapVelocity = -135.0;
      _emitBurst(count: 7, celebratory: true);
      _ensureTickerRunning();
    }
    widget.onTap?.call();
  }

  void _onHoverMove(Offset localPos, Size boxSize) {
    if (!widget.interactive || boxSize.width <= 0 || boxSize.height <= 0) return;
    final nx = ((localPos.dx / boxSize.width) * 2.0 - 1.0).clamp(-1.0, 1.0);
    final ny = ((localPos.dy / boxSize.height) * 2.0 - 1.0).clamp(-1.0, 1.0);
    _targetLook = Offset(nx, ny);
    _ensureTickerRunning();
  }

  void _emitBurst({required int count, required bool celebratory}) {
    if (widget.height < 26) return;
    for (var i = 0; i < count; i++) {
      final angle = (i / count) * math.pi * 2 + (_rng.nextDouble() - 0.5) * 0.45;
      final speed = (celebratory ? 0.55 : 0.35) + _rng.nextDouble() * 0.45;
      _particles.add(_MascotParticle(
        x: (_rng.nextDouble() - 0.5) * 0.25,
        y: -0.05 + (_rng.nextDouble() - 0.5) * 0.25,
        vx: math.cos(angle) * speed,
        vy: math.sin(angle) * speed - (celebratory ? 0.45 : 0.15),
        life: 0,
        maxLife: 0.55 + _rng.nextDouble() * 0.40,
        size: 1.6 + _rng.nextDouble() * 1.4,
        isGold: i.isEven || celebratory,
        isDiamond: i % 3 != 0,
      ));
    }
    if (_particles.length > 24) {
      _particles.removeRange(0, _particles.length - 24);
    }
  }

  void _spawnAmbientParticle() {
    if (widget.height < 34 || _particles.length >= 14) return;
    switch (widget.state) {
      case ApsaraMascotState.idle:
        _particles.add(_MascotParticle(
          x: (_rng.nextDouble() - 0.5) * 0.72,
          y: 0.32 + _rng.nextDouble() * 0.12,
          vx: (_rng.nextDouble() - 0.5) * 0.08,
          vy: -0.18 - _rng.nextDouble() * 0.12,
          life: 0,
          maxLife: 1.8 + _rng.nextDouble() * 1.0,
          size: 1.3 + _rng.nextDouble() * 0.9,
          isGold: true,
          isDiamond: true,
        ));
      case ApsaraMascotState.thinking:
        final side = _rng.nextBool() ? 1.0 : -1.0;
        _particles.add(_MascotParticle(
          x: side * (0.28 + _rng.nextDouble() * 0.22),
          y: 0.05 + (_rng.nextDouble() - 0.5) * 0.25,
          vx: side * 0.06,
          vy: -0.26 - _rng.nextDouble() * 0.14,
          life: 0,
          maxLife: 1.35 + _rng.nextDouble() * 0.7,
          size: 1.4 + _rng.nextDouble() * 1.0,
          isGold: _rng.nextDouble() > 0.65,
          isDiamond: true,
        ));
      case ApsaraMascotState.tools:
        final angle = _rng.nextDouble() * math.pi * 2;
        _particles.add(_MascotParticle(
          x: math.cos(angle) * 0.24,
          y: math.sin(angle) * 0.18,
          vx: math.cos(angle) * 0.36,
          vy: math.sin(angle) * 0.28 - 0.18,
          life: 0,
          maxLife: 0.62 + _rng.nextDouble() * 0.35,
          size: 1.4 + _rng.nextDouble() * 1.1,
          isGold: _rng.nextBool(),
          isDiamond: _rng.nextBool(),
        ));
      case ApsaraMascotState.verifying:
      case ApsaraMascotState.approval:
      case ApsaraMascotState.success:
      case ApsaraMascotState.error:
        break;
    }
  }

  /// Smooth sine-bell pulse `0 -> 1 -> 0` over `[start, end]`.
  static double _bell(double t, double start, double end) {
    if (t <= start || t >= end) return 0;
    final u = (t - start) / (end - start);
    return math.sin(u * math.pi);
  }

  void _onTick(Duration elapsed) {
    final dt = _lastElapsed == Duration.zero
        ? 0.016
        : ((elapsed - _lastElapsed).inMicroseconds / 1e6).clamp(0.001, 0.05);
    _lastElapsed = elapsed;
    _time += dt;
    _stateTime += dt;

    // 1. Critically-damped spring for hover & cursor gaze
    final hoverTarget = _hovered ? 1.0 : 0.0;
    _hoverProgress += (hoverTarget - _hoverProgress) * (1.0 - math.exp(-dt * 12.0));
    final lookTarget = _hovered ? _targetLook : Offset.zero;
    final lookSmooth = 1.0 - math.exp(-dt * 11.0);
    _smoothLook = Offset(
      _smoothLook.dx + (lookTarget.dx - _smoothLook.dx) * lookSmooth,
      _smoothLook.dy + (lookTarget.dy - _smoothLook.dy) * lookSmooth,
    );

    // 2. Spring-damper physics for interactive tap hop (k=320, damping=20)
    if (_tapOffset.abs() > 0.01 || _tapVelocity.abs() > 0.05) {
      final springForce = -320.0 * _tapOffset - 20.0 * _tapVelocity;
      _tapVelocity += springForce * dt;
      _tapOffset += _tapVelocity * dt;
    } else {
      _tapOffset = 0;
      _tapVelocity = 0;
    }

    // 3. Compute state-specific target pose
    final amp = (widget.height / 52.0).clamp(0.42, 1.45);
    double targetDx = 0;
    double targetDy = 0;
    double targetRot = 0;
    double targetSx = 1.0;
    double targetSy = 1.0;
    double targetAura = 0.30;

    switch (widget.state) {
      case ApsaraMascotState.idle:
        // Serene figure-8 celestial levitation with organic breathing
        final phase = _time * 1.45;
        final floatWave = math.sin(phase);
        final swayWave = math.sin(phase * 0.5);
        final breath = (math.sin(phase * 0.85 - 0.6) + 1.0) * 0.5;
        targetDx = swayWave * (1.25 * amp);
        targetDy = -((floatWave + 1.0) * 0.5) * (3.1 * amp);
        targetRot = swayWave * 0.022;
        targetSy = 1.0 + breath * 0.018;
        targetSx = 1.0 - breath * 0.011;
        targetAura = 0.24 + breath * 0.14;

      case ApsaraMascotState.thinking:
        // Contemplative levitation with slow meditative sway & gentle head-tilt
        final phase = _time * 2.2;
        final drift = (1.0 - math.cos(phase)) * 0.5;
        final tilt = math.sin(phase * 0.65);
        targetDx = tilt * (1.1 * amp);
        targetDy = -drift * (3.6 * amp) - (0.6 * amp);
        targetRot = tilt * 0.038;
        targetSy = 1.0 + drift * 0.016;
        targetSx = 1.0 - drift * 0.010;
        targetAura = 0.42 + drift * 0.24;

      case ApsaraMascotState.tools:
        // Energetic, crisp two-beat working cadence with playful tilt & squash/stretch
        final cycle = (_stateTime % 1.15) / 1.15;
        final beat1 = _bell(cycle, 0.10, 0.48);
        final beat2 = _bell(cycle, 0.54, 0.88);
        final lift = beat1 * 3.8 + beat2 * 2.3;
        targetDx = (beat1 - beat2) * (1.3 * amp);
        targetDy = -lift * amp;
        targetRot = (beat1 * 0.042 - beat2 * 0.032);
        targetSy = 1.0 + (beat1 * 0.036 + beat2 * 0.022);
        targetSx = 1.0 - (beat1 * 0.024 + beat2 * 0.015);
        targetAura = 0.48 + (beat1 * 0.28 + beat2 * 0.18);

      case ApsaraMascotState.verifying:
        // Smooth horizontal inspection glide with deliberate center linger
        final phase = _time * 2.4;
        final s = math.sin(phase);
        final smoothGlance = s * s.abs();
        _scanPhase = (_stateTime % 1.8) / 1.8;
        targetDx = smoothGlance * (2.4 * amp);
        targetDy = -((math.cos(phase * 2.0) + 1.0) * 0.5) * (1.6 * amp) - (0.5 * amp);
        targetRot = smoothGlance * 0.035;
        targetSy = 1.0 + (1.0 - s.abs()) * 0.014;
        targetSx = 1.0 - (1.0 - s.abs()) * 0.008;
        targetAura = 0.40 + (1.0 - (_scanPhase - 0.5).abs() * 2.0) * 0.22;

      case ApsaraMascotState.approval:
        // Patient, respectful Sampeah lift with calm welcoming cadence
        final cycle = (_stateTime % 2.6) / 2.6;
        final lift = _bell(cycle, 0.22, 0.78);
        final eased = lift * lift * (3.0 - 2.0 * lift);
        targetDy = -eased * (2.8 * amp);
        targetSy = 1.0 + eased * 0.020;
        targetSx = 1.0 - eased * 0.012;
        targetAura = 0.34 + eased * 0.34;

      case ApsaraMascotState.success:
        final dur = _oneShotDuration(ApsaraMascotState.success);
        _oneShotProgress = (_stateTime / dur).clamp(0.0, 1.0);
        if (_oneShotProgress < 1.0) {
          final hop1 = _bell(_oneShotProgress, 0.0, 0.46);
          final hop2 = _bell(_oneShotProgress, 0.50, 0.88);
          targetDy = -(hop1 * 6.5 + hop2 * 3.2) * amp;
          targetRot = (hop1 * 0.055 - hop2 * 0.035);
          targetSy = 1.0 + (hop1 * 0.065 + hop2 * 0.035);
          targetSx = 1.0 - (hop1 * 0.042 + hop2 * 0.022);
          targetAura = 0.55 + (1.0 - _oneShotProgress) * 0.40;
        } else {
          // Settle into a very soft living breath after celebration
          final settleWave = (math.sin(_time * 1.4) + 1.0) * 0.5;
          targetDy = -settleWave * (1.2 * amp);
          targetAura = 0.22 + settleWave * 0.08;
          _oneShotDone = true;
        }

      case ApsaraMascotState.error:
        final dur = _oneShotDuration(ApsaraMascotState.error);
        _oneShotProgress = (_stateTime / dur).clamp(0.0, 1.0);
        if (_oneShotProgress < 1.0) {
          final decay = math.pow(1.0 - _oneShotProgress, 1.4).toDouble();
          final shake = math.sin(_oneShotProgress * math.pi * 6.0) * decay;
          targetDx = shake * (4.2 * amp);
          targetRot = shake * 0.075;
          targetSy = 1.0 - decay * 0.025;
          targetSx = 1.0 + decay * 0.025;
          targetAura = 0.55 * decay;
        } else {
          targetAura = 0.14;
          _oneShotDone = true;
        }
    }

    // Add interactive hover levitation & squash/stretch from tap spring
    final tapStretch = (-_tapVelocity / 1800.0).clamp(-0.08, 0.08);
    targetDy += -_hoverProgress * (2.8 * amp) + (_tapOffset * 0.09 * amp);
    targetSy += tapStretch + _hoverProgress * 0.015;
    targetSx -= tapStretch * 0.7;

    // 4. Exponentially smooth transitions so switching states NEVER snaps
    final blend = 1.0 - math.exp(-dt * 14.0);
    _dx += (targetDx - _dx) * blend;
    _dy += (targetDy - _dy) * blend;
    _rotZ += (targetRot - _rotZ) * blend;
    _scaleX += (targetSx - _scaleX) * blend;
    _scaleY += (targetSy - _scaleY) * blend;
    _auraIntensity += (targetAura - _auraIntensity) * (1.0 - math.exp(-dt * 8.0));

    // 5. Update procedural micro-particles
    final spawnInterval = switch (widget.state) {
      ApsaraMascotState.tools => 0.22,
      ApsaraMascotState.thinking => 0.34,
      ApsaraMascotState.idle => 0.78,
      _ => 999.0,
    };
    _ambientSpawnAccum += dt;
    if (_ambientSpawnAccum >= spawnInterval) {
      _ambientSpawnAccum = 0;
      _spawnAmbientParticle();
    }

    for (var i = _particles.length - 1; i >= 0; i--) {
      final p = _particles[i];
      p.life += dt;
      if (p.life >= p.maxLife) {
        _particles.removeAt(i);
        continue;
      }
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      // Gentle upward buoyancy or soft gravity depending on particle type
      p.vx *= math.exp(-dt * 1.4);
      if (widget.state == ApsaraMascotState.success) {
        p.vy += 0.95 * dt; // soft confetti arc
      }
    }

    // Pause ticker on completed one-shot error/success once settled and not hovered
    if (_isOneShot(widget.state) &&
        _oneShotDone &&
        !_hovered &&
        _hoverProgress < 0.01 &&
        _particles.isEmpty &&
        _tapOffset.abs() < 0.05 &&
        _tapVelocity.abs() < 0.1 &&
        widget.state == ApsaraMascotState.error) {
      _ticker?.stop();
    }

    _frameTick.value++;
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _frameTick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final width = widget.height * (160 / 220);
    // Slight breathing room for aura & sparkles without bloating inline layout
    final showEffects = widget.showAura && widget.height >= 26;

    final spriteImage = AnimatedSwitcher(
      duration: ClaudeMotion.medium,
      switchInCurve: ClaudeMotion.springOut,
      switchOutCurve: Curves.easeOut,
      transitionBuilder: (child, animation) {
        final scale = Tween<double>(begin: 0.92, end: 1.0).animate(
          CurvedAnimation(parent: animation, curve: ClaudeMotion.springOut),
        );
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(scale: scale, child: child),
        );
      },
      child: Image.asset(
        widget.state.assetPath,
        key: ValueKey(widget.state),
        width: width,
        height: widget.height,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.none,
        excludeFromSemantics: true,
      ),
    );

    final animatedMascot = RepaintBoundary(
      child: SizedBox(
        width: width,
        height: widget.height,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            if (showEffects)
              Positioned.fill(
                child: CustomPaint(
                  painter: _MascotBackdropPainter(
                    repaint: _frameTick,
                    state: widget.state,
                    dyGetter: () => _dy,
                    auraGetter: () => _auraIntensity,
                    stateTimeGetter: () => _stateTime,
                    oneShotProgressGetter: () => _oneShotProgress,
                    goldColor: t.accent,
                    azureColor: t.thinkingAccent,
                    successColor: t.success,
                    dangerColor: t.danger,
                    isDark: isDark,
                  ),
                ),
              ),
            AnimatedBuilder(
              animation: _frameTick,
              builder: (context, child) {
                final hoverScale = 1.0 + _hoverProgress * 0.055;
                final matrix = Matrix4.identity()
                  ..setEntry(3, 2, 0.0018)
                  ..translateByDouble(_dx, _dy, 0.0, 1.0)
                  ..rotateY(_smoothLook.dx * 0.16 * _hoverProgress)
                  ..rotateX(-_smoothLook.dy * 0.12 * _hoverProgress)
                  ..rotateZ(_rotZ)
                  ..scaleByDouble(_scaleX * hoverScale, _scaleY * hoverScale, 1.0, 1.0);

                return Transform(
                  alignment: Alignment.center,
                  transform: matrix,
                  child: child,
                );
              },
              child: spriteImage,
            ),
            if (showEffects)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _MascotForegroundPainter(
                      repaint: _frameTick,
                      state: widget.state,
                      particles: _particles,
                      scanPhaseGetter: () => _scanPhase,
                      timeGetter: () => _time,
                      goldColor: t.accent,
                      azureColor: t.thinkingAccent,
                      successColor: t.success,
                      isDark: isDark,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    if (!widget.interactive && widget.onTap == null) return animatedMascot;

    return MouseRegion(
      cursor: widget.onTap != null ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) {
        _hovered = true;
        _ensureTickerRunning();
      },
      onHover: (event) => _onHoverMove(event.localPosition, Size(width, widget.height)),
      onExit: (_) {
        _hovered = false;
        _targetLook = Offset.zero;
        _ensureTickerRunning();
      },
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: _onTap,
        child: animatedMascot,
      ),
    );
  }
}

/// Paints the grounded dynamic lotus shadow, soft celestial aura glow,
/// and state-specific expanding ripple rings behind the sprite.
class _MascotBackdropPainter extends CustomPainter {
  _MascotBackdropPainter({
    required super.repaint,
    required this.state,
    required this.dyGetter,
    required this.auraGetter,
    required this.stateTimeGetter,
    required this.oneShotProgressGetter,
    required this.goldColor,
    required this.azureColor,
    required this.successColor,
    required this.dangerColor,
    required this.isDark,
  });

  final ApsaraMascotState state;
  final double Function() dyGetter;
  final double Function() auraGetter;
  final double Function() stateTimeGetter;
  final double Function() oneShotProgressGetter;
  final Color goldColor;
  final Color azureColor;
  final Color successColor;
  final Color dangerColor;
  final bool isDark;

  final Paint _shadowPaint = Paint();
  final Paint _auraPaint = Paint();
  final Paint _ringPaint = Paint()..style = PaintingStyle.stroke;

  Color get _auraColor => switch (state) {
        ApsaraMascotState.idle => goldColor,
        ApsaraMascotState.thinking => azureColor,
        ApsaraMascotState.tools => goldColor,
        ApsaraMascotState.verifying => azureColor,
        ApsaraMascotState.approval => goldColor,
        ApsaraMascotState.success => successColor,
        ApsaraMascotState.error => dangerColor,
      };

  @override
  void paint(Canvas canvas, Size size) {
    final dy = dyGetter();
    final aura = auraGetter().clamp(0.0, 1.0);
    final cx = size.width * 0.5;
    final cy = size.height * 0.48;

    // 1. Soft radial celestial halo behind the mascot
    if (aura > 0.04) {
      final radius = size.width * 0.72;
      final baseAlpha = (isDark ? 0.24 : 0.16) * aura;
      _auraPaint.shader = RadialGradient(
        colors: [
          _auraColor.withValues(alpha: baseAlpha),
          _auraColor.withValues(alpha: baseAlpha * 0.35),
          _auraColor.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.52, 1.0],
      ).createShader(Rect.fromCircle(center: Offset(cx, cy + dy * 0.5), radius: radius));
      canvas.drawCircle(Offset(cx, cy + dy * 0.5), radius, _auraPaint);
    }

    // 2. Grounded levitation contact shadow beneath the lotus (shrinks as she rises)
    final liftFactor = (-dy / (size.height * 0.14)).clamp(0.0, 1.0);
    final shadowW = size.width * (0.46 - liftFactor * 0.11);
    final shadowH = (size.height * 0.055).clamp(2.0, 5.0);
    final shadowAlpha = (isDark ? 0.36 : 0.16) * (1.0 - liftFactor * 0.35);
    _shadowPaint.color = (isDark ? Colors.black : const Color(0xFF3A2C14))
        .withValues(alpha: shadowAlpha);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, size.height * 0.97),
        width: shadowW,
        height: shadowH,
      ),
      _shadowPaint,
    );

    // 3. State-specific ripple rings (Approval pulse / Error shockwave / Tools orbit)
    if (state == ApsaraMascotState.approval) {
      final cycle = (stateTimeGetter() % 2.6) / 2.6;
      if (cycle < 0.75) {
        final u = cycle / 0.75;
        final ringRadius = size.width * (0.36 + u * 0.42);
        final alpha = (1.0 - u) * (1.0 - u) * (isDark ? 0.36 : 0.28);
        _ringPaint
          ..color = goldColor.withValues(alpha: alpha)
          ..strokeWidth = 1.2;
        canvas.drawCircle(Offset(cx, cy), ringRadius, _ringPaint);
      }
    } else if (state == ApsaraMascotState.error) {
      final p = oneShotProgressGetter();
      if (p > 0 && p < 0.85) {
        final u = p / 0.85;
        final ringRadius = size.width * (0.30 + u * 0.45);
        _ringPaint
          ..color = dangerColor.withValues(alpha: (1.0 - u) * 0.42)
          ..strokeWidth = 1.4;
        canvas.drawCircle(Offset(cx, cy), ringRadius, _ringPaint);
      }
    }
  }

  @override
  bool shouldRepaint(_MascotBackdropPainter oldDelegate) =>
      oldDelegate.state != state ||
      oldDelegate.goldColor != goldColor ||
      oldDelegate.azureColor != azureColor ||
      oldDelegate.isDark != isDark;
}

/// Paints crisp pixel-art micro-particles (golden dust, sparkles, confetti)
/// and the subtle verifying scanline shimmer in front of the sprite.
class _MascotForegroundPainter extends CustomPainter {
  _MascotForegroundPainter({
    required super.repaint,
    required this.state,
    required this.particles,
    required this.scanPhaseGetter,
    required this.timeGetter,
    required this.goldColor,
    required this.azureColor,
    required this.successColor,
    required this.isDark,
  });

  final ApsaraMascotState state;
  final List<_MascotParticle> particles;
  final double Function() scanPhaseGetter;
  final double Function() timeGetter;
  final Color goldColor;
  final Color azureColor;
  final Color successColor;
  final bool isDark;

  final Paint _particlePaint = Paint();
  final Paint _scanPaint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.5;
    final cy = size.height * 0.5;
    final unit = (size.height / 52.0).clamp(0.5, 1.5);

    // 1. Subtle verifying scan sheen passing smoothly across the sprite
    if (state == ApsaraMascotState.verifying && size.height >= 34) {
      final phase = scanPhaseGetter();
      final y = size.height * (0.14 + phase * 0.72);
      final fade = math.sin(phase * math.pi);
      _scanPaint.shader = LinearGradient(
        colors: [
          azureColor.withValues(alpha: 0.0),
          azureColor.withValues(alpha: fade * (isDark ? 0.55 : 0.42)),
          goldColor.withValues(alpha: fade * (isDark ? 0.65 : 0.50)),
          azureColor.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(size.width * 0.12, y - 1, size.width * 0.76, 2));
      canvas.drawRect(
        Rect.fromLTWH(size.width * 0.12, y - 0.8, size.width * 0.76, 1.6),
        _scanPaint,
      );
    }

    // 2. Subtle crown glint on idle/success at larger sizes
    if ((state == ApsaraMascotState.idle || state == ApsaraMascotState.success) &&
        size.height >= 46) {
      final glintCycle = (timeGetter() % 4.4) / 4.4;
      if (glintCycle > 0.76 && glintCycle < 0.94) {
        final u = (glintCycle - 0.76) / 0.18;
        final alpha = math.sin(u * math.pi) * (isDark ? 0.85 : 0.75);
        final gx = size.width * 0.50;
        final gy = size.height * 0.13;
        final arm = 2.6 * unit * math.sin(u * math.pi);
        _particlePaint.color = const Color(0xFFFFF5D6).withValues(alpha: alpha);
        canvas.drawRect(Rect.fromCenter(center: Offset(gx, gy), width: arm * 2.2, height: 1.4 * unit), _particlePaint);
        canvas.drawRect(Rect.fromCenter(center: Offset(gx, gy), width: 1.4 * unit, height: arm * 2.2), _particlePaint);
      }
    }

    // 3. Procedural pixel-craft particles
    for (var i = 0; i < particles.length; i++) {
      final p = particles[i];
      final prog = p.progress;
      // Fade in quickly, fade out smoothly
      final fade = prog < 0.18
          ? prog / 0.18
          : math.pow(1.0 - (prog - 0.18) / 0.82, 1.5).toDouble();
      if (fade <= 0.02) continue;

      final px = cx + p.x * size.width;
      final py = cy + p.y * size.height;
      final s = p.size * unit * (0.75 + 0.25 * fade);

      final color = state == ApsaraMascotState.success && !p.isGold
          ? successColor
          : (p.isGold ? goldColor : azureColor);
      _particlePaint.color = color.withValues(alpha: fade * (isDark ? 0.90 : 0.82));

      if (p.isDiamond) {
        // Crisp 3-pixel stepped pixel-star matching the mascot's pixel-art DNA
        final u = s.clamp(1.0, 2.6);
        canvas.drawRect(Rect.fromCenter(center: Offset(px, py), width: u * 2.4, height: u * 0.9), _particlePaint);
        canvas.drawRect(Rect.fromCenter(center: Offset(px, py), width: u * 0.9, height: u * 2.4), _particlePaint);
      } else {
        canvas.drawRect(Rect.fromCenter(center: Offset(px, py), width: s, height: s), _particlePaint);
      }
    }
  }

  @override
  bool shouldRepaint(_MascotForegroundPainter oldDelegate) =>
      oldDelegate.state != state ||
      oldDelegate.goldColor != goldColor ||
      oldDelegate.azureColor != azureColor ||
      oldDelegate.isDark != isDark;
}

/// The Apsara app icon, with smooth breathing glow for activity and tactile hover lift.
class ApsaraBrandIcon extends StatefulWidget {
  const ApsaraBrandIcon({
    super.key,
    this.size = 24,
    this.spinning = false,
    this.interactive = false,
  });

  final double size;
  final bool spinning;
  final bool interactive;

  @override
  State<ApsaraBrandIcon> createState() => _ApsaraBrandIconState();
}

class _ApsaraBrandIconState extends State<ApsaraBrandIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  bool _hovered = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateMotion();
  }

  @override
  void didUpdateWidget(ApsaraBrandIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateMotion();
  }

  void _updateMotion() {
    final disabled = MediaQuery.disableAnimationsOf(context) || _inWidgetTestBinding();
    if (widget.spinning && !disabled) {
      if (!_pulse.isAnimating) unawaited(_pulse.repeat(reverse: true));
    } else {
      _pulse.reset();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final motionDisabled = MediaQuery.disableAnimationsOf(context);
    final icon = RepaintBoundary(
      child: AnimatedScale(
        scale: _hovered && !motionDisabled ? 1.09 : 1.0,
        duration: ClaudeMotion.medium,
        curve: ClaudeMotion.springOut,
        child: AnimatedBuilder(
          animation: _pulse,
          builder: (context, child) {
            final wave = Curves.easeInOutSine.transform(_pulse.value);
            return Transform.translate(
              offset: Offset(0, -wave * 1.4),
              child: Opacity(
                opacity: widget.spinning ? 1.0 - wave * 0.28 : 1.0,
                child: child,
              ),
            );
          },
          child: Image.asset(
            'assets/brand/logo-mark.png',
            width: widget.size,
            height: widget.size,
            filterQuality: widget.size >= 20 ? FilterQuality.none : FilterQuality.medium,
            excludeFromSemantics: true,
          ),
        ),
      ),
    );

    if (!widget.interactive) return icon;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: icon,
    );
  }
}
