import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/scene/scene_background.dart';
import '../../core/fx/fx.dart';
import '../../core/haptics.dart';
import '../../core/l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/credited_photo.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/shimmer_effect.dart';
import '../../data/image_credits.dart';
import '../../state/entitlements.dart';
import 'guess_controller.dart';
import 'reporter_service.dart';
import 'guess_settings_sheet.dart';
import 'moderation/message_guard.dart';

/// Mystery athlete: interrogate a fictional reporter, then submit a guess.
class GuessScreen extends ConsumerStatefulWidget {
  const GuessScreen({super.key});

  @override
  ConsumerState<GuessScreen> createState() => _GuessScreenState();
}

class _GuessScreenState extends ConsumerState<GuessScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _focus = FocusNode();
  Timer? _ticker;
  Timer? _introTimer;

  /// The reporter "types" the opening line on every visit (feels like a live chat).
  bool _introTyped = false;

  /// Messages already on screen when the page opened are shown as-is; newer
  /// reporter answers type themselves out.
  late final int _seenMessages = ref.read(guessProvider).messages.length;

  @override
  void initState() {
    super.initState();
    _seenMessages; // fix the count before anything new arrives
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final reduced = Fx.reduced(context);
      _introTimer = Timer(Duration(milliseconds: reduced ? 0 : 1100 + math.Random().nextInt(600)), () {
        if (mounted) setState(() => _introTyped = true);
      });
    });
    // Refreshes the case countdown chip.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _introTimer?.cancel();
    _input.dispose();
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _toast(String text, {bool isError = true}) {
    AppToast.show(
      context,
      text,
      icon: isError ? Icons.warning_amber_rounded : Icons.info_outline_rounded,
      color: isError ? AppColors.warning : AppColors.goldLight,
      isError: isError,
    );
  }

  /// Keeps the newest line in view while the reporter types.
  void _followTyping() {
    if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _send() async {
    final l = context.l10n;
    final block = await ref.read(guessProvider.notifier).ask(_input.text);
    if (!mounted) return;
    if (block == null) {
      _input.clear();
      return;
    }
    Haptics.heavy();
    _toast(switch (block) {
      AskBlock.outOfQuestions => l.outOfQuestions,
      AskBlock.empty => l.guardEmpty,
      AskBlock.tooLong => l.guardTooLong(MessageGuard.maxChars),
      AskBlock.tooManyWords => l.guardTooManyWords(MessageGuard.maxWords),
      AskBlock.cooldown => l.guardCooldown,
      AskBlock.profanity => l.guardProfanity,
      AskBlock.manipulation => l.guardManipulation,
      AskBlock.gibberish => l.guardGibberish,
    });
  }

  Future<void> _openGuessSheet() async {
    _focus.unfocus();
    // The sheet submits by itself and stays open for close/wrong guesses;
    // it returns the final result (correct / lost) when the case ends.
    final result = await showModalBottomSheet<GuessResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (_) => const _GuessSheet(),
    );
    if (result == null || !mounted) return;
    final l = context.l10n;
    if (result == GuessResult.correct) {
      CelebrationOverlay.show(context);
      AppHud.show(
        context,
        icon: Icons.emoji_events_rounded,
        label: l.caseSolved,
        color: AppColors.goldLight,
      );
    } else {
      Haptics.heavy();
    }
  }

  String _countdown(DateTime expires) {
    final l = context.l10n;
    final d = expires.difference(DateTime.now());
    if (d.isNegative) return l.renewing;
    return l.countdown(
      d.inDays.toString().padLeft(2, '0'),
      (d.inHours % 24).toString().padLeft(2, '0'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = ref.watch(guessProvider);
    final ctrl = ref.read(guessProvider.notifier);
    final ent = ref.watch(entitlementsProvider);
    final maxQ = ctrl.maxQuestions; // the server's limit once the case is loaded
    ref.listen(guessProvider.select((v) => v.messages.length), (_, _) => _scrollToEnd());

    // Opened as a page from Trivia (no top status bar / tab bar here).
    final safe = MediaQuery.paddingOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final bottom = math.max(keyboard + 8, safe.bottom + 12);
    final playing = s.status == GuessStatus.playing;
    final outOfQuestions = s.questionsUsed >= maxQ;

    return Scaffold(
      backgroundColor: AppColors.background,
      // The chat handles the keyboard inset itself (see `bottom`).
      resizeToAvoidBottomInset: false,
      body: SceneBackground(
      // Microphones → magnifiers & case files → camera flashes (D2).
      controller: _scroll,
      resolve: SceneResolvers.cycle(
        const [FigureSet.reporter, FigureSet.investigation, FigureSet.media],
        every: 420,
      ),
      child: Padding(
      padding: EdgeInsets.fromLTRB(16, safe.top + 6, 16, bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Semantics(
                button: true,
                label: MaterialLocalizations.of(context).backButtonTooltip,
                child: GestureDetector(
                  onTap: () => Navigator.of(context).maybePop(),
                  behavior: HitTestBehavior.opaque,
                  child: const Padding(
                    padding: EdgeInsets.fromLTRB(0, 8, 10, 8),
                    child: Icon(Icons.arrow_back_ios_new_rounded, size: 22, color: AppColors.goldLight),
                  ),
                ),
              ),
              Expanded(
                child: Text(l.mysteryAthlete,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.largeTitle),
              ),
              FrostedPill(
                padding: const EdgeInsets.all(8),
                borderRadius: 18,
                onTap: () => GuessSettingsSheet.show(context),
                child: Semantics(
                  button: true,
                  label: l.guessSettings,
                  child: const Icon(Icons.tune_rounded, size: 20, color: AppColors.goldLight),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          // Counters sit under the title so the title never truncates.
          Row(
            children: [
              _Chip(l.questionsCounter(s.questionsUsed, maxQ)),
              const SizedBox(width: 6),
              _Chip(
                s.gameCase == null ? '—' : _countdown(s.gameCase!.expiresAt),
                icon: Icons.schedule,
                gold: true,
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (keyboard == 0) ...[
            // The sport is NOT shown: it is something the player must ask.
            _CaseBanner(
              caseNumber: s.gameCase?.caseNumber,
              solved: s.status == GuessStatus.won,
            ),
            const SizedBox(height: 8),
          ],
          Expanded(
            child: s.status == GuessStatus.unavailable
                ? _Unavailable(onRetry: ctrl.retry)
                : s.status == GuessStatus.won || s.status == GuessStatus.lost
                ? _ResultCard(
                    name: s.revealedName ?? '',
                    summary: s.revealedSummary,
                    credit: s.status == GuessStatus.won ? ImageCredits.byId(s.revealedImageId) : null,
                    lost: s.status == GuessStatus.lost,
                    onTraining: ent.guessTraining ? ctrl.newTrainingCase : null,
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemCount: _introTyped ? s.messages.length + (s.sending ? 1 : 0) + 1 : 1,
                    itemBuilder: (_, i) {
                      if (i == 0) {
                        return _introTyped
                            ? _Bubble(ChatMessage(ChatRole.reporter, l.reporterIntro),
                                key: const ValueKey('intro'), typewriter: true, onGrow: _followTyping)
                            : const _TypingBubble();
                      }
                      final idx = i - 1;
                      if (idx >= s.messages.length) return const _TypingBubble();
                      final m = s.messages[idx];
                      return _Bubble(m,
                          key: ValueKey('m$idx'),
                          typewriter: m.role == ChatRole.reporter && !m.restored && idx >= _seenMessages,
                          onGrow: _followTyping);
                    },
                  ),
          ),
          if (playing) ...[
            const SizedBox(height: 6),
            _InputBar(
              controller: _input,
              focusNode: _focus,
              enabled: _introTyped && !outOfQuestions && !s.sending,
              hint: outOfQuestions ? l.outOfQuestionsHint : l.askHint,
              onSend: _send,
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 50,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.goldLight,
                  backgroundColor: AppColors.surface.withValues(alpha: 0.8),
                  side: const BorderSide(color: AppColors.gold, width: 1.6),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                onPressed: _openGuessSheet,
                child: Text(l.submitGuess),
              ),
            ),
          ],
        ],
      ),
    ),
    ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.text, {this.icon, this.gold = false});
  final String text;
  final IconData? icon;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    final color = gold ? AppColors.goldLight : AppColors.textPrimary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.stroke),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
          ],
          Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color)),
        ],
      ),
    );
  }
}

/// Fictional reporter avatar + hidden athlete silhouette. No real likeness
/// is shown before a correct guess.
class _CaseBanner extends StatelessWidget {
  const _CaseBanner({this.caseNumber, required this.solved});
  final int? caseNumber;
  final bool solved;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Container(
      height: 84,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.stroke),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF26262C), Color(0xFF141417)],
        ),
      ),
      child: Row(
        children: [
          const ReporterAvatar(size: 58),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.reporterName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(
                  l.mysteryCase('${caseNumber ?? '—'}'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.goldLight, fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ],
            ),
          ),
          // The hidden athlete: a silhouette until the case is solved.
          Container(
            width: 54,
            height: 62,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.stroke),
              gradient: RadialGradient(colors: [AppColors.gold.withValues(alpha: 0.3), Colors.black]),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Positioned(bottom: -6, child: Icon(Icons.person, size: 60, color: Colors.black)),
                if (solved)
                  const Icon(Icons.check_circle, color: AppColors.success, size: 26)
                else
                  const Text('?',
                      style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: AppColors.goldLight)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "Muhabir Deniz": a small drawn portrait (blazer, headset mic) instead of a stock icon.
class ReporterAvatar extends StatelessWidget {
  const ReporterAvatar({super.key, this.size = 58});
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        label: context.l10n.reporterName,
        image: true,
        child: SizedBox.square(dimension: size, child: const CustomPaint(painter: _ReporterPainter())),
      );
}

