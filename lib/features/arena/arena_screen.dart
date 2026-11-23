import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/fx/fx.dart';
import '../../core/haptics.dart';
import '../../core/l10n.dart';
import '../../core/scene/scene_background.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/shimmer_effect.dart';
import '../../core/widgets/spring_button.dart';
import '../../data/content.dart';
import '../../data/models.dart';
import '../../state/player_state.dart';
import '../../state/settings_state.dart';
import '../trivia/quiz_screen.dart';
import 'arena_segment_layout.dart';
import 'arena_settings_sheet.dart';
import 'quick_question_sheet.dart';
import 'story_card.dart';

enum _ChapterState { locked, current, done }

/// One scroll band of the journey (for the themed background).
typedef _Band = ({double start, double end, FigureSet set, Color tint});

/// The long career journey (D1/D2): seasons → chapters → 3 stories, each
/// with 3–4 branching questions, + final. Bottom = start; the map scrolls
/// upward and the background figures follow the sport of the chapter you
/// are looking at. Chapters of sports turned off in Arena Ayarları are
/// left out of the path.
class ArenaScreen extends ConsumerStatefulWidget {
  const ArenaScreen({super.key});

  @override
  ConsumerState<ArenaScreen> createState() => _ArenaScreenState();
}

class _ArenaScreenState extends ConsumerState<ArenaScreen> {
  static const _segmentH = ArenaSegmentLayout.height;
  static const _seasonH = 164.0;
  static const _collapsedH = 66.0;
  static const _endH = 150.0;

  final _scroll = ScrollController();
  String? _scrolledFor;
  String? _precachedFor;
  List<_Band> _bands = const [];
  double _listBottom = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _toast(String text, {bool isError = true}) {
    AppToast.show(
      context,
      text,
      icon: isError ? Icons.lock_outline_rounded : Icons.info_outline_rounded,
      color: isError ? AppColors.warning : AppColors.goldLight,
      isError: isError,
    );
  }

  // ---------------------------------------------------------------- actions

  Future<void> _onStage(Chapter c, _ChapterState state, int i) async {
    final l = context.l10n;
    final player = ref.read(playerProvider);
    if (state == _ChapterState.locked) return _toast(l.chapterLocked);
    final reachable = c.stages.take(i).every((s) => player.completedStages.contains(s.id));
    if (!reachable) return _toast(l.finishPrevious);
    await StoryCard.open(context, c.stages[i], c);
  }

  Future<void> _onBranch(Chapter c, _ChapterState state, int stageIdx, int q, Offset at) async {
    final l = context.l10n;
    final player = ref.read(playerProvider);
    final stage = c.stages[stageIdx];
    if (state == _ChapterState.locked) return _toast(l.chapterLocked);
    final reachable = c.stages.take(stageIdx).every((s) => player.completedStages.contains(s.id));
    if (!reachable) return _toast(l.finishPrevious);
    if (player.branchAnswers.containsKey(stage.branchId(q))) return;
    if (!player.openedStages.contains(stage.id)) {
      _toast(l.openStoryFirst, isError: false);
      await StoryCard.open(context, stage, c);
      return;
    }
    await QuickQuestionSheet.show(
      context,
      stage.branchQuestions[q],
      label: '${l.branchQuestion} ${q + 1}/${stage.branchQuestions.length}',
      onAnswered: (correct) {
        final done = ref.read(playerProvider.notifier).answerBranch(stage, q, correct: correct);
        if (!done) return;
        // Stage finished → a key flies into the wallet.
        Future.delayed(const Duration(milliseconds: 350), () {
          if (!mounted) return;
          FxFly.to(
            context,
            from: at,
            target: FxTargets.keys,
            icon: const Icon(Icons.vpn_key_rounded, color: AppColors.goldLight, size: 26),
          );
          AppToast.success(context, l.stageComplete, icon: Icons.vpn_key_rounded);
          final allDone = c.stages.every((s) => ref.read(playerProvider).completedStages.contains(s.id));
          if (allDone) {
            Future.delayed(const Duration(milliseconds: 1400), () {
              if (mounted) AppToast.show(context, l.finalUnlocked, icon: Icons.lock_open_rounded);
            });
          }
        });
      },
    );
  }

