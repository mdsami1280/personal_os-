import 'package:ai_orchestration/ai_orchestration.dart';

import 'manifest.dart';
import 'plugin_context.dart';

/// A plugin is a Dart-code function that adds tools and cards to the running
/// app. It never touches the core; it never sees other plugins.
typedef PluginRegister = void Function(PluginContext ctx, PluginToolRegistrar tools);

class PluginToolRegistrar {
  PluginToolRegistrar(this._registry, this._pluginId);
  final ToolRegistry _registry;
  final String _pluginId;

  void registerTool(Tool tool) {
    _registry.register(tool, owner: 'plugin:$_pluginId');
  }
}

class PluginRegistry {
  PluginRegistry(this._toolRegistry);
  final ToolRegistry _toolRegistry;
  final Map<String, PluginManifest> _installed = {};

  void install(PluginManifest manifest, PluginRegister entrypoint, PluginContext ctx) {
    if (_installed.containsKey(manifest.id)) {
      _toolRegistry.unregisterOwner('plugin:${manifest.id}');
    }
    _installed[manifest.id] = manifest;
    entrypoint(ctx, PluginToolRegistrar(_toolRegistry, manifest.id));
  }

  void uninstall(String pluginId) {
    _installed.remove(pluginId);
    _toolRegistry.unregisterOwner('plugin:$pluginId');
  }

  List<PluginManifest> get installed => _installed.values.toList();
}
