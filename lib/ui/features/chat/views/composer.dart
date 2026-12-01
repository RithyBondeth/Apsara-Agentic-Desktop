import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../../../../domain/models/engine_info.dart';
import '../../../core/theme/app_theme.dart';
import '../view_models/chat_view_model.dart';

/// Claude Desktop floating rounded composer card with:
/// - Auto-growing prompt input
/// - Project folder / attach button (`+` or `📁 folder`)
/// - Search & Tools (MCP) popover toggle with active count badge
/// - Extended Thinking toggle pill
/// - Writing Style selector (`Normal`, `Concise`, `Explanatory`, `Formal`)
/// - Model selector popover + terracotta Send / Stop button
class Composer extends StatefulWidget {
  const Composer({
    super.key,
    required this.enabled,
    required this.running,
    required this.workspacePath,
    required this.models,
    required this.selectedModel,
    required this.extendedThinking,
    required this.responseStyle,
    required this.connectors,
    required this.onToggleThinking,
    required this.onSelectStyle,
    required this.onToggleConnector,
    required this.onPickWorkspace,
    required this.onSelectModel,
    required this.onSend,
    required this.onStop,
    this.placeholder = 'How can I help you today?',
    this.minLines = 1,
  });

  final bool enabled;
  final bool running;
  final String? workspacePath;
  final List<EngineModel> models;
  final String? selectedModel;
  final bool extendedThinking;
  final ResponseStyle responseStyle;
  final List<LocalToolConnector> connectors;
  final VoidCallback onToggleThinking;
  final ValueChanged<ResponseStyle> onSelectStyle;
  final ValueChanged<String> onToggleConnector;
  final VoidCallback? onPickWorkspace;
  final ValueChanged<String>? onSelectModel;
  final ValueChanged<String> onSend;
  final VoidCallback onStop;
  final String placeholder;
  final int minLines;

  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends State<Composer> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  bool _focused = false;
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
    _focus.addListener(() => setState(() => _focused = _focus.hasFocus));
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text;
    if (!widget.enabled || widget.running || text.trim().isEmpty) return;
    widget.onSend(text);
    _controller.clear();
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasText = _controller.text.trim().isNotEmpty;
    final canSend = widget.enabled && !widget.running && hasText;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: ClaudeMotion.medium,
        curve: ClaudeMotion.springOut,
        decoration: BoxDecoration(
          color: t.bg000,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: _focused
                ? t.borderFocus
                : _hovered
                    ? t.borderStrong
                    : t.border,
            width: 0.9,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: isDark
                    ? (_focused ? 0.36 : 0.22)
                    : (_focused ? 0.075 : 0.04),
              ),
              blurRadius: _focused ? 28 : 18,
              offset: Offset(0, _focused ? 6 : 3),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CallbackShortcuts(
              bindings: {const SingleActivator(LogicalKeyboardKey.enter): _submit},
              child: TextField(
                controller: _controller,
                focusNode: _focus,
                enabled: widget.enabled,
                autofocus: true,
                minLines: widget.minLines,
                maxLines: 8,
                keyboardType: TextInputType.multiline,
                style: AppTheme.sansStyle(size: 15, wght: 420, color: t.ink, height: 1.5),
                decoration: InputDecoration(
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
                  hintText: widget.placeholder,
                  hintStyle: AppTheme.sansStyle(size: 15, wght: 405, color: t.inkFaint, height: 1.5),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(11, 2, 11, 10),
              child: Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _WorkspaceAttachButton(
                            workspacePath: widget.workspacePath,
                            onTap: widget.running ? null : widget.onPickWorkspace,
                          ),
                          const SizedBox(width: 5),
                          _ToolsConnectorButton(
                            connectors: widget.connectors,
                            onToggle: widget.onToggleConnector,
                          ),
                          const SizedBox(width: 5),
                          _ExtendedThinkingButton(
                            active: widget.extendedThinking,
                            onTap: widget.onToggleThinking,
                          ),
                          const SizedBox(width: 5),
                          _StylePickerButton(
                            selected: widget.responseStyle,
                            onSelected: widget.onSelectStyle,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (widget.models.isNotEmpty) ...[
                    _ClaudeModelSelector(
                      models: widget.models,
                      selectedModel: widget.selectedModel,
                      onSelected: widget.running ? null : widget.onSelectModel,
                    ),
                    const SizedBox(width: 6),
                  ],
                  _SendOrStopButton(
                    running: widget.running,
                    canSend: canSend,
                    onSend: _submit,
                    onStop: widget.onStop,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkspaceAttachButton extends StatefulWidget {
  const _WorkspaceAttachButton({required this.workspacePath, required this.onTap});

  final String? workspacePath;
  final VoidCallback? onTap;

  @override
  State<_WorkspaceAttachButton> createState() => _WorkspaceAttachButtonState();
}

class _WorkspaceAttachButtonState extends State<_WorkspaceAttachButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final hasWorkspace = widget.workspacePath != null;
    final label = hasWorkspace ? p.basename(widget.workspacePath!) : 'Select project folder';

    return Tooltip(
      message: widget.workspacePath ?? 'Open a local project folder',
      child: MouseRegion(
        cursor: widget.onTap != null ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: ClaudeMotion.fast,
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 9.5),
            decoration: BoxDecoration(
              color: _hovered
                  ? t.subtle
                  : hasWorkspace
                      ? t.subtle.withValues(alpha: 0.6)
                      : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: hasWorkspace ? Colors.transparent : t.border,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  hasWorkspace ? Icons.folder_outlined : Icons.add_rounded,
                  size: 16,
                  color: _hovered ? t.ink : t.inkMuted,
                ),
                const SizedBox(width: 5.5),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 145),
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.sansStyle(
                      size: 12.5,
                      wght: 470,
                      color: _hovered ? t.ink : t.inkMuted,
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

/// Claude Desktop's Search & Tools (MCP) slider button + popover.
class _ToolsConnectorButton extends StatefulWidget {
  const _ToolsConnectorButton({required this.connectors, required this.onToggle});

  final List<LocalToolConnector> connectors;
  final ValueChanged<String> onToggle;

  @override
  State<_ToolsConnectorButton> createState() => _ToolsConnectorButtonState();
}

class _ToolsConnectorButtonState extends State<_ToolsConnectorButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final enabledCount = widget.connectors.where((c) => c.enabled).length;

    return PopupMenuButton<String>(
      tooltip: 'Search and tools',
      offset: const Offset(0, -10),
      position: PopupMenuPosition.over,
      onSelected: widget.onToggle,
      itemBuilder: (ctx) => [
        PopupMenuItem<String>(
          enabled: false,
          height: 30,
          child: Text(
            'Workspace & MCP tools',
            style: AppTheme.sansStyle(size: 11.5, wght: 560, color: t.inkFaint),
          ),
        ),
        for (final c in widget.connectors)
          PopupMenuItem<String>(
            value: c.id,
            height: 44,
            child: SizedBox(
              width: 230,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(c.name, style: AppTheme.sansStyle(size: 13, wght: 500, color: t.ink)),
                        Text(c.description, style: AppTheme.sansStyle(size: 11, wght: 410, color: t.inkFaint)),
                      ],
                    ),
                  ),
                  Icon(
                    c.enabled ? Icons.toggle_on_rounded : Icons.toggle_off_outlined,
                    size: 26,
                    color: c.enabled ? t.thinkingAccent : t.inkFaint,
                  ),
                ],
              ),
            ),
          ),
      ],
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedContainer(
          duration: ClaudeMotion.fast,
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 8.5),
          decoration: BoxDecoration(
            color: _hovered ? t.subtle : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: t.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.tune_rounded, size: 15.5, color: _hovered ? t.ink : t.inkMuted),
              if (enabledCount > 0) ...[
                const SizedBox(width: 5),
                Text(
                  '$enabledCount',
                  style: AppTheme.sansStyle(size: 11.5, wght: 540, color: t.thinkingAccent),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Claude Desktop's Extended Thinking toggle button.
class _ExtendedThinkingButton extends StatefulWidget {
  const _ExtendedThinkingButton({required this.active, required this.onTap});

  final bool active;
  final VoidCallback onTap;

  @override
  State<_ExtendedThinkingButton> createState() => _ExtendedThinkingButtonState();
}

class _ExtendedThinkingButtonState extends State<_ExtendedThinkingButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final fg = widget.active ? t.thinkingAccent : (_hovered ? t.ink : t.inkMuted);

    return Tooltip(
      message: widget.active ? 'Extended thinking: On' : 'Extended thinking: Off',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: ClaudeMotion.fast,
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 8.5),
            decoration: BoxDecoration(
              color: widget.active
                  ? t.thinkingAccent.withValues(alpha: 0.11)
                  : (_hovered ? t.subtle : Colors.transparent),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: widget.active ? t.thinkingAccent.withValues(alpha: 0.38) : t.border,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.schedule_rounded, size: 15.5, color: fg),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Claude Desktop's writing style picker (`Normal`, `Concise`, `Explanatory`, `Formal`).
class _StylePickerButton extends StatefulWidget {
  const _StylePickerButton({required this.selected, required this.onSelected});

  final ResponseStyle selected;
  final ValueChanged<ResponseStyle> onSelected;

  @override
  State<_StylePickerButton> createState() => _StylePickerButtonState();
}

class _StylePickerButtonState extends State<_StylePickerButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final customized = widget.selected != ResponseStyle.normal;

    return PopupMenuButton<ResponseStyle>(
      tooltip: 'Choose style',
      offset: const Offset(0, -10),
      position: PopupMenuPosition.over,
      onSelected: widget.onSelected,
      itemBuilder: (ctx) => [
        PopupMenuItem<ResponseStyle>(
          enabled: false,
          height: 30,
          child: Text('Choose style', style: AppTheme.sansStyle(size: 11.5, wght: 560, color: t.inkFaint)),
        ),
        for (final s in ResponseStyle.values)
          PopupMenuItem<ResponseStyle>(
            value: s,
            height: 44,
            child: SizedBox(
              width: 210,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(s.label, style: AppTheme.sansStyle(size: 13, wght: 500, color: t.ink)),
                        Text(s.description, style: AppTheme.sansStyle(size: 11, wght: 410, color: t.inkFaint)),
                      ],
                    ),
                  ),
                  if (s == widget.selected) Icon(Icons.check_rounded, size: 16, color: t.accent),
                ],
              ),
            ),
          ),
      ],
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedContainer(
          duration: ClaudeMotion.fast,
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 8.5),
          decoration: BoxDecoration(
            color: customized
                ? t.thinkingAccent.withValues(alpha: 0.11)
                : (_hovered ? t.subtle : Colors.transparent),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: customized ? t.thinkingAccent.withValues(alpha: 0.38) : t.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.draw_outlined,
                size: 15.5,
                color: customized ? t.thinkingAccent : (_hovered ? t.ink : t.inkMuted),
              ),
              if (customized) ...[
                const SizedBox(width: 5),
                Text(
                  widget.selected.label,
                  style: AppTheme.sansStyle(size: 12, wght: 500, color: t.thinkingAccent),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Popover model selector styled after Claude Desktop's model picker.
class _ClaudeModelSelector extends StatefulWidget {
  const _ClaudeModelSelector({
    required this.models,
    required this.selectedModel,
    required this.onSelected,
  });

  final List<EngineModel> models;
  final String? selectedModel;
  final ValueChanged<String>? onSelected;

  @override
  State<_ClaudeModelSelector> createState() => _ClaudeModelSelectorState();
}

class _ClaudeModelSelectorState extends State<_ClaudeModelSelector> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final active = widget.models.where((m) => m.id == widget.selectedModel).firstOrNull ?? widget.models.first;

    return PopupMenuButton<String>(
      enabled: widget.onSelected != null,
      tooltip: 'Select model',
      offset: const Offset(0, -10),
      position: PopupMenuPosition.over,
      onSelected: widget.onSelected,
      itemBuilder: (context) => [
        for (final m in widget.models)
          PopupMenuItem<String>(
            value: m.id,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: SizedBox(
              width: 245,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                m.label,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.serifStyle(
                                  size: 14.5,
                                  wght: m.id == active.id ? 540 : 440,
                                  color: t.ink,
                                  height: 1.25,
                                ),
                              ),
                            ),
                            if (m.free) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: t.subtle,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  'Free',
                                  style: AppTheme.sansStyle(size: 10.5, wght: 520, color: t.inkMuted),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          m.provider.isEmpty ? m.id : m.provider,
                          style: AppTheme.sansStyle(size: 11.5, wght: 410, color: t.inkFaint, height: 1.25),
                        ),
                      ],
                    ),
                  ),
                  if (m.id == active.id) Icon(Icons.check_rounded, size: 17, color: t.thinkingAccent),
                ],
              ),
            ),
          ),
      ],
      child: MouseRegion(
        cursor: widget.onSelected != null ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedContainer(
          duration: ClaudeMotion.fast,
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(
            color: _hovered ? t.subtle.withValues(alpha: 0.7) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                active.label,
                style: AppTheme.serifStyle(
                  size: 13.8,
                  wght: 460,
                  color: _hovered ? t.ink : t.inkMuted,
                  height: 1.2,
                ),
              ),
              const SizedBox(width: 3),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 16,
                color: _hovered ? t.ink : t.inkMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SendOrStopButton extends StatefulWidget {
  const _SendOrStopButton({
    required this.running,
    required this.canSend,
    required this.onSend,
    required this.onStop,
  });

  final bool running;
  final bool canSend;
  final VoidCallback onSend;
  final VoidCallback onStop;

  @override
  State<_SendOrStopButton> createState() => _SendOrStopButtonState();
}

class _SendOrStopButtonState extends State<_SendOrStopButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final interactive = widget.running || widget.canSend;

    final Color bg;
    final Color fg;
    if (widget.running) {
      bg = _hovered ? t.ink : t.subtle;
      fg = _hovered ? t.canvas : t.ink;
    } else if (widget.canSend) {
      bg = _hovered ? t.accentHover : t.accent;
      fg = Colors.white;
    } else {
      bg = t.subtle.withValues(alpha: 0.75);
      fg = t.inkFaint;
    }

    return Tooltip(
      message: widget.running ? 'Stop response' : 'Send message (Enter)',
      child: MouseRegion(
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
          onTap: widget.running ? widget.onStop : (widget.canSend ? widget.onSend : null),
          child: AnimatedScale(
            scale: _pressed ? 0.91 : 1.0,
            duration: ClaudeMotion.micro,
            curve: ClaudeMotion.springOut,
            child: AnimatedContainer(
              duration: ClaudeMotion.fast,
              curve: ClaudeMotion.smooth,
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(widget.running ? 16 : 10),
              ),
              alignment: Alignment.center,
              child: AnimatedSwitcher(
                duration: ClaudeMotion.fast,
                transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
                child: Icon(
                  widget.running ? Icons.stop_rounded : Icons.arrow_upward_rounded,
                  key: ValueKey(widget.running),
                  size: 17,
                  color: fg,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
