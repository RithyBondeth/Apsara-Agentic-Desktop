import 'package:flutter/material.dart';

import '../../../../domain/models/platform_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apsara_widgets.dart';
import '../../../core/widgets/smooth_transitions.dart';
import '../../platform/view_models/platform_view_model.dart';

enum _HubTab { discover, installed, skills }

/// Plugins, Skills & MCP Servers Hub (inspired by Antigravity Marketplace & Claude Integrations).
class PluginsMarketplaceView extends StatefulWidget {
  const PluginsMarketplaceView({super.key, required this.platform});

  final PlatformViewModel platform;

  @override
  State<PluginsMarketplaceView> createState() => _PluginsMarketplaceViewState();
}

class _PluginsMarketplaceViewState extends State<PluginsMarketplaceView> {
  _HubTab _tab = _HubTab.discover;
  String _query = '';
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() => setState(() => _query = _searchController.text.trim().toLowerCase()));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _showAddMcpDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final cmdCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Add custom MCP server',
          style: AppTheme.serifStyle(size: 20, wght: 500, color: ctx.tokens.ink),
        ),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Connect any local stdio Model Context Protocol server (`npx`, `uvx`, or binary).',
                style: AppTheme.sansStyle(size: 13, wght: 420, color: ctx.tokens.inkMuted),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Server name', hintText: 'e.g. SQLite Explorer'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: cmdCtrl,
                style: AppTheme.monoStyle(size: 12.5, color: ctx.tokens.ink),
                decoration: const InputDecoration(
                  labelText: 'Command & arguments',
                  hintText: 'uvx mcp-server-sqlite --db-path ./app.db',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Connect server')),
        ],
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      widget.platform.addCustomMcpPlugin(name: nameCtrl.text, command: cmdCtrl.text);
      setState(() => _tab = _HubTab.installed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final platform = widget.platform;

    return ListenableBuilder(
      listenable: platform,
      builder: (context, _) {
        final plugins = platform.plugins.where((p) {
          if (_tab == _HubTab.installed && !p.installed) return false;
          if (_query.isEmpty) return true;
          return p.name.toLowerCase().contains(_query) ||
              p.description.toLowerCase().contains(_query) ||
              p.tools.any((tool) => tool.toLowerCase().contains(_query));
        }).toList();

        final skills = platform.skills.where((s) {
          if (_query.isEmpty) return true;
          return s.name.toLowerCase().contains(_query) ||
              s.slashCommand.toLowerCase().contains(_query) ||
              s.description.toLowerCase().contains(_query);
        }).toList();

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(40, 28, 40, 48),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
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
                                'Plugins & Skills',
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
                                'Extend Apsara with Model Context Protocol servers, browser automation, and reusable agent skills.',
                                style: AppTheme.sansStyle(size: 14, wght: 415, color: t.inkMuted),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        FilledButton.icon(
                          onPressed: () => _showAddMcpDialog(context),
                          icon: const Icon(Icons.add_rounded, size: 17),
                          label: const Text('Add MCP server'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 40),
                    offsetY: 8,
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SlidingPillSegmented<_HubTab>(
                          items: _HubTab.values,
                          selected: _tab,
                          labelBuilder: (tab) => switch (tab) {
                            _HubTab.discover => 'Discover (${platform.plugins.length})',
                            _HubTab.installed => 'Installed (${platform.installedPluginCount})',
                            _HubTab.skills => 'Agent Skills (${platform.skills.length})',
                          },
                          onChanged: (next) => setState(() => _tab = next),
                        ),
                        SizedBox(
                          width: 270,
                          height: 36,
                          child: TextField(
                            controller: _searchController,
                            style: AppTheme.sansStyle(size: 13, wght: 430, color: t.ink),
                            decoration: InputDecoration(
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              prefixIcon: Icon(Icons.search_rounded, size: 16, color: t.inkFaint),
                              hintText: 'Filter plugins, tools, or skills…',
                              hintStyle: AppTheme.sansStyle(size: 13, wght: 410, color: t.inkFaint),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  AnimatedSwitcher(
                    duration: ClaudeMotion.medium,
                    switchInCurve: ClaudeMotion.springOut,
                    child: _tab == _HubTab.skills
                        ? _SkillsList(key: const ValueKey('skills'), skills: skills, platform: platform)
                        : _PluginsGrid(
                            key: ValueKey(_tab),
                            plugins: plugins,
                            platform: platform,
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

class _PluginsGrid extends StatelessWidget {
  const _PluginsGrid({super.key, required this.plugins, required this.platform});

  final List<PluginEntry> plugins;
  final PlatformViewModel platform;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (plugins.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Center(
          child: Text(
            'No plugins match your filter.',
            style: AppTheme.sansStyle(size: 14, color: t.inkFaint),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 660 ? 2 : 1;
        final spacing = 14.0;
        final itemWidth = (constraints.maxWidth - (cols - 1) * spacing) / cols;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (var i = 0; i < plugins.length; i++)
              SizedBox(
                width: itemWidth,
                child: FadeSlideIn(
                  delay: Duration(milliseconds: (i * 25).clamp(0, 150)),
                  offsetY: 10,
                  child: _PluginCard(plugin: plugins[i], platform: platform),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _PluginCard extends StatelessWidget {
  const _PluginCard({required this.plugin, required this.platform});

  final PluginEntry plugin;
  final PlatformViewModel platform;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return HoverLiftCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: plugin.installed ? t.accent.withValues(alpha: 0.13) : t.subtle,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Text(
                  plugin.iconGlyph,
                  style: AppTheme.sansStyle(
                    size: 13,
                    wght: 650,
                    color: plugin.installed ? t.accent : t.inkSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plugin.name,
                      style: AppTheme.serifStyle(size: 16.5, wght: 530, color: t.ink, height: 1.2),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      plugin.author,
                      style: AppTheme.sansStyle(size: 11.5, wght: 440, color: t.inkFaint, height: 1.2),
                    ),
                  ],
                ),
              ),
              if (plugin.installed) ...[
                Switch.adaptive(
                  value: plugin.enabled,
                  activeTrackColor: t.accent,
                  onChanged: (_) => platform.togglePluginEnabled(plugin.id),
                ),
              ] else
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    minimumSize: Size.zero,
                  ),
                  onPressed: () => platform.togglePluginInstall(plugin.id),
                  child: const Text('Install'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            plugin.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.sansStyle(size: 13, wght: 420, color: t.inkMuted, height: 1.45),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final tool in plugin.tools.take(3))
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3),
                  decoration: BoxDecoration(
                    color: t.codeBg,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: t.border),
                  ),
                  child: Text(
                    tool,
                    style: AppTheme.monoStyle(size: 11, wght: 430, color: t.inkMuted),
                  ),
                ),
              if (plugin.installed)
                GestureDetector(
                  onTap: () => platform.togglePluginInstall(plugin.id),
                  child: Padding(
                    padding: const EdgeInsets.only(left: 4, top: 3),
                    child: Text(
                      'Remove',
                      style: AppTheme.sansStyle(size: 11.5, wght: 460, color: t.inkFaint),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SkillsList extends StatelessWidget {
  const _SkillsList({super.key, required this.skills, required this.platform});

  final List<SkillEntry> skills;
  final PlatformViewModel platform;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      children: [
        for (var i = 0; i < skills.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: FadeSlideIn(
              delay: Duration(milliseconds: i * 30),
              offsetY: 8,
              child: HoverLiftCard(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: t.codeBg,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: t.border),
                      ),
                      child: Text(
                        skills[i].slashCommand,
                        style: AppTheme.monoStyle(size: 12, wght: 520, color: t.accent),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            skills[i].name,
                            style: AppTheme.serifStyle(size: 16, wght: 520, color: t.ink, height: 1.25),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            skills[i].description,
                            style: AppTheme.sansStyle(size: 13, wght: 420, color: t.inkMuted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Switch.adaptive(
                      value: skills[i].enabled,
                      activeTrackColor: t.accent,
                      onChanged: (_) => platform.toggleSkill(skills[i].id),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
