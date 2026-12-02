import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/theme/prufani_theme.dart';
import '../../economy/domain/economy_models.dart';
import '../domain/home_overview.dart';

const _cardShadow = <BoxShadow>[
  BoxShadow(color: Color(0x1D6C47A3), blurRadius: 12, offset: Offset(0, 5)),
];

class HomeBrandHeader extends StatelessWidget {
  const HomeBrandHeader({super.key, required this.onSettings});

  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 84,
        child: Row(children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Image.asset(
                PrufaniAssets.logo,
                width: 285,
                height: 81,
                fit: BoxFit.contain,
                alignment: Alignment.centerLeft,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Semantics(
            label: 'Настройки',
            button: true,
            child: Material(
              color: const Color(0xFFF6ECFF),
              borderRadius: BorderRadius.circular(17),
              child: InkWell(
                onTap: onSettings,
                borderRadius: BorderRadius.circular(17),
                child: Container(
                  width: 46,
                  height: 46,
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(color: const Color(0xFFE2D2F7)),
                  ),
                  child: SvgPicture.asset(
                    PrufaniAssets.settings,
                    colorFilter: const ColorFilter.mode(
                        PrufaniColors.primaryDark, BlendMode.srcIn),
                  ),
                ),
              ),
            ),
          ),
        ]),
      );
}

/// Refreshes only the resource strip, not the entire dashboard, once per second.
class ResourceStrip extends StatefulWidget {
  const ResourceStrip({
    super.key,
    required this.wallet,
    required this.onCoins,
    required this.onLives,
    required this.onHints,
    this.onRegenDue,
  });

  final GameWallet wallet;
  final VoidCallback onCoins;
  final VoidCallback onLives;
  final VoidCallback onHints;
  final VoidCallback? onRegenDue;

  @override
  State<ResourceStrip> createState() => _ResourceStripState();
}

class _ResourceStripState extends State<ResourceStrip> {
  Timer? _clock;
  DateTime _now = DateTime.now();
  DateTime? _notifiedDeadline;

  @override
  void initState() {
    super.initState();
    _startClockIfNeeded();
  }

  @override
  void didUpdateWidget(ResourceStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.wallet.nextLifeAt != oldWidget.wallet.nextLifeAt ||
        widget.wallet.lives != oldWidget.wallet.lives) {
      _clock?.cancel();
      _clock = null;
      _notifiedDeadline = null;
      _now = DateTime.now();
      _startClockIfNeeded();
    }
  }

  void _startClockIfNeeded() {
    if (widget.wallet.lives >= widget.wallet.maxLives ||
        widget.wallet.nextLifeAt == null) return;
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
      final deadline = widget.wallet.nextLifeAt!;
      if (!_now.isBefore(deadline) && _notifiedDeadline != deadline) {
        _notifiedDeadline = deadline;
        widget.onRegenDue?.call();
      }
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: PrufaniResourceCard(
            icon: PrufaniAssets.coins,
            value: formatCoins(widget.wallet.coins),
            background: const Color(0xFFFFF2D7),
            onTap: widget.onCoins,
            showPlus: true,
          ),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: PrufaniResourceCard(
            icon: PrufaniAssets.heart,
            value: '${widget.wallet.lives}/${widget.wallet.maxLives}',
            caption: widget.wallet.lives < widget.wallet.maxLives
                ? lifeCountdown(widget.wallet, _now)
                : null,
            background: const Color(0xFFFFE8F1),
            onTap: widget.onLives,
          ),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: PrufaniResourceCard(
            icon: PrufaniAssets.bulb,
            value: '${widget.wallet.hints}',
            background: const Color(0xFFF0E7FF),
            onTap: widget.onHints,
            showPlus: true,
          ),
        ),
      ]);
}

String formatCoins(int value) {
  final raw = value.toString();
  final digits = raw.startsWith('-') ? raw.substring(1) : raw;
  final grouped = digits.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ' ',
  );
  return raw.startsWith('-') ? '-$grouped' : grouped;
}

String lifeCountdown(GameWallet wallet, DateTime now) {
  if (wallet.lives >= wallet.maxLives) return '';
  final deadline = wallet.nextLifeAt;
  if (deadline == null) return 'Ожидание';
  final remaining = deadline.difference(now);
  if (remaining.inSeconds <= 0) return 'Обновление...';
  final seconds = remaining.inSeconds;
  final hours = seconds ~/ 3600;
  final minutes = (seconds % 3600) ~/ 60;
  final rest = seconds % 60;
  if (hours > 0) return 'через $hours:${minutes.toString().padLeft(2, '0')}';
  return 'через $minutes:${rest.toString().padLeft(2, '0')}';
}