  Future<void> _onBonus(Chapter c, _ChapterState state, int i, Offset at) async {
    final l = context.l10n;
    final id = '${c.id}-b$i';
    if (state == _ChapterState.locked) return _toast(l.chapterLocked);
    if (ref.read(playerProvider).completedBonus.contains(id)) return;
    await QuickQuestionSheet.show(
      context,
      c.bonus[i],
      label: l.bonusQuestion,
      onAnswered: (correct) {
        ref.read(playerProvider.notifier).completeBonus(id, correct: correct);
        if (!correct) return;
        Future.delayed(const Duration(milliseconds: 350), () {
          if (!mounted) return;
          FxFly.to(
            context,
            from: at,
            target: FxTargets.keys,
            icon: const Icon(Icons.vpn_key_rounded, color: AppColors.goldLight, size: 26),
          );
          AppToast.success(context, l.bonusKey, icon: Icons.vpn_key_rounded);
        });
      },
    );
  }

  Future<void> _onFinal(Chapter c, _ChapterState state) async {
    final l = context.l10n;
    if (state == _ChapterState.locked) return _toast(l.chapterLocked);
    final player = ref.read(playerProvider);
    final done = c.stages.where((s) => player.completedStages.contains(s.id)).length;
    if (done < c.stages.length) return _toast(l.finalNeedsStages(done));
    final correct = await QuizScreen.open(
      context,
      title: c.isSeasonFinale ? l.seasonFinal : l.finalMatch,
      questions: c.finalQuestions,
      starReward: c.isSeasonFinale ? 100 : 50,
    );
    if (correct == null || !mounted) return;
    final firstTime = !ref.read(playerProvider).completedChapters.contains(c.id);
    ref.read(playerProvider.notifier).completeChapter(c.id);
    if (!firstTime) return;
    Haptics.medium();
    if (c.isSeasonFinale) {
      await TrophyOverlay.show(
        context,
        icon: Icons.emoji_events_rounded,
        title: l.seasonCup(c.season),
        subtitle: l.seasonCupSub,
      );
    } else {
      await TrophyOverlay.show(
        context,
        icon: Icons.workspace_premium_rounded,
        title: l.chapterComplete,
        subtitle: c.title,
        color: c.color.computeLuminance() < 0.15 ? AppColors.goldLight : c.color,
      );
    }
  }

  // ---------------------------------------------------------------- background

