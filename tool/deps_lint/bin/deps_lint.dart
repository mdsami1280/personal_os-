import 'dart:io';

import 'package:yaml/yaml.dart';

/// Enforces the dependency-direction rules of the monorepo:
/// - core_* and domain_* MUST NOT depend on data_*, platform_*, or ui_*.
/// - ui_* MAY depend on core_*, ai_*, plos_providers.
/// - ai_* MAY depend on core_*.
/// - data_* MAY depend on core_*, ai_*.
/// - platform_* MAY depend on core_*, data_*, ai_*.
/// - Anything else fails.
///
/// Exits 0 on success, 1 on violations.
Future<void> main(List<String> args) async {
  final root = Directory('packages');
  if (!root.existsSync()) {
    stderr.writeln('Run from the workspace root (packages/ not found).');
    exit(2);
  }

  var violations = 0;
  await for (final entry in root.list()) {
    if (entry is! Directory) continue;
    final name = entry.uri.pathSegments.where((s) => s.isNotEmpty).last;
    final ps = File('${entry.path}/pubspec.yaml');
    if (!ps.existsSync()) continue;
    final y = loadYaml(ps.readAsStringSync());
    final deps = ((y as Map)['dependencies'] as Map?) ?? const {};
    for (final k in deps.keys) {
      final target = k.toString();
      if (!_allowed(name, target)) {
        stderr.writeln('DEPS VIOLATION: $name depends on $target');
        violations++;
      }
    }
  }
  if (violations > 0) {
    stderr.writeln('$violations violation(s).');
    exit(1);
  }
  stdout.writeln('deps_lint: OK');
}

bool _allowed(String from, String to) {
  final external = !to.startsWith('core_') &&
      !to.startsWith('domain_') &&
      !to.startsWith('data_') &&
      !to.startsWith('platform_') &&
      !to.startsWith('ui_') &&
      !to.startsWith('ai_') &&
      to != 'plos_providers' &&
      to != 'plos_app' &&
      to != 'plugin_runtime';
  if (external) return true; // Pub deps are fine everywhere.

  // core_* can only depend on core_*.
  if (from.startsWith('core_')) return to.startsWith('core_');

  // domain_* can depend on core_*, ai_*, other domain_* (kept narrow).
  if (from.startsWith('domain_')) {
    return to.startsWith('core_') || to.startsWith('ai_');
  }

  // ai_* can depend on core_*.
  if (from.startsWith('ai_')) return to.startsWith('core_');

  // data_* can depend on core_*, ai_*.
  if (from.startsWith('data_')) return to.startsWith('core_') || to.startsWith('ai_');

  // platform_* can depend on core_*, data_*, ai_*.
  if (from.startsWith('platform_')) {
    return to.startsWith('core_') || to.startsWith('data_') || to.startsWith('ai_');
  }

  // ui_* can depend on core_*, ai_*, plos_providers, plugin_runtime.
  if (from.startsWith('ui_')) {
    return to.startsWith('core_') ||
        to.startsWith('ai_') ||
        to == 'plos_providers' ||
        to == 'plugin_runtime';
  }

  // plos_providers depends on core_*, ai_*.
  if (from == 'plos_providers') {
    return to.startsWith('core_') || to.startsWith('ai_');
  }

  // plugin_runtime depends on core_*, ai_*.
  if (from == 'plugin_runtime') {
    return to.startsWith('core_') || to.startsWith('ai_');
  }

  return false;
}