class PrufaniResourceCard extends StatelessWidget {
  const PrufaniResourceCard({
    super.key,
    required this.icon,
    required this.value,
    required this.background,
    required this.onTap,
    this.caption,
    this.showPlus = false,
  });

  final String icon;
  final String value;
  final String? caption;
  final Color background;
  final VoidCallback onTap;
  final bool showPlus;

  @override
  Widget build(BuildContext context) => Material(
        color: background,
        borderRadius: BorderRadius.circular(19),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(19),
          child: Container(
            height: 56, // previous home was 67 dp; 16% more compact
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(19),
              border: Border.all(color: const Color(0xFFE7D9F2)),
              boxShadow: _cardShadow,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: Row(children: [
              Image.asset(icon, width: 29, height: 29, fit: BoxFit.contain),
              const SizedBox(width: 2),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: Text(
                            value,
                            key: ValueKey(value),
                            maxLines: 1,
                            style: const TextStyle(
                              color: PrufaniColors.ink,
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (caption != null && caption!.isNotEmpty)
                      SizedBox(
                        width: double.infinity,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(caption!,
                              maxLines: 1,
                              style: const TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                  color: PrufaniColors.primaryDark)),
                        ),
                      ),
                  ],
                ),
              ),
              if (showPlus) ...[
                const SizedBox(width: 2),
                Container(
                  width: 19,
                  height: 19,
                  decoration: BoxDecoration(
                    color: background == const Color(0xFFFFF2D7)
                        ? PrufaniColors.yellow
                        : const Color(0xFFD5BCFF),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.add_rounded,
                      size: 17, color: PrufaniColors.ink),
                ),
              ],
            ]),
          ),
        ),
      );
}

class PrufaniPrimaryButton extends StatefulWidget {
  const PrufaniPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  State<PrufaniPrimaryButton> createState() => _PrufaniPrimaryButtonState();
}

class _PrufaniPrimaryButtonState extends State<PrufaniPrimaryButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) => AnimatedScale(
        scale: _pressed ? 0.975 : 1,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 110),
        child: Material(
          color: widget.onPressed == null
              ? const Color(0xFFE0D9D6)
              : PrufaniColors.yellow,
          borderRadius: BorderRadius.circular(17),
          child: InkWell(
            onHighlightChanged: (pressed) {
              if (mounted) setState(() => _pressed = pressed);
            },
            onTap: widget.onPressed,
            borderRadius: BorderRadius.circular(17),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child:
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(widget.label,
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: PrufaniColors.ink,
                          )),
                    ),
                  ),
                  if (widget.onPressed != null) ...[
                    const SizedBox(width: 5),
                    const Icon(Icons.arrow_forward_rounded,
                        size: 19, color: PrufaniColors.ink),
                  ],
                ]),
              ),
            ),
          ),
        ),
      );
}

class PrufaniProgressCard extends StatelessWidget {
  const PrufaniProgressCard({
    super.key,
    required this.overview,
    required this.onPrimaryAction,
    this.onChange,
    this.onLevels,
  });

  final HomeOverview overview;
  final VoidCallback? onPrimaryAction, onChange, onLevels;

  @override
  Widget build(BuildContext context) {
    final level = overview.displayedLevelNumber;
    final label = level == null
        ? 'К уровням'
        : overview.canResume
            ? 'Продолжить · уровень $level'
            : 'Играть · уровень $level';
    final sticker = switch (overview.category?.slug) {
      'bloggers' => 'home_bloggers_sticker',
      'tiktokers' => 'home_tiktokers_sticker',
      _ => 'home_streamers_sticker',
    };

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF5E3),
        borderRadius: BorderRadius.circular(28),
        boxShadow: _cardShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: Stack(children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF7C39BF), Color(0xFF56219C)],
                ),
              ),
            ),
          ),
          Positioned(
            right: -68,
            top: -20,
            child: IgnorePointer(
              child: Opacity(
                opacity: .32,
                child: Image.asset('assets/prufani/decor/rays.png', width: 270),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(children: [
              Row(children: [
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        overview.category?.title ?? 'Категории',
                        style: const TextStyle(
                          fontSize: 26, fontWeight: FontWeight.w900,
                          height: 1.1, color: Colors.white,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: onChange,
                        icon: const Icon(Icons.swap_horiz_rounded, size: 19),
                        label: const Text('Сменить'),
                        style: TextButton.styleFrom(foregroundColor: Colors.white),
                      ),
                      Material(
                        color: const Color(0xFFF4E4FF),
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: onLevels,
                          child: Padding(
                            padding: const EdgeInsets.all(9),
                            child: Column(children: [
                              Row(children: [
                                Expanded(child: Text(
                                  'Пройдено ${overview.completedCount} из ${overview.totalCount}',
                                  style: const TextStyle(fontWeight: FontWeight.w800),
                                )),
                                const Icon(Icons.chevron_right_rounded, size: 17),
                              ]),
                              const SizedBox(height: 6),
                              LinearProgressIndicator(
                                value: overview.completionFraction,
                                minHeight: 5,
                                color: PrufaniColors.gold,
                                backgroundColor: const Color(0xFFD5B5F4),
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ]),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Image.asset(
                    'assets/prufani/illustrations/$sticker.webp',
                    height: 146,
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: PrufaniPrimaryButton(label: label, onPressed: onPrimaryAction),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Kept as a compatibility name for older imports in this codebase.
class ProgressHeroCard extends StatelessWidget {
  const ProgressHeroCard(
      {super.key, required this.overview, required this.onContinue});
  final HomeOverview overview;
  final VoidCallback onContinue;
  @override
  Widget build(BuildContext context) =>
      PrufaniProgressCard(overview: overview, onPrimaryAction: onContinue);
}

String categoryAsset(String? slug) {
  switch (slug) {
    case 'bloggers':
      return PrufaniAssets.bloggers;
    case 'tiktokers':
      return PrufaniAssets.tiktokers;
    default:
      return PrufaniAssets.streamers;
  }
}

class HomeFeatureCards extends StatelessWidget {
  const HomeFeatureCards({super.key});

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
            child: _FeatureCard(
          icon: 'assets/prufani/icons/features/home_daily_sticker.webp',
          title: 'Загадка дня',
          description: 'Новая цитата каждый день',
          color: const Color(0xFFFFF2D7),
        )),
        const SizedBox(width: 8),
        Expanded(
            child: _FeatureCard(
          icon: 'assets/prufani/icons/features/home_case_404_sticker.webp',
          title: 'Дело 404',
          description: 'Особая загадка',
          color: const Color(0xFFEEE6FF),
          badge: 'Скоро',
        )),
      ]);
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard(
      {required this.icon,
      required this.title,
      required this.description,
      required this.color,
      this.badge});

  final String icon;
  final String title;
  final String description;
  final Color color;
  final String? badge;

  @override
  Widget build(BuildContext context) => Semantics(
        label: '$title — скоро',
        enabled: false,
        child: Container(
          constraints: const BoxConstraints(minHeight: 100),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(20),
            boxShadow: _cardShadow,
          ),
          child: Row(children: [
            Image.asset(icon, width: 52, height: 54, fit: BoxFit.contain),
            const SizedBox(width: 6),
            Expanded(
                child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(title,
                      maxLines: 1,
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: PrufaniColors.ink)),
                ),
                const SizedBox(height: 2),
                Text(description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 10.5,
                        height: 1.15,
                        color: PrufaniColors.ink)),
                if (badge != null) ...[
                  const SizedBox(height: 3),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                        color: const Color(0xFFD5BEFF),
                        borderRadius: BorderRadius.circular(8)),
                    child: Text(badge!,
                        style: const TextStyle(
                            color: PrufaniColors.primaryDark,
                            fontSize: 9,
                            fontWeight: FontWeight.w800)),
                  ),
                ],
              ],
            )),
          ]),
        ),
      );
}

class HomeRewardBanner extends StatelessWidget {
  const HomeRewardBanner({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: PrufaniColors.lavender,
        borderRadius: BorderRadius.circular(20), boxShadow: _cardShadow),
    child: Column(children: [
      const Row(children: [
        Icon(Icons.card_giftcard_rounded, color: PrufaniColors.primaryDark),
        SizedBox(width: 8),
        Expanded(child: Text('Неделя подарков', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900))),
        Text('Скоро', style: TextStyle(color: PrufaniColors.primaryDark)),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        for (var day = 1; day <= 7; day++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: day == 7 ? const Color(0xFFFFEEBD) : Colors.white70,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(children: [
                    Image.asset(
                      day == 7 ? 'assets/prufani/icons/features/home_week_chest_sticker.webp'
                          : day == 4 ? PrufaniAssets.bulb
                          : day == 2 || day == 6 ? PrufaniAssets.heart : PrufaniAssets.coin,
                      width: 29, height: 29, fit: BoxFit.contain,
                    ),
                    Text('$day', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                  ]),
                ),
              ),
            ),
          ),
      ]),
    ]),
  );
}

