import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/fx/fx.dart';
import '../../core/haptics.dart';
import '../../core/ios_ui.dart';
import '../../core/l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/layout.dart';
import '../../state/player_state.dart';
import '../arena/arena_screen.dart';
import '../analysis/analysis_screen.dart';
import '../profile/profile_screen.dart';
import '../trivia/trivia_screen.dart';
import 'glass_tab_bar.dart';
import 'top_status_bar.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> with RouteAware {
  int _index = 0;
  late final AppLifecycleListener _life;

  // Rewards earned while another screen (quiz, story) was on top are
  // played when the user comes back here.
  int _pendingStars = 0;
  int? _pendingLevel;

  static const _tabs = <Widget>[
    ArenaScreen(),
    TriviaScreen(),
    AnalysisScreen(),
    ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    Fx.refreshLowPower();
    _life = AppLifecycleListener(
      onResume: () {
        Fx.refreshLowPower();
        // New day while the app was in the background → reset daily tasks / streak check.
        ref.read(playerProvider.notifier).rollover();
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) appRouteObserver.subscribe(this, route);
  }

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    _life.dispose();
    super.dispose();
  }

  bool get _onTop => ModalRoute.of(context)?.isCurrent ?? true;

  @override
  void didPopNext() {
    // Let the pop transition finish first.
    Future.delayed(const Duration(milliseconds: 380), _flush);
  }

  void _flush() {
    if (!mounted || !_onTop) return;
    final stars = _pendingStars;
    final level = _pendingLevel;
    _pendingStars = 0;
    _pendingLevel = null;
    if (stars > 0) _flyStars(stars);
    if (level != null) {
      Future.delayed(Duration(milliseconds: stars > 0 ? 1100 : 0), () {
        if (mounted) _levelUp(level);
      });
    }
  }

  void _flyStars(int delta) {
    final size = MediaQuery.sizeOf(context);
    FxFly.to(
      context,
      from: Offset(size.width / 2, size.height * 0.55),
      target: FxTargets.stars,
      icon: const Icon(Icons.star_rounded, color: AppColors.proYellow, size: 26),
      count: (delta / 5).ceil().clamp(1, 6),
      color: AppColors.proYellow,
    );
  }

  void _levelUp(int level) {
    final l = context.l10n;
    TrophyOverlay.show(
      context,
      icon: Icons.military_tech_rounded,
      title: l.levelUp(level),
      subtitle: l.levelUpSub,
    );
  }

  void _select(int i) {
    if (i == _index) return;
    Haptics.selection();
    setState(() => _index = i);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(playerProvider.select((p) => p.stars), (prev, next) {
      final delta = next - (prev ?? next);
      if (delta <= 0) return;
      _onTop ? _flyStars(delta) : _pendingStars += delta;
    });
    ref.listen(playerProvider.select((p) => p.level), (prev, next) {
      if (prev == null || next <= prev) return;
      _onTop ? _levelUp(next) : _pendingLevel = next;
    });

    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: AppColors.background,
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          // Each tab paints its own themed, scroll-driven background (D2).
          _FadeIndexedStack(index: _index, children: _tabs),
          // Scrim so scrolled content dissolves before it reaches the status chips:
          // solid behind the chips, then a short fade below them (no blur, D5).
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            // Arena paints its own, deeper scrim under its season row.
            height: top + Chrome.topBarHeight + (_index == 0 ? 0 : Chrome.topScrimExtra),
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: const [AppColors.background, Color(0xF20B0B0D), Color(0x000B0B0D)],
                    stops: _index == 0
                        ? const [0, 0.85, 1]
                        : [0, (top + Chrome.topBarHeight - 6) / (top + Chrome.topBarHeight + Chrome.topScrimExtra), 1],
                  ),
                ),
              ),
            ),
          ),
          Positioned(top: top, left: 0, right: 0, child: const TopStatusBar()),
          Positioned(
            left: 16,
            right: 16,
            bottom: MediaQuery.paddingOf(context).bottom > 0
                ? MediaQuery.paddingOf(context).bottom - 8
                : Chrome.tabBarBottomGap + 8,
            child: GlassTabBar(index: _index, onSelect: _select),
          ),
        ],
      ),
    );
  }
}

/// Keeps every tab alive (like IndexedStack) but cross-fades with a small
/// lift. Only the incoming and outgoing tabs are on stage during the fade;
/// the rest are offstage (not painted, not ticking, not in semantics).
class _FadeIndexedStack extends StatefulWidget {
  const _FadeIndexedStack({required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  State<_FadeIndexedStack> createState() => _FadeIndexedStackState();
}

class _FadeIndexedStackState extends State<_FadeIndexedStack> {
  static const _d = Duration(milliseconds: 260);
  int? _leaving;
  int _generation = 0;

  @override
  void didUpdateWidget(_FadeIndexedStack old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    _leaving = old.index;
    final gen = ++_generation;
    Future.delayed(_d, () {
      if (mounted && gen == _generation) setState(() => _leaving = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = Fx.reduced(context) ? Duration.zero : _d;
    return Stack(
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < widget.children.length; i++)
          Offstage(
            offstage: i != widget.index && i != _leaving,
            child: TickerMode(
              enabled: i == widget.index,
              child: IgnorePointer(
                ignoring: i != widget.index,
                child: ExcludeSemantics(
                  excluding: i != widget.index,
                  child: AnimatedOpacity(
                    opacity: i == widget.index ? 1 : 0,
                    duration: d,
                    curve: Curves.easeOut,
                    child: AnimatedSlide(
                      offset: i == widget.index ? Offset.zero : const Offset(0, 0.015),
                      duration: d,
                      curve: Curves.easeOutCubic,
                      child: RepaintBoundary(child: widget.children[i]),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
