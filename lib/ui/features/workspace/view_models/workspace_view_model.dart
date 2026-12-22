import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../data/repositories/engine_repository.dart';
import '../../../../data/repositories/settings_repository.dart';
import '../../../../data/services/json_rpc_peer.dart' show JsonRpcError;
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
  bool _refreshingModels = false;
  List<EngineProvider>? _providers = const [];

  List<String> get recent => _recent;
  String? get current => _current;
  ConnectionStatus get status => _status;
  EngineInfo? get info => _info;
  List<EngineModel> get models => _models;
  String? get model => _model;

  /// Null when the connected CLI is too old to manage keys.
  List<EngineProvider>? get providers => _providers;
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
    _providers = const [];
    notifyListeners();

    // Drops the previous project's engine right away, before anything can be sent to it.
    final disconnected = _engine.disconnect();
    _recent = await _settings.addRecentWorkspace(path);
    try {
      await disconnected;
      _info = await _engine.connect(path);
      _model = _info!.model;
      await _restoreModel();
      _status = ConnectionStatus.connected;
      notifyListeners();
      _models = await _engine.listModels();
      _providers = await _engine.listProviders();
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

  /// The preview engine's sample models are never remembered.
  Future<void> _restoreModel() async {
    if (_engine.isMock) return;
    final saved = await _settings.engineModel();
    if (saved == null || saved == _model) return;
    try {
      _model = await _engine.selectModel(saved);
    } catch (_) {
      // Retired since it was picked: stay on the engine's default.
    }
  }

  Future<void> refreshProviders() async {
    if (_status != ConnectionStatus.connected) return;
    final path = _current;
    final List<EngineProvider>? providers;
    try {
      providers = await _engine.listProviders();
    } catch (_) {
      return; // Keep what we have; a lost connection is reported elsewhere.
    }
    if (path != _current) return;
    _providers = providers;
    notifyListeners();
  }

  /// Saves [key] and returns what to tell the user. Throws when it was refused.
  /// If the current model has no key, switches to this provider's default.
  Future<String> saveProviderKey(EngineProvider provider, String key) async {
    final String warning;
    try {
      warning = await _engine.setProviderKey(provider.id, key);
    } on JsonRpcError catch (error) {
      throw StateError(error.message);
    }
    await refreshProviders();
    await refreshModels();
    if (warning.isNotEmpty) return warning;
    final current = _models.where((m) => m.id == _model).firstOrNull;
    if (current != null && !current.keyReady && provider.defaultModel.isNotEmpty) {
      await selectModel(provider.defaultModel);
      final next = _models.where((m) => m.id == _model).firstOrNull;
      if (next != null && next.id == provider.defaultModel) {
        return '${provider.name} key saved. Now using ${next.label} (${next.price}).';
      }
    }
    return '${provider.name} key saved.';
  }

  Future<void> removeProviderKey(EngineProvider provider) async {
    await _engine.removeProviderKey(provider.id);
    await refreshProviders();
    await refreshModels();
  }

  /// Picks up keys added and local models installed since connecting.
  Future<void> refreshModels() async {
    if (_status != ConnectionStatus.connected || _refreshingModels) return;
    _refreshingModels = true;
    final path = _current;
    try {
      final models = await _engine.listModels();
      if (path == _current) {
        _models = models;
        notifyListeners();
      }
    } catch (_) {
      // Keep the list we have; a lost connection is reported elsewhere.
    } finally {
      _refreshingModels = false;
    }
  }

  Future<void> selectModel(String id) async {
    try {
      _model = await _engine.selectModel(id);
      if (!_engine.isMock) await _settings.setEngineModel(_model!);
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
