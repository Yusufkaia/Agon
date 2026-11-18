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

  @override
  void initState() {
    super.initState();
    // Refreshes the case countdown chip.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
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
    });
  }

  Future<void> _openGuessSheet() async {
    _focus.unfocus();
    final name = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _AthletePickerSheet(),
    );
    if (name == null || !mounted) return;
    final l = context.l10n;
    final ok = await ref.read(guessProvider.notifier).submitGuess(name);
    if (!mounted) return;
    if (ok) {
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
    final maxQ = ent.guessQuestionsPerCase;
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
              _Chip(l.questionsCounter(s.questionsUsed, maxQ)),
              const SizedBox(width: 6),
              _Chip(
                s.gameCase == null ? '—' : _countdown(s.gameCase!.expiresAt),
                icon: Icons.schedule,
                gold: true,
              ),
              const SizedBox(width: 6),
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
            child: s.status == GuessStatus.won
                ? _ResultCard(
                    name: s.revealedName ?? '',
                    summary: s.revealedSummary,
                    credit: ImageCredits.byId(s.revealedImageId),
                    onTraining: ent.guessTraining ? ctrl.newTrainingCase : null,
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemCount: s.messages.length + (s.sending ? 1 : 0) + 1,
                    itemBuilder: (_, i) {
                      if (i == 0) {
                        return _Bubble(ChatMessage(ChatRole.reporter, l.reporterIntro));
                      }
                      final idx = i - 1;
                      if (idx >= s.messages.length) {
                        return const _Bubble(ChatMessage(ChatRole.reporter, '…'));
                      }
                      return _Bubble(s.messages[idx]);
                    },
                  ),
          ),
          if (playing) ...[
            const SizedBox(height: 6),
            _InputBar(
              controller: _input,
              focusNode: _focus,
              enabled: !outOfQuestions && !s.sending,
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
      height: 150,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.stroke),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2A2A30), Color(0xFF151518)],
        ),
      ),
      child: Stack(
        children: [
          // Reporter (placeholder until the custom illustration lands).
          Positioned(
            left: 18,
            top: 16,
            child: Column(
              children: [
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF3A4252),
                    border: Border.all(color: AppColors.gold, width: 2),
                  ),
                  child: const Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(Icons.support_agent, size: 58, color: Color(0xFFF1D2B6)),
                      Positioned(
                        right: 2,
                        bottom: 2,
                        child: CircleAvatar(
                          radius: 15,
                          backgroundColor: AppColors.proYellow,
                          child: Icon(Icons.mic, size: 18, color: Colors.black),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(l.reporterName,
                    style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
              ],
            ),
          ),
          Positioned(
            right: 20,
            top: 14,
            bottom: 34,
            width: 110,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.stroke),
                gradient: RadialGradient(
                  colors: [AppColors.gold.withValues(alpha: 0.35), Colors.black],
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Icon(Icons.person, size: 92, color: Colors.black),
                  if (!solved)
                    const Text('?',
                        style: TextStyle(
                            fontSize: 38, fontWeight: FontWeight.w900, color: AppColors.goldLight))
                  else
                    const Icon(Icons.check_circle, color: AppColors.success, size: 36),
                ],
              ),
            ),
          ),
          Positioned(
            right: 16,
            left: 120,
            bottom: 8,
            child: Text(
              l.mysteryCase('${caseNumber ?? '—'}'),
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: AppColors.goldLight, fontWeight: FontWeight.w800, fontSize: 15),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.message);
  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    if (message.role == ChatRole.system) {
      final l = context.l10n;
      final text = switch (message.note) {
        SystemNote.onlyFirstQuestion => l.onlyFirstQuestion(message.text),
        SystemNote.wrongGuess => l.wrongGuess(message.text),
        SystemNote.reporterUnavailable => l.reporterUnavailable,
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
        child: Text(message.text, style: const TextStyle(fontSize: 17, height: 1.25)),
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
  const _ResultCard({required this.name, this.summary, this.credit, this.onTraining});
  final String name;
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
        color: AppColors.goldLight,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.gold, width: 1.6),
            boxShadow: [
              BoxShadow(
                color: AppColors.gold.withValues(alpha: 0.2),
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
                    border: Border.all(color: AppColors.danger, width: 3),
                  ),
                  child: Text(
                    l.caseSolved.toUpperCase(),
                    style: const TextStyle(
                      color: AppColors.danger,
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
                  if (!Fx.reduced(context))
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

/// Guess is picked from an autocomplete list — never free text.
class _AthletePickerSheet extends ConsumerStatefulWidget {
  const _AthletePickerSheet();

  @override
  ConsumerState<_AthletePickerSheet> createState() => _AthletePickerSheetState();
}

class _AthletePickerSheetState extends ConsumerState<_AthletePickerSheet> {
  List<String> _results = const [];

  Future<void> _search(String q) async {
    final r = await ref.read(guessProvider.notifier).search(q);
    if (mounted) setState(() => _results = r);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 16),
      child: SizedBox(
        height: 380,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.pickerTitle, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            TextField(
              autofocus: true,
              maxLength: 40,
              onChanged: _search,
              keyboardAppearance: Brightness.dark,
              cursorColor: AppColors.gold,
              decoration: InputDecoration(
                hintText: l.pickerHint,
                counterText: '',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: AppColors.surfaceHigh,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _results.isEmpty
                  ? Center(
                      child: Text(l.pickerEmpty,
                          style: const TextStyle(color: AppColors.textMuted)))
                  : ListView.builder(
                      itemCount: _results.length,
                      itemBuilder: (_, i) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.person_outline, color: AppColors.goldLight),
                        title: Text(_results[i]),
                        onTap: () => Navigator.pop(context, _results[i]),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
