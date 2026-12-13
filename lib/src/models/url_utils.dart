import 'dart:io';

import 'browser_settings.dart';

const String kDesktopUserAgent =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) '
    'Chrome/131.0.0.0 Safari/537.36';

const String kMobileUserAgent =
    'Mozilla/5.0 (Linux; Android 14; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) '
    'Chrome/131.0.0.0 Mobile Safari/537.36';

final RegExp _hostLike = RegExp(
  r'^[a-zA-Zа-яА-Я0-9](?:[a-zA-Zа-яА-Я0-9\-]*[a-zA-Zа-яА-Я0-9])?'
  r'(?:\.[a-zA-Zа-яА-Я0-9](?:[a-zA-Zа-яА-Я0-9\-]*[a-zA-Zа-яА-Я0-9])?)*'
  r'(?::\d{1,5})?(?:[/?#].*)?$',
);

final RegExp _knownScheme = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.\-]*:');

bool isSearchQuery(String input) {
  final text = input.trim();
  if (text.isEmpty) return false;
  if (text.contains(' ')) return true;
  if (text.startsWith(RegExp(r'[?.]'))) return true;
  if (!text.contains('.')) return true;
  return !_hostLike.hasMatch(text);
}

String normalizeInput(String raw, SearchEngine engine) {
  final input = raw.trim();
  if (input.isEmpty) return '';

  final lower = input.toLowerCase();

  if (lower.startsWith('http://') ||
      lower.startsWith('https://') ||
      lower.startsWith('file:') ||
      lower.startsWith('about:') ||
      lower.startsWith('data:') ||
      lower.startsWith('view-source:')) {
    return input;
  }

  if (lower == 'localhost' || lower.startsWith('localhost:')) {
    return 'http://$input';
  }

  final hasScheme = _knownScheme.hasMatch(input);
  final isIp = RegExp(r'^\d{1,3}(\.\d{1,3}){3}(:\d+)?(/.*)?$').hasMatch(input);

  if (isIp) return 'http://$input';

  if (!hasScheme && _hostLike.hasMatch(input) && input.contains('.')) {
    return 'https://$input';
  }

  if (hasScheme) return input;

  return engine.searchUrl(input);
}

String displayUrl(String url) {
  if (url.isEmpty) return '';
  try {
    final uri = Uri.parse(url);
    if (uri.host.isEmpty) return url;
    final text = uri.host + (uri.path == '/' ? '' : uri.path);
    final query = uri.hasQuery ? '?${uri.query}' : '';
    return '$text$query';
  } catch (_) {
    return url;
  }
}

String hostOf(String url) {
  try {
    return Uri.parse(url).host;
  } catch (_) {
    return '';
  }
}

bool isSecureUrl(String url) => url.toLowerCase().startsWith('https://');

String prettySize(int bytes) {
  if (bytes <= 0) return '—';
  const units = ['Б', 'КБ', 'МБ', 'ГБ'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  final digits = value >= 100 || unit == 0 ? 0 : 1;
  return '${value.toStringAsFixed(digits)} ${units[unit]}';
}

String formatDateTime(DateTime time) {
  final now = DateTime.now();
  final sameDay =
      now.year == time.year && now.month == time.month && now.day == time.day;
  final two = (int n) => n.toString().padLeft(2, '0');
  if (sameDay) return '${two(time.hour)}:${two(time.minute)}';
  return '${two(time.day)}.${two(time.month)}.${time.year}';
}

String defaultDownloadsPathHint() =>
    Platform.isWindows ? 'Папка «Загрузки»' : 'Папка приложения';

String decodeFullSafe(String value) {
  try {
    return Uri.decodeFull(value);
  } catch (_) {
    return value;
  }
}
