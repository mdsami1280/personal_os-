import 'package:meta/meta.dart';

@immutable
class PluginManifest {
  const PluginManifest({
    required this.id,
    required this.name,
    required this.version,
    required this.capabilities,
    this.uiCards = const [],
    this.tools = const [],
  });

  final String id;
  final String name;
  final String version;
  final List<PluginCapability> capabilities;
  final List<PluginUiCard> uiCards;
  final List<PluginToolManifest> tools;
}

@immutable
class PluginCapability {
  const PluginCapability({required this.domain, required this.mode});
  final String domain; // memory | tasks | goals | learning | notifications | ...
  final String mode;   // read | compose | execute | write
}

@immutable
class PluginUiCard {
  const PluginUiCard({required this.id, required this.surface});
  final String id;
  final String surface; // home | assistant | tasks | ...
}

@immutable
class PluginToolManifest {
  const PluginToolManifest({
    required this.id,
    required this.description,
    required this.sideEffects,
  });
  final String id;
  final String description;
  final String sideEffects; // read | compose | execute
}
