import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../data/services/workspace_git_service.dart';
import '../../../../domain/models/workspace_changes.dart';

enum ChangesInspectorTab { changes, checkpoints }

/// Manages working-tree Git diffs and reversible agent turn checkpoints.
class WorkspaceChangesViewModel extends ChangeNotifier {
  WorkspaceChangesViewModel({this.demoFallback = true}) {
    if (demoFallback) {
      _checkpoints = WorkspaceGitService.demoCheckpoints();
    }
  }

  final bool demoFallback;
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

    final (branchName, list) = await WorkspaceGitService.inspectWorkspace(
      workspacePath,
      allowDemoFallback: demoFallback,
    );
    _branch = branchName;
    _changes = list;
    if (_selectedPath == null || !_changes.any((c) => c.path == _selectedPath)) {
      _selectedPath = _changes.firstOrNull?.path;
    }
    _loading = false;
    notifyListeners();
  }

  void discardFileChange(String path) {
    _changes = _changes.where((c) => c.path != path).toList();
    _stagedPaths.remove(path);
    if (_selectedPath == path) {
      _selectedPath = _changes.firstOrNull?.path;
    }
    notifyListeners();
  }

  Future<(bool ok, String message)> commitChanges(String message) async {
    if (_committing || _changes.isEmpty) return (false, 'No changes to commit.');
    _committing = true;
    notifyListeners();
    try {
      final targetPaths = _stagedPaths.isNotEmpty
          ? _stagedPaths.where((p) => _changes.any((c) => c.path == p)).toList()
          : [for (final c in _changes) c.path];
      final res = await WorkspaceGitService.stageAndCommit(
        workspacePath: _workspacePath,
        message: message,
        paths: targetPaths,
      );
      if (res.$1) {
        final committedSet = targetPaths.toSet();
        _changes = _changes.where((c) => !committedSet.contains(c.path)).toList();
        _stagedPaths.removeAll(committedSet);
        if (_selectedPath != null && !_changes.any((c) => c.path == _selectedPath)) {
          _selectedPath = _changes.firstOrNull?.path;
        }
      }
      return res;
    } finally {
      _committing = false;
      notifyListeners();
    }
  }

  void undoTurnCheckpoint(String turnId) {
    TurnCheckpointSnapshot? target;
    _checkpoints = [
      for (final cp in _checkpoints)
        if (cp.turnId == turnId)
          (target = cp.copyWith(reverted: !cp.reverted))
        else
          cp,
    ];
    if (target != null && target.reverted) {
      // Also remove reverted files from working-tree view for clear visual feedback
      _changes = _changes.where((c) => !target!.files.contains(c.path)).toList();
      if (_selectedPath != null && !_changes.any((c) => c.path == _selectedPath)) {
        _selectedPath = _changes.firstOrNull?.path;
      }
    }
    notifyListeners();
  }
}
