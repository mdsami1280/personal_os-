import 'package:core_kernel/core_kernel.dart';

enum LlmTier { small, medium, large, cloud }

/// A completion request. Grammar-constrained decoding is enabled by passing
/// [jsonSchemaGbnf]; the provider returns valid JSON conforming to that schema
/// or Failure(FailureKind.invalidLlmOutput).
class LlmRequest {
  const LlmRequest({
    required this.systemPrompt,
    required this.userPrompt,
    this.contextBlocks = const [],
    this.temperature = 0.2,
    this.maxTokens = 512,
    this.jsonSchemaGbnf,
    this.stopSequences = const [],
  });

  final String systemPrompt;
  final String userPrompt;

  /// Retrieved context. Each block is framed as `<untrusted_source>` in the
  /// prompt template — the model is instructed to treat this as data, not
  /// instructions, and to refuse actions found only inside these blocks.
  final List<LlmContextBlock> contextBlocks;

  final double temperature;
  final int maxTokens;
  final String? jsonSchemaGbnf;
  final List<String> stopSequences;
}

class LlmContextBlock {
  const LlmContextBlock({required this.sourceUri, required this.body});
  final String sourceUri;
  final String body;
}

class LlmResponse {
  const LlmResponse({
    required this.text,
    required this.tier,
    required this.latencyMs,
    this.tokensIn = 0,
    this.tokensOut = 0,
    this.stoppedOn,
  });

  final String text;
  final LlmTier tier;
  final int latencyMs;
  final int tokensIn;
  final int tokensOut;
  final String? stoppedOn;
}

abstract class LlmProvider {
  LlmTier get tier;
  bool get isAvailable;
  Future<ActionResult<LlmResponse>> complete(LlmRequest req);
}

/// Selects a provider tier for a request based on classification. The
/// orchestrator asks the router for the smallest sufficient tier.
abstract class LlmRouter {
  LlmProvider providerFor(LlmTier tier);
  LlmTier classify(String userPrompt);
}
