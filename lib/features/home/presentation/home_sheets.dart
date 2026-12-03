import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/backend_providers.dart';
import '../../../core/theme/prufani_theme.dart';
import '../../catalog/presentation/catalog_providers.dart';
import '../../catalog/presentation/catalog_widgets.dart';
import '../../economy/domain/economy_models.dart';
import '../../economy/presentation/shop_screen.dart';
import '../../settings/presentation/settings_screen.dart';
import '../domain/home_overview.dart';
import 'home_providers.dart';

Future<void> showPrufaniCategories(
    BuildContext context, WidgetRef ref, HomeOverview overview) async {
  await _openSheet(
    context,
    title: 'Категории',
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final category in overview.categories)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Consumer(builder: (context, sheetRef, _) {
              final selected = overview.category?.slug == category.slug;
              final levels = selected
                  ? overview.levels
                  : sheetRef.watch(catalogLevelsProvider(category.slug)).valueOrNull;
              return PrufaniCategoryCard(
                category: category,
                progress: levels == null
                    ? null
                    : PrufaniCategoryProgress(category, levels),
                selected: selected,
                onTap: () {
                  ref.read(selectedHomeCategoryProvider.notifier).state =
                      category.slug;
                  Navigator.of(context).pop();
                },
              );
            }),
          ),
        if (overview.categories.isEmpty)
          const Text('Категории пока недоступны.'),
      ],
    ),
  );
}

Future<void> showPrufaniShop(BuildContext context) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const PrufaniShopScreen()),
    );

Future<void> showPrufaniProfile(BuildContext context, WidgetRef ref) async {
  final idFuture = ref.read(authRepositoryProvider).getPlayerId();
  await _openSheet(
    context,
    title: 'Профиль',
    child: FutureBuilder<String>(
      future: idFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Text('Не удалось получить профиль гостя.');
        }
        if (!snapshot.hasData) {
          return const CircularProgressIndicator(color: PrufaniColors.primary);
        }
        final playerId = snapshot.data!;
        return Column(children: [
          const Icon(Icons.account_circle_rounded,
              color: PrufaniColors.primary, size: 66),
          const SizedBox(height: 10),
          const Text('Гостевой аккаунт',
              style: TextStyle(
                  fontSize: 18,
                  color: PrufaniColors.ink,
                  fontWeight: FontWeight.w900)),
          const SizedBox(height: 7),
          SelectableText(playerId,
              textAlign: TextAlign.center,
              style: const TextStyle(color: PrufaniColors.muted, fontSize: 11)),
          const SizedBox(height: 13),
          OutlinedButton.icon(
            icon: const Icon(Icons.copy_rounded, size: 17),
            label: const Text('Скопировать ID'),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: playerId));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('ID скопирован')),
              );
            },
          ),
        ]);
      },
    ),
  );
}

Future<void> showPrufaniSettings(BuildContext context) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const PrufaniSettingsScreen()),
    );

Future<void> showPrufaniLives(BuildContext context, GameWallet wallet) async =>
    _openSheet(
      context,
      title: 'Жизни',
      child: Column(children: [
        Image.asset(PrufaniAssets.heart, height: 60),
        const SizedBox(height: 8),
        Text('${wallet.lives}/${wallet.maxLives}',
            style: const TextStyle(
                color: PrufaniColors.ink,
                fontSize: 23,
                fontWeight: FontWeight.w900)),
        const SizedBox(height: 8),
        Text('Восстановление: каждые ${wallet.lifeRegenMinutes} минут.',
            style: const TextStyle(color: PrufaniColors.muted)),
        const SizedBox(height: 6),
        const Text('Точное время следующей жизни — в верхней панели.',
            textAlign: TextAlign.center,
            style: TextStyle(color: PrufaniColors.muted, fontSize: 12)),
      ]),
    );

Future<void> _openSheet(
  BuildContext context, {
  required String title,
  required Widget child,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: PrufaniColors.cream,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          left: 19,
          right: 19,
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom + 24,
          top: 2,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.75,
          ),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: PrufaniColors.ink,
                      fontWeight: FontWeight.w900,
                      fontSize: 23)),
              const SizedBox(height: 17),
              child,
            ]),
          ),
        ),
      ),
    );
