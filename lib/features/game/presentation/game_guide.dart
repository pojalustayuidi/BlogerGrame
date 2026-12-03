import 'package:flutter/material.dart';

import '../../../core/theme/prufani_theme.dart';

Future<void> showPrufaniGameGuide(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const _GameGuide());

class _GameGuide extends StatefulWidget {
  const _GameGuide();

  @override
  State<_GameGuide> createState() => _GameGuideState();
}

class _GameGuideState extends State<_GameGuide> {
  static const _pages = [
    ('input', 'Выбери клетку', 'Нажми на клетку и введи букву с клавиатуры.'),
    ('matching', 'Одинаковые числа', 'Под одним числом всегда одна буква. Заполняй клетки по одной.'),
    ('attempts', 'Попытки и подсказки', 'За ошибку уходит попытка. Подсказка открывает букву в выбранной клетке.'),
  ];

  final _controller = PageController();
  var _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _move(int page) {
    _controller.animateToPage(page,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 240),
        curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _page == _pages.length - 1;
    return Dialog(
      backgroundColor: PrufaniColors.cream,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                IconButton(
                  tooltip: 'Назад',
                  onPressed: _page == 0 ? null : () => _move(_page - 1),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                const Expanded(
                  child: Text('Как играть',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                ),
                IconButton(
                  tooltip: 'Закрыть',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ]),
              SizedBox(
                height: (constraints.maxHeight - 160).clamp(180.0, 290.0).toDouble(),
                child: PageView.builder(
                  controller: _controller,
                  itemCount: _pages.length,
                  onPageChanged: (index) => setState(() => _page = index),
                  itemBuilder: (context, index) {
                    final (asset, title, description) = _pages[index];
                    return SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Column(children: [
                        Image.asset('assets/prufani/illustrations/game_guide_$asset.webp',
                            height: 135, fit: BoxFit.contain,
                            excludeFromSemantics: true),
                        Text(title, textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
                        const SizedBox(height: 6),
                        Text(description, textAlign: TextAlign.center),
                      ]),
                    );
                  },
                ),
              ),
              Semantics(
                label: 'Страница ${_page + 1} из ${_pages.length}',
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var i = 0; i < _pages.length; i++)
                    Container(
                      width: i == _page ? 14 : 8,
                      height: 8,
                      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: i == _page
                            ? PrufaniColors.primary
                            : const Color(0xFFD9BDEF),
                      ),
                    ),
                ]),
              ),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: isLast ? () => Navigator.pop(context) : () => _move(_page + 1),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFFFD65D),
                    foregroundColor: PrufaniColors.ink,
                  ),
                  child: Text(isLast ? 'Понятно' : 'Далее'),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