  SceneFrame _resolveScene(double pixels, double viewport) {
    if (_bands.isEmpty) return const SceneFrame(FigureSet.trophy);
    final pos = pixels + viewport * 0.55 - _listBottom;
    var i = _bands.indexWhere((b) => pos < b.end);
    if (i < 0) i = _bands.length - 1;
    final band = _bands[i];
    final next = i + 1 < _bands.length ? _bands[i + 1] : band;
    const fadeZone = 220.0;
    final t = ((pos - (band.end - fadeZone)) / fadeZone).clamp(0.0, 1.0);
    return SceneFrame(
      band.set,
      b: next.set,
      t: t,
      tint: Color.lerp(band.tint, next.tint, t),
    );
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final player = ref.watch(playerProvider);
    final l = context.l10n;
    final pad = Chrome.contentPadding(context, h: 0);
    _listBottom = pad.bottom - 8;

    final visible = Content.chapters
        .where((c) => c.sports.any(settings.arenaSports.contains))
        .toList();
    final currentIdx = visible.indexWhere((c) => !player.completedChapters.contains(c.id));

    // Bottom→top item list (ListView is reversed) + background bands.
    final items = <(Widget, double)>[];
    final bands = <_Band>[];
    double y = 0;
    void add(Widget w, double h, FigureSet set, Color tint) {
      items.add((w, h));
      bands.add((start: y, end: y + h, set: set, tint: tint));
      y += h;
    }

    double? currentOffset;
    var currentStartsSeason = false;
    int? lastSeason;
    for (var i = 0; i < visible.length; i++) {
      final c = visible[i];
      if (c.season != lastSeason) {
        lastSeason = c.season;
        final inSeason = visible.where((x) => x.season == c.season).toList();
        final doneInSeason = inSeason.where((x) => player.completedChapters.contains(x.id)).length;
        add(
          _SeasonBanner(
            season: c.season,
            done: doneInSeason,
            total: inSeason.length,
            sports: {for (final x in inSeason) ...x.sports}.toList(),
          ),
          _seasonH,
          FigureSet.trophy,
          AppColors.gold,
        );
      }
      final state = i < currentIdx || currentIdx == -1
          ? _ChapterState.done
          : (i == currentIdx ? _ChapterState.current : _ChapterState.locked);
      if (state == _ChapterState.current) {
        currentOffset = y;
        currentStartsSeason = i == 0 || visible[i - 1].season != c.season;
      }
      final set = c.sports.length == 1 ? FigureSet.forSport(c.sports.first) : FigureSet.trophy;
      if (state == _ChapterState.done && !settings.showCompletedChapters) {
        add(_CollapsedChapter(chapter: c), _collapsedH, set, c.color);
        continue;
      }
      add(
        _ChapterSegment(
          chapter: c,
          state: state,
          isFirst: i == 0,
          player: player,
          onStage: (s) => _onStage(c, state, s),
          onBranch: (s, q, at) => _onBranch(c, state, s, q, at),
          onBonus: (b, at) => _onBonus(c, state, b, at),
          onFinal: () => _onFinal(c, state),
        ),
        _segmentH,
        set,
        c.color,
      );
    }
    add(const _JourneyEnd(), _endH, FigureSet.trophy, AppColors.gold);
    _bands = bands;

    // Jump to the active chapter once per filter/progress combination.
    final scrollKey = '${settings.arenaSports.length}-$currentIdx-${settings.showCompletedChapters}';
    if (_scrolledFor != scrollKey && currentOffset != null) {
      _scrolledFor = scrollKey;
      // First chapter of a season: keep its season banner in view above the tab bar too.
      final target = math.max(0.0, currentOffset - (currentStartsSeason ? _seasonH + 24 : 40));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scroll.hasClients) return;
        _scroll.animateTo(
          target.clamp(0.0, _scroll.position.maxScrollExtent),
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOutCubic,
        );
      });
    }
    // Warm the current chapter's covers so story cards open instantly.
    if (currentIdx >= 0 && _precachedFor != visible[currentIdx].id) {
      _precachedFor = visible[currentIdx].id;
      final stages = visible[currentIdx].stages;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) precacheStageCovers(context, stages);
      });
    }

    final season = currentIdx >= 0 ? visible[currentIdx].season : Content.seasonCount;
    final inSeason = visible.where((c) => c.season == season);
    final doneCount = inSeason.where((c) => player.completedChapters.contains(c.id)).length;

    return SceneBackground(
      controller: _scroll,
      reverse: true,
      resolve: _resolveScene,
      child: Stack(
        children: [
          ListView.builder(
            controller: _scroll,
            reverse: true,
            padding: EdgeInsets.only(top: pad.top + 72, bottom: _listBottom),
            itemCount: items.length,
            itemBuilder: (_, i) => RepaintBoundary(
              child: SizedBox(height: items[i].$2, child: items[i].$1),
            ),
          ),
          // Content dissolves before it reaches the status chips and the season row.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: pad.top + 64,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: const [AppColors.background, Color(0xF00B0B0D), Color(0x000B0B0D)],
                    stops: [0, (pad.top + 36) / (pad.top + 64), 1],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: pad.top - 2,
            left: 16,
            right: 16,
            child: Row(
              children: [
                // The season chip shrinks only when the row really runs out of space.
                Expanded(
                  child: Row(
                    children: [
                    Flexible(
                      child: FrostedPill(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                        child: Text(
                          '${l.seasonLabel(season)} · ${l.seasonProgress(doneCount, inSeason.length)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Semantics(
                      label: '${l.keysLabel}: ${player.keys}',
                      child: FrostedPill(
                        key: FxTargets.keys,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.vpn_key_rounded, size: 17, color: AppColors.goldLight),
                            const SizedBox(width: 5),
                            IgniteOnIncrease(
                              value: player.keys,
                              color: AppColors.goldLight,
                              child: RollingNumber(
                                value: player.keys,
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FrostedPill(
                  padding: const EdgeInsets.all(10),
                  borderRadius: 22,
                  onTap: () => ArenaSettingsSheet.show(context),
                  child: Semantics(
                    label: l.arenaSettings,
                    button: true,
                    child: const Icon(Icons.tune_rounded, size: 22, color: AppColors.goldLight),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Segment

class _ChapterSegment extends StatelessWidget {
  const _ChapterSegment({
    required this.chapter,
    required this.state,
    required this.isFirst,
    required this.player,
    required this.onStage,
    required this.onBranch,
    required this.onBonus,
    required this.onFinal,
  });

  final Chapter chapter;
  final _ChapterState state;
  final bool isFirst;
  final PlayerState player;
  final ValueChanged<int> onStage;
  final void Function(int stage, int question, Offset at) onBranch;
  final void Function(int bonus, Offset at) onBonus;
  final VoidCallback onFinal;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final mirror = chapter.number.isEven;
    final locked = state == _ChapterState.locked;
    final done = state == _ChapterState.done;
    final reduced = Fx.reduced(context);

    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth, h = c.maxHeight;

      final completed = chapter.stages.map((s) => player.completedStages.contains(s.id)).toList();
      final currentStage = locked ? -1 : completed.indexOf(false);
      final allStagesDone = !completed.contains(false);

      Widget node(Offset center, double size, Widget child) => Positioned(
            left: center.dx - size / 2,
            top: center.dy - size / 2,
            width: size,
            height: size,
            child: child,
          );

      // All positions come from ArenaSegmentLayout (spacing is tested there).
      final lay = ArenaSegmentLayout(
        width: w,
        mirror: mirror,
        currentStage: currentStage,
        branchCounts: [for (final st in chapter.stages) st.branchQuestions.length],
        bonusCount: chapter.bonus.length,
        seasonFinale: chapter.isSeasonFinale,
      );
      final branchCenters = lay.branches;

      return Opacity(
        opacity: locked ? 0.5 : 1,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _PathPainter(
                  color: locked ? AppColors.textMuted : AppColors.gold,
                  points: [
                    Offset(w / 2, h),
                    ...lay.stages,
                    lay.finalCenter,
                    Offset(w / 2, 0),
                  ],
                  spokes: [
                    for (var s = 0; s < branchCenters.length; s++)
                      for (final b in branchCenters[s]) (lay.stages[s], b),
                    for (var b = 0; b < lay.bonus.length; b++)
                      (lay.stages[b == 0 ? 0 : 1], lay.bonus[b]),
                  ],
                ),
              ),
            ),
            // Final (+ rays once unlocked)
            if (!locked && allStagesDone && !done && !reduced)
              Positioned(
                left: lay.finalCenter.dx - 110,
                top: lay.finalCenter.dy - 110,
                width: 220,
                height: 220,
                child: const IgnorePointer(
                  child: RepaintBoundary(
                    child: SunburstRays(size: 220, color: AppColors.gold, rayCount: 14),
                  ),
                ),
              ),
            node(
              lay.finalCenter,
              lay.finalSize,
              _FinalNode(
                unlocked: !locked && allStagesDone,
                done: done,
                seasonFinale: chapter.isSeasonFinale,
                onTap: onFinal,
              ),
            ),
            Positioned.fromRect(
              rect: lay.finalLabel,
              child: Text(
                chapter.isSeasonFinale ? l.seasonFinal : l.finalMatch,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
            // Bonus bubbles
            for (var i = 0; i < lay.bonus.length; i++)
              node(
                lay.bonus[i],
                ArenaSegmentLayout.bonusSize,
                Builder(
                  builder: (ctx) {
                    final id = '${chapter.id}-b$i';
                    final answered = player.completedBonus.contains(id);
                    return _CoinNode(
                      ringColor: const Color(0xFFBF5AF2),
                      highlight: !locked && !answered,
                      pulse: false,
                      onTap: () => onBonus(i, Fx.centerOfContext(ctx) ?? Offset.zero),
                      child: Icon(
                        answered ? Icons.check : Icons.card_giftcard_rounded,
                        color: const Color(0xFFD9A7FF),
                        size: 22,
                      ),
                    );
                  },
                ),
              ),
            // Branch questions
            for (var s = 0; s < branchCenters.length; s++)
              for (var q = 0; q < branchCenters[s].length; q++)
                node(
                  branchCenters[s][q],
                  ArenaSegmentLayout.branchSize,
                  Builder(builder: (ctx) {
                    final stage = chapter.stages[s];
                    final answer = player.branchAnswers[stage.branchId(q)];
                    final reachable = !locked && completed.take(s).every((d) => d);
                    final open = reachable && player.openedStages.contains(stage.id);
                    return _BranchNode(
                      answer: answer,
                      available: open && answer == null,
                      dim: !reachable,
                      color: chapter.color,
                      onTap: () => onBranch(s, q, Fx.centerOfContext(ctx) ?? Offset.zero),
                    );
                  }),
                ),
            // Stages
            for (var i = 0; i < lay.stages.length; i++)
              () {
                final stage = chapter.stages[i];
                final isCurrent = i == currentStage;
                final opened = player.openedStages.contains(stage.id);
                final size = lay.stageSizes[i];
                final Widget content = isCurrent
                    ? Text('${stage.number}',
                        style: const TextStyle(
                            fontSize: 40, fontWeight: FontWeight.w800, color: AppColors.goldLight))
                    : completed[i]
                        ? const Icon(Icons.vpn_key_rounded, color: AppColors.goldLight, size: 24)
                        : Icon(locked ? Icons.lock_rounded : Icons.lock_outline_rounded,
                            color: AppColors.gold, size: 24);
                return node(
                  lay.stages[i],
                  size,
                  _CoinNode(
                    ringColor: AppColors.gold,
                    highlight: isCurrent,
                    pulse: isCurrent && !opened,
                    big: isCurrent,
                    onTap: () => onStage(i),
                    child: content,
                  ),
                );
              }(),
            // "Start here / Continue" beside the active stage, opposite its
            // branch fan — never touching the banner (see ArenaSegmentLayout).
            if (state == _ChapterState.current && lay.tooltip != null)
              Positioned.fromRect(
                rect: lay.tooltip!,
                child: _Tooltip(
                  isFirst && currentStage == 0 && player.openedStages.isEmpty
                      ? l.startHere
                      : l.continueHere,
                  pointsRight: lay.tooltipOnLeft,
                ),
              ),
            // Chapter banner (start of the chapter, bottom of the segment)
            Positioned.fromRect(
              rect: lay.banner,
              child: _ChapterBanner(
                chapter: chapter,
                state: state,
                stagesDone: completed.where((d) => d).length,
              ),
            ),
          ],
        ),
      );
    });
  }
}

class _BranchNode extends StatelessWidget {
  const _BranchNode({
    required this.answer,
    required this.available,
    required this.dim,
    required this.color,
    required this.onTap,
  });

  final bool? answer;
  final bool available;
  final bool dim;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ring = switch (answer) {
      true => AppColors.success,
      false => AppColors.danger,
      null => available ? AppColors.goldLight : AppColors.textMuted,
    };
    return SpringButton(
      onTap: onTap,
      child: Opacity(
        opacity: dim ? 0.45 : 1,
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF1B1B1F),
            border: Border.all(color: ring, width: 2.2),
            boxShadow: [
              if (available) BoxShadow(color: AppColors.gold.withValues(alpha: 0.45), blurRadius: 14),
              if (answer == true) BoxShadow(color: AppColors.success.withValues(alpha: 0.35), blurRadius: 10),
            ],
          ),
          alignment: Alignment.center,
          // Only the question you can answer now shows "?"; the rest are quiet dots.
          child: answer == null && !available
              ? Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: ring),
                )
              : Icon(
                  switch (answer) {
                    true => Icons.check_rounded,
                    false => Icons.close_rounded,
                    null => Icons.question_mark_rounded,
                  },
                  size: 18,
                  color: ring,
                ),
        ),
      ),
    );
  }
}

/// No live blur (D5): a pre-mixed translucent gradient looks the same and
/// costs nothing while scrolling.
class _ChapterBanner extends StatelessWidget {
  const _ChapterBanner({required this.chapter, required this.state, required this.stagesDone});

  final Chapter chapter;
  final _ChapterState state;
  final int stagesDone;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final color = chapter.color;
    final active = state == _ChapterState.current;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(colors: [
          Color.alphaBlend(color.withValues(alpha: 0.38), const Color(0xFF16161A)),
          const Color(0xF217171A),
        ]),
        border: Border.all(
          color: active ? color : AppColors.stroke,
          width: active ? 1.6 : 1,
        ),
        boxShadow: active ? [BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 18)] : null,
      ),
      child: Row(
        children: [
          Text(chapter.sports.map((s) => s.emoji).join(),
              style: TextStyle(fontSize: chapter.sports.length > 2 ? 16 : 26)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${l.chapterLabel(chapter.number).toUpperCase()} · '
                  '${chapter.sports.map((s) => s.label(l)).join(' · ')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 11.5,
                      letterSpacing: 0.8,
                      fontWeight: FontWeight.w800,
                      color: color.computeLuminance() < 0.2 ? AppColors.goldLight : color),
                ),
                const SizedBox(height: 2),
                Text(chapter.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
          if (state == _ChapterState.done)
            const Icon(Icons.emoji_events, color: AppColors.goldLight)
          else if (state == _ChapterState.locked)
            const Icon(Icons.lock_rounded, color: AppColors.textMuted)
          else
            Row(
              children: [
                for (var i = 0; i < chapter.stages.length; i++)
                  Icon(Icons.vpn_key_rounded,
                      size: 17, color: i < stagesDone ? AppColors.goldLight : AppColors.textMuted),
              ],
            ),
        ],
      ),
    );
  }
}

