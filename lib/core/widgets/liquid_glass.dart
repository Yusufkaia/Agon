import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A rounded surface backed by native iOS Liquid Glass (`UIGlassEffect`,
/// iOS 26+) through a platform view. Older iOS gets a system material blur
/// natively; non-iOS targets (tests, previews) get a Flutter blur fallback.
///
/// Flutter [child] content is drawn on top of the glass.
class LiquidGlass extends StatelessWidget {
  const LiquidGlass({
    super.key,
    required this.child,
    this.borderRadius = 28,
    this.tintAlpha = 0.0,
    this.useNative = true,
  });

  final Widget child;
  final double borderRadius;

  /// Optional black tint (0–1) applied to the native glass for contrast.
  final double tintAlpha;

  /// Native platform views are not free; small pills can opt out.
  final bool useNative;

  static bool get _nativeAvailable =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    final native = useNative && _nativeAvailable;

    return ClipRRect(
      borderRadius: radius,
      child: Stack(
        children: [
          Positioned.fill(
            child: native
                ? UiKitView(
                    viewType: 'agon/liquid_glass',
                    creationParams: {
                      'cornerRadius': borderRadius,
                      'tintAlpha': tintAlpha,
                    },
                    creationParamsCodec: const StandardMessageCodec(),
                    hitTestBehavior: PlatformViewHitTestBehavior.transparent,
                  )
                : BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                    child: const ColoredBox(color: Color(0x8C1E1E22)),
                  ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: const Color(0x2EFFFFFF), width: 0.8),
            ),
            child: child,
          ),
        ],
      ),
    );
  }
}

/// Small chrome pill (top chips, Arena header). Content scrolls under these
/// every frame, so a live blur would re-render constantly (D5): a pre-mixed,
/// near-opaque surface looks the same on the dark board at no GPU cost.
class FrostedPill extends StatelessWidget {
  const FrostedPill({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    this.borderRadius = 22,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: const Color(0xEB1C1C20),
          borderRadius: BorderRadius.circular(borderRadius),
          border: Border.all(color: const Color(0x33FFFFFF), width: 0.8),
        ),
        child: child,
      ),
    );
  }
}
