class EngineModel {
  const EngineModel({required this.id, required this.label, required this.provider, required this.free});

  factory EngineModel.fromJson(Map<String, Object?> json) => EngineModel(
        id: json['id'] as String? ?? '',
        label: json['label'] as String? ?? json['id'] as String? ?? '',
        provider: json['provider'] as String? ?? '',
        free: json['free'] as bool? ?? false,
      );

  final String id;
  final String label;
  final String provider;
  final bool free;
}

class EngineInfo {
  const EngineInfo({required this.name, required this.version, required this.workspace, required this.model});

  final String name;
  final String version;
  final String workspace;
  final String model;
}
