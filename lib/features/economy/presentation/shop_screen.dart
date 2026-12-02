import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/di/backend_providers.dart';
import '../../../core/network/backend_exception.dart';
import '../../../core/network/request_id.dart';
import '../../../core/theme/prufani_theme.dart';
import '../../home/presentation/home_providers.dart';
import '../domain/economy_models.dart';

class PrufaniShopScreen extends ConsumerStatefulWidget {
  const PrufaniShopScreen({super.key});

  @override
  ConsumerState<PrufaniShopScreen> createState() => _PrufaniShopScreenState();
}

typedef _Purchase = ({String sku, String id});

class _PrufaniShopScreenState extends ConsumerState<PrufaniShopScreen> {
  List<ShopOffer>? _offers;
  GameWallet? _wallet;
  late SharedPreferences _prefs;
  late String _pendingKey;
  _Purchase? _pending;
  bool _loading = true;
  bool _buying = false;
  String? _message;
  bool _success = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repository = ref.read(economyRepositoryProvider);
    final auth = ref.read(authRepositoryProvider);
    setState(() {
      _loading = true;
      _message = null;
      _success = false;
    });
    try {
      final playerId = await auth.getPlayerId();
      _prefs = await SharedPreferences.getInstance();
      _pendingKey = 'prufani.shop.pending.$playerId';
      final saved = _prefs.getString(_pendingKey);
      final data = saved == null
          ? null
          : jsonDecode(saved) as Map<String, dynamic>;
      final offers = await repository.shopOffers();
      final wallet = await repository.wallet();
      if (!mounted) return;
      setState(() {
        _offers = offers;
        _wallet = wallet;
        _pending = data == null
            ? null
            : (sku: data['sku'] as String, id: data['id'] as String);
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _offers = null;
          _wallet = null;
          _message = 'Не удалось открыть магазин. Проверь соединение.';
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _confirm(ShopOffer offer) async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_title(offer)),
        content: Text('Списать ${offer.costCoins} монет?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Купить'),
          ),
        ],
      ),
    );
    if (!mounted || approved != true) return;
    await _buy((sku: offer.sku, id: generateRequestId()));
  }

  Future<void> _buy(_Purchase purchase) async {
    if (_buying) return;
    final repository = ref.read(economyRepositoryProvider);
    setState(() {
      _buying = true;
      _message = null;
      _success = false;
    });
    try {
      if (_pending == null) {
        final saved = await _prefs.setString(
          _pendingKey,
          jsonEncode({'sku': purchase.sku, 'id': purchase.id}),
        );
        if (!saved) throw StateError('Purchase could not be stored');
        _pending = purchase;
      }
      final receipt = await repository.buyShopItem(
        sku: purchase.sku,
        requestId: purchase.id,
      );
      if (!mounted) return;
      _wallet = receipt.wallet;
      ref.invalidate(homeOverviewProvider);
      await _clearPending();
      _success = true;
      _message = 'Покупка зачислена';
    } catch (error) {
      final rejection = switch (error) {
        BackendException(code: 'NOT_ENOUGH_COINS') => 'Не хватает монет.',
        BackendException(code: 'LIVES_CAP_EXCEEDED') => 'Столько жизней не поместится.',
        BackendException(code: 'HINTS_CAP_EXCEEDED') => 'Столько подсказок не поместится.',
        BackendException(code: 'INVALID_PURCHASE') => 'Этот набор больше недоступен.',
        _ => null,
      };
      if (rejection != null) {
        try {
          await _clearPending();
          _wallet = await repository.wallet();
          if (mounted) ref.invalidate(homeOverviewProvider);
        } catch (_) {
          // The purchase was rejected. Keep any unresolved local record.
        }
        _message = rejection;
      } else {
        _message = _pending == null
            ? 'Не удалось сохранить покупку. Попробуй ещё раз.'
            : 'Покупка ещё не подтверждена. Повтори проверку.';
      }
    } finally {
      if (mounted) setState(() => _buying = false);
    }
  }

  Future<void> _clearPending() async {
    if (!await _prefs.remove(_pendingKey)) {
      throw StateError('Purchase could not be cleared');
    }
    _pending = null;
  }

  static String _title(ShopOffer offer) =>
      '${offer.kind == 'lives' ? 'Жизни' : 'Подсказки'} ×${offer.quantity}';

  bool _fits(ShopOffer offer, GameWallet wallet) => offer.kind == 'lives'
      ? wallet.lives + offer.quantity <= wallet.maxLives
      : wallet.hints + offer.quantity <= wallet.maxHints;

  @override
  Widget build(BuildContext context) {
    final wallet = _wallet;
    final pending = _pending;
    return PopScope(
      canPop: !_buying,
      child: Scaffold(
        backgroundColor: PrufaniColors.cream,
        appBar: AppBar(
          title: const Text('Магазин'),
          actions: [
            IconButton(
              tooltip: 'Обновить баланс',
              onPressed: _buying || _loading ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: _loading
                  ? const CircularProgressIndicator()
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      children: [
                        if (wallet != null) ...[
                          Card(
                            color: PrufaniColors.lavender,
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(children: [
                                Image.asset(PrufaniAssets.coins, width: 56, height: 56),
                                const SizedBox(width: 14),
                                Expanded(child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('${wallet.coins} монет',
                                        style: Theme.of(context).textTheme.titleLarge),
                                    const SizedBox(height: 4),
                                    Text('Жизни ${wallet.lives}/${wallet.maxLives} · '
                                        'Подсказки ${wallet.hints}/${wallet.maxHints}'),
                                  ],
                                )),
                              ]),
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        if (_buying) const LinearProgressIndicator(),
                        if (_message != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(_message!, style: TextStyle(
                                color: _success ? const Color(0xFF26744D) : PrufaniColors.ink)),
                          ),
                        if (pending != null && !_buying)
                          FilledButton.icon(
                            onPressed: () => _buy(pending),
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Проверить покупку'),
                          ),
                        if (wallet == null)
                          FilledButton(onPressed: _load, child: const Text('Повторить')),
                        if (_offers?.isEmpty ?? false)
                          const Text('Предложений пока нет.'),
                        if (wallet != null)
                          for (final offer in _offers ?? const <ShopOffer>[])
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _OfferCard(
                                title: _title(offer),
                                asset: offer.kind == 'lives' ? PrufaniAssets.heart : PrufaniAssets.bulb,
                                cost: offer.costCoins,
                                reason: !_fits(offer, wallet)
                                    ? 'Предел запаса'
                                    : wallet.coins < offer.costCoins ? 'Не хватает монет' : null,
                                onBuy: _buying || pending != null ||
                                        !_fits(offer, wallet) || wallet.coins < offer.costCoins
                                    ? null
                                    : () => _confirm(offer),
                              ),
                            ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({
    required this.title,
    required this.asset,
    required this.cost,
    required this.reason,
    required this.onBuy,
  });

  final String title;
  final String asset;
  final int cost;
  final String? reason;
  final VoidCallback? onBuy;

  @override
  Widget build(BuildContext context) => Card(
        color: Colors.white,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          leading: Image.asset(asset, width: 38, height: 38),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: reason == null ? null : Text(reason!),
          trailing: FilledButton.tonalIcon(
            onPressed: onBuy,
            icon: Image.asset(PrufaniAssets.coin, width: 19, height: 19),
            label: Text('$cost', semanticsLabel: '$cost монет'),
          ),
        ),
      );
}
