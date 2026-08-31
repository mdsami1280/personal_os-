import 'package:core_contracts/core_contracts.dart';

/// A tier router that picks the smallest sufficient tier for the request.
/// Very small heuristic; the real router will use a classifier model in
/// phase 2. The single-tier map is fine for MVP with FakeLlmProvider.
class SimpleLlmRouter implements LlmRouter {
  SimpleLlmRouter(Map<LlmTier, LlmProvider> providers) : _providers = providers;
  final Map<LlmTier, LlmProvider> _providers;

  @override
  LlmProvider providerFor(LlmTier tier) {
    final t = _pickAvailable(tier);
    final p = _providers[t];
    if (p == null) {
      throw StateError('No provider registered for tier $t');
    }
    return p;
  }

  LlmTier _pickAvailable(LlmTier preferred) {
    // If the preferred tier is present and available, use it. Otherwise
    // fall back to whatever the smallest available tier is.
    final p = _providers[preferred];
    if (p != null && p.isAvailable) return preferred;
    for (final t in LlmTier.values) {
      final q = _providers[t];
      if (q != null && q.isAvailable) return t;
    }
    return preferred;
  }

  @override
  LlmTier classify(String userPrompt) {
    final len = userPrompt.length;
    final lower = userPrompt.toLowerCase();
    final wantsLong = lower.contains('explain') || lower.contains('teach') || lower.contains('draft') || len > 240;
    if (wantsLong) return LlmTier.medium;
    return LlmTier.small;
  }
}
