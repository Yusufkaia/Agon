import 'package:material_ui/material_ui.dart';

import '../../core/l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/agon_image.dart';
import '../../core/widgets/credited_photo.dart';
import '../../data/image_credits.dart';

/// Lists every licensed photo in the app (required attribution).
class ImageCreditsScreen extends StatelessWidget {
  const ImageCreditsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(backgroundColor: AppColors.background, title: Text(l.imageCredits)),
      backgroundColor: AppColors.background,
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        itemCount: ImageCredits.all.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(l.imageCreditsIntro,
                  style: const TextStyle(color: AppColors.textSecondary)),
            );
          }
          final c = ImageCredits.all[i - 1];
          return InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => showCreditSheet(context, c),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.stroke),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(width: 64, height: 64, child: AgonImage(credit: c)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text('${c.author} · ${c.license}',
                            style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: AppColors.textMuted),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
