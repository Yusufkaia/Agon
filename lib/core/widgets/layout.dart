import 'package:material_ui/material_ui.dart';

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
    return EdgeInsets.fromLTRB(
      h,
      mq.top + topBarHeight + 4,
      h,
      mq.bottom + tabBarHeight + tabBarBottomGap + 24,
    );
  }
}
