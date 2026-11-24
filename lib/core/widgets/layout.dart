import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Shared chrome dimensions so tab content can pad around the floating bars.
abstract final class Chrome {
  static const topBarHeight = 56.0;

  /// Extra fade under the chips so scrolled content dissolves before reaching them.
  static const topScrimExtra = 28.0;
  static const tabBarHeight = 70.0;
  static const tabBarBottomGap = 8.0;

  /// Padding for scrollable tab content: clears status bar + top chips and
  /// the floating tab bar.
  static EdgeInsets contentPadding(BuildContext context, {double h = 16}) {
    final mq = MediaQuery.paddingOf(context);
    return EdgeInsets.fromLTRB(h, mq.top + topBarHeight + 4, h, mq.bottom + tabBarHeight + tabBarBottomGap + 24);
  }
}

/// Pushed pages draw content edge to edge; this fades scrolled content out under
/// the status bar so the clock and battery stay readable (the tab shell has its own scrim).
class StatusBarScrim extends StatelessWidget {
  const StatusBarScrim({super.key, required this.child});
  final Widget child;

  static const _fade = 14.0;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Stack(
      children: [
        Positioned.fill(child: child),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: top + _fade,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [AppColors.background, AppColors.background, AppColors.background.withValues(alpha: 0)],
                  stops: [0, top / (top + _fade), 1],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
