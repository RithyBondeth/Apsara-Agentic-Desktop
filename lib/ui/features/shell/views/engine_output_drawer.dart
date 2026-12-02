import 'dart:async';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../../../../data/repositories/engine_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apsara_widgets.dart';
import '../../settings/view_models/preferences_view_model.dart';
import '../../workspace/view_models/workspace_view_model.dart';

enum _LogFilter {
  all('All'),
  rpc('RPC'),
  tools('Tools'),
  errors('Errors');

  const _LogFilter(this.label);
  final String label;
}

class _LogLine {
  const _LogLine({
    required this.timestamp,
    required this.channel,
    required this.message,
    this.isError = false,
  });

  final String timestamp;
  final String channel; // 'RPC' | 'TOOL' | 'SYS' | 'ERR'
  final String message;
  final bool isError;
}

/// Collapsible, drag-resizable bottom drawer (`⌘J`) displaying live `apsara serve --stdio`
/// stderr diagnostics, JSON-RPC lifecycle events, and tool execution traces.
class EngineOutputDrawer extends StatefulWidget {
  const EngineOutputDrawer({
    super.key,
    required this.height,
    required this.isMock,
    required this.workspacePath,
    required this.onResizeDelta,
    required this.onResetHeight,
    required this.onClose,
  });

  final double height;
  final bool isMock;
  final String? workspacePath;
  final ValueChanged<double> onResizeDelta;
  final VoidCallback onResetHeight;
  final VoidCallback onClose;

  @override
  State<EngineOutputDrawer> createState() => _EngineOutputDrawerState();
}

class _EngineOutputDrawerState extends State<EngineOutputDrawer> {
  final List<_LogLine> _entries = [];
  final _scroll = ScrollController();
  StreamSubscription<String>? _sub;
  _LogFilter _filter = _LogFilter.all;
  bool _resizeHovered = false;

  @override
  void initState() {
    super.initState();
    _seedInitialLogs();
    final engine = context.read<EngineRepository>();
    _sub = engine.logs.listen(_appendRawLine);
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    _scroll.dispose();
    super.dispose();
  }

  static String _nowStamp() {
    final now = DateTime.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final ss = now.second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }

  void _seedInitialLogs() {
    final ws = widget.workspacePath != null ? p.basename(widget.workspacePath!) : 'workspace';
    final stamp = _nowStamp();
    if (widget.isMock) {
      _entries.addAll([
        _LogLine(
          timestamp: stamp,
          channel: 'SYS',
          message: 'Apsara Desktop 0.1.0 connected to in-process showcase engine ($ws)',
        ),
        _LogLine(
          timestamp: stamp,
          channel: 'RPC',
          message: '--> initialize {protocolVersion: 0, client: "apsara-desktop"}',
        ),
        _LogLine(
          timestamp: stamp,
          channel: 'RPC',
          message: '<-- ok {engine: "apsara-mock", model: "opencode/space-bunny-free"}',
        ),
        _LogLine(
          timestamp: stamp,
          channel: 'TOOL',
          message: 'MCP registry ready · 3 servers active (github-mcp, playwright-browser, postgres-inspector)',
        ),
      ]);
    } else {
      _entries.add(
        _LogLine(
          timestamp: stamp,
          channel: 'SYS',
          message: 'Listening to `apsara serve --stdio` stderr stream ($ws)…',
        ),
      );
    }
  }

