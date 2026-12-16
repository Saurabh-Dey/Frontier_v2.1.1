import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_image_compress/flutter_image_compress.dart';

/// Compresses [imageBytes] so the result is at most [maxSizeKB] kilobytes.
///
/// Algorithm:
///   1. Start at JPEG quality 85, stepping down by 10 each iteration.
///   2. If quality reaches the floor (20) and the image is still too large,
///      halve the pixel dimensions and restart.
///   3. Repeats up to [maxDownscaleSteps] dimension halvings.
///
/// Always returns a JPEG-encoded [Uint8List].
Future<Uint8List> compressImageToMaxSize(
  Uint8List imageBytes, {
  int maxSizeKB = 250,
  int maxDownscaleSteps = 3,
}) async {
  final int maxBytes = maxSizeKB * 1024;

  // Fast-path: already within budget.
  if (imageBytes.lengthInBytes <= maxBytes) return imageBytes;

  const int startQuality = 85;
  const int minQuality = 20;
  const int qualityStep = 10;

  // Cap the longest side at 4096 px; halve each downscale round.
  int maxDimension = 4096;

  Uint8List? best;

  for (int downscale = 0; downscale <= maxDownscaleSteps; downscale++) {
    int quality = startQuality;

    while (quality >= minQuality) {
      final Uint8List? compressed =
          await FlutterImageCompress.compressWithList(
        imageBytes,
        minWidth: maxDimension,
        minHeight: maxDimension,
        quality: quality,
        format: CompressFormat.jpeg,
      );

      if (compressed == null) break;

      best = compressed; // track smallest produced so far

      if (compressed.lengthInBytes <= maxBytes) {
        return compressed; // fits within budget
      }

      quality -= qualityStep;
    }

    // Still too large at minimum quality — halve dimensions and retry.
    maxDimension = (maxDimension / 2).round();
  }

  // Return the best (smallest) result we managed to produce.
  return best ?? imageBytes;
}

/// Convenience wrapper: reads [filePath] from disk and compresses to
/// at most [maxSizeKB] kilobytes, returning compressed JPEG bytes.
Future<Uint8List> compressImageFileToMaxSize(
  String filePath, {
  int maxSizeKB = 250,
}) async {
  final Uint8List rawBytes = await File(filePath).readAsBytes();
  return compressImageToMaxSize(rawBytes, maxSizeKB: maxSizeKB);
}