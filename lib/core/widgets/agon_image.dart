import 'package:material_ui/material_ui.dart';

import '../../data/image_credits.dart';

/// Responsive, low-weight photo (docs/experience-plan.md D4).
///
/// * Picks the smallest bundled WebP variant that covers the on-screen
///   physical width — never the original.
/// * Decodes at display size (`ResizeImage`) to keep GPU memory low.
/// * Shows a tiny blurred preview instantly, then fades the sharp image in.
class AgonImage extends StatelessWidget {
  const AgonImage({
    super.key,
    required this.credit,
    this.fit = BoxFit.cover,
    this.alignment,
    this.fadeDuration = const Duration(milliseconds: 380),
  });

  final ImageCredit credit;
  final BoxFit fit;
  /// Defaults to the photo's own focus ([ImageCredit.focus]).
  final Alignment? alignment;
  final Duration fadeDuration;

  /// Resolves the provider for a given logical width (shared with precache).
  static ImageProvider providerFor(ImageCredit credit, double logicalWidth, double dpr) {
    final px = (logicalWidth * dpr).clamp(64.0, 4096.0);
    final path = credit.variantFor(px);
    return ResizeImage(AssetImage(path), width: px.round(), allowUpscaling: false);
  }

  /// Warm the cache for the next screen (e.g. next stage's cover).
  static Future<void> precache(BuildContext context, ImageCredit credit, double logicalWidth) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return precacheImage(providerFor(credit, logicalWidth, dpr), context);
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(builder: (context, c) {
      final w = c.hasBoundedWidth ? c.maxWidth : MediaQuery.sizeOf(context).width;
      final preview = Image.memory(
        credit.preview,
        fit: fit,
        alignment: alignment ?? credit.focus,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
      );
      return Stack(
        fit: StackFit.passthrough,
        children: [
          // Instant preview: a 20 px image upscaled with bilinear filtering is
          // naturally soft — no runtime blur filter (GPU-free).
          Positioned.fill(child: preview),
          Image(
            image: providerFor(credit, w, dpr),
            fit: fit,
            alignment: alignment ?? credit.focus,
            width: c.hasBoundedWidth ? c.maxWidth : null,
            height: c.hasBoundedHeight ? c.maxHeight : null,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
            frameBuilder: (context, child, frame, sync) {
              if (sync) return child;
              return AnimatedOpacity(
                opacity: frame == null ? 0 : 1,
                duration: fadeDuration,
                curve: Curves.easeOut,
                child: child,
              );
            },
          ),
        ],
      );
    });
  }
}
