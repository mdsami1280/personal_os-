import 'dart:async';

class SttResult {
  const SttResult({
    required this.text,
    required this.confidence,
    this.alternatives = const [],
  });

  final String text;
  final double confidence;
  final List<String> alternatives;
}

abstract class SttProvider {
  bool get isAvailable;
  Future<void> start({String locale = 'en-IN'});
  Stream<SttResult> stream();
  Future<SttResult?> stop();
}
