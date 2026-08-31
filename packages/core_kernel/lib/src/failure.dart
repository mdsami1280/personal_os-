import 'package:meta/meta.dart';

/// Structured reason a step could not be completed.
///
/// Failure messages are user-facing (they will be shown verbatim), so they must
/// be plain-language, specific, and actionable. `cause` carries an internal
/// exception for the audit log; it is never shown to the user.
@immutable
class Failure {
  const Failure(this.kind, this.message, {this.cause, this.hint});

  final FailureKind kind;
  final String message;
  final Object? cause;
  final String? hint;

  @override
  String toString() => 'Failure(${kind.name}: $message)';
}

enum FailureKind {
  /// A required Android permission was not granted.
  permission,

  /// A network operation failed (offline, DNS, TLS).
  network,

  /// The referenced entity does not exist (contact, thread, document).
  notFound,

  /// The referenced entity was ambiguous — many candidates matched.
  ambiguous,

  /// The user's request would violate a third-party ToS (e.g. WhatsApp
  /// UI automation). The assistant refuses in all cases.
  tosViolation,

  /// The action would move money or share a document; consent is required
  /// but has not been granted.
  consentRequired,

  /// The LLM produced output that could not be validated against the
  /// action envelope schema.
  invalidLlmOutput,

  /// A retrieval sanity check failed — the response referenced content
  /// that is not present in the retrieved bundle.
  fabricationRejected,

  /// A platform channel call failed unexpectedly.
  platform,

  /// The database rejected an operation (constraint, corruption).
  storage,

  /// Cryptographic key material was unavailable (Keystore not unlocked).
  crypto,

  /// A precondition of the step was not met.
  precondition,

  /// A time-critical operation timed out.
  timeout,

  /// Fallback; use sparingly.
  unknown,
}
