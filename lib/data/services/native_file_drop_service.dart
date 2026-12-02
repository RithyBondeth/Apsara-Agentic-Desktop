import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/models/workspace_changes.dart';

/// Listens to native macOS Finder file drag-and-drop events from `MainFlutterWindow.swift`.
class NativeFileDropService extends ChangeNotifier {
  NativeFileDropService() {
    _channel.setMethodCallHandler(_handleCall);
  }

  static const _channel = MethodChannel('dev.apsara/file_drop');

  bool _draggingOverWindow = false;
  final List<ValueChanged<List<PromptAttachment>>> _listeners = [];

  bool get draggingOverWindow => _draggingOverWindow;

  void addDropHandler(ValueChanged<List<PromptAttachment>> handler) {
    _listeners.add(handler);
  }

  void removeDropHandler(ValueChanged<List<PromptAttachment>> handler) {
    _listeners.remove(handler);
  }

  /// Used by native channel and widget tests to inject dropped file paths.
  void dispatchDroppedPaths(List<String> paths) {
    final items = <PromptAttachment>[];
    for (final raw in paths) {
      if (raw.trim().isEmpty) continue;
      int? size;
      try {
        final f = File(raw);
        if (f.existsSync()) size = f.lengthSync();
      } catch (_) {}
      items.add(PromptAttachment(path: raw, byteSize: size));
    }
    if (items.isEmpty) return;
    for (final listener in List.of(_listeners)) {
      listener(items);
    }
  }

  Future<Object?> _handleCall(MethodCall call) async {
    switch (call.method) {
      case 'onDragHover':
        final active = call.arguments as bool? ?? false;
        if (_draggingOverWindow != active) {
          _draggingOverWindow = active;
          notifyListeners();
        }
      case 'onFilesDropped':
        _draggingOverWindow = false;
        notifyListeners();
        final rawList = (call.arguments as List<Object?>?) ?? const [];
        dispatchDroppedPaths([
          for (final item in rawList)
            if (item is String) item,
        ]);
    }
    return null;
  }
}
