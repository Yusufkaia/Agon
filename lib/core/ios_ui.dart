import 'package:cupertino_ui/cupertino_ui.dart'
    show
        CupertinoAlertDialog,
        CupertinoDialogAction,
        CupertinoPageRoute,
        CupertinoTheme,
        CupertinoThemeData,
        showCupertinoDialog;
import 'package:material_ui/material_ui.dart';

import 'fx/fx.dart';
import 'haptics.dart';
import 'l10n.dart';

/// Lets screens react when a pushed route is popped (deferred rewards).
final appRouteObserver = RouteObserver<PageRoute<dynamic>>();

/// iOS-standard dialogs and transitions (docs/experience-plan.md D3).
abstract final class IosUi {
  /// Native-looking confirmation. Returns true when confirmed.
  static Future<bool> confirm(
    BuildContext context, {
    required String title,
    String? message,
    required String confirmLabel,
    String? cancelLabel,
    bool destructive = false,
  }) async {
    Haptics.light();
    final l = context.l10n;
    final ok = await showCupertinoDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => CupertinoTheme(
        data: const CupertinoThemeData(brightness: Brightness.dark),
        child: CupertinoAlertDialog(
          title: Text(title),
          content: message == null ? null : Text(message),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(cancelLabel ?? l.cancel),
            ),
            CupertinoDialogAction(
              isDefaultAction: !destructive,
              isDestructiveAction: destructive,
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(confirmLabel),
            ),
          ],
        ),
      ),
    );
    return ok ?? false;
  }

  /// Native-looking alert with optional secondary action.
  /// Returns the index of the pressed action (0 = primary, 1 = secondary).
  static Future<int?> alert(
    BuildContext context, {
    required String title,
    String? message,
    required String primaryLabel,
    String? secondaryLabel,
  }) {
    Haptics.light();
    return showCupertinoDialog<int>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => CupertinoTheme(
        data: const CupertinoThemeData(brightness: Brightness.dark),
        child: CupertinoAlertDialog(
          title: Text(title),
          content: message == null ? null : Text(message),
          actions: [
            if (secondaryLabel != null)
              CupertinoDialogAction(
                onPressed: () => Navigator.pop(ctx, 1),
                child: Text(secondaryLabel),
              ),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () => Navigator.pop(ctx, 0),
              child: Text(primaryLabel),
            ),
          ],
        ),
      ),
    );
  }

  /// Standard iOS push (edge swipe to go back).
  static Route<T> page<T>(Widget child, {bool fullscreen = false}) =>
      CupertinoPageRoute<T>(builder: (_) => child, fullscreenDialog: fullscreen);

  /// Card that grows out of the tapped spot with a dimmed backdrop.
  static Route<T> zoom<T>(Widget child) => PageRouteBuilder<T>(
        opaque: false,
        barrierDismissible: true,
        barrierColor: Colors.black54,
        barrierLabel: 'dismiss',
        transitionDuration: const Duration(milliseconds: 420),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, _, _) => child,
        transitionsBuilder: (context, anim, _, child) {
          if (Fx.reduced(context)) return FadeTransition(opacity: anim, child: child);
          final curved = CurvedAnimation(
            parent: anim,
            curve: Curves.easeOutBack,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
            child: ScaleTransition(
              scale: Tween(begin: 0.86, end: 1.0).animate(curved),
              child: child,
            ),
          );
        },
      );
}
