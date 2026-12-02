import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../data/services/demo_seed_data.dart';
import '../../../../domain/models/platform_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apsara_widgets.dart';
import '../../../core/widgets/smooth_transitions.dart';
import '../../chat/view_models/chat_view_model.dart';
import '../../platform/view_models/platform_view_model.dart';
import '../../workspace/view_models/workspace_view_model.dart';

/// Remote Coding via Phone ("Apsara Mobile Companion"):
/// Pair your iPhone or Android device over an end-to-end encrypted peer tunnel to
/// steer coding tasks, inspect diffs, and approve gated actions from anywhere.
class RemoteCompanionView extends StatelessWidget {
  const RemoteCompanionView({
    super.key,
    required this.platform,
    required this.workspaces,
    required this.chat,
  });

  final PlatformViewModel platform;
  final WorkspaceViewModel workspaces;
  final ChatViewModel chat;

  Future<void> _simulateMobilePrompt(BuildContext context) async {
    if (workspaces.status != ConnectionStatus.connected) {
      await workspaces.open(workspaces.current ?? '/mock/mobile-session');
    }
    platform.setSection(NavSection.chat);
    await chat.send('📱 [Sent from iPhone] Review recent workspace changes and edit README.md with a summary.');
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ListenableBuilder(
      listenable: platform,
      builder: (context, _) {
        final active = platform.remoteRelayActive;

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(40, 28, 40, 48),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 940),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FadeSlideIn(
                    offsetY: 8,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 12,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    'Remote Companion',
                                    style: AppTheme.serifStyle(
                                      size: 32,
                                      wght: 430,
                                      opsz: 36,
                                      color: t.ink,
                                      letterSpacing: -0.5,
                                      height: 1.15,
                                    ),
                                  ),
                                  AnimatedContainer(
                                    duration: ClaudeMotion.fast,
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: active
                                          ? t.success.withValues(alpha: 0.14)
                                          : t.subtle,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 7,
                                          height: 7,
                                          decoration: BoxDecoration(
                                            color: active ? t.success : t.inkFaint,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          active ? 'E2EE Relay Online' : 'Relay Paused',
                                          style: AppTheme.sansStyle(
                                            size: 11.5,
                                            wght: 540,
                                            color: active ? t.success : t.inkMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Continue coding from your phone, inspect live diffs on the go, and approve gated tool calls remotely.',
                                style: AppTheme.sansStyle(size: 14, wght: 415, color: t.inkMuted),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        OutlinedButton.icon(
                          onPressed: active ? () => _simulateMobilePrompt(context) : null,
                          icon: const Icon(Icons.smartphone_rounded, size: 16),
                          label: const Text('Test phone prompt'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 26),
                  // Top split: QR Pairing Card + Security & Routing Policies
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth >= 720;
                      final qrCard = _QrPairingCard(platform: platform);
                      final policyCard = _RemotePolicyCard(platform: platform);

                      if (!wide) {
                        return Column(
                          children: [
                            qrCard,
                            const SizedBox(height: 16),
                            policyCard,
                          ],
                        );
                      }
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 5, child: qrCard),
                          const SizedBox(width: 16),
                          Expanded(flex: 6, child: policyCard),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 28),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 90),
                    offsetY: 8,
                    child: Text(
                      'Paired devices',
                      style: AppTheme.serifStyle(size: 20, wght: 510, color: t.ink),
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (var i = 0; i < platform.devices.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: FadeSlideIn(
                        delay: Duration(milliseconds: 110 + i * 35),
                        offsetY: 8,
                        child: _DeviceRowCard(
                          device: platform.devices[i],
                          relayActive: active,
                          onTogglePush: () => platform.toggleDevicePush(platform.devices[i].id),
                          onRevoke: () => platform.revokeDevice(platform.devices[i].id),
                        ),
                      ),
                    ),
                  const SizedBox(height: 22),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 160),
                    offsetY: 8,
                    child: Text(
                      'Recent mobile activity',
                      style: AppTheme.serifStyle(size: 20, wght: 510, color: t.ink),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 185),
                    offsetY: 8,
                    child: HoverLiftCard(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      child: Column(
                        children: [
                          for (var i = 0; i < DemoSeedData.mobileActivityLog.length; i++) ...[
                            if (i > 0) Divider(color: t.border, height: 18),
                            _MobileActivityRow(entry: DemoSeedData.mobileActivityLog[i]),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _QrPairingCard extends StatelessWidget {
  const _QrPairingCard({required this.platform});

  final PlatformViewModel platform;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return FadeSlideIn(
      delay: const Duration(milliseconds: 35),
      offsetY: 10,
      child: HoverLiftCard(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Row(
              children: [
                Icon(Icons.qr_code_2_rounded, size: 18, color: t.accent),
                const SizedBox(width: 8),
                Text(
                  'Pair mobile device',
                  style: AppTheme.serifStyle(size: 17, wght: 520, color: t.ink, height: 1.2),
                ),
                const Spacer(),
                ChromeIconButton(
                  icon: Icons.refresh_rounded,
                  size: 16,
                  tooltip: 'Rotate pairing code',
                  onPressed: platform.regeneratePairingCode,
                ),
              ],
            ),
            const SizedBox(height: 18),
            AnimatedSwitcher(
              duration: ClaudeMotion.medium,
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.94, end: 1.0).animate(anim),
                  child: child,
                ),
              ),
              child: Container(
                key: ValueKey(platform.qrSeed),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: t.border),
                ),
                child: SizedBox(
                  width: 148,
                  height: 148,
                  child: CustomPaint(
                    painter: _QrMatrixPainter(seed: platform.qrSeed),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Scan with Apsara iOS / Android or enter code:',
              style: AppTheme.sansStyle(size: 12.5, wght: 420, color: t.inkMuted),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: t.codeBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: t.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    platform.pairingCode,
                    style: AppTheme.monoStyle(size: 16, wght: 600, color: t.ink, letterSpacing: 2.0),
                  ),
                  const SizedBox(width: 8),
                  CopyIconButton(textToCopy: platform.pairingCode, size: 14),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Paints a crisp 21x21 Version-1 QR code matrix with authentic corner finder patterns.
class _QrMatrixPainter extends CustomPainter {
  const _QrMatrixPainter({required this.seed});
  final int seed;

  bool _isFinder(int r, int c, int topR, int leftC) {
    final dr = r - topR;
    final dc = c - leftC;
    if (dr < 0 || dr > 6 || dc < 0 || dc > 6) return false;
    if (dr == 0 || dr == 6 || dc == 0 || dc == 6) return true;
    if (dr >= 2 && dr <= 4 && dc >= 2 && dc <= 4) return true;
    return false;
  }

  bool _inFinderZone(int r, int c) {
    return (r <= 7 && c <= 7) || (r <= 7 && c >= 13) || (r >= 13 && c <= 7);
  }

  @override
  void paint(Canvas canvas, Size size) {
    const grid = 21;
    final cell = size.width / grid;
    final rng = math.Random(seed);
    final paint = Paint()..color = const Color(0xFF141413);

    for (var r = 0; r < grid; r++) {
      for (var c = 0; c < grid; c++) {
        final bool dark;
        if (_inFinderZone(r, c)) {
          dark = _isFinder(r, c, 0, 0) || _isFinder(r, c, 0, 14) || _isFinder(r, c, 14, 0);
        } else if (r == 6 || c == 6) {
          dark = (r + c).isEven; // Timing pattern
        } else {
          dark = rng.nextBool();
        }
        if (dark) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(c * cell + 0.4, r * cell + 0.4, cell - 0.8, cell - 0.8),
              const Radius.circular(1.4),
            ),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_QrMatrixPainter old) => old.seed != seed;
}

class _RemotePolicyCard extends StatelessWidget {
  const _RemotePolicyCard({required this.platform});

  final PlatformViewModel platform;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return FadeSlideIn(
      delay: const Duration(milliseconds: 65),
      offsetY: 10,
      child: HoverLiftCard(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Mobile capabilities & security',
              style: AppTheme.serifStyle(size: 17, wght: 520, color: t.ink, height: 1.2),
            ),
            const SizedBox(height: 6),
            Text(
              'Your API keys and source files never leave this Mac. Messages are signed with X25519 session keys.',
              style: AppTheme.sansStyle(size: 12.8, wght: 415, color: t.inkMuted, height: 1.45),
            ),
            const SizedBox(height: 18),
            _TogglePolicyRow(
              icon: Icons.sensors_rounded,
              title: 'Enable Remote Companion tunnel',
              subtitle: 'Allow paired mobile devices to view live runs and send prompts',
              value: platform.remoteRelayActive,
              onChanged: platform.setRemoteRelayActive,
            ),
            Divider(color: t.border, height: 22),
            _TogglePolicyRow(
              icon: Icons.verified_user_outlined,
              title: 'Route approval prompts to phone',
              subtitle: 'Approve or deny file edits & commands from iOS/Android notifications',
              value: platform.mobilePushApprovals,
              onChanged: platform.remoteRelayActive ? platform.setMobilePushApprovals : null,
            ),
            Divider(color: t.border, height: 22),
            _TogglePolicyRow(
              icon: Icons.terminal_rounded,
              title: 'Allow remote shell execution',
              subtitle: 'Permit allowlisted verification commands triggered from phone',
              value: platform.allowRemoteTerminal,
              onChanged: platform.remoteRelayActive ? platform.setAllowRemoteTerminal : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _TogglePolicyRow extends StatelessWidget {
  const _TogglePolicyRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: t.subtle,
            borderRadius: BorderRadius.circular(9),
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 17, color: t.inkSecondary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTheme.sansStyle(size: 13.5, wght: 510, color: t.ink)),
              const SizedBox(height: 2),
              Text(subtitle, style: AppTheme.sansStyle(size: 12, wght: 410, color: t.inkFaint)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Switch.adaptive(
          value: value,
          activeTrackColor: t.accent,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _DeviceRowCard extends StatelessWidget {
  const _DeviceRowCard({
    required this.device,
    required this.relayActive,
    required this.onTogglePush,
    required this.onRevoke,
  });

  final PairedDevice device;
  final bool relayActive;
  final VoidCallback onTogglePush;
  final VoidCallback onRevoke;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final online = relayActive && device.online;

    return HoverLiftCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: online ? t.accent.withValues(alpha: 0.13) : t.subtle,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.phone_iphone_rounded,
              size: 19,
              color: online ? t.accent : t.inkMuted,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        device.name,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.serifStyle(size: 16, wght: 520, color: t.ink, height: 1.2),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 6.5,
                      height: 6.5,
                      decoration: BoxDecoration(
                        color: online ? t.success : t.inkFaint,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      online ? device.lastActive : 'Standby',
                      style: AppTheme.sansStyle(
                        size: 11.5,
                        wght: 480,
                        color: online ? t.success : t.inkFaint,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${device.platform}  ·  ${device.location}',
                  style: AppTheme.sansStyle(size: 12.5, wght: 415, color: t.inkMuted),
                ),
              ],
            ),
          ),
          Tooltip(
            message: 'Push approvals to this device',
            child: FilterChip(
              label: const Text('Push approvals'),
              selected: device.pushApprovals,
              onSelected: (_) => onTogglePush(),
              showCheckmark: true,
            ),
          ),
          const SizedBox(width: 8),
          ChromeIconButton(
            icon: Icons.link_off_rounded,
            size: 17,
            tooltip: 'Revoke device',
            onPressed: onRevoke,
          ),
        ],
      ),
    );
  }
}

class _MobileActivityRow extends StatelessWidget {
  const _MobileActivityRow({required this.entry});

  final MobileActivityEntry entry;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final color = entry.approved ? t.success : t.danger;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.13),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              entry.approved ? Icons.check_rounded : Icons.block_rounded,
              size: 14,
              color: color,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.summary,
                  style: AppTheme.sansStyle(size: 13.5, wght: 520, color: t.ink),
                ),
                const SizedBox(height: 2),
                Text(
                  '${entry.device}  ·  ${entry.detail}',
                  style: AppTheme.sansStyle(size: 12, wght: 415, color: t.inkMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            entry.timeAgo,
            style: AppTheme.sansStyle(size: 11.5, wght: 430, color: t.inkFaint),
          ),
        ],
      ),
    );
  }
}
