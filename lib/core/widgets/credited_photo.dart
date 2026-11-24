import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/image_credits.dart';
import '../l10n.dart';
import '../theme/app_colors.dart';
import 'agon_image.dart';
import 'app_toast.dart';

/// A licensed photo with an ⓘ button that opens author/license/source.
/// Attribution is mandatory for CC BY / BY-SA (docs/image-plan.md § 3).
class CreditedPhoto extends StatelessWidget {
  const CreditedPhoto({
    super.key,
    required this.credit,
    this.height,
    this.borderRadius = 20,
    this.fit = BoxFit.cover,
    this.alignment,
  });

  final ImageCredit credit;
  final double? height;
  final double borderRadius;
  final BoxFit fit;
  /// Defaults to the photo's own focus ([ImageCredit.focus]).
  final Alignment? alignment;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            AgonImage(credit: credit, fit: fit, alignment: alignment),
            Positioned(
              left: 8,
              right: 8,
              bottom: 8,
              child: LayoutBuilder(
                builder: (context, box) {
                  // Narrow photos show the license only; the sheet has the full credit.
                  final label =
                      box.maxWidth < 200 ? credit.license : '${credit.author} · ${credit.license}';
                  return Align(
                    alignment: Alignment.centerRight,
                    child: Semantics(
                      button: true,
                      label: context.l10n.imageCredits,
                      child: GestureDetector(
                        onTap: () => showCreditSheet(context, credit),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.info_outline, size: 13, color: Colors.white70),
                              const SizedBox(width: 4),
                              Flexible(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 200),
                                  child: Text(
                                    label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 11, color: Colors.white70),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showCreditSheet(BuildContext context, ImageCredit c) {
  final l = context.l10n;
  Widget row(String k, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 72,
              child: Text(k, style: const TextStyle(color: AppColors.textSecondary)),
            ),
            Expanded(child: SelectableText(v)),
          ],
        ),
      );

  return showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(c.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            row(l.author, c.author),
            row(l.license, c.license),
            row(l.source, c.sourceUrl),
            if (c.modified)
              Text(l.modifiedNote, style: const TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: c.sourceUrl));
                    Navigator.pop(ctx);
                    AppToast.success(context, l.linkCopied);
                  },
                  icon: const Icon(Icons.link, color: AppColors.goldLight),
                  label: Text(l.copyLink, style: const TextStyle(color: AppColors.goldLight)),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
