import 'package:material_ui/material_ui.dart';

import '../scene/scene_background.dart';

/// Static (or scroll-driven) themed background for secondary screens.
/// Thin wrapper over [SceneBackground] (docs/experience-plan.md D2).
class TacticBackground extends StatelessWidget {
  const TacticBackground({
    super.key,
    this.set = FigureSet.trophy,
    this.controller,
    this.child,
  });

  final FigureSet set;
  final ScrollController? controller;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return SceneBackground(
      controller: controller,
      resolve: SceneResolvers.fixed(set),
      child: child,
    );
  }
}