class _ReporterPainter extends CustomPainter {
  const _ReporterPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final c = Offset(w / 2, w / 2);
    final circle = Path()..addOval(Rect.fromCircle(center: c, radius: w / 2));
    canvas.save();
    canvas.clipPath(circle);
    // Studio backdrop.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3C4A63), Color(0xFF1C2230)],
        ).createShader(Offset.zero & size),
    );
    // Blazer + shirt + gold lapel pin.
    final body = Path()
      ..moveTo(w * 0.08, w * 1.02)
      ..quadraticBezierTo(w * 0.12, w * 0.70, w * 0.50, w * 0.68)
      ..quadraticBezierTo(w * 0.88, w * 0.70, w * 0.92, w * 1.02)
      ..close();
    canvas.drawPath(body, Paint()..color = const Color(0xFF15171C));
    final shirt = Path()
      ..moveTo(w * 0.40, w * 0.69)
      ..lineTo(w * 0.50, w * 0.86)
      ..lineTo(w * 0.60, w * 0.69)
      ..close();
    canvas.drawPath(shirt, Paint()..color = const Color(0xFFEDEDED));
    canvas.drawCircle(Offset(w * 0.30, w * 0.82), w * 0.035, Paint()..color = AppColors.goldLight);
    // Neck and head.
    final skin = Paint()..color = const Color(0xFFE9C4A2);
    canvas.drawRect(Rect.fromLTWH(w * 0.44, w * 0.56, w * 0.12, w * 0.14), skin);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.5, w * 0.43), width: w * 0.34, height: w * 0.38), skin);
    // Hair.
    final hair = Path()
      ..moveTo(w * 0.32, w * 0.44)
      ..quadraticBezierTo(w * 0.30, w * 0.20, w * 0.52, w * 0.21)
      ..quadraticBezierTo(w * 0.72, w * 0.22, w * 0.68, w * 0.44)
      ..quadraticBezierTo(w * 0.62, w * 0.30, w * 0.46, w * 0.31)
      ..quadraticBezierTo(w * 0.38, w * 0.33, w * 0.32, w * 0.44)
      ..close();
    canvas.drawPath(hair, Paint()..color = const Color(0xFF2B1D14));
    // Headset: band, ear cup and boom mic.
    final band = Paint()
      ..color = const Color(0xFF101114)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.035;
    canvas.drawArc(Rect.fromCenter(center: Offset(w * 0.5, w * 0.40), width: w * 0.42, height: w * 0.44), 3.4, 2.6,
        false, band);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.30, w * 0.45), width: w * 0.08, height: w * 0.12),
        Paint()..color = const Color(0xFF101114));
    final boom = Paint()
      ..color = const Color(0xFF101114)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.025
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * 0.31, w * 0.50), Offset(w * 0.43, w * 0.57), boom);
    canvas.drawCircle(Offset(w * 0.44, w * 0.575), w * 0.03, Paint()..color = AppColors.gold);
    canvas.restore();
    canvas.drawCircle(
      c,
      w / 2 - 1,
      Paint()
        ..color = AppColors.gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_ReporterPainter oldDelegate) => false;
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.message, {super.key, this.typewriter = false, this.onGrow});
  final ChatMessage message;

  /// Type the text out letter by letter (new reporter lines only).
  final bool typewriter;
  final VoidCallback? onGrow;

  @override
  Widget build(BuildContext context) {
    if (message.role == ChatRole.system) {
      final l = context.l10n;
      final text = switch (message.note) {
        SystemNote.onlyFirstQuestion => l.onlyFirstQuestion(message.text),
        SystemNote.wrongGuess => l.wrongGuess(message.text),
        SystemNote.reporterUnavailable => l.reporterUnavailable,
        SystemNote.slowDown => l.guessSlowDown,
        SystemNote.alreadyAsked => l.guessAlreadyAsked,
        SystemNote.dailyLimit => l.guessDailyLimit,
        null => message.text,
      };
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
        child: Text(text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.warning, fontSize: 13)),
      );
    }
    final user = message.role == ChatRole.user;
    return Align(
      alignment: user ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.76),
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        decoration: BoxDecoration(
          color: user ? const Color(0xFF141416) : const Color(0xFF3A3A40),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(user ? 20 : 6),
            bottomRight: Radius.circular(user ? 6 : 20),
          ),
          border: user ? Border.all(color: AppColors.gold, width: 1.4) : null,
        ),
        child: typewriter
            ? _Typewriter(message.text, style: const TextStyle(fontSize: 17, height: 1.25), onGrow: onGrow)
            : Text(message.text, style: const TextStyle(fontSize: 17, height: 1.25)),
      ),
    );
  }
}

