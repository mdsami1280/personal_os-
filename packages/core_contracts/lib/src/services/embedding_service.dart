import 'dart:typed_data';

abstract class EmbeddingProvider {
  int get dimensions;
  Future<Float32List> embed(String text);
  Future<List<Float32List>> embedBatch(List<String> texts);
}
