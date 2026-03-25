import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class OcrService {
  // Reuse recognizer — creating it is expensive
  static final _recognizer = TextRecognizer(
    script: TextRecognitionScript.latin,
  );

  /// Extracts all text from the image at [imagePath].
  /// Returns raw text string — e.g. "STARBUCKS 15/03/2024 TOTAL 18.50"
  static Future<String> extractText(String imagePath) async {
    try {
      final inputImage = InputImage.fromFilePath(imagePath);
      final result = await _recognizer.processImage(inputImage);

      // Join all recognised text blocks into one string
      final text = result.blocks
          .map((block) => block.text)
          .join('\n');

      return text;
    } catch (e) {
      // Return empty string — parser will handle gracefully
      return '';
    }
  }

  /// Call this when the app closes to free resources
  static void dispose() => _recognizer.close();
}
