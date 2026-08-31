import 'dart:typed_data';

class OcrBlock {
  const OcrBlock({required this.text, required this.confidence});
  final String text;
  final double confidence;
}

class OcrResult {
  const OcrResult({required this.blocks});
  final List<OcrBlock> blocks;
  String get fullText => blocks.map((b) => b.text).join('\n');
}

abstract class OcrProvider {
  Future<OcrResult> recognize(Uint8List imageBytes);
}
