import 'dart:math' as math;
import 'dart:typed_data';

import 'package:core_contracts/core_contracts.dart';

/// A hash-projection embedder. Produces a stable normalised 384-dim vector for
/// a given text without any weights. Retrieval quality is intentionally
/// limited (bag-of-words hashing, not semantic), but the retrieval pipeline is
/// exercised end-to-end. Replace this file with an ONNX runtime + bge-small
/// weights when you're ready.
class FakeEmbeddingProvider implements EmbeddingProvider {
  @override
  final int dimensions = 384;

  @override
  Future<Float32List> embed(String text) async {
    final v = Float32List(dimensions);
    final tokens = text
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty);
    for (final tok in tokens) {
      // Two-hash trick: sign bit + bucket. Reduces collisions in hashed BOW.
      final h1 = _hash(tok, 0x1a2b3c4d);
      final h2 = _hash(tok, 0x5e6f7081);
      final bucket = (h1 & 0x7fffffff) % dimensions;
      final sign = (h2 & 1) == 0 ? 1.0 : -1.0;
      v[bucket] += sign;
    }
    _l2Normalise(v);
    return v;
  }

  @override
  Future<List<Float32List>> embedBatch(List<String> texts) async {
    final out = <Float32List>[];
    for (final t in texts) {
      out.add(await embed(t));
    }
    return out;
  }

  static int _hash(String s, int seed) {
    var h = seed;
    for (var i = 0; i < s.length; i++) {
      h ^= s.codeUnitAt(i);
      h = (h * 0x01000193) & 0xffffffff; // FNV-like prime
    }
    return h;
  }

  static void _l2Normalise(Float32List v) {
    var n = 0.0;
    for (final x in v) {
      n += x * x;
    }
    if (n == 0) return;
    final f = 1.0 / math.sqrt(n);
    for (var i = 0; i < v.length; i++) {
      v[i] = v[i] * f;
    }
  }
}
