import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../data/repositories/engine_repository.dart';
import '../../../../data/services/json_rpc_peer.dart';
import '../../../../data/services/workspace_git_service.dart';
import '../../../../domain/models/workspace_changes.dart';

enum ChangesInspectorTab { changes, checkpoints }

/// Manages working-tree Git diffs and reversible agent turn checkpoints.
class WorkspaceChangesViewModel extends ChangeNotifier {
  WorkspaceChangesViewModel({this.demoFallback = true, this._engine}) : _isDemo = demoFallback {
    if (demoFallback) {
      _checkpoints = WorkspaceGitService.demoCheckpoints();
    }
  }

  final bool demoFallback;
  final EngineRepository? _engine;
  bool _isDemo;
  int _refreshId = 0;
  bool _paneOpen = false;
  ChangesInspectorTab _tab = ChangesInspectorTab.changes;
  String? _workspacePath;
  String? _branch;
  List<WorkspaceFileChange> _changes = const [];
  List<TurnCheckpointSnapshot> _checkpoints = const [];
  final Set<String> _stagedPaths = {};
  String? _selectedPath;
  bool _loading = false;
  bool _committing = false;

  bool get paneOpen => _paneOpen;
  ChangesInspectorTab get tab => _tab;
  String? get branch => _branch;
  List<WorkspaceFileChange> get changes => List.unmodifiable(_changes);
  List<TurnCheckpointSnapshot> get checkpoints => List.unmodifiable(_checkpoints);
  Set<String> get stagedPaths => Set.unmodifiable(_stagedPaths);
  bool get loading => _loading;
  bool get committing => _committing;

  /// True while showing showcase data, which no action writes to disk.
  bool get isDemo => _isDemo;

  bool isStaged(String path) => _stagedPaths.contains(path);

  void toggleStage(String path) {
    if (!_stagedPaths.remove(path)) {
      _stagedPaths.add(path);
    }
    notifyListeners();
  }

  WorkspaceFileChange? get selectedChange =>
      _changes.where((c) => c.path == _selectedPath).firstOrNull ?? _changes.firstOrNull;

  int get totalAdditions => _changes.fold(0, (sum, c) => sum + c.additions);
  int get totalDeletions => _changes.fold(0, (sum, c) => sum + c.deletions);

  void togglePane({bool? open, ChangesInspectorTab? initialTab}) {
    final next = open ?? !_paneOpen;
    _paneOpen = next;
    if (initialTab != null) _tab = initialTab;
    if (_paneOpen && _changes.isEmpty) {
      unawaited(refresh(_workspacePath));
    }
    notifyListeners();
  }

  void setTab(ChangesInspectorTab next) {
    if (_tab == next) return;
    _tab = next;
    notifyListeners();
  }

  void selectFile(String path) {
    if (_selectedPath == path) return;
    _selectedPath = path;
    notifyListeners();
  }

  Future<void> refresh(String? workspacePath) async {
    _workspacePath = workspacePath;
    _loading = true;
    notifyListeners();

    final id = ++_refreshId;
    final snapshot = await WorkspaceGitService.inspectWorkspace(
      workspacePath,
      allowDemoFallback: demoFallback && (_engine?.isMock ?? true),
    );
    final checkpoints = snapshot.isDemo ? null : await _loadCheckpoints(workspacePath);
    if (id != _refreshId) return; // A newer refresh owns the state.
    if (snapshot.isDemo && !_isDemo) {
      _checkpoints = WorkspaceGitService.demoCheckpoints();
    } else if (checkpoints != null) {
      _checkpoints = checkpoints;
    }
    _isDemo = snapshot.isDemo;
    _branch = snapshot.branch;
    _changes = snapshot.changes;
    _stagedPaths.retainWhere((path) => _changes.any((c) => c.path == path));
    if (_selectedPath == null || !_changes.any((c) => c.path == _selectedPath)) {
      _selectedPath = _changes.firstOrNull?.path;
    }
    _loading = false;
    notifyListeners();
  }

  Future<List<TurnCheckpointSnapshot>> _loadCheckpoints(String? workspacePath) async {
    final engine = _engine;
    if (engine == null || workspacePath == null || engine.workspace != workspacePath) return const [];
    try {
      return await engine.listCheckpoints();
    } catch (_) {
      return const []; // The engine stopped; its status is shown elsewhere.
    }
  }

  void _removeFromView(Set<String> paths) {
    _changes = _changes.where((c) => !paths.contains(c.path)).toList();
    _stagedPaths.removeAll(paths);
    if (_selectedPath != null && !_changes.any((c) => c.path == _selectedPath)) {
      _selectedPath = _changes.firstOrNull?.path;
    }
  }

  Future<(bool ok, String message)> discardFileChange(String path) async {
    final change = _changes.where((c) => c.path == path).firstOrNull;
    if (change == null) return (false, 'That change is no longer there.');
    if (_committing) return (false, 'Wait for the commit to finish.');
    if (_isDemo) {
      _removeFromView({path});
      notifyListeners();
      return (true, 'Preview data: no file was changed');
    }
    final workspace = _workspacePath;
    if (workspace == null) return (false, 'Open a project first.');
    final res = await WorkspaceGitService.discard(workspacePath: workspace, change: change);
    if (_workspacePath == workspace) await refresh(workspace);
    return res;
  }

  Future<(bool ok, String message)> commitChanges(String message) async {
    if (_committing || _changes.isEmpty) return (false, 'No changes to commit.');
    final targets = _stagedPaths.isEmpty
        ? _changes
        : [
            for (final c in _changes)
              if (_stagedPaths.contains(c.path)) c,
          ];
    if (_isDemo) {
      _removeFromView({for (final c in targets) c.path});
      notifyListeners();
      return (true, 'Preview data: nothing was committed');
    }
    final workspace = _workspacePath;
    if (workspace == null) return (false, 'Open a project first.');
    _committing = true;
    notifyListeners();
    try {
      final res = await WorkspaceGitService.commit(
        workspacePath: workspace,
        message: message,
        changes: targets,
      );
      if (_workspacePath == workspace) await refresh(workspace);
      return res;
    } finally {
      _committing = false;
      notifyListeners();
    }
  }

  /// Puts back the files one agent turn changed. Files edited since are left alone.
  Future<(bool ok, String message)> undoTurnCheckpoint(String turnId) async {
    final target = _checkpoints.where((c) => c.turnId == turnId).firstOrNull;
    if (target == null) return (false, 'That checkpoint is no longer there.');
    if (_isDemo) {
      final reverted = !target.reverted;
      _checkpoints = [
        for (final cp in _checkpoints) cp.turnId == turnId ? cp.copyWith(reverted: reverted) : cp,
      ];
      if (reverted) _removeFromView(target.files.toSet());
      notifyListeners();
      return (true, 'Preview data: no file was changed');
    }
    final engine = _engine;
    final workspace = _workspacePath;
    if (engine == null || workspace == null || engine.workspace != workspace) {
      return (false, 'Connect to this project first.');
    }
    try {
      final result = await engine.undoTurn(turnId);
      int count(String key) => (result[key] as List<Object?>? ?? const []).length;
      final undone = count('restored') + count('removed');
      final conflicts = count('conflicts');
      if (conflicts > 0) {
        return (false, 'Undid $undone path(s). Left $conflicts alone because they changed after this turn.');
      }
      return (true, undone == 0 ? 'Nothing left to undo' : 'Undid $undone path(s)');
    } on JsonRpcError catch (e) {
      return (false, e.message);
    } on StateError catch (e) {
      return (false, e.message);
    } finally {
      if (_workspacePath == workspace) await refresh(workspace);
    }
  }
}
