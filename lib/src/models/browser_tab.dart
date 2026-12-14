import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'url_utils.dart';

class BrowserTab {
  BrowserTab({required this.id, this.isPrivate = false, String url = ''})
      : url = url;

  final String id;
  final bool isPrivate;

  String url;
  String title = '';
  String? faviconUrl;
  double progress = 0;
  bool isLoading = false;
  bool canGoBack = false;
  bool canGoForward = false;
  String? errorMessage;
  String? errorDescription;
  int adBlocked = 0;
  double zoom = 1.0;

  /// Сайт открыл что-то на весь экран (видео YouTube и т. п.):
  /// приложение прячет свои панели и разворачивает окно.
  bool contentFullscreen = false;

  InAppWebViewController? webController;

  bool get isFresh => url.isEmpty && webController == null;
  bool get showStartPage => url.isEmpty;
  bool get isSecure => isSecureUrl(url);

  String get displayTitle {
    if (title.trim().isEmpty) {
      final host = hostOf(url);
      return host.isEmpty ? 'Новая вкладка' : host;
    }
    return title.trim();
  }

  void reset() {
    url = '';
    title = '';
    faviconUrl = null;
    progress = 0;
    isLoading = false;
    canGoBack = false;
    canGoForward = false;
    errorMessage = null;
    errorDescription = null;
    adBlocked = 0;
  }
}