enum HomeTab { home, achievements, shop, profile }

/// Four stable tabs. Pack selection is entered only through the home CTA,
/// not through a duplicate "Играть" item in the bottom navigation.
class PrufaniBottomNavigation extends StatelessWidget {
  const PrufaniBottomNavigation({
    super.key,
    required this.onSelect,
    this.selectedTab = HomeTab.home,
  });

  final ValueChanged<HomeTab> onSelect;

  /// Detail screens may pass null so none of the main destinations is active.
  final HomeTab? selectedTab;

  @override
  Widget build(BuildContext context) {
    const tabs = <(HomeTab, String, String)>[
      (HomeTab.home, 'Главная', PrufaniAssets.home),
      (
        HomeTab.achievements,
        'Ачивки',
        'assets/prufani/icons/features/trophy.png'
      ),
      (HomeTab.shop, 'Магазин', PrufaniAssets.shop),
      (HomeTab.profile, 'Профиль', PrufaniAssets.profile),
    ];
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 4, 10, 5),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF8EFFF),
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: const Color(0xFFE1CBF9)),
        boxShadow: _cardShadow,
      ),
      child: Row(children: [
        for (final (tab, label, asset) in tabs)
          Expanded(
              child: Material(
            color: tab == selectedTab
                ? PrufaniColors.primaryDark
                : Colors.transparent,
            borderRadius: BorderRadius.circular(19),
            child: InkWell(
              onTap: () => onSelect(tab),
              borderRadius: BorderRadius.circular(19),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 54),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1),
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        asset.endsWith('.svg')
                            ? SvgPicture.asset(asset,
                                width: 20,
                                height: 20,
                                colorFilter: ColorFilter.mode(
                                  tab == selectedTab
                                      ? Colors.white
                                      : PrufaniColors.primaryDark,
                                  BlendMode.srcIn,
                                ))
                            : Image.asset(asset,
                                width: 24, height: 22, fit: BoxFit.contain),
                        const SizedBox(height: 3),
                        SizedBox(
                            width: double.infinity,
                            child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(label,
                                    maxLines: 1,
                                    style: TextStyle(
                                        fontSize: 10.5,
                                        color: tab == selectedTab
                                            ? Colors.white
                                            : PrufaniColors.ink,
                                        fontWeight: FontWeight.w800)))),
                      ]),
                ),
              ),
            ),
          )),
      ]),
    );
  }
}

/// Kept to preserve existing imports and compatibility with the home feature.
class HomeBottomNavigation extends StatelessWidget {
  const HomeBottomNavigation({super.key, required this.onSelect});
  final ValueChanged<HomeTab> onSelect;
  @override
  Widget build(BuildContext context) =>
      PrufaniBottomNavigation(onSelect: onSelect);
}

class HomeLoadingPanel extends StatelessWidget {
  const HomeLoadingPanel({super.key});
  @override
  Widget build(BuildContext context) => Container(
        height: 175,
        decoration: BoxDecoration(
          color: PrufaniColors.lavender,
          borderRadius: BorderRadius.circular(22),
        ),
        child: const Center(
            child: CircularProgressIndicator(color: PrufaniColors.primary)),
      );
}

class HomeErrorPanel extends StatelessWidget {
  const HomeErrorPanel({super.key, required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
            color: PrufaniColors.lavender,
            borderRadius: BorderRadius.circular(22)),
        child: Column(children: [
          const Icon(Icons.wifi_off_rounded,
              size: 38, color: PrufaniColors.primaryDark),
          const SizedBox(height: 8),
          const Text('Не удалось загрузить меню',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: PrufaniColors.ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          const Text('Проверь соединение и попробуй снова.',
              textAlign: TextAlign.center,
              style: TextStyle(color: PrufaniColors.muted, fontSize: 12)),
          const SizedBox(height: 12),
          PrufaniPrimaryButton(label: 'Повторить', onPressed: onRetry),
        ]),
      );
}

double clampHomePadding(double width) =>
    math.min(18.0, math.max(9.0, width * .043));
