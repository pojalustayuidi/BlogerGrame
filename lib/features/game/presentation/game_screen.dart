import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/prufani_theme.dart';
import '../../../core/di/backend_providers.dart';
import '../../economy/domain/economy_models.dart';
import '../../home/presentation/home_providers.dart';
import '../../home/presentation/home_screen.dart';
import '../../catalog/presentation/catalog_providers.dart';
import '../domain/game_models.dart';
import 'game_guide.dart';
import 'game_play_controller.dart';
import 'game_widgets.dart';

/// Full-screen gameplay. The existing category -> levels route pushes this
/// page; no legacy whole-phrase-check API is used.
class PrufaniGameScreen extends ConsumerWidget {
  const PrufaniGameScreen({super.key, required this.initialAttempt});

  final PuzzleAttempt initialAttempt;

  Future<void> _confirmHint(BuildContext context,
      PrufaniGameController controller, GamePlayState state) async {
    if (!state.canType) return;
    if (state.wallet != null && state.wallet!.hints <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Подсказки закончились. Загляни в магазин!')));
      return;
    }
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: PrufaniColors.cream,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Раскрыть букву?'),
        content: const Text(
          'Откроется буква в выбранной клетке. Расход: 1 подсказка.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Отмена')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Раскрыть')),
        ],
      ),
    );
    if (approved == true) await controller.revealSelected();
  }

  Future<void> _goHome(BuildContext context, WidgetRef ref,
      PrufaniGameController controller, GamePlayState state) async {
    if (!state.canLeave) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content:
              Text('Дождись ответа сервера или повтори незавершённый ввод.')));
      return;
    }
    if (state.attempt.status == 'in_progress') {
      final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
                  backgroundColor: PrufaniColors.cream,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(23)),
                  title: const Text('Выйти из уровня?'),
                  content: Text(!state.roundPaused &&
                          state.attempt.mistakes % state.attempt.triesPerLife > 0
                      ? 'Буквы сбросятся. За выход после ошибки спишется 1 жизнь.'
                      : 'Введённые буквы сбросятся. Шифр останется прежним.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        child: const Text('Остаться')),
                    FilledButton(
                        onPressed: () => Navigator.pop(dialogContext, true),
                        child: const Text('Выйти')),
                  ]));
      if (confirmed != true || !context.mounted) return;
      final success = await controller.forfeit();
      if (!success || !context.mounted) return;
      final notice = controller.snapshot.message;
      if (notice != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(notice)));
      }
    }
    ref.invalidate(homeOverviewProvider);
    if (state.isSolved) ref.invalidate(catalogCategoriesProvider);
    Navigator.of(context).pushAndRemoveUntil<void>(
        MaterialPageRoute<void>(builder: (_) => const PrufaniHomeScreen()),
        (route) => false);
  }

  Future<void> _restart(BuildContext context, WidgetRef ref,
      PrufaniGameController controller) async {
    final fresh = await controller.restart();
    if (fresh == null || !context.mounted) return;
    try {
      final id = await ref.read(authRepositoryProvider).getPlayerId();
      await ref.read(homeAttemptStoreProvider).save(id, fresh);
    } catch (error) {
      if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Не удалось сохранить новую попытку: $error')));
      return;
    }
    if (!context.mounted) return;
    ref.invalidate(homeOverviewProvider);
    ref.invalidate(catalogLevelsProvider(fresh.category));
    await Navigator.of(context).pushReplacement<void, void>(
        MaterialPageRoute<void>(
            builder: (_) => PrufaniGameScreen(initialAttempt: fresh)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = prufaniGameProvider(initialAttempt);
    final state = ref.watch(provider);
    final controller = ref.read(provider.notifier);
    final complete = state.isSolved;
    final ended = state.roundEnded;
    final paused = state.roundPaused;
    final hasPending = state.pending != null;
    final warning = state.message;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: PopScope(
        canPop: false,
        child: Stack(children: [
          Scaffold(
            backgroundColor: PrufaniColors.cream,
            resizeToAvoidBottomInset: true,
            // The hint action and keyboard have their own fixed area.
            // Scrolling a long quote cannot move them off-screen.
            bottomNavigationBar: SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 4),
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    child: complete
                        ? Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: FilledButton.icon(
                              onPressed: state.busy
                                  ? null
                                  : state.attempt.reveal == null
                                      ? controller.finishWithoutBonus
                                      : () => _goHome(
                                          context, ref, controller, state),
                              icon: Icon(state.attempt.reveal == null
                                  ? Icons.check_circle_rounded
                                  : Icons.home_rounded),
                              label: Text(state.attempt.reveal == null
                                  ? 'Пропустить блиц'
                                  : 'На главную'),
                              style: FilledButton.styleFrom(
                                backgroundColor: PrufaniColors.primaryDark,
                                padding: const EdgeInsets.symmetric(vertical: 15),
                              ),
                            ),
                          )
                        : ended
                            ? Padding(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: SizedBox(
                                    width: double.infinity,
                                    child: FilledButton.icon(
                                      onPressed: state.busy
                                          ? null
                                          : () =>
                                              _restart(context, ref, controller),
                                      icon: const Icon(Icons.refresh_rounded),
                                      label: Text((state.wallet?.lives ?? 0) == 0
                                          ? 'Проверить запас жизней'
                                          : 'Начать заново'),
                                      style: FilledButton.styleFrom(
                                          backgroundColor:
                                              PrufaniColors.primaryDark,
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 15)),
                                    )))
                            : Column(mainAxisSize: MainAxisSize.min, children: [
                                PrufaniKeyboard(
                                  attempt: state.attempt,
                                  enabled: state.canType,
                                  onKey: controller.input,
                                  compact: MediaQuery.sizeOf(context).height < 640,
                                ),
                              ]),
                  ),
                ),
              ),
            ),
            body: Stack(children: [
              Positioned.fill(
                child: Image.asset(
                  'assets/prufani/backgrounds/home_sticker_paper.webp',
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                ),
              ),
              SafeArea(
                bottom: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 5, 12, 7),
                      child: Column(children: [
                        PrufaniPlayHeader(
                          onBack: () => _goHome(context, ref, controller, state),
                          wallet: state.wallet,
                          attempt: state.attempt,
                          exitEnabled: state.canLeave,
                          onHelp: () => showPrufaniGameGuide(context),
                        ),
                        const SizedBox(height: 5),
                        SizedBox(
                          height: 3,
                          child: state.initializing || state.busy
                              ? const LinearProgressIndicator(
                                  color: PrufaniColors.primary, minHeight: 3)
                              : null,
                        ),
                        if (warning != null) ...[
                          const SizedBox(height: 6),
                          _GameStatusBanner(
                            message: warning,
                            error: state.isError,
                            onRetry: hasPending || state.isError
                                ? (state.busy ? null : controller.retry)
                                : null,
                            retryLabel: hasPending ? 'Повторить' : 'Обновить',
                          ),
                        ] else if (hasPending && !state.busy) ...[
                          const SizedBox(height: 6),
                          _GameStatusBanner(
                            message: 'Осталась непроверенная буква. Повтори ввод.',
                            error: true,
                            onRetry: state.busy ? null : controller.retry,
                            retryLabel: 'Повторить',
                          ),
                        ],
                        if (!complete && !paused && !state.attempt.paidRound &&
                            state.wallet != null &&
                            state.wallet!.lives == 0) ...[
                          const SizedBox(height: 6),
                          const _NoLivesBanner(),
                        ],
                        const SizedBox(height: 8),
                        // A constrained viewport is the ONLY scrolling part of
                        // the active game page, with a visible right-side track.
                        Expanded(
                          child: complete
                              ? SingleChildScrollView(
                                  child: _SolvedPanel(state: state, onAnswer: controller.answerAuthor))
                              : ended
                                  ? SingleChildScrollView(
                                      child: _RoundEndedPanel(state: state))
                                  : PrufaniBoardViewport(
                                      attempt: state.attempt,
                                      selectedPosition: state.selectedPosition,
                                      wrongPosition: state.wrongFlash
                                          ? state.feedbackPosition
                                          : null,
                                      feedbackPosition: state.feedbackPosition,
                                      feedbackLetter: state.feedbackLetter,
                                      enabled: !paused && !state.busy &&
                                          !hasPending &&
                                          !state.needsRefresh,
                                      onSelect: controller.select,
                                      wallet: state.wallet,
                                      onHint: () => _confirmHint(context, controller, state),
                                    ),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            ]),
          ),
          Positioned.fill(
            child: paused
                ? _RoundPauseOverlay(
                    state: state,
                    onContinue: controller.continueWithLife,
                    onExit: () => _goHome(context, ref, controller, state),
                  )
                : const SizedBox.shrink(),
          ),
        ]),
      ),
    );
  }
}