  void _appendRawLine(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || !mounted) return;
    final lower = trimmed.toLowerCase();
    final isErr = lower.contains('error') || lower.contains('traceback') || lower.contains('exception');
    final channel = isErr
        ? 'ERR'
        : (lower.contains('rpc') || lower.contains('json') || lower.contains('turn/'))
            ? 'RPC'
            : (lower.contains('tool') || lower.contains('mcp'))
                ? 'TOOL'
                : 'SYS';
    setState(() {
      _entries.add(_LogLine(
        timestamp: _nowStamp(),
        channel: channel,
        message: trimmed,
        isError: isErr,
      ));
      if (_entries.length > 400) {
        _entries.removeRange(0, _entries.length - 400);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  List<_LogLine> get _filtered => switch (_filter) {
        _LogFilter.all => _entries,
        _LogFilter.rpc => _entries.where((e) => e.channel == 'RPC').toList(),
        _LogFilter.tools => _entries.where((e) => e.channel == 'TOOL').toList(),
        _LogFilter.errors => _entries.where((e) => e.isError || e.channel == 'ERR').toList(),
      };

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final prefs = context.watch<PreferencesViewModel>();
    final workspaces = context.watch<WorkspaceViewModel>();
    final palette = prefs.resolveCodePalette(Theme.of(context).brightness);
    final rows = _filtered;
    final allText = rows.map((e) => '[${e.timestamp}] [${e.channel}] ${e.message}').join('\n');

    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        color: palette.background,
        border: Border(top: BorderSide(color: t.borderStrong)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Drag handle to resize drawer height
          MouseRegion(
            cursor: SystemMouseCursors.resizeRow,
            onEnter: (_) => setState(() => _resizeHovered = true),
            onExit: (_) => setState(() => _resizeHovered = false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onDoubleTap: widget.onResetHeight,
              onVerticalDragUpdate: (d) => widget.onResizeDelta(d.delta.dy),
              child: Container(
                height: 6,
                alignment: Alignment.center,
                color: Colors.transparent,
                child: AnimatedContainer(
                  duration: ClaudeMotion.fast,
                  width: _resizeHovered ? 48 : 28,
                  height: _resizeHovered ? 2.5 : 1.5,
                  decoration: BoxDecoration(
                    color: _resizeHovered ? t.accent : t.borderStrong.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
          ),
          // Header strip
          Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: palette.headerBg,
              border: Border(bottom: BorderSide(color: palette.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.terminal_rounded, size: 14, color: t.accent),
                        const SizedBox(width: 7),
                        Text(
                          'Engine Output',
                          style: AppTheme.sansStyle(size: 12, wght: 580, color: palette.plain),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: (workspaces.status == ConnectionStatus.connected ? t.success : t.inkFaint)
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 5.5,
                                height: 5.5,
                                decoration: BoxDecoration(
                                  color: workspaces.status == ConnectionStatus.connected ? t.success : t.inkFaint,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                widget.isMock ? 'mock stdio' : 'apsara serve',
                                style: AppTheme.monoStyle(
                                  size: 10.5,
                                  wght: 520,
                                  color: workspaces.status == ConnectionStatus.connected ? t.success : palette.comment,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        for (final f in _LogFilter.values) ...[
                          _FilterChip(
                            label: f.label,
                            selected: _filter == f,
                            textColor: palette.plain,
                            mutedColor: palette.comment,
                            accent: t.accent,
                            onTap: () => setState(() => _filter = f),
                          ),
                          const SizedBox(width: 4),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                CopyIconButton(textToCopy: allText, size: 13.5),
                const SizedBox(width: 2),
                ChromeIconButton(
                  icon: Icons.delete_sweep_outlined,
                  size: 15,
                  tooltip: 'Clear output',
                  onPressed: () {
                    setState(_entries.clear);
                    ApsaraToast.show(context, 'Cleared engine output', icon: Icons.delete_sweep_outlined);
                  },
                ),
                const SizedBox(width: 2),
                ChromeIconButton(
                  icon: Icons.close_rounded,
                  size: 15,
                  tooltip: 'Hide output drawer (⌘J)',
                  onPressed: widget.onClose,
                ),
              ],
            ),
          ),
          // Log stream viewport
          Expanded(
            child: rows.isEmpty
                ? Center(
                    child: Text(
                      'No matching engine log entries.',
                      style: AppTheme.monoStyle(size: 12, wght: 420, color: palette.comment),
                    ),
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    itemCount: rows.length,
                    itemBuilder: (context, i) {
                      final line = rows[i];
                      final badgeColor = switch (line.channel) {
                        'ERR' => t.danger,
                        'RPC' => palette.keyword,
                        'TOOL' => palette.function,
                        _ => palette.comment,
                      };
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              line.timestamp,
                              style: AppTheme.monoStyle(size: 11.5, wght: 420, color: palette.gutterText),
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                              width: 40,
                              child: Text(
                                line.channel,
                                style: AppTheme.monoStyle(size: 11, wght: 620, color: badgeColor),
                              ),
                            ),
                            Expanded(
                              child: SelectableText(
                                line.message,
                                style: AppTheme.monoStyle(
                                  size: 12,
                                  wght: 420,
                                  color: line.isError ? t.danger : palette.plain,
                                  height: 1.45,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.textColor,
    required this.mutedColor,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color textColor;
  final Color mutedColor;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: AnimatedContainer(
          duration: ClaudeMotion.fast,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: selected ? accent.withValues(alpha: 0.16) : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            label,
            style: AppTheme.sansStyle(
              size: 11.5,
              wght: selected ? 600 : 450,
              color: selected ? accent : mutedColor,
            ),
          ),
        ),
      ),
    );
  }
}
