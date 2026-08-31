import 'package:core_contracts/core_contracts.dart';
import 'package:core_kernel/core_kernel.dart';

import 'tool.dart';

/// Central registry of tools. Every domain module registers its tools here
/// during startup; plugins register through a scoped [PluginToolRegistrar].
class ToolRegistry {
  ToolRegistry(this._consent);
  final ConsentService _consent;
  final Map<String, Tool> _tools = {};
  final Map<String, String> _owners = {}; // toolId -> ownerId ('core' | 'plugin:...')

  void register(Tool tool, {String owner = 'core'}) {
    if (_tools.containsKey(tool.id)) {
      throw StateError('Tool ${tool.id} already registered by ${_owners[tool.id]}');
    }
    _tools[tool.id] = tool;
    _owners[tool.id] = owner;
  }

  void unregisterOwner(String owner) {
    final ids = _owners.entries.where((e) => e.value == owner).map((e) => e.key).toList();
    for (final id in ids) {
      _tools.remove(id);
      _owners.remove(id);
    }
  }

  Tool? byId(String id) => _tools[id];

  List<Map<String, Object?>> manifestsForPlanner({SideEffects? maxEffect}) {
    return _tools.values
        .where((t) => maxEffect == null ||
            (t.sideEffects.index <= maxEffect.index))
        .map((t) => t.manifest())
        .toList();
  }

  Future<ActionResult<Map<String, Object?>>> invoke(
    String toolId,
    Map<String, Object?> input,
  ) async {
    final t = _tools[toolId];
    if (t == null) {
      return Failure_(Failure(FailureKind.notFound, 'Unknown tool: $toolId'));
    }
    if (t.needsConsent != null) {
      final ok = await _consent.isGranted(t.needsConsent!);
      if (!ok) {
        return Failure_(Failure(
          FailureKind.consentRequired,
          'This action needs your consent first: ${t.needsConsent}',
        ));
      }
    }
    return t.handler(input);
  }
}
