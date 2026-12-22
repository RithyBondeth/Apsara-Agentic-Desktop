/// Capability groups shown in the model picker, strongest first.
enum ModelLevel {
  frontier('Frontier'),
  balanced('Balanced'),
  economy('Fast & low cost'),
  local('On this computer'),
  legacy('Older models'),
  other('Models');

  const ModelLevel(this.label);

  final String label;
}

class EngineModel {
  const EngineModel({
    required this.id,
    required this.label,
    required this.provider,
    required this.free,
    this.level = ModelLevel.other,
    this.price = '',
    this.description = '',
    this.keyReady = true,
    this.available = true,
    this.note = '',
  });

  factory EngineModel.fromJson(Map<String, Object?> json) => EngineModel(
        id: json['id'] as String? ?? '',
        label: json['label'] as String? ?? json['id'] as String? ?? '',
        provider: json['provider'] as String? ?? '',
        free: json['free'] as bool? ?? false,
        level: ModelLevel.values.asNameMap()[json['level']] ?? ModelLevel.other,
        price: json['price'] as String? ?? '',
        description: json['description'] as String? ?? '',
        keyReady: json['keyReady'] as bool? ?? true,
        available: json['available'] as bool? ?? true,
        note: json['note'] as String? ?? '',
      );

  final String id;
  final String label;
  final String provider;
  final bool free;
  final ModelLevel level;
  final String price;
  final String description;

  /// Whether the provider's API key is set, or none is needed.
  final bool keyReady;

  /// False when the model can't be used yet; [note] says why.
  final bool available;
  final String note;
}

/// A model provider and whether the engine can use it. Never holds the key.
class EngineProvider {
  const EngineProvider({
    required this.id,
    required this.name,
    this.envVar = '',
    this.local = false,
    this.ready = false,
    this.source = '',
    this.defaultModel = '',
  });

  factory EngineProvider.fromJson(Map<String, Object?> json) => EngineProvider(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? json['id'] as String? ?? '',
        envVar: json['envVar'] as String? ?? '',
        local: json['local'] as bool? ?? false,
        ready: json['ready'] as bool? ?? false,
        source: json['source'] as String? ?? '',
        defaultModel: json['defaultModel'] as String? ?? '',
      );

  final String id;
  final String name;
  final String envVar;

  /// Runs on this computer and needs no key.
  final bool local;
  final bool ready;

  /// `stored`, `environment` (shell or project `.env`), or empty.
  final String source;
  final String defaultModel;
}

class EngineInfo {
  const EngineInfo({required this.name, required this.version, required this.workspace, required this.model});

  final String name;
  final String version;
  final String workspace;
  final String model;
}
