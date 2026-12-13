import 'dart:io';

import 'package:flutter/services.dart';

/// Системные действия Android (настройки по умолчанию, автозаполнение,
/// ссылки, которыми открыли приложение).
/// На остальных платформах методы возвращают false/null.
class SystemActions {
  static const MethodChannel _channel =
      MethodChannel('ru.shubka.browser/system');

  /// Ссылка, которой запустили приложение (если запускали по ссылке).
  static void Function(String url)? onOpenUrl;

  static void init() {
    if (!Platform.isAndroid) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'openUrl') {
        final url = call.arguments as String?;
        if (url != null && url.isNotEmpty) onOpenUrl?.call(url);
      }
      return null;
    });
  }

  /// Ссылка из интента запуска. Забирается один раз.
  static Future<String?> takeLaunchUrl() async {
    if (!Platform.isAndroid) return null;
    try {
      return await _channel.invokeMethod<String>('getLaunchUrl');
    } catch (_) {
      return null;
    }
  }

  static Future<bool> openDefaultAppsSettings() async {
    if (!Platform.isAndroid) return false;
    try {
      final result = await _channel.invokeMethod<bool>('openDefaultApps');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openAutofillSettings() async {
    if (!Platform.isAndroid) return false;
    try {
      final result = await _channel.invokeMethod<bool>('openAutofillSettings');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }
}