/// Only the cipher board scrolls. The keyboard and action toolbar remain fixed.
/// Metrics are captured *after* layout and passed to a passive indicator.
/// This prevents a scroll-driven build from querying ScrollPosition while its
/// dimensions are being updated (the previous test could hit a null value).
class PrufaniBoardViewport extends StatefulWidget {
  const PrufaniBoardViewport({
    super.key,
    required this.attempt,
    required this.selectedPosition,
    required this.onSelect,
    this.wrongPosition,
    this.feedbackPosition,
    this.feedbackLetter,
    this.enabled = true,
    this.wallet,
    this.onHint,
  });

  final PuzzleAttempt attempt;
  final int? selectedPosition;
  final int? wrongPosition;
  final int? feedbackPosition;
  final String? feedbackLetter;
  final ValueChanged<int> onSelect;
  final bool enabled;
  final GameWallet? wallet;
  final VoidCallback? onHint;

  @override
  State<PrufaniBoardViewport> createState() => _PrufaniBoardViewportState();
}

class _PrufaniBoardViewportState extends State<PrufaniBoardViewport> {
  final ScrollController _scroll = ScrollController();
  bool _hasOverflow = false;
  bool _updateScheduled = false;
  double _thumbFraction = 0.9;
  double _scrollFraction = 0.0;

  @override
  void initState() {
    super.initState();
    _scheduleMetricsUpdate();
    _scrollSelectionIntoView();
  }

  @override
  void didUpdateWidget(covariant PrufaniBoardViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.attempt != widget.attempt) {
      _scheduleMetricsUpdate();
    }
    if (oldWidget.selectedPosition != widget.selectedPosition ||
        (!oldWidget.enabled && widget.enabled)) {
      _scrollSelectionIntoView();
    }
  }

  void _scrollSelectionIntoView() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_scroll.hasClients ||
          !_scroll.position.hasContentDimensions) return;
      final selected = widget.selectedPosition;
      if (selected == null) return;
      if (!widget.enabled) return;
      final key = ValueKey('cipher-cell-$selected');
      Element? target;
      void findCell(Element element) {
        if (target != null) return;
        if (element.widget.key == key) {
          target = element;
        } else {
          element.visitChildren(findCell);
        }
      }

      context.visitChildElements(findCell);
      final cell = target;
      if (cell == null) return;
      // Does not scroll if the cell is already visible. When a long quote
      // moves the selection below the fold, gently reveal it in-place.
      Scrollable.ensureVisible(
        cell,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        alignment: .4,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  /// Reading scroll metrics during build/layout is fragile. This is the only
  /// place that reads a ScrollPosition, and it runs after the frame is laid out.
  void _scheduleMetricsUpdate() {
    if (_updateScheduled) return;
    _updateScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateScheduled = false;
      if (!mounted || !_scroll.hasClients) return;
      final position = _scroll.position;
      if (!position.hasContentDimensions ||
          !position.hasViewportDimension ||
          !position.hasPixels) {
        return;
      }
      final maxExtent = position.maxScrollExtent;
      final viewport = position.viewportDimension;
      if (!maxExtent.isFinite || !viewport.isFinite || viewport <= 0) return;

      final overflowing = maxExtent > 2;
      final thumb = overflowing
          ? (viewport / (viewport + maxExtent)).clamp(0.16, 0.9).toDouble()
          : 0.9;
      final fraction = overflowing
          ? (position.pixels / maxExtent).clamp(0.0, 1.0).toDouble()
          : 0.0;

      if (_hasOverflow != overflowing ||
          (_thumbFraction - thumb).abs() > 0.001 ||
          (_scrollFraction - fraction).abs() > 0.001) {
        setState(() {
          _hasOverflow = overflowing;
          _thumbFraction = thumb;
          _scrollFraction = fraction;
        });
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (notification) {
          if (notification.depth == 0) _scheduleMetricsUpdate();
          return false;
        },
        child: NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification.depth == 0) _scheduleMetricsUpdate();
            return false;
          },
          child: Row(children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: SingleChildScrollView(
                  key: const ValueKey('game-board-scroll'),
                  controller: _scroll,
                  physics: const ClampingScrollPhysics(),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: PrufaniCipherBoard(
                      attempt: widget.attempt,
                      selectedPosition: widget.selectedPosition,
                      wrongPosition: widget.wrongPosition,
                      feedbackPosition: widget.feedbackPosition,
                      feedbackLetter: widget.feedbackLetter,
                      enabled: widget.enabled,
                      onSelect: widget.onSelect,
                      wallet: widget.wallet,
                      onHint: widget.onHint,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 5),
            SizedBox(
              width: 8,
              child: AnimatedOpacity(
                opacity: _hasOverflow ? 1 : 0,
                duration: const Duration(milliseconds: 180),
                child: _BoardScrollTrack(
                  thumbFraction: _thumbFraction,
                  scrollFraction: _scrollFraction,
                ),
              ),
            ),
          ]),
        ),
      );
}

/// Pure visual indicator: no ScrollController/position reads in build.
class _BoardScrollTrack extends StatelessWidget {
  const _BoardScrollTrack({
    required this.thumbFraction,
    required this.scrollFraction,
  });

  final double thumbFraction;
  final double scrollFraction;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Индикатор прокрутки цитаты',
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: LayoutBuilder(builder: (context, constraints) {
            final height = constraints.maxHeight;
            if (!height.isFinite || height <= 0) {
              return const SizedBox.shrink();
            }
            final fraction = thumbFraction.clamp(0.16, 0.9).toDouble();
            final thumbHeight = height * fraction;
            final top = (height - thumbHeight) *
                scrollFraction.clamp(0.0, 1.0).toDouble();
            return Stack(fit: StackFit.expand, children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFFEFE1F7),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              Positioned(
                key: const ValueKey('game-board-scroll-thumb'),
                top: top,
                left: 0,
                right: 1,
                height: thumbHeight,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFC49DEB), Color(0xFF8E53C8)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ]);
          }),
        ),
      );
}

class _GameStatusBanner extends StatelessWidget {
  const _GameStatusBanner({
    required this.message,
    required this.error,
    this.onRetry,
    this.retryLabel = 'Повторить',
  });

  final String message;
  final bool error;
  final VoidCallback? onRetry;
  final String retryLabel;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(9, 5, 5, 5),
        decoration: BoxDecoration(
          color: error ? const Color(0xFFFFE9EF) : const Color(0xFFE4FFF1),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Row(children: [
          Icon(
              error
                  ? Icons.info_outline_rounded
                  : Icons.check_circle_outline_rounded,
              color: error ? const Color(0xFFBB3755) : const Color(0xFF279467),
              size: 18),
          const SizedBox(width: 6),
          Expanded(
              child: Text(message,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: PrufaniColors.ink))),
          if (onRetry != null)
            TextButton(
                onPressed: onRetry,
                child: Text(retryLabel, style: const TextStyle(fontSize: 11))),
        ]),
      );
}

class _SolvedPanel extends StatelessWidget {
  const _SolvedPanel({required this.state, required this.onAnswer});
  final GamePlayState state;
  final ValueChanged<String> onAnswer;
  @override
  Widget build(BuildContext context) {
    final reveal = state.attempt.reveal;
    final quote = state.attempt.layout
        .map((cell) => cell.given ?? cell.letter ?? cell.separator ?? '')
        .join();
    final usedHint = state.attempt.layout.any((cell) => cell.hinted);
    final stars = usedHint ? 1 : state.attempt.mistakes == 0 ? 3 : 2;
    final start = state.attempt.startedAt;
    final end = state.attempt.completedAt;
    final duration =
        start != null && end != null ? end.difference(start) : null;
    final time = duration == null
        ? null
        : '${duration.inMinutes.toString().padLeft(2, '0')}:'
            '${(duration.inSeconds % 60).toString().padLeft(2, '0')}';
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
          color: const Color(0xFFFFF4D8),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white, width: 2)),
      child: Column(children: [
        Image.asset('assets/prufani/illustrations/mascot_victory_small.png',
            height: 131, fit: BoxFit.contain),
        const Text('Уровень пройден!',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w900,
                color: PrufaniColors.primaryDark)),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < 3; i++)
            Icon(i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
                color: PrufaniColors.primaryDark),
        ]),
        const SizedBox(height: 12),
        if (reveal != null) ...[
          Text('«${reveal.quote}»',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: PrufaniColors.ink)),
          const SizedBox(height: 8),
          if (reveal.bonusResult == 'correct')
            Text(reveal.bonusCoins > 0
                ? 'Верно! +${reveal.bonusCoins} монет за блиц'
                : 'Автор угадан!'),
          if (reveal.bonusResult == 'incorrect') const Text('Автор не угадан'),
          Text(reveal.creator ?? 'Автор не указан',
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: PrufaniColors.primaryDark)),
        ] else ...[
          Text('«$quote»', textAlign: TextAlign.center),
          const SizedBox(height: 10),
          if (state.attempt.bonusOptions.length == 4) ...[
            const Text('Кто это сказал?',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            for (final option in state.attempt.bonusOptions)
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonal(
                  onPressed: state.busy ? null : () => onAnswer(option.id),
                  child: Text(option.name),
                ),
              ),
          ] else
            const Text('Блиц для этой цитаты недоступен.'),
        ],
        const SizedBox(height: 13),
        Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              if (time != null)
                _StatChip(icon: Icons.timer_outlined, label: time),
              _StatChip(
                  icon: Icons.close_rounded,
                  label: 'Ошибки: ${state.attempt.mistakes}'),
              if (state.earnedCoins > 0)
                _StatChip(
                    icon: Icons.monetization_on_rounded,
                    label: '+${state.earnedCoins} монет'),
            ]),
      ]),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(13)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 16, color: PrufaniColors.primaryDark),
        const SizedBox(width: 5),
        Text(label,
            style: const TextStyle(
                color: PrufaniColors.ink,
                fontSize: 12,
                fontWeight: FontWeight.w800)),
      ]));
}

class _RoundPauseOverlay extends StatelessWidget {
  const _RoundPauseOverlay({
    required this.state,
    required this.onContinue,
    required this.onExit,
  });

  final GamePlayState state;
  final VoidCallback onContinue;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final letters = state.attempt.layout.where((cell) => cell.isLetter);
    final filled = letters.where((cell) => cell.isFilled).length;

    return BlockSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        child: ColoredBox(
          color: const Color(0x80402760),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                primary: false,
                padding: const EdgeInsets.all(22),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 370),
                  child: Card(
                    color: PrufaniColors.cream,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Semantics(
                            label: 'Попытки исчерпаны',
                            excludeSemantics: true,
                            child: Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (var i = 0; i < state.attempt.triesPerLife; i++)
                                  Container(
                                    width: 37,
                                    height: 37,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFBE0EA),
                                      borderRadius: BorderRadius.circular(11),
                                      border: Border.all(color: const Color(0xFFF0BACF)),
                                    ),
                                    child: const Icon(Icons.close_rounded,
                                        color: Color(0xFFA53B65), size: 20),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Попытки закончились',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900),
                          ),
                          const SizedBox(height: 8),
                          Text('Открыто $filled из ${letters.length}',
                              style: const TextStyle(color: PrufaniColors.primaryDark)),
                          Text('Жизни: ${state.wallet?.lives ?? '—'}'),
                          if (state.message case final message?)
                            Text(message, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          _RoundPauseActions(
                            busy: !state.canLeave,
                            onContinue: onContinue,
                            onExit: onExit,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoundPauseActions extends StatelessWidget {
  const _RoundPauseActions({
    required this.busy,
    required this.onContinue,
    required this.onExit,
  });

  final bool busy;
  final VoidCallback onContinue;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            onPressed: busy ? null : onContinue,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFFFDB68),
              foregroundColor: PrufaniColors.ink,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Продолжить', style: TextStyle(fontWeight: FontWeight.w900)),
                Text('−1 жизнь  ·  +3 попытки'),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: const Color(0xFFF0E7FA),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Row(
              children: [
                Icon(Icons.ondemand_video_rounded, color: PrufaniColors.primaryDark),
                SizedBox(width: 8),
                Expanded(child: Text('Реклама · +3 попытки')),
                SizedBox(width: 6),
                Text('Скоро', style: TextStyle(
                  color: PrufaniColors.primaryDark, fontWeight: FontWeight.w800,
                )),
              ],
            ),
          ),
          TextButton(
            onPressed: busy ? null : onExit,
            child: const Text('Выйти из уровня'),
          ),
        ],
      );
}

class _RoundEndedPanel extends StatelessWidget {
  const _RoundEndedPanel({required this.state});
  final GamePlayState state;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: const Color(0xFFFFE8EE),
          borderRadius: BorderRadius.circular(23),
          border: Border.all(color: Colors.white, width: 2)),
      child: Column(children: [
        const Icon(Icons.favorite_border_rounded,
            size: 69, color: PrufaniColors.pink),
        const SizedBox(height: 12),
        const Text('Попытки закончились',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w900,
                color: PrufaniColors.primaryDark)),
        const SizedBox(height: 8),
        const Text(
            'Три ошибки — потеряна одна жизнь. '
            'Начни заново с чистого поля. Цифры останутся прежними.',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 13, height: 1.35, color: PrufaniColors.ink)),
        if ((state.wallet?.lives ?? 0) == 0) ...[
          const SizedBox(height: 9),
          const Text(
              'Жизни закончились. Вернись домой и дождись восстановления.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: PrufaniColors.primaryDark)),
        ],
      ]));
}

class _NoLivesBanner extends StatelessWidget {
  const _NoLivesBanner();
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFE5EF),
          borderRadius: BorderRadius.circular(17),
        ),
        child: const Text(
            'Жизни закончились. Новые попытки будут доступны '
            'после восстановления жизни или покупки в магазине.',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 12,
                color: PrufaniColors.ink,
                fontWeight: FontWeight.w700)),
      );
}
