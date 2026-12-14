import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Управление окном Windows (свернуть/развернуть/закрыть) через нативный канал.
class WindowControls {
  static const MethodChannel _channel = MethodChannel('ru.shubka.browser/window');

  static bool get isDesktopWindows => Platform.isWindows || kIsWeb ? false : Platform.isWindows;

  static Future<void> minimize() async {
    if (!Platform.isWindows) return;
    await _channel.invokeMethod('minimize');
  }

  static Future<void> toggleMaximize() async {
    if (!Platform.isWindows) return;
    await _channel.invokeMethod('toggleMaximize');
  }

  static Future<bool> isMaximized() async {
    if (!Platform.isWindows) return false;
    try {
      return await _channel.invokeMethod<bool>('isMaximized') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> close() async {
    if (!Platform.isWindows) return;
    await _channel.invokeMethod('close');
  }

  static Future<void> startDrag() async {
    if (!Platform.isWindows) return;
    await _channel.invokeMethod('startDrag');
  }

  /// Полноэкранный режим окна (для видео на весь экран).
  static Future<void> setFullscreen(bool enabled) async {
    if (!Platform.isWindows) return;
    try {
      await _channel.invokeMethod('setFullscreen', enabled);
    } catch (_) {
      // канал недоступен — просто игнорируем
    }
  }
}