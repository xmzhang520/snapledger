import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

class ImageCompressor {
  /// Compresses [sourcePath] to under [maxKB] kilobytes.
  /// Returns the path of the compressed file.
  static Future<String> compress(
    String sourcePath, {
    int maxKB = 200,
    int maxWidth = 1200,
    int maxHeight = 1600,
  }) async {
    // Save compressed file to temp directory
    final tempDir = await getTemporaryDirectory();
    final filename = p.basenameWithoutExtension(sourcePath);
    final targetPath = p.join(tempDir.path, '${filename}_compressed.jpg');

    // Walk quality down until file is small enough
    int quality = 85;
    while (quality >= 20) {
      final result = await FlutterImageCompress.compressAndGetFile(
        sourcePath,
        targetPath,
        minWidth: maxWidth,
        minHeight: maxHeight,
        quality: quality,
        format: CompressFormat.jpeg,
        keepExif: false,  // strip metadata — reduces size further
      );

      if (result == null) break;

      final sizeKB = await File(result.path).length() ~/ 1024;

      // Log in debug so you can see compression working
      debugPrint('Compressed at quality $quality → ${sizeKB}KB');

      if (sizeKB <= maxKB) return result.path;

      quality -= 10; // try lower quality
    }

    // Fallback — return whatever we got at lowest quality
    return targetPath;
  }

  /// Returns file size in KB — useful for debug logging
  static Future<int> fileSizeKB(String path) async {
    return await File(path).length() ~/ 1024;
  }
}
