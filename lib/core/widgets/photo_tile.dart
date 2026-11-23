import 'package:material_ui/material_ui.dart';

import '../../data/image_credits.dart';
import '../l10n.dart';
import '../theme/app_colors.dart';
import 'agon_image.dart';
import 'credited_photo.dart';

/// A card on a real photo: dark scrim for legible text, a small ⓘ for the
/// mandatory attribution (docs/image-plan.md § 3) and a coloured fallback when
/// the photo is missing, so a card never looks empty.
class PhotoTile extends StatelessWidget {
  const PhotoTile({
    super.key,
    required this.imageId,
    required this.fallback,
    required this.child,
    this.alignment,
    this.borderRadius = 20,
    this.scrim = 0.72,
    this.onTap,
    this.border,
    this.creditTop = true,
  });

  final String? imageId;

  /// Gradient colours used when there is no photo (and tinted over the scrim).
  final List<Color> fallback;
  final Widget child;

  /// Defaults to the photo's own focus.
  final Alignment? alignment;
  final double borderRadius;

  /// Strength of the bottom scrim (0–1).
  final double scrim;
  final VoidCallback? onTap;
  final Color? border;

  /// ⓘ in the top-right (default) or bottom-right corner.
  final bool creditTop;

  @override
  Widget build(BuildContext context) {
    final credit = ImageCredits.byId(imageId);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius),
          // A quiet hairline; the photo carries the colour (no coloured rims).
          border: Border.all(color: border ?? const Color(0x1FFFFFFF), width: 0.8),
          color: credit == null ? null : AppColors.surface,
          gradient: credit != null
              ? null
              : LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: fallback.length >= 2 ? fallback : [...fallback, AppColors.surface],
                ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (credit != null) AgonImage(credit: credit, alignment: alignment),
            // Scrim: transparent at the top, dark where the text sits.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.45, 1.0],
                  colors: [
                    Colors.black.withValues(alpha: credit == null ? 0.0 : 0.10),
                    Colors.black.withValues(alpha: credit == null ? 0.10 : scrim * 0.45),
                    Colors.black.withValues(alpha: credit == null ? 0.35 : scrim),
                  ],
                ),
              ),
            ),
            // Fixed-size cards: large text sizes are honoured up to 1.2× so the
            // layout never overflows (longer labels ellipsize instead).
            MediaQuery.withClampedTextScaling(maxScaleFactor: 1.2, child: child),
            if (credit != null)
              Positioned(
                right: 6,
                top: creditTop ? 6 : null,
                bottom: creditTop ? null : 6,
                child: Semantics(
                  button: true,
                  label: context.l10n.imageCredits,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => showCreditSheet(context, credit),
                    child: Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: Colors.black45, shape: BoxShape.circle),
                      child: const Icon(Icons.info_outline, size: 14, color: Colors.white70),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Legible white text on photos.
const photoTextShadow = [Shadow(color: Colors.black87, blurRadius: 8, offset: Offset(0, 1))];

/// Two-column grid of equal tiles inside a scrolling list (no nested scrolling).
class PhotoGrid extends StatelessWidget {
  const PhotoGrid({super.key, required this.children, this.aspectRatio = 1, this.spacing = 12, this.columns = 2});
  final List<Widget> children;

  /// width / height of each tile.
  final double aspectRatio;
  final double spacing;
  final int columns;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final tileW = (c.maxWidth - spacing * (columns - 1)) / columns;
      final tileH = tileW / aspectRatio;
      final rows = <Widget>[];
      for (var i = 0; i < children.length; i += columns) {
        if (i > 0) rows.add(SizedBox(height: spacing));
        final inRow = (children.length - i).clamp(0, columns);
        rows.add(SizedBox(
          height: tileH,
          // A short last row stretches its tiles, so the grid never ends with a hole.
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var k = 0; k < inRow; k++) ...[
                if (k > 0) SizedBox(width: spacing),
                Expanded(child: children[i + k]),
              ],
            ],
          ),
        ));
      }
      return Column(children: rows);
    });
  }
}
