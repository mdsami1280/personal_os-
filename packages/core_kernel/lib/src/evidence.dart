import 'package:meta/meta.dart';

/// A traceable pointer to source data that supports a Success outcome.
///
/// Every retrieval-based response and every consequential action attaches at
/// least one Evidence entry. The audit log stores these verbatim so a user
/// can ask "why did you do that?" and see the source.
@immutable
class Evidence {
  const Evidence({
    required this.sourceUri,
    required this.snippet,
    this.confidence = 1.0,
    this.at,
  });

  /// An internal URI, e.g. `plos://messages/<id>`, `plos://documents/<id>`.
  final String sourceUri;

  /// A short human-readable snippet extracted from the source. Kept short so
  /// audit rows do not accumulate sensitive content.
  final String snippet;

  final double confidence;
  final DateTime? at;

  Map<String, Object?> toJson() => {
        'source_uri': sourceUri,
        'snippet': snippet,
        'confidence': confidence,
        if (at != null) 'at': at!.toIso8601String(),
      };
}
