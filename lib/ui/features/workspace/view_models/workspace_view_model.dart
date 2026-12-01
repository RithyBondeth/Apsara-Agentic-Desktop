import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../data/repositories/engine_repository.dart';
import '../../../../data/repositories/settings_repository.dart';
import '../../../../domain/models/engine_info.dart';

enum ConnectionStatus { idle, connecting, connected, failed }

/// Owns the workspace list and the engine connection lifecycle.
class WorkspaceViewModel extends ChangeNotifier {
  WorkspaceViewModel({required this._engine, required this._settings});

  final EngineRepository _engine;
  final SettingsRepository _settings;

  List<String> _recent = const [];
  String? _current;
  ConnectionStatus _status = ConnectionStatus.idle;
  EngineInfo? _info;
  List<EngineModel> _models = const [];
  String? _model;
  String? _error;

  List<String> get recent => _recent;
  String? get current => _current;
  ConnectionStatus get status => _status;
  EngineInfo? get info => _info;
  List<EngineModel> get models => _models;
  String? get model => _model;
  String? get error => _error;

  Future<void> load({List<String>? demoSeedPaths, String? autoOpenPath}) async {
    _recent = await _settings.recentWorkspaces();
    if (demoSeedPaths != null && demoSeedPaths.isNotEmpty) {
      for (final p in demoSeedPaths.reversed) {
        if (!_recent.contains(p)) {
          _recent = await _settings.addRecentWorkspace(p);
        }
      }
    }
    notifyListeners();
    if (autoOpenPath != null && _current == null) {
      await open(autoOpenPath);
    }
  }

  Future<void> open(String path) async {
    _current = path;
    _status = ConnectionStatus.connecting;
    _error = null;
    _info = null;
    _models = const [];
    notifyListeners();

    _recent = await _settings.addRecentWorkspace(path);
    try {
      _info = await _engine.connect(path);
      _model = _info!.model;
      _status = ConnectionStatus.connected;
      notifyListeners();
      _models = await _engine.listModels();
    } catch (e) {
      _status = ConnectionStatus.failed;
      _error = e.toString().replaceFirst('Bad state: ', '');
    }
    notifyListeners();
  }

  Future<void> reconnect() async {
    final path = _current;
    if (path != null) await open(path);
  }

  Future<void> forget(String path) async {
    _recent = await _settings.removeRecentWorkspace(path);
    notifyListeners();
  }

  Future<void> selectModel(String id) async {
    try {
      _model = await _engine.selectModel(id);
    } catch (e) {
      _error = e.toString();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    unawaited(_engine.disconnect());
    super.dispose();
  }
}