class _CollapsedChapter extends StatelessWidget {
  const _CollapsedChapter({required this.chapter});
  final Chapter chapter;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.stroke),
        ),
        child: Row(
          children: [
            const Icon(Icons.check_circle, color: AppColors.success, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${l.chapterLabel(chapter.number)} · ${chapter.title}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Text(chapter.sports.map((s) => s.emoji).join()),
          ],
        ),
      ),
    );
  }
}

class _SeasonBanner extends StatelessWidget {
  const _SeasonBanner({
    required this.season,
    required this.done,
    required this.total,
    required this.sports,
  });

  final int season;
  final int done;
  final int total;
  final List<SportType> sports;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final complete = done == total && total > 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: ShimmerGlow(
        color: AppColors.goldLight,
        enabled: complete && !Fx.reduced(context),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF3A2C0C), Color(0xFF151208)],
            ),
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.7), width: 1.4),
            boxShadow: [BoxShadow(color: AppColors.gold.withValues(alpha: 0.18), blurRadius: 24)],
          ),
          child: Row(
            children: [
              Icon(complete ? Icons.emoji_events : Icons.emoji_events_outlined,
                  size: 48, color: AppColors.goldLight),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(l.seasonLabel(season).toUpperCase(),
                        maxLines: 1,
                        style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5,
                            color: AppColors.goldLight)),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: total == 0 ? 0 : done / total,
                        minHeight: 8,
                        backgroundColor: Colors.black45,
                        color: AppColors.gold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text('${l.seasonProgress(done, total)}  ${sports.map((s) => s.emoji).join(' ')}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _JourneyEnd extends StatelessWidget {
  const _JourneyEnd();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.flag_circle_outlined, size: 44, color: AppColors.textMuted),
          const SizedBox(height: 8),
          Text(context.l10n.journeyEnd, style: const TextStyle(color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Nodes

class _CoinNode extends StatelessWidget {
  const _CoinNode({
    required this.child,
    required this.onTap,
    required this.ringColor,
    this.highlight = false,
    this.pulse = false,
    this.big = false,
  });

  final Widget child;
  final VoidCallback onTap;
  final Color ringColor;
  final bool highlight;
  final bool pulse;
  final bool big;

  @override
  Widget build(BuildContext context) {
    Widget node = Container(
      padding: EdgeInsets.all(big ? 11 : 0),
      decoration: big
          ? const BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [Color(0xFF8A6418), Color(0xFF4A3508)]),
            )
          : null,
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF1B1B1F),
          border: Border.all(color: ringColor, width: big ? 5 : 3),
          boxShadow: [
            if (highlight) BoxShadow(color: ringColor.withValues(alpha: 0.55), blurRadius: 24),
            const BoxShadow(color: Colors.black54, blurRadius: 8, offset: Offset(0, 4)),
          ],
        ),
        child: child,
      ),
    );

    // Only the one node that invites a tap breathes (D5: few animations).
    if (pulse && !Fx.reduced(context)) {
      node = RepaintBoundary(
        child: PulsingGlow(color: AppColors.goldLight, radius: 36, blurRadius: 22, child: node),
      );
    }
    return SpringButton(onTap: onTap, child: node);
  }
}

class _FinalNode extends StatelessWidget {
  const _FinalNode({
    required this.unlocked,
    required this.done,
    required this.seasonFinale,
    required this.onTap,
  });

  final bool unlocked;
  final bool done;
  final bool seasonFinale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    Widget node = Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        const Positioned(
          top: -20,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Icon(Icons.star, size: 13, color: AppColors.gold),
              SizedBox(width: 8),
              Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: Icon(Icons.star, size: 17, color: AppColors.goldLight),
              ),
              SizedBox(width: 8),
              Icon(Icons.star, size: 13, color: AppColors.gold),
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const RadialGradient(colors: [Color(0xFF3A2C0C), Color(0xFF17130A)]),
            border: Border.all(color: AppColors.goldLight, width: seasonFinale ? 6 : 5),
            boxShadow: [
              BoxShadow(
                color: AppColors.gold.withValues(alpha: unlocked ? 0.65 : 0.25),
                blurRadius: unlocked ? 30 : 18,
              ),
            ],
          ),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                done
                    ? Icons.emoji_events
                    : unlocked
                        ? Icons.lock_open_rounded
                        : Icons.lock_rounded,
                size: 18,
                color: done ? AppColors.goldLight : AppColors.textSecondary,
              ),
              // Part of the badge graphic: fixed size so it always fits the circle.
              Text(context.l10n.finalBadge,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                      fontSize: seasonFinale ? 24 : 21,
                      fontWeight: FontWeight.w900,
                      color: AppColors.goldLight,
                      letterSpacing: 0.5)),
            ],
          ),
        ),
      ],
    );

    if (unlocked && !done && !Fx.reduced(context)) {
      node = RepaintBoundary(child: ShimmerGlow(color: AppColors.goldLight, child: node));
    }
    return SpringButton(onTap: onTap, child: node);
  }
}

class _Tooltip extends StatelessWidget {
  const _Tooltip(this.text, {required this.pointsRight});
  final String text;

  /// Arrow on the right edge (tooltip is left of the stage) or the left edge.
  final bool pointsRight;

  @override
  Widget build(BuildContext context) {
    final bubble = Flexible(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: AppColors.surfaceHigh,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.stroke),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(text, maxLines: 1, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        ),
      ),
    );
    final arrow = CustomPaint(size: const Size(8, 16), painter: _ArrowPainter(pointsRight: pointsRight));
    return Row(
      mainAxisAlignment: pointsRight ? MainAxisAlignment.end : MainAxisAlignment.start,
      children: pointsRight ? [bubble, arrow] : [arrow, bubble],
    );
  }
}

class _ArrowPainter extends CustomPainter {
  const _ArrowPainter({required this.pointsRight});
  final bool pointsRight;

  @override
  void paint(Canvas canvas, Size s) {
    final path = pointsRight
        ? (Path()
          ..moveTo(0, 0)
          ..lineTo(s.width, s.height / 2)
          ..lineTo(0, s.height))
        : (Path()
          ..moveTo(s.width, 0)
          ..lineTo(0, s.height / 2)
          ..lineTo(s.width, s.height));
    canvas.drawPath(path..close(), Paint()..color = AppColors.surfaceHigh);
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => old.pointsRight != pointsRight;
}

/// Dashed path through the stages + thin dashed spokes to branch/bonus nodes.
class _PathPainter extends CustomPainter {
  _PathPainter({required this.points, required this.spokes, required this.color});

  final List<Offset> points;
  final List<(Offset, Offset)> spokes;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < points.length - 1; i++) {
      final a = points[i], b = points[i + 1];
      final midY = (a.dy + b.dy) / 2;
      path.cubicTo(a.dx, midY, b.dx, midY, b.dx, b.dy);
    }
    _dash(canvas, path, paint, 14, 7); // calmer: longer dashes, fewer gaps

    final thin = Paint()
      ..color = color.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    // Spokes are plain hairlines: the stage path stays the one line to follow.
    for (final (a, b) in spokes) {
      canvas.drawLine(a, b, thin);
    }
  }

  void _dash(Canvas canvas, Path path, Paint paint, double on, double off) {
    for (final PathMetric m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + on), paint);
        d += on + off;
      }
    }
  }

  @override
  bool shouldRepaint(_PathPainter old) =>
      old.color != color || old.points.length != points.length || old.spokes.length != spokes.length ||
      !_same(old.points, points);

  static bool _same(List<Offset> a, List<Offset> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
