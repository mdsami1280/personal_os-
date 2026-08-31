import 'dart:async';

import 'package:rxdart/rxdart.dart';

import 'events.dart';

/// A typed event bus. Modules publish [DomainEvent]s; other modules subscribe.
/// Interceptors receive every event before subscribers — this is where the
/// audit log hooks in.
class EventBus {
  EventBus();

  final _subject = PublishSubject<DomainEvent>();
  final _interceptors = <void Function(DomainEvent)>[];

  void addInterceptor(void Function(DomainEvent) fn) {
    _interceptors.add(fn);
  }

  void publish(DomainEvent event) {
    for (final fn in _interceptors) {
      try {
        fn(event);
      } catch (_) {
        // Interceptor failure never blocks event delivery.
      }
    }
    _subject.add(event);
  }

  Stream<T> on<T extends DomainEvent>() =>
      _subject.stream.where((e) => e is T).cast<T>();

  Stream<DomainEvent> all() => _subject.stream;

  Future<void> close() => _subject.close();
}
