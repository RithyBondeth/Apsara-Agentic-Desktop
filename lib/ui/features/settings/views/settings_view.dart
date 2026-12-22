import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../data/repositories/engine_repository.dart';
import '../../../../data/repositories/settings_repository.dart';
import '../../../../data/services/demo_seed_data.dart';
import '../../../../data/services/engine_transport.dart';
import '../../../../domain/models/engine_info.dart';
import '../../../core/code/code_theme.dart';
import '../../../core/code/syntax_code_block.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apsara_widgets.dart';
import '../../../core/widgets/smooth_transitions.dart';
import '../../chat/view_models/chat_view_model.dart';
import '../../platform/view_models/platform_view_model.dart';
import '../../workspace/view_models/workspace_view_model.dart';
import '../view_models/preferences_view_model.dart';

/// Full-viewport Settings, Profile & Code Theme Studio modeled after Claude Desktop.
class SettingsView extends StatefulWidget {
  const SettingsView({
    super.key,
    required this.platform,
    required this.preferences,
  });

  final PlatformViewModel platform;
  final PreferencesViewModel preferences;

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  late int _tab = widget.platform.settingsInitialTab;

  @override
  void didUpdateWidget(SettingsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.platform.settingsInitialTab != widget.platform.settingsInitialTab) {
      _tab = widget.platform.settingsInitialTab;
    }
  }

  static const _tabs = [
    (Icons.person_outline_rounded, 'Profile'),
    (Icons.palette_outlined, 'Appearance & Code'),
    (Icons.key_rounded, 'Model Keys (BYOK)'),
    (Icons.shield_outlined, 'Permissions'),
    (Icons.keyboard_command_key_rounded, 'Shortcuts'),
  ];

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top navigation bar with Back button
        WindowDragArea(
          child: SizedBox(
            height: 46,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  _BackPillButton(onTap: widget.platform.closeSettings),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 980),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(32, 8, 32, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FadeSlideIn(
                      offsetY: 8,
                      child: Text(
                        'Settings',
                        style: AppTheme.serifStyle(
                          size: 32,
                          wght: 430,
                          opsz: 36,
                          color: t.ink,
                          letterSpacing: -0.5,
                          height: 1.15,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final wide = constraints.maxWidth >= 680;
                          final navList = Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (var i = 0; i < _tabs.length; i++)
                                _SettingsSideTab(
                                  icon: _tabs[i].$1,
                                  label: _tabs[i].$2,
                                  selected: _tab == i,
                                  onTap: () => setState(() => _tab = i),
                                ),
                            ],
                          );

                          final detailContent = ClaudeViewportSwitcher(
                            duration: ClaudeMotion.fast,
                            child: SingleChildScrollView(
                              key: ValueKey(_tab),
                              padding: const EdgeInsets.only(bottom: 40, right: 6),
                              child: switch (_tab) {
                                0 => _ProfileTab(preferences: widget.preferences),
                                1 => _AppearanceAndCodeTab(preferences: widget.preferences),
                                2 => _ProvidersAndCliTab(platform: widget.platform),
                                3 => _PermissionsTab(platform: widget.platform),
                                _ => const _ShortcutsTab(),
                              },
                            ),
                          );

                          if (!wide) {
                            return Column(
                              children: [
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: [
                                      for (var i = 0; i < _tabs.length; i++)
                                        Padding(
                                          padding: const EdgeInsets.only(right: 6),
                                          child: ChoiceChip(
                                            label: Text(_tabs[i].$2),
                                            selected: _tab == i,
                                            onSelected: (_) => setState(() => _tab = i),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Expanded(child: detailContent),
                              ],
                            );
                          }

                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(width: 210, child: navList),
                              const SizedBox(width: 36),
                              Expanded(child: detailContent),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BackPillButton extends StatefulWidget {
  const _BackPillButton({required this.onTap});
  final VoidCallback onTap;

  @override
  State<_BackPillButton> createState() => _BackPillButtonState();
}

class _BackPillButtonState extends State<_BackPillButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: ClaudeMotion.fast,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: _hovered ? t.subtle : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.arrow_back_rounded, size: 16, color: _hovered ? t.ink : t.inkMuted),
              const SizedBox(width: 6),
              Text(
                'Back',
                style: AppTheme.sansStyle(
                  size: 13,
                  wght: 500,
                  color: _hovered ? t.ink : t.inkMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsSideTab extends StatefulWidget {
  const _SettingsSideTab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_SettingsSideTab> createState() => _SettingsSideTabState();
}

class _SettingsSideTabState extends State<_SettingsSideTab> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: ClaudeMotion.fast,
          margin: const EdgeInsets.only(bottom: 3),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: widget.selected
                ? t.subtle
                : _hovered
                    ? t.subtle.withValues(alpha: 0.55)
                    : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            children: [
              Icon(
                widget.icon,
                size: 16.5,
                color: widget.selected ? t.ink : t.inkMuted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.label,
                  style: AppTheme.sansStyle(
                    size: 13.5,
                    wght: widget.selected ? 540 : 430,
                    color: widget.selected ? t.ink : t.inkSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── 0. Profile Tab ────────────────────────────────────────────────────────────

class _ProfileTab extends StatefulWidget {
  const _ProfileTab({required this.preferences});

  final PreferencesViewModel preferences;

  @override
  State<_ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<_ProfileTab> {
  late final _fullNameCtrl = TextEditingController(text: widget.preferences.fullName);
  late final _displayNameCtrl = TextEditingController(text: widget.preferences.displayName);
  late final _prefsCtrl = TextEditingController(text: widget.preferences.personalPreferences);

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _displayNameCtrl.dispose();
    _prefsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final prefs = widget.preferences;

    return ListenableBuilder(
      listenable: prefs,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HoverLiftCard(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Avatar & Monogram Color Picker
                Row(
                  children: [
                    UserAvatarBadge(
                      initials: prefs.initials,
                      backgroundColor: prefs.avatarColor,
                      size: 54,
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            prefs.fullName.isEmpty ? 'Operator' : prefs.fullName,
                            style: AppTheme.serifStyle(size: 20, wght: 530, color: t.ink, height: 1.2),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${prefs.workRole}  ·  Local BYOK Workspace',
                            style: AppTheme.sansStyle(size: 12.5, wght: 420, color: t.inkMuted),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (var i = 0; i < PreferencesViewModel.avatarSwatches.length; i++)
                                GestureDetector(
                                  onTap: () => prefs.updateProfile(avatarColorIndex: i),
                                  child: MouseRegion(
                                    cursor: SystemMouseCursors.click,
                                    child: AnimatedContainer(
                                      duration: ClaudeMotion.fast,
                                      width: 22,
                                      height: 22,
                                      decoration: BoxDecoration(
                                        color: PreferencesViewModel.avatarSwatches[i],
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: prefs.avatarColorIndex == i ? t.ink : Colors.transparent,
                                          width: 2,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: prefs.avatarColorIndex == i
                                          ? const Icon(Icons.check_rounded, size: 12, color: Colors.white)
                                          : null,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Full name', style: AppTheme.sansStyle(size: 13, wght: 520, color: t.ink)),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _fullNameCtrl,
                            onChanged: (v) => prefs.updateProfile(fullName: v),
                            decoration: const InputDecoration(hintText: 'Your full name'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'What should Apsara call you?',
                            style: AppTheme.sansStyle(size: 13, wght: 520, color: t.ink),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _displayNameCtrl,
                            onChanged: (v) => prefs.updateProfile(displayName: v),
                            decoration: const InputDecoration(hintText: 'Preferred name'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  'What best describes your work?',
                  style: AppTheme.sansStyle(size: 13, wght: 520, color: t.ink),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  initialValue: PreferencesViewModel.workRoles.contains(prefs.workRole)
                      ? prefs.workRole
                      : PreferencesViewModel.workRoles.first,
                  dropdownColor: t.card,
                  borderRadius: BorderRadius.circular(12),
                  items: [
                    for (final role in PreferencesViewModel.workRoles)
                      DropdownMenuItem(
                        value: role,
                        child: Text(role, style: AppTheme.sansStyle(size: 13.5, color: t.ink)),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) prefs.updateProfile(workRole: v);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          HoverLiftCard(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'What personal preferences should Apsara consider in responses?',
                  style: AppTheme.serifStyle(size: 17, wght: 520, color: t.ink, height: 1.25),
                ),
                const SizedBox(height: 5),
                Text(
                  'Your preferences apply across all conversations alongside project-specific instructions.',
                  style: AppTheme.sansStyle(size: 12.8, wght: 415, color: t.inkMuted),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _prefsCtrl,
                  minLines: 4,
                  maxLines: 7,
                  onChanged: (v) => prefs.updateProfile(personalPreferences: v),
                  style: AppTheme.sansStyle(size: 13.5, wght: 420, color: t.ink, height: 1.5),
                  decoration: const InputDecoration(
                    hintText:
                        'e.g. Prefer concise diffs, strong static typing, Dart 3 pattern matching, and explain subtle trade-offs briefly.',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── 1. Appearance & Code Theme Studio Tab ─────────────────────────────────────

class _AppearanceAndCodeTab extends StatelessWidget {
  const _AppearanceAndCodeTab({required this.preferences});

  final PreferencesViewModel preferences;

  static const _sampleCode = '''// Live Code Theme Preview · Apsara Engine
class WorkspaceSession {
  const WorkspaceSession({required this.root, this.verified = true});

  final String root;
  final bool verified;

  Future<int> runCheck(List<String> command) async {
    final result = await Process.run(command.first, command.skip(1).toList());
    return result.exitCode; // 0 == verified clean
  }
}''';

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final brightness = Theme.of(context).brightness;

    return ListenableBuilder(
      listenable: preferences,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HoverLiftCard(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Color mode', style: AppTheme.serifStyle(size: 17.5, wght: 520, color: t.ink)),
                const SizedBox(height: 4),
                Text(
                  'Select warm parchment light mode, warm graphite dark mode, or sync with macOS.',
                  style: AppTheme.sansStyle(size: 12.8, wght: 415, color: t.inkMuted),
                ),
                const SizedBox(height: 14),
                SlidingPillSegmented<ThemeMode>(
                  items: const [ThemeMode.light, ThemeMode.dark, ThemeMode.system],
                  selected: preferences.themeMode,
                  iconBuilder: (m) => switch (m) {
                    ThemeMode.light => Icons.light_mode_outlined,
                    ThemeMode.dark => Icons.dark_mode_outlined,
                    ThemeMode.system => Icons.brightness_auto_outlined,
                  },
                  labelBuilder: (m) => switch (m) {
                    ThemeMode.light => 'Light',
                    ThemeMode.dark => 'Dark',
                    ThemeMode.system => 'Auto (System)',
                  },
                  onChanged: preferences.setThemeMode,
                ),
                const SizedBox(height: 20),
                Divider(color: t.border, height: 1),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.l10n.languageLabel,
                            style: AppTheme.serifStyle(size: 17, wght: 520, color: t.ink),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            context.l10n.languageSubtitle,
                            style: AppTheme.sansStyle(size: 12.5, wght: 415, color: t.inkMuted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    SlidingPillSegmented<AppLocale>(
                      items: AppLocale.values,
                      selected: preferences.locale,
                      compact: true,
                      labelBuilder: (l) => l.label,
                      onChanged: (loc) {
                        preferences.setLocale(loc);
                        ApsaraToast.show(
                          context,
                          loc == AppLocale.km ? 'បានប្តូរទៅភាសាខ្មែរ' : 'Switched to English',
                          icon: Icons.translate_rounded,
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Divider(color: t.border, height: 1),
                const SizedBox(height: 18),
                LayoutBuilder(
                  builder: (context, c) {
                    final wide = c.maxWidth >= 520;
                    final label = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Font style', style: AppTheme.serifStyle(size: 17, wght: 520, color: t.ink)),
                        const SizedBox(height: 3),
                        Text(
                          'Applied across the entire workspace, sidebar, headers, and conversations.',
                          style: AppTheme.sansStyle(size: 12.5, wght: 415, color: t.inkMuted),
                        ),
                      ],
                    );
                    final picker = SlidingPillSegmented<AppFontStyle>(
                      items: AppFontStyle.values,
                      selected: preferences.fontStyle,
                      compact: true,
                      labelBuilder: (f) => f.label,
                      onChanged: preferences.setFontStyle,
                    );
                    if (wide) {
                      return Row(
                        children: [
                          Expanded(child: label),
                          const SizedBox(width: 12),
                          picker,
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [label, const SizedBox(height: 12), picker],
                    );
                  },
                ),
                const SizedBox(height: 18),
                Divider(color: t.border, height: 1),
                const SizedBox(height: 18),
                LayoutBuilder(
                  builder: (context, c) {
                    final wide = c.maxWidth >= 520;
                    final label = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Interface text size (${(preferences.uiScale * 100).round()}%)',
                          style: AppTheme.serifStyle(size: 17, wght: 520, color: t.ink),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Scale typography compactly or comfortably across the whole desktop app.',
                          style: AppTheme.sansStyle(size: 12.5, wght: 415, color: t.inkMuted),
                        ),
                      ],
                    );
                    final presets = Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final (text, scale) in const [
                          ('85%', 0.85),
                          ('90%', 0.90),
                          ('100%', 1.00),
                          ('108%', 1.08),
                        ])
                          _ScalePresetChip(
                            label: text,
                            selected: (preferences.uiScale - scale).abs() < 0.015,
                            onTap: () => preferences.setUiScale(scale),
                          ),
                      ],
                    );
                    if (wide) {
                      return Row(
                        children: [
                          Expanded(child: label),
                          const SizedBox(width: 12),
                          presets,
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [label, const SizedBox(height: 12), presets],
                    );
                  },
                ),
                const SizedBox(height: 6),
                Slider(
                  min: 0.80,
                  max: 1.15,
                  divisions: 14,
                  activeColor: t.accent,
                  value: preferences.uiScale,
                  onChanged: preferences.setUiScale,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          // Code Syntax Theme Studio
          HoverLiftCard(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Code syntax theme', style: AppTheme.serifStyle(size: 18, wght: 520, color: t.ink)),
                const SizedBox(height: 4),
                Text(
                  'Applied across inline fenced code blocks, the Split-Pane Artifacts viewer, and approval diffs.',
                  style: AppTheme.sansStyle(size: 12.8, wght: 415, color: t.inkMuted),
                ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 560 ? 3 : 2;
                    const gap = 10.0;
                    final cardWidth = (constraints.maxWidth - (cols - 1) * gap) / cols;

                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final themeId in CodeThemeId.values)
                          SizedBox(
                            width: cardWidth,
                            child: _CodeThemeSwatchCard(
                              themeId: themeId,
                              palette: CodeThemePalette.resolve(themeId, brightness),
                              selected: preferences.codeTheme == themeId,
                              onTap: () => preferences.setCodeTheme(themeId),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 18),
                SyntaxCodeBlock(code: _sampleCode, language: 'dart'),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text(
                      'Code size (${preferences.codeFontSize.toStringAsFixed(1)}px)',
                      style: AppTheme.sansStyle(size: 13, wght: 510, color: t.ink),
                    ),
                    Expanded(
                      child: Slider(
                        min: 10.0,
                        max: 16.0,
                        divisions: 12,
                        activeColor: t.accent,
                        value: preferences.codeFontSize.clamp(10.0, 16.0),
                        onChanged: preferences.setCodeFontSize,
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: ApsaraSwitchRow(
                        dense: true,
                        title: 'Show line numbers',
                        value: preferences.showLineNumbers,
                        onChanged: preferences.setShowLineNumbers,
                      ),
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      child: ApsaraSwitchRow(
                        dense: true,
                        title: 'Wrap long lines',
                        value: preferences.wrapCodeLines,
                        onChanged: preferences.setWrapCodeLines,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CodeThemeSwatchCard extends StatefulWidget {
  const _CodeThemeSwatchCard({
    required this.themeId,
    required this.palette,
    required this.selected,
    required this.onTap,
  });

  final CodeThemeId themeId;
  final CodeThemePalette palette;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_CodeThemeSwatchCard> createState() => _CodeThemeSwatchCardState();
}

class _CodeThemeSwatchCardState extends State<_CodeThemeSwatchCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final p = widget.palette;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: ClaudeMotion.fast,
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: widget.selected ? t.subtle.withValues(alpha: 0.65) : t.canvas,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: widget.selected
                  ? t.accent
                  : (_hovered ? t.borderFocus : t.border),
              width: widget.selected ? 1.5 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Mini code editor window preview
              Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: p.background,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: p.border),
                ),
                child: Row(
                  children: [
                    for (final c in [p.keyword, p.function, p.string, p.type, p.number])
                      Container(
                        width: 10,
                        height: 10,
                        margin: const EdgeInsets.only(right: 5),
                        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.themeId.label,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.sansStyle(
                        size: 12.5,
                        wght: widget.selected ? 560 : 480,
                        color: t.ink,
                      ),
                    ),
                  ),
                  if (widget.selected) Icon(Icons.check_circle_rounded, size: 15, color: t.accent),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── 2. Providers & CLI Tab ────────────────────────────────────────────────────

class _ProvidersAndCliTab extends StatefulWidget {
  const _ProvidersAndCliTab({required this.platform});

  final PlatformViewModel platform;

  @override
  State<_ProvidersAndCliTab> createState() => _ProvidersAndCliTabState();
}

class _ProvidersAndCliTabState extends State<_ProvidersAndCliTab> {
  final _cliCtrl = TextEditingController();
  late final SettingsRepository _settings = context.read<SettingsRepository>();
  String? _detectedCliPath;
  bool _checkingCli = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<WorkspaceViewModel>().refreshProviders();
    });
    _settings.engineExecutable().then((v) {
      if (mounted) _cliCtrl.text = v ?? '';
      _probeCli(v);
    });
  }

  Future<void> _probeCli([String? configured]) async {
    if (!mounted) return;
    setState(() => _checkingCli = true);
    final found = await resolveEngineExecutable(configured: configured ?? _cliCtrl.text.trim());
    if (!mounted) return;
    setState(() {
      _detectedCliPath = found;
      _checkingCli = false;
    });
  }

  Future<void> _switchEngineMode(EngineMode nextMode) async {
    final prefs = context.read<PreferencesViewModel>();
    final engine = context.read<EngineRepository>();
    final workspaces = context.read<WorkspaceViewModel>();
    prefs.setEngineMode(nextMode);
    engine.setMode(nextMode);
    if (workspaces.current != null) {
      await workspaces.reconnect();
    }
    if (!mounted) return;
    ApsaraToast.show(
      context,
      nextMode == EngineMode.process
          ? 'Switched to Live CLI (apsara serve --stdio)'
          : 'Switched to Preview (Mock) engine',
      icon: nextMode == EngineMode.process ? Icons.terminal_rounded : Icons.auto_awesome_outlined,
    );
  }

  @override
  void dispose() {
    _cliCtrl.dispose();
    super.dispose();
  }

  Future<void> _promptKey(EngineProvider provider) async {
    final message = await showDialog<String>(
      context: context,
      builder: (_) => _ProviderKeyDialog(
        provider: provider,
        onSave: (key) => context.read<WorkspaceViewModel>().saveProviderKey(provider, key),
      ),
    );
    if (message != null && mounted) ApsaraToast.show(context, message, icon: Icons.key_rounded);
  }

  Future<void> _removeKey(EngineProvider provider) async {
    final workspaces = context.read<WorkspaceViewModel>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Remove the ${provider.name} key?',
          style: AppTheme.serifStyle(size: 19, wght: 510, color: ctx.tokens.ink),
        ),
        content: Text(
          'This deletes it from this computer. The key itself stays valid with ${provider.name}.',
          style: AppTheme.sansStyle(size: 12.8, wght: 420, color: ctx.tokens.inkMuted),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Remove key')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await workspaces.removeProviderKey(provider);
    } catch (_) {
      if (mounted) ApsaraToast.show(context, 'The key could not be removed.', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    final activeEngineMode = context.select<PreferencesViewModel, EngineMode>((p) => p.engineMode);
    final workspaces = context.watch<WorkspaceViewModel>();
    // The engine stores the keys, so there has to be a real one running.
    final providerNotice = activeEngineMode == EngineMode.mock
        ? 'Preview mode does not use API keys. Switch to the live CLI below to add yours.'
        : workspaces.status != ConnectionStatus.connected
            ? 'Open a project to manage API keys.'
            : workspaces.providers == null
                ? 'This version of the Apsara CLI cannot manage keys from here. Update it, or run `apsara login`.'
                : null;

    return ListenableBuilder(
      listenable: widget.platform,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HoverLiftCard(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Bring-Your-Own-Key Providers', style: AppTheme.serifStyle(size: 18, wght: 520, color: t.ink)),
                const SizedBox(height: 4),
                Text(
                  'Keys are saved on this computer in ~/.apsara/credentials.json and sent only to the provider they belong to.',
                  style: AppTheme.sansStyle(size: 12.8, wght: 415, color: t.inkMuted),
                ),
                const SizedBox(height: 16),
                if (providerNotice != null)
                  Text(providerNotice, style: AppTheme.sansStyle(size: 12.8, wght: 460, color: t.ink))
                else
                  for (final p in workspaces.providers ?? const <EngineProvider>[])
                    _ProviderRow(
                      provider: p,
                      onEdit: () => _promptKey(p),
                      onRemove: () => _removeKey(p),
                    ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          HoverLiftCard(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Apsara Python CLI executable',
                        style: AppTheme.serifStyle(size: 17.5, wght: 520, color: t.ink),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: activeEngineMode == EngineMode.process
                            ? t.success.withValues(alpha: 0.14)
                            : t.subtle,
                        borderRadius: BorderRadius.circular(ApsaraRadius.pill),
                      ),
                      child: Text(
                        activeEngineMode == EngineMode.mock ? l10n.previewModeLabel : l10n.liveModeLabel,
                        style: AppTheme.sansStyle(
                          size: 11.5,
                          wght: 520,
                          color: activeEngineMode == EngineMode.process ? t.success : t.inkMuted,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Switch between the in-process preview showcase and the real `apsara serve --stdio` Python runtime at any time.',
                  style: AppTheme.sansStyle(size: 12.8, wght: 415, color: t.inkMuted),
                ),
                const SizedBox(height: 14),
                SlidingPillSegmented<EngineMode>(
                  items: const [EngineMode.mock, EngineMode.process],
                  selected: activeEngineMode,
                  iconBuilder: (m) => m == EngineMode.mock ? Icons.auto_awesome_outlined : Icons.terminal_rounded,
                  labelBuilder: (m) => m == EngineMode.mock ? l10n.previewModeLabel : l10n.liveModeLabel,
                  onChanged: _switchEngineMode,
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _cliCtrl,
                        onChanged: (v) {
                          _settings.setEngineExecutable(v);
                          _probeCli(v);
                        },
                        style: AppTheme.monoStyle(size: 12.5, wght: 430, color: t.ink),
                        decoration: const InputDecoration(
                          hintText: 'Auto-detect (~/.local/bin/apsara, Homebrew, sibling .venv, PATH)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: _checkingCli ? null : () => _probeCli(),
                      icon: const Icon(Icons.radar_rounded, size: 14.5),
                      label: Text(_checkingCli ? 'Checking…' : 'Detect CLI'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    PixelStatusLed(
                      color: _detectedCliPath != null ? t.success : t.inkFaint,
                      size: 5.5,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        _detectedCliPath != null
                            ? 'Detected: $_detectedCliPath'
                            : 'Not found on PATH — install `apsara-agentic` or paste the path above.',
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.monoStyle(
                          size: 11.2,
                          wght: 440,
                          color: _detectedCliPath != null ? t.success : t.inkFaint,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProviderRow extends StatelessWidget {
  const _ProviderRow({required this.provider, required this.onEdit, required this.onRemove});

  final EngineProvider provider;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final p = provider;
    final fromEnvironment = p.source == 'environment';
    final status = p.local ? (p.ready ? 'Running' : 'Not running') : (p.ready ? 'Key set' : 'Not set');
    final detail = p.local
        ? (p.ready ? 'No key needed' : 'No key needed. Open Ollama to use local models.')
        : fromEnvironment
            ? 'Set by ${p.envVar} in your shell or project .env. Change it there.'
            : p.envVar;
    final buttonStyle = OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      minimumSize: Size.zero,
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: t.canvas,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(p.name, style: AppTheme.sansStyle(size: 13.5, wght: 550, color: t.ink)),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: p.ready ? t.success.withValues(alpha: 0.14) : t.subtle,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        status,
                        style: AppTheme.sansStyle(size: 10.5, wght: 540, color: p.ready ? t.success : t.inkFaint),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(detail, style: AppTheme.sansStyle(size: 12, wght: 415, color: t.inkMuted)),
              ],
            ),
          ),
          if (!p.local && !fromEnvironment) ...[
            if (p.ready) ...[
              TextButton(onPressed: onRemove, child: const Text('Remove')),
              const SizedBox(width: 6),
            ],
            OutlinedButton(style: buttonStyle, onPressed: onEdit, child: Text(p.ready ? 'Replace' : 'Add key')),
          ],
        ],
      ),
    );
  }
}

/// Asks for a key and stays open with the reason when the engine refuses it.
class _ProviderKeyDialog extends StatefulWidget {
  const _ProviderKeyDialog({required this.provider, required this.onSave});

  final EngineProvider provider;
  final Future<String> Function(String key) onSave;

  @override
  State<_ProviderKeyDialog> createState() => _ProviderKeyDialogState();
}

class _ProviderKeyDialogState extends State<_ProviderKeyDialog> {
  final _ctrl = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_ctrl.text.trim().isEmpty) {
      setState(() => _error = 'Paste your API key first.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final message = await widget.onSave(_ctrl.text);
      if (mounted) Navigator.of(context).pop(message);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.toString().replaceFirst('Bad state: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AlertDialog(
      title: Text(
        '${widget.provider.name} API key',
        style: AppTheme.serifStyle(size: 19, wght: 510, color: t.ink),
      ),
      content: SizedBox(
        width: 410,
        child: TextField(
          controller: _ctrl,
          autofocus: true,
          obscureText: true,
          enableSuggestions: false,
          autocorrect: false,
          onSubmitted: (_) => _save(),
          style: AppTheme.monoStyle(size: 12.5, color: t.ink),
          decoration: InputDecoration(
            labelText: widget.provider.envVar,
            hintText: 'Paste API key…',
            errorText: _error,
            errorMaxLines: 4,
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Saving…' : 'Save key')),
      ],
    );
  }
}

// ── 3. Permissions Tab ────────────────────────────────────────────────────────

class _PermissionsTab extends StatelessWidget {
  const _PermissionsTab({required this.platform});

  final PlatformViewModel platform;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ListenableBuilder(
      listenable: platform,
      builder: (context, _) => HoverLiftCard(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Safety, Checkpoints & Governance', style: AppTheme.serifStyle(size: 18, wght: 520, color: t.ink)),
            const SizedBox(height: 5),
            Text(
              'Every workspace write creates an automatic turn checkpoint before touching disk so changes can be undone.',
              style: AppTheme.sansStyle(size: 12.8, wght: 415, color: t.inkMuted),
            ),
            const SizedBox(height: 18),
            ApsaraSwitchRow(
              title: 'Enable Remote Phone tunnel',
              subtitle: 'Allow paired phones to observe turns over E2EE relay',
              value: platform.remoteRelayActive,
              onChanged: platform.setRemoteRelayActive,
            ),
            Divider(color: t.border),
            ApsaraSwitchRow(
              title: 'Forward approvals to paired phone',
              subtitle: 'Approve or deny file writes from iOS/Android notifications',
              value: platform.mobilePushApprovals,
              onChanged: platform.setMobilePushApprovals,
            ),
            Divider(color: t.border),
            ApsaraSwitchRow(
              title: 'Allow remote verification commands',
              subtitle: 'Permit allowlisted test/lint commands initiated remotely',
              value: platform.allowRemoteTerminal,
              onChanged: platform.setAllowRemoteTerminal,
            ),
            Divider(color: t.border),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Mockup showcase dataset', style: AppTheme.sansStyle(size: 13.5, wght: 520, color: t.ink)),
                      const SizedBox(height: 2),
                      Text(
                        'Restore all demo projects, multi-language threads, artifacts, and pending approval cards.',
                        style: AppTheme.sansStyle(size: 12, color: t.inkFaint),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: () {
                    final chat = context.read<ChatViewModel>();
                    final ws = context.read<WorkspaceViewModel>();
                    platform.seedProjectInstructions(DemoSeedData.projectInstructions);
                    ws.load(
                      demoSeedPaths: DemoSeedData.demoWorkspaces,
                      autoOpenPath: DemoSeedData.cliWorkspace,
                    );
                    chat.seedDemoData(
                      threadsByWorkspace: DemoSeedData.buildWorkspaceThreads(),
                      initialWorkspace: DemoSeedData.cliWorkspace,
                      approvalThreadId: 'demo-cli-approval',
                      demoApproval: DemoSeedData.demoPendingApproval(),
                      openFirstThread: true,
                    );
                    platform.closeSettings();
                  },
                  icon: const Icon(Icons.auto_fix_high_rounded, size: 15),
                  label: const Text('Reload showcase'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── 4. Shortcuts Tab ──────────────────────────────────────────────────────────

class _ShortcutsTab extends StatelessWidget {
  const _ShortcutsTab();

  static const _shortcuts = [
    ('New chat', '⌘ N'),
    ('Search chats & commands', '⌘ K'),
    ('Toggle sidebar', '⌘ B'),
    ('Open settings & profile', '⌘ ,'),
    ('Jump to Chat / Projects / Plugins / Automations / Remote', '⌘ 1 – 5'),
    ('Approve gated action', '⌘ ↵'),
    ('Deny gated action', 'Esc'),
    ('Send prompt', 'Enter'),
    ('Insert newline', '⇧ Enter'),
  ];

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return HoverLiftCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Keyboard Shortcuts', style: AppTheme.serifStyle(size: 18, wght: 520, color: t.ink)),
          const SizedBox(height: 14),
          for (final (label, keys) in _shortcuts)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(label, style: AppTheme.sansStyle(size: 13.5, wght: 430, color: t.ink)),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                    decoration: BoxDecoration(
                      color: t.subtle,
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: t.border),
                    ),
                    child: Text(keys, style: AppTheme.monoStyle(size: 11.5, wght: 520, color: t.inkSecondary)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ScalePresetChip extends StatelessWidget {
  const _ScalePresetChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return GestureDetector(
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: AnimatedContainer(
          duration: ClaudeMotion.fast,
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: selected ? t.accent.withValues(alpha: 0.14) : t.subtle,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? t.accent.withValues(alpha: 0.45) : t.border,
            ),
          ),
          child: Text(
            label,
            style: AppTheme.monoStyle(
              size: 11.5,
              wght: selected ? 600 : 460,
              color: selected ? t.accent : t.inkSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
