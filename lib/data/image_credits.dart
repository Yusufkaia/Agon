import 'dart:convert';

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

/// A licensed photo plus its responsive variants. Every real photo in the
/// app MUST come from `assets/content/images.json`, which `tool/images.py`
/// builds from license-checked sources (docs/image-plan.md).
class ImageCredit {
  const ImageCredit({
    required this.id,
    required this.title,
    required this.author,
    required this.license,
    required this.licenseUrl,
    required this.sourceUrl,
    required this.width,
    required this.height,
    required this.variants,
    required this.preview,
    this.modified = false,
    this.focusX,
    this.focusY,
  });

  final String id;
  final String title;
  final String author;
  final String license;
  final String licenseUrl;
  final String sourceUrl;

  /// Cropped / edited (must be disclosed for CC BY / BY-SA).
  final bool modified;

  /// Source pixel size (aspect ratio for layout before decode).
  final int width;
  final int height;

  /// Actual pixel width → bundled WebP asset path, ascending.
  final Map<int, String> variants;

  /// ~150–400 byte WebP shown blurred while the real image decodes.
  final Uint8List preview;

  double get aspectRatio => width / height;

  /// Where to keep the crop when the frame is a different shape (−1…1, from
  /// `"focus": [x, y]` in tool/images/sources.json). Without one, portrait
  /// photos keep their upper part — that is where faces are — and others stay centred.
  final double? focusX;
  final double? focusY;

  Alignment get focus => Alignment(focusX ?? 0, focusY ?? (height > width * 1.05 ? -0.55 : 0));

  /// Largest available variant (credits list, tests).
  String get asset => variants[variants.keys.reduce((a, b) => a > b ? a : b)]!;

  /// Smallest variant that still covers [pixelWidth] physical pixels, so a
  /// phone never downloads/decodes more than it can show.
  String variantFor(double pixelWidth) {
    final widths = variants.keys.toList()..sort();
    for (final w in widths) {
      if (w >= pixelWidth) return variants[w]!;
    }
    return variants[widths.last]!;
  }

  factory ImageCredit.fromJson(Map<String, dynamic> j) => ImageCredit(
        id: j['id'] as String,
        title: j['title'] as String,
        author: j['author'] as String,
        license: j['license'] as String,
        licenseUrl: j['license_url'] as String? ?? '',
        sourceUrl: j['source_url'] as String,
        modified: j['modified'] as bool? ?? false,
        width: j['width'] as int,
        height: j['height'] as int,
        variants: {
          for (final e in (j['variants'] as Map<String, dynamic>).entries)
            int.parse(e.key): e.value as String,
        },
        preview: base64Decode(j['preview'] as String),
        focusX: (j['focus'] as List?)?.elementAtOrNull(0)?.toDouble(),
        focusY: (j['focus'] as List?)?.elementAtOrNull(1)?.toDouble(),
      );
}

/// Whitelisted licenses (docs/image-plan.md § 1).
const allowedLicenses = {
  'Public domain', 'CC0', 'PD-USGov',
  'CC BY 2.0', 'CC BY 2.5', 'CC BY 3.0', 'CC BY 4.0',
  'CC BY-SA 2.0', 'CC BY-SA 2.5', 'CC BY-SA 3.0', 'CC BY-SA 4.0',
};

abstract final class ImageCredits {
  static const manifestPath = 'assets/content/images.json';
  static List<ImageCredit> _all = const [];

  static List<ImageCredit> get all => _all;

  /// Call once before `runApp`.
  static Future<void> load([AssetBundle? bundle]) async {
    loadJson(await (bundle ?? rootBundle).loadString(manifestPath));
  }

  static void loadJson(String json) {
    _all = [
      for (final e in jsonDecode(json) as List<dynamic>)
        ImageCredit.fromJson(e as Map<String, dynamic>),
    ];
  }

  static ImageCredit? byId(String? id) {
    if (id == null) return null;
    for (final c in _all) {
      if (c.id == id) return c;
    }
    return null;
  }
}
