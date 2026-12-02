import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../../../../domain/models/platform_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apsara_widgets.dart';
import '../../../core/widgets/smooth_transitions.dart';
import '../../chat/view_models/chat_view_model.dart';
import '../../platform/view_models/platform_view_model.dart';
import '../../workspace/view_models/workspace_view_model.dart';

/// Scheduled Background Agents & Automations (inspired by Codex Automations & Antigravity Schedules).
class AutomationsView extends StatelessWidget {
  const AutomationsView({
    super.key,
    required this.platform,
    required this.workspaces,
    required this.chat,
  });

  final PlatformViewModel platform;
  final WorkspaceViewModel workspaces;
  final ChatViewModel chat;

  Future<void> _showCreateDialog(BuildContext context) async {
    final titleCtrl = TextEditingController();
    final scheduleCtrl = TextEditingController(text: 'Weekdays · 09:00');
    final promptCtrl = TextEditingController();
    final defaultWs = workspaces.current == null ? 'All active projects' : p.basename(workspaces.current!);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'New background automation',
          style: AppTheme.serifStyle(size: 20, wght: 500, color: ctx.tokens.ink),
        ),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Automation name',
                  hintText: 'e.g. Daily PR & Test Triage',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: scheduleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Schedule cadence',
                  hintText: 'e.g. Every morning · 08:00',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: promptCtrl,
                minLines: 3,
                maxLines: 6,
                decoration: const InputDecoration(
                  labelText: 'Agent instructions',
                  hintText: 'What should Apsara inspect, verify, or summarize?',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Create schedule')),
        ],
      ),
    );
    if (ok == true && titleCtrl.text.trim().isNotEmpty && promptCtrl.text.trim().isNotEmpty) {
      platform.addAutomation(
        title: titleCtrl.text,
        schedule: scheduleCtrl.text,
        workspaceName: defaultWs,
        prompt: promptCtrl.text,
      );
    }
  }

  Future<void> _triggerNow(AutomationJob job) async {
    if (workspaces.status != ConnectionStatus.connected) {
      await workspaces.open(workspaces.current ?? '/mock/${job.workspaceName}');
    }
    platform.setSection(NavSection.chat);
    await chat.send('⚡ [Automation: ${job.title}] ${job.prompt}');
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ListenableBuilder(
      listenable: platform,
      builder: (context, _) {
        final jobs = platform.automations;

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(40, 28, 40, 48),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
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
                              Text(
                                'Automations',
                                style: AppTheme.serifStyle(
                                  size: 32,
                                  wght: 430,
                                  opsz: 36,
                                  color: t.ink,
                                  letterSpacing: -0.5,
                                  height: 1.15,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Run recurring background tasks in isolated worktrees—test healing, security scans, and morning digests.',
                                style: AppTheme.sansStyle(size: 14, wght: 415, color: t.inkMuted),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        FilledButton.icon(
                          onPressed: () => _showCreateDialog(context),
                          icon: const Icon(Icons.add_rounded, size: 17),
                          label: const Text('New automation'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 26),
                  for (var i = 0; i < jobs.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: FadeSlideIn(
                        delay: Duration(milliseconds: 35 + i * 35),
                        offsetY: 10,
                        child: HoverLiftCard(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: jobs[i].enabled
                                          ? t.accent.withValues(alpha: 0.13)
                                          : t.subtle,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    alignment: Alignment.center,
                                    child: Icon(
                                      Icons.schedule_send_outlined,
                                      size: 18,
                                      color: jobs[i].enabled ? t.accent : t.inkMuted,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          jobs[i].title,
                                          style: AppTheme.serifStyle(
                                            size: 17,
                                            wght: 530,
                                            color: t.ink,
                                            height: 1.2,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${jobs[i].schedule}  ·  ${jobs[i].workspaceName}  ·  ${jobs[i].lastRun}',
                                          style: AppTheme.sansStyle(size: 12, wght: 430, color: t.inkFaint),
                                        ),
                                      ],
                                    ),
                                  ),
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                                      minimumSize: Size.zero,
                                    ),
                                    onPressed: () => _triggerNow(jobs[i]),
                                    icon: const Icon(Icons.play_arrow_rounded, size: 15),
                                    label: const Text('Run now'),
                                  ),
                                  const SizedBox(width: 10),
                                  Switch.adaptive(
                                    value: jobs[i].enabled,
                                    activeTrackColor: t.accent,
                                    onChanged: (_) => platform.toggleAutomation(jobs[i].id),
                                  ),
                                  ChromeIconButton(
                                    icon: Icons.delete_outline_rounded,
                                    size: 16,
                                    tooltip: 'Delete automation',
                                    onPressed: () => platform.deleteAutomation(jobs[i].id),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                                decoration: BoxDecoration(
                                  color: t.codeBg,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: t.border),
                                ),
                                child: Text(
                                  jobs[i].prompt,
                                  style: AppTheme.sansStyle(size: 13, wght: 420, color: t.inkMuted, height: 1.45),
                                ),
                              ),
                            ],
                          ),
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
