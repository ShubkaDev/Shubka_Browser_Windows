import 'package:flutter/material.dart';

/// Встроенные страницы браузера, которые открываются как обычные вкладки.
class InternalPageInfo {
  const InternalPageInfo(this.id, this.title, this.icon);

  final String id;
  final String title;
  final IconData icon;
}

const String kInternalScheme = 'shubka://';

const List<InternalPageInfo> kInternalPages = [
  InternalPageInfo('settings', 'Настройки', Icons.settings_rounded),
  InternalPageInfo('downloads', 'Загрузки', Icons.download_rounded),
  InternalPageInfo('bookmarks', 'Закладки', Icons.star_outline_rounded),
  InternalPageInfo('history', 'История', Icons.history_rounded),
  InternalPageInfo('library', 'Библиотека', Icons.auto_stories_rounded),
  InternalPageInfo('passwords', 'Пароли', Icons.key_rounded),
  InternalPageInfo('extensions', 'Расширения', Icons.extension_rounded),
  InternalPageInfo('tabs', 'Вкладки', Icons.tab_rounded),
];

String internalUrl(String id) => '$kInternalScheme$id';

InternalPageInfo? internalPageOf(String id) {
  for (final page in kInternalPages) {
    if (page.id == id) return page;
  }
  return null;
}

/// Идентификатор встроенной страницы по адресу вкладки (или null).
String? internalIdOfUrl(String url) {
  if (!url.startsWith(kInternalScheme)) return null;
  final id = url.substring(kInternalScheme.length);
  return internalPageOf(id) == null ? null : id;
}

bool isInternalUrl(String url) => internalIdOfUrl(url) != null;
