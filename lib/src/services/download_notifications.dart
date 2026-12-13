import 'dart:io';

import 'package:flutter/services.dart';

/// Уведомления о загрузках (Android): прогресс во время скачивания и
/// уведомление «Скачано» с переходом на экран загрузок.
class DownloadNotifications {
  static const MethodChannel _channel =
      MethodChannel('ru.shubka.browser/downloads');

  static bool get isSupported => Platform.isAndroid;

  /// Колбэк, вызываемый при нажатии на уведомление о скачивании.
  static void Function()? onOpenDownloads;

  static Future<void> ensureReady() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod('requestPermission');
    } catch (_) {}
  }

  static Future<void> progress({
    required String id,
    required String name,
    required int received,
    required int total,
  }) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod('progress', {
        'id': id,
        'name': name,
        'received': received,
        'total': total,
      });
    } catch (_) {}
  }

  static Future<void> complete({required String id, required String name}) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod('complete', {'id': id, 'name': name});
    } catch (_) {}
  }

  static Future<void> failed({required String id, required String name}) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod('failed', {'id': id, 'name': name});
    } catch (_) {}
  }

  static Future<void> cancel(String id) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod('cancel', id);
    } catch (_) {}
  }

  /// Подписка на события от нативного слоя (открытие экрана загрузок).
  static void init() {
    if (!isSupported) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'openDownloads') {
        onOpenDownloads?.call();
      }
      return null;
    });
  }
}