/// Reveals text like someone typing: ~45 characters a second, at most ~1.6 s for
/// long answers. Plays once per widget (keyed by message), instant with reduced motion.
class _Typewriter extends StatefulWidget {
  const _Typewriter(this.text, {required this.style, this.onGrow});
  final String text;
  final TextStyle style;
  final VoidCallback? onGrow;

  @override
  State<_Typewriter> createState() => _TypewriterState();
}

class _TypewriterState extends State<_Typewriter> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  int _shown = 0;

  @override
  void initState() {
    super.initState();
    final ms = (widget.text.length * 22).clamp(250, 1600);
    _c = AnimationController(vsync: this, duration: Duration(milliseconds: ms))
      ..addListener(() {
        final n = (widget.text.length * _c.value).ceil();
        if (n != _shown) {
          setState(() => _shown = n);
          WidgetsBinding.instance.addPostFrameCallback((_) => widget.onGrow?.call());
        }
      });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (Fx.reduced(context)) {
        _c.value = 1;
      } else {
        _c.forward();
      }
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  // The bubble grows with the text, like a real chat (no empty box up front).
  Widget build(BuildContext context) =>
      Text(widget.text.substring(0, _shown.clamp(1, widget.text.length)), style: widget.style);
}

/// "Reporter is typing…" with three bouncing dots (static with reduced motion).
class _TypingBubble extends StatefulWidget {
  const _TypingBubble();

