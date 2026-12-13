import 'package:flutter/material.dart';

/// Плитка быстрого доступа на стартовой странице.
class TileShortcut {
  TileShortcut({
    required this.id,
    required this.title,
    required this.url,
  });

  final String id;
  String title;
  String url;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'url': url,
      };

  factory TileShortcut.fromJson(Map<String, dynamic> json) => TileShortcut(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        url: json['url'] as String? ?? '',
      );
}

/// Стандартный набор плиток — используется, пока пользователь не изменил список.
class TilePreset {
  const TilePreset(this.title, this.url);

  final String title;
  final String url;
}

const List<TilePreset> kDefaultTiles = [
  TilePreset('Яндекс', 'https://ya.ru'),
  TilePreset('ВКонтакте', 'https://vk.com'),
  TilePreset('RuTube', 'https://rutube.ru'),
  TilePreset('Ozon', 'https://www.ozon.ru'),
  TilePreset('Wildberries', 'https://www.wildberries.ru'),
  TilePreset('Avito', 'https://www.avito.ru'),
  TilePreset('Госуслуги', 'https://www.gosuslugi.ru'),
  TilePreset('Кинопоиск', 'https://www.kinopoisk.ru'),
  TilePreset('Погода', 'https://yandex.ru/pogoda'),
  TilePreset('Переводчик', 'https://translate.yandex.ru'),
  TilePreset('Почта', 'https://mail.ru'),
  TilePreset('GitHub', 'https://github.com'),
  TilePreset('RuStore', 'https://www.rustore.ru'),
  TilePreset('MAX', 'https://max.ru'),
  TilePreset('Маркет', 'https://market.yandex.ru'),
  TilePreset('Дзен', 'https://dzen.ru'),
  TilePreset('Рамблер', 'https://www.rambler.ru'),
  TilePreset('Википедия', 'https://ru.wikipedia.org'),
];

/// Оформление плитки: цвет и иконка.
class TileStyle {
  const TileStyle(this.color, this.icon);

  final Color color;
  final IconData icon;
}

const Map<String, TileStyle> _knownStyles = {
  'ya.ru': TileStyle(Color(0xFFE5312B), Icons.travel_explore),
  'yandex.ru': TileStyle(Color(0xFFE5312B), Icons.travel_explore),
  'vk.com': TileStyle(Color(0xFF2A7BFF), Icons.people_alt_rounded),
  'rutube.ru': TileStyle(Color(0xFF3B3B4D), Icons.play_circle_fill_rounded),
  'ozon.ru': TileStyle(Color(0xFF005BFF), Icons.shopping_bag_rounded),
  'wildberries.ru': TileStyle(Color(0xFFCB11AB), Icons.local_mall_rounded),
  'avito.ru': TileStyle(Color(0xFF22AAFF), Icons.sell_rounded),
  'gosuslugi.ru': TileStyle(Color(0xFF4A6BFF), Icons.account_balance_rounded),
  'kinopoisk.ru': TileStyle(Color(0xFFFF7A2F), Icons.movie_rounded),
  'translate.yandex.ru':
      TileStyle(Color(0xFF9B7BFF), Icons.translate_rounded),
  'mail.ru': TileStyle(Color(0xFF005FF9), Icons.alternate_email_rounded),
  'github.com': TileStyle(Color(0xFF24292F), Icons.code_rounded),
  'rustore.ru': TileStyle(Color(0xFF0077FF), Icons.shop_rounded),
  'max.ru': TileStyle(Color(0xFF6C4CF1), Icons.chat_bubble_rounded),
  'market.yandex.ru': TileStyle(Color(0xFFFFCC00), Icons.storefront_rounded),
  'dzen.ru': TileStyle(Color(0xFF151515), Icons.article_rounded),
  'rambler.ru': TileStyle(Color(0xFF315EFB), Icons.explore_rounded),
  'wikipedia.org': TileStyle(Color(0xFF636466), Icons.menu_book_rounded),
  'youtube.com': TileStyle(Color(0xFFFF0000), Icons.smart_display_rounded),
  'telegram.org': TileStyle(Color(0xFF29A9EB), Icons.send_rounded),
  't.me': TileStyle(Color(0xFF29A9EB), Icons.send_rounded),
  'sberbank.ru': TileStyle(Color(0xFF21A038), Icons.savings_rounded),
  'tinkoff.ru': TileStyle(Color(0xFFFFDD2F), Icons.credit_card_rounded),
  'mail.yandex.ru': TileStyle(Color(0xFFE5312B), Icons.mark_email_read_rounded),
  'maps.yandex.ru': TileStyle(Color(0xFFE5312B), Icons.map_rounded),
};

const List<Color> _palette = [
  Color(0xFF6C4CF1),
  Color(0xFF2F7DF6),
  Color(0xFFE439B3),
  Color(0xFF16A085),
  Color(0xFFE39A2B),
  Color(0xFF9B51E0),
  Color(0xFF00A3A3),
  Color(0xFFE5312B),
];

String _hostOf(String url) {
  try {
    final host = Uri.parse(url).host.toLowerCase();
    return host.startsWith('www.') ? host.substring(4) : host;
  } catch (_) {
    return '';
  }
}

TileStyle styleForTile(String url) {
  final host = _hostOf(url);
  final direct = _knownStyles[host];
  if (direct != null) return direct;
  final suffix = _knownStyles.entries
      .where((entry) => host.endsWith('.${entry.key}'))
      .toList();
  if (suffix.isNotEmpty) return suffix.first.value;
  final color = _palette[host.hashCode.abs() % _palette.length];
  return TileStyle(color, Icons.public_rounded);
}
