import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Mirrors `src/lib/image-compress.ts`:
/// accepts images up to 5 MiB and compresses to JPEG targeting <= 300 KiB.
class KycImageCompressor {
  const KycImageCompressor._();

  static const int maxUploadBytes = 5 * 1024 * 1024; // 5 MiB
  static const int targetBytes = 300 * 1024; // 300 KiB

  static Uint8List compressToJpeg(
    Uint8List sourceBytes, {
    int targetMaxBytes = targetBytes,
  }) {
    if (sourceBytes.isEmpty) {
      throw ArgumentError('Image file is empty.');
    }
    if (sourceBytes.lengthInBytes > maxUploadBytes) {
      throw ArgumentError(
        'Image is ${formatBytes(sourceBytes.lengthInBytes)} — maximum allowed is 5 MB.',
      );
    }

    final decoded = img.decodeImage(sourceBytes);
    if (decoded == null) {
      throw ArgumentError('Unsupported or corrupt image file.');
    }

    var maxSide = 1600;
    const qualities = [82, 70, 60, 50, 40];

    for (var attempt = 0; attempt < 6; attempt++) {
      final longest = decoded.width > decoded.height
          ? decoded.width
          : decoded.height;
      final img.Image resized;
      if (longest > maxSide) {
        if (decoded.width >= decoded.height) {
          resized = img.copyResize(decoded, width: maxSide);
        } else {
          resized = img.copyResize(decoded, height: maxSide);
        }
      } else {
        resized = decoded;
      }

      for (final quality in qualities) {
        final encoded = Uint8List.fromList(
          img.encodeJpg(resized, quality: quality),
        );
        if (encoded.lengthInBytes <= targetMaxBytes) {
          return encoded;
        }
        if (quality == 40 && attempt == 5) {
          return encoded;
        }
      }
      maxSide = (maxSide * 0.75).round();
    }

    throw StateError('Could not compress image below 300 KB');
  }

  static String formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / 1024 / 1024).toStringAsFixed(2)} MB';
  }
}
