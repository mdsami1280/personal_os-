import 'package:meta/meta.dart';

import 'evidence.dart';
import 'failure.dart';
import 'user_ask.dart';

/// The only shape an action-with-consequence may return.
///
/// One of exactly three outcomes; there is no fourth. This is a Principle-1.3
/// guarantee: "no silent side-effects, no fabricated success".
@immutable
sealed class ActionResult<T> {
  const ActionResult();

  R when<R>({
    required R Function(T value, List<Evidence> evidence) success,
    required R Function(Failure failure) failure,
    required R Function(UserAsk ask) pendingUser,
  });

  bool get isSuccess => this is Success<T>;
  bool get isFailure => this is Failure_<T>;
  bool get isPendingUser => this is PendingUser<T>;

  /// Convenience: unwrap or throw. Prefer [when] in production code.
  T get value => when(
        success: (v, _) => v,
        failure: (f) => throw StateError('ActionResult.value on Failure: ${f.message}'),
        pendingUser: (a) => throw StateError('ActionResult.value on PendingUser: ${a.prompt}'),
      );
}

@immutable
final class Success<T> extends ActionResult<T> {
  const Success(this.data, {this.evidence = const []});

  final T data;
  final List<Evidence> evidence;

  @override
  R when<R>({
    required R Function(T value, List<Evidence> evidence) success,
    required R Function(Failure failure) failure,
    required R Function(UserAsk ask) pendingUser,
  }) => success(data, evidence);
}

/// Named `Failure_` because [Failure] itself is the reason type in
/// [failure.dart]. This class is the [ActionResult] variant.
@immutable
final class Failure_<T> extends ActionResult<T> {
  const Failure_(this.failure);
  final Failure failure;

  @override
  R when<R>({
    required R Function(T value, List<Evidence> evidence) success,
    required R Function(Failure failure) failure,
    required R Function(UserAsk ask) pendingUser,
  }) => failure(this.failure);
}

@immutable
final class PendingUser<T> extends ActionResult<T> {
  const PendingUser(this.ask, {this.timeout});
  final UserAsk ask;
  final Duration? timeout;

  @override
  R when<R>({
    required R Function(T value, List<Evidence> evidence) success,
    required R Function(Failure failure) failure,
    required R Function(UserAsk ask) pendingUser,
  }) => pendingUser(ask);
}

/// Extension helpers that keep call sites terse without hiding intent.
extension ActionResultX<T> on ActionResult<T> {
  ActionResult<R> mapSuccess<R>(R Function(T) f) => when(
        success: (v, e) => Success<R>(f(v), evidence: e),
        failure: (fl) => Failure_<R>(fl),
        pendingUser: (a) => PendingUser<R>(a),
      );

  Future<ActionResult<R>> flatMapAsync<R>(
    Future<ActionResult<R>> Function(T) f,
  ) async => await when(
        success: (v, _) => f(v),
        failure: (fl) => Future.value(Failure_<R>(fl)),
        pendingUser: (a) => Future.value(PendingUser<R>(a)),
      );
}