  @override
  State<_TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<_TypingBubble> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = Fx.reduced(context);
    return Semantics(
      liveRegion: true,
      label: context.l10n.guessReporterTyping,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 5),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
              decoration: const BoxDecoration(
                color: Color(0xFF3A3A40),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                  bottomLeft: Radius.circular(6),
                  bottomRight: Radius.circular(20),
                ),
              ),
              child: AnimatedBuilder(
                animation: _c,
                builder: (_, _) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < 3; i++)
                      Transform.translate(
                        offset: Offset(0, reduced ? 0 : -3 * math.sin(((_c.value - i * 0.18) % 1) * math.pi).clamp(0, 1)),
                        child: Container(
                          width: 8,
                          height: 8,
                          margin: EdgeInsets.only(right: i < 2 ? 5 : 0),
                          decoration: BoxDecoration(
                            color: AppColors.textSecondary.withValues(
                                alpha: reduced ? 0.8 : 0.45 + 0.55 * math.sin(((_c.value - i * 0.18) % 1) * math.pi).clamp(0, 1)),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 4, 0, 5),
              child: Text(context.l10n.guessReporterTyping,
                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted, fontStyle: FontStyle.italic)),
            ),
          ],
        ),
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.hint,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;
  final String hint;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 4, 6, 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.stroke),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              enabled: enabled,
              maxLines: 1,
              maxLength: MessageGuard.maxChars,
              maxLengthEnforcement: MaxLengthEnforcement.enforced,
              textInputAction: TextInputAction.send,
              keyboardAppearance: Brightness.dark,
              onSubmitted: (_) => onSend(),
              inputFormatters: [
                // No newline / tab spam, no runs of spaces.
                FilteringTextInputFormatter.deny(RegExp(r'[\n\r\t]')),
                FilteringTextInputFormatter.deny(RegExp(r' {2,}'), replacementString: ' '),
              ],
              style: const TextStyle(fontSize: 17),
              cursorColor: AppColors.gold,
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: const TextStyle(color: AppColors.textMuted),
                border: InputBorder.none,
                counterText: '',
                isDense: true,
              ),
            ),
          ),
          // Live character counter.
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (_, v, _) {
              final n = v.text.characters.length;
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text('$n/${MessageGuard.maxChars}',
                    style: TextStyle(
                        fontSize: 13,
                        color: n >= MessageGuard.maxChars
                            ? AppColors.danger
                            : AppColors.textSecondary)),
              );
            },
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: enabled ? onSend : null,
            child: CircleAvatar(
              radius: 21,
              backgroundColor: enabled ? AppColors.proYellow : AppColors.surfaceHigh,
              child: Icon(Icons.send_rounded,
                  color: enabled ? Colors.black : AppColors.textMuted, size: 21),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown only after a correct guess — the first time the identity appears.
class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.name, this.summary, this.credit, this.onTraining, this.lost = false});
  final String name;

  /// Three wrong guesses: grey "case closed" stamp, no photo, no celebration.
  final bool lost;
  final String? summary;
  final ImageCredit? credit;
  final VoidCallback? onTraining;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final initials =
        name.split(' ').where((p) => p.isNotEmpty).map((p) => p[0]).take(2).join();
    return SingleChildScrollView(
      child: ShimmerGlow(
        color: lost ? AppColors.textMuted : AppColors.goldLight,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: lost ? AppColors.stroke : AppColors.gold, width: 1.6),
            boxShadow: [
              BoxShadow(
                color: (lost ? Colors.black : AppColors.gold).withValues(alpha: 0.2),
                blurRadius: 28,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Rubber stamp slams onto the card (D3).
              StampIn(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: lost ? AppColors.textSecondary : AppColors.danger, width: 3),
                  ),
                  child: Text(
                    lost ? l.guessLostStamp : l.caseSolved.toUpperCase(),
                    style: TextStyle(
                      color: lost ? AppColors.textSecondary : AppColors.danger,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2.0,
                      fontSize: 18,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Stack(
                alignment: Alignment.center,
                children: [
                  if (!Fx.reduced(context) && !lost)
                    const RepaintBoundary(
                      child: SunburstRays(size: 240, color: AppColors.gold, rayCount: 16),
                    ),
                  if (credit != null)
                    SizedBox(
                      width: 170,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: CreditedPhoto(credit: credit!, height: 210, alignment: Alignment.topCenter),
                      ),
                    )
                  else
                    CircleAvatar(
                      radius: 54,
                      backgroundColor: AppColors.gold.withValues(alpha: 0.25),
                      child: Text(
                        initials,
                        style: const TextStyle(
                          fontSize: 38,
                          fontWeight: FontWeight.w800,
                          color: AppColors.goldLight,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
            if (lost) ...[
              Text(l.guessLostBody, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: 6),
            ],
            Text(name,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
            if (summary != null) ...[
              const SizedBox(height: 6),
              Text(summary!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.textSecondary)),
            ],
            if (onTraining != null) ...[
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.proYellow,
                  foregroundColor: Colors.black,
                ),
                onPressed: onTraining,
                icon: const Icon(Icons.fitness_center),
                label: Text(l.newTrainingCase,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
}

/// The guess: a typed name, checked on the server without AI. Three wrong names
/// close the case; a near miss (typo, swapped letters) shows yellow "close" and is
/// free twice. Stays open after close/wrong; pops with the final result.
class _GuessSheet extends ConsumerStatefulWidget {
  const _GuessSheet();

  @override
  ConsumerState<_GuessSheet> createState() => _GuessSheetState();
}

class _GuessSheetState extends ConsumerState<_GuessSheet> {
  final _input = TextEditingController();
  bool _busy = false;

  /// Last feedback line and its colour.
  (String, Color)? _feedback;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  /// Same rules as the server (server/agon_guess/names.py), so obvious non-names
  /// never leave the phone: 2+ letters, no digits or "?", ≤ 40 chars, ≤ 4 words.
  static bool _looksLikeName(String t) {
    final s = MessageGuard.normalize(t);
    if (RegExp(r'\p{L}', unicode: true).allMatches(s).length < 2) return false;
    if (s.length > 40 || s.split(' ').length > 4) return false;
    if (RegExp(r"[^\p{L}\s'’\-.]", unicode: true).hasMatch(s)) return false;
    return !MessageGuard.containsProfanity(s) && !MessageGuard.isGibberish(s);
  }

  Future<void> _submit() async {
    final l = context.l10n;
    final name = MessageGuard.normalize(_input.text);
    if (_busy || name.isEmpty) return;
    if (!_looksLikeName(name)) {
      Haptics.medium();
      setState(() => _feedback = (l.guessInvalidName, AppColors.textSecondary));
      return;
    }
    setState(() => _busy = true);
    final out = await ref.read(guessProvider.notifier).submitGuess(name);
    if (!mounted) return;
    setState(() => _busy = false);
    if (out == null) {
      setState(() => _feedback = (l.reporterUnavailable, AppColors.textSecondary));
      return;
    }
    switch (out.result) {
      case GuessResult.correct || GuessResult.lost:
        Navigator.of(context).pop(out.result);
      case GuessResult.close:
        Haptics.medium();
        setState(() => _feedback = (out.attemptUsed ? l.guessCloseUsed : l.guessCloseFree, AppColors.proYellow));
      case GuessResult.wrong:
        Haptics.heavy();
        _input.clear();
        setState(() => _feedback = (l.guessWrongLeft(out.attemptsLeft ?? 0), AppColors.danger));
      case GuessResult.invalid:
        setState(() => _feedback = (l.guessInvalidName, AppColors.textSecondary));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = ref.watch(guessProvider);
    final left = s.attemptsLeft.clamp(0, GuessController.attempts);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.guessSheetTitle, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          // Attempts: gold = left, grey = used.
          Row(
            children: [
              for (var i = 0; i < GuessController.attempts; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Icon(
                    i < left ? Icons.circle : Icons.circle_outlined,
                    size: 14,
                    color: i < left ? AppColors.gold : AppColors.textMuted,
                  ),
                ),
              const SizedBox(width: 4),
              Text(l.guessAttemptsLeft(left), style: const TextStyle(color: AppColors.textSecondary)),
            ],
          ),
          if (s.guesses.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final (name, r) in s.guesses) _GuessChip(name: name, result: r)],
            ),
          ],
          const SizedBox(height: 14),
          TextField(
            controller: _input,
            autofocus: true,
            maxLength: 40,
            enabled: !_busy,
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            keyboardAppearance: Brightness.dark,
            cursorColor: AppColors.gold,
            onSubmitted: (_) => _submit(),
            onChanged: (_) {
              if (_feedback != null) setState(() => _feedback = null);
            },
            decoration: InputDecoration(
              hintText: l.guessSheetHint,
              counterText: '',
              prefixIcon: const Icon(Icons.person_search_rounded),
              filled: true,
              fillColor: AppColors.surfaceHigh,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            child: _feedback == null
                ? const SizedBox(height: 10)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(4, 10, 4, 4),
                    child: Text(_feedback!.$1,
                        style: TextStyle(color: _feedback!.$2, fontWeight: FontWeight.w700)),
                  ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.gold,
                foregroundColor: Colors.black,
                shape: const StadiumBorder(),
              ),
              onPressed: _busy || left == 0 ? null : _submit,
              child: _busy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(l.submitGuess, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
    );
  }
}

/// A previous guess: yellow "close", red "wrong".
class _GuessChip extends StatelessWidget {
  const _GuessChip({required this.name, required this.result});
  final String name;
  final GuessResult result;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final close = result == GuessResult.close;
    final color = close ? AppColors.proYellow : AppColors.danger;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.7)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: color, fontWeight: FontWeight.w700, decoration: close ? null : TextDecoration.lineThrough)),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
            child: Text(close ? l.guessCloseBadge : l.guessWrongBadge,
                style: const TextStyle(color: Colors.black, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.8)),
          ),
        ],
      ),
    );
  }
}

/// The server could not be reached (offline, or Firebase not configured).
class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.onRetry});
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded, size: 44, color: AppColors.textSecondary),
            const SizedBox(height: 14),
            Text(l.guessOffline, textAlign: TextAlign.center, style: AppText.body),
            const SizedBox(height: 18),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.goldLight,
                side: const BorderSide(color: AppColors.gold, width: 1.4),
                shape: const StadiumBorder(),
              ),
              onPressed: onRetry,
              child: Text(l.guessRetry, style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }
}
