import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../models/browser_settings.dart';
import '../models/browser_tab.dart';
import '../models/download_item.dart';
import '../models/internal_page.dart';
import '../models/library_items.dart';
import '../models/tile_shortcut.dart';
import '../models/url_utils.dart';
import '../services/article_reader.dart';
import '../services/extensions_service.dart';
import '../services/prefs_store.dart';
import '../services/download_notifications.dart';
import '../services/window_controls.dart';

class BrowserController extends ChangeNotifier {
  BrowserController(this._store);

  /// Показывает сообщение пользователю (снекбар в приложении).
  static void Function(String message)? onUserMessage;

  static void _say(String message) => onUserMessage?.call(message);

  final PrefsStore _store;
  final Dio _dio = Dio();

  final List<BrowserTab> tabs = <BrowserTab>[];
  final List<Bookmark> bookmarks = <Bookmark>[];
  final List<HistoryEntry> history = <HistoryEntry>[];
  final List<DownloadItem> downloads = <DownloadItem>[];
  final List<Note> notes = <Note>[];
  final List<ReadingItem> reading = <ReadingItem>[];
  final List<LinkCollection> collections = <LinkCollection>[];
  final List<TileShortcut> shortcuts = <TileShortcut>[];

  BrowserSettings settings = const BrowserSettings();
  int activeIndex = 0;
  bool ready = false;

  /// Открывает встроенную страницу отдельной вкладкой. Если она уже открыта,
  /// переключаемся на существующую вкладку, а не создаём новую.
  void openInternalPage(String id) {
    final info = internalPageOf(id);
    if (info == null) return;
    final url = internalUrl(id);
    final index = tabs.indexWhere((tab) => tab.url == url);
    if (index >= 0) {
      selectTab(index);
      return;
    }
    final tab = _createTab(url: url);
    tab.title = info.title;
    tabs.add(tab);
    activeIndex = tabs.length - 1;
    notifyListeners();
  }

  int _tabCounter = 0;
  String? _lastHistoryUrl;
  DateTime _lastHistoryTime = DateTime.fromMillisecondsSinceEpoch(0);

  /// Логин/пароль/url, пойманные на странице авторизации (если есть).
  (String, String, String)? _pendingCredentials;
  bool _credentialsHandled = false;
  (String, String, String)? get pendingCredentials => _pendingCredentials;
  bool get credentialsHandled => _credentialsHandled;

  BrowserTab? get activeTab {
    if (tabs.isEmpty) return null;
    final index = activeIndex.clamp(0, tabs.length - 1);
    return tabs[index];
  }

  double get loadProgress => activeTab?.progress ?? 0;

  bool get isBookmarked {
    final url = activeTab?.url ?? '';
    return bookmarks.any((item) => item.url == url);
  }

  Future<void> init() async {
    settings = _store.loadSettings();
    bookmarks
      ..clear()
      ..addAll(_store.loadBookmarks());
    history
      ..clear()
      ..addAll(_store.loadHistory());
    downloads
      ..clear()
      ..addAll(_store.loadDownloads());
    notes
      ..clear()
      ..addAll(_store.loadNotes());
    reading
      ..clear()
      ..addAll(_store.loadReading());
    collections
      ..clear()
      ..addAll(_store.loadCollections());
    shortcuts
      ..clear()
      ..addAll(_store.loadShortcuts());
    if (shortcuts.isEmpty) {
      _seedShortcuts();
    }

    final restored = settings.restoreTabs ? _store.loadSessionTabs() : const <String>[];
    if (restored.isNotEmpty) {
      for (final url in restored) {
        tabs.add(_createTab(url: url));
      }
    } else {
      tabs.add(_createTab());
    }
    activeIndex = 0;
    ready = true;
    notifyListeners();
    unawaited(_pruneDownloads());
    pinnedExtensionIds
      ..clear()
      ..addAll(_store.loadPinnedExtensions());
    unawaited(refreshExtensions());
  }

  // ------------------------------------------------------------ расширения

  static const int maxPinnedExtensions = 5;

  List<BrowserExtension> installedExtensions = const [];

  /// ID закреплённых расширений — их иконки показываются в тулбаре.
  final List<String> pinnedExtensionIds = <String>[];

  List<BrowserExtension> get pinnedExtensions => pinnedExtensionIds
      .map((id) {
        for (final extension in installedExtensions) {
          if (extension.id == id) return extension;
        }
        return null;
      })
      .whereType<BrowserExtension>()
      .take(maxPinnedExtensions)
      .toList();

  bool isExtensionPinned(String id) => pinnedExtensionIds.contains(id);

  Future<void> refreshExtensions() async {
    var loaded = false;
    try {
      installedExtensions = await ExtensionsService.list();
      loaded = true;
    } catch (_) {
      // Движок ещё не готов: список не трогаем и закрепления не чистим.
      return;
    }
    if (loaded) {
      final known = installedExtensions.map((item) => item.id).toSet();
      final before = pinnedExtensionIds.length;
      pinnedExtensionIds.removeWhere((id) => !known.contains(id));
      if (pinnedExtensionIds.length != before) {
        await _store.savePinnedExtensions(pinnedExtensionIds);
      }
    }
    notifyListeners();
  }

  Future<void> toggleExtensionPin(String id) async {
    if (!pinnedExtensionIds.remove(id)) {
      if (pinnedExtensionIds.length >= maxPinnedExtensions) {
        _say('Можно закрепить не больше $maxPinnedExtensions расширений');
        return;
      }
      pinnedExtensionIds.add(id);
    }
    await _store.savePinnedExtensions(pinnedExtensionIds);
    notifyListeners();
  }

  /// Установка расширения из скачанного магазином файла .crx.
  Future<void> installExtensionFromCrxFile(String path) async {
    try {
      final extension = await ExtensionsService.installFromFile(path);
      await refreshExtensions();
      _say('Расширение установлено: ${extension.name}');
    } catch (error) {
      _say('Не удалось установить расширение: $error');
    }
  }

  /// Удаляет расширение и убирает его из закреплённых.
  Future<void> removeExtension(String id) async {
    await ExtensionsService.remove(id);
    pinnedExtensionIds.remove(id);
    await _store.savePinnedExtensions(pinnedExtensionIds);
    await refreshExtensions();
    _say('Расширение удалено');
  }

  /// Открывает страницу расширения (popup или настройки) отдельной вкладкой.
  Future<void> openExtensionPage(BrowserExtension extension) async {
    final page = extension.popupPath;
    if (page == null || page.isEmpty) {
      _say('У расширения «${extension.name}» нет всплывающего окна');
      openInternalPage('extensions');
      return;
    }
    final url = 'chrome-extension://${extension.id}/$page';
    final index = tabs.indexWhere((tab) => tab.url == url);
    if (index >= 0) {
      selectTab(index);
      return;
    }
    newTab(url: url);
  }

  BrowserTab _createTab({String url = '', bool isPrivate = false}) {
    _tabCounter++;
    return BrowserTab(id: 'tab-${DateTime.now().microsecondsSinceEpoch}-$_tabCounter',
        url: url, isPrivate: isPrivate);
  }

  // ---------------------------------------------------------------- вкладки

  BrowserTab newTab({String url = '', bool isPrivate = false, bool select = true}) {
    final tab = _createTab(url: url, isPrivate: isPrivate);
    tabs.add(tab);
    if (select) activeIndex = tabs.length - 1;
    notifyListeners();
    return tab;
  }

  void selectTab(int index) {
    if (index < 0 || index >= tabs.length) return;
    if (activeIndex == index) return;
    activeIndex = index;
    notifyListeners();
  }

  void closeTab(int index) {
    if (index < 0 || index >= tabs.length) return;
    final tab = tabs.removeAt(index);
    tab.webController = null;
    if (tabs.isEmpty) {
      tabs.add(_createTab());
      activeIndex = 0;
    } else if (activeIndex >= tabs.length) {
      activeIndex = tabs.length - 1;
    } else if (index < activeIndex) {
      activeIndex--;
    }
    notifyListeners();
    _persistSession();
  }

  void closeActiveTab() => closeTab(activeIndex);

  void closeAllTabs() {
    for (final tab in tabs) {
      tab.webController = null;
    }
    tabs
      ..clear()
      ..add(_createTab());
    activeIndex = 0;
    notifyListeners();
    _persistSession();
  }

  void duplicateTab(BrowserTab tab) {
    final url = tab.url;
    newTab(url: url);
  }

  // ------------------------------------------------------------ навигация

  Future<void> navigate(String input, {BrowserTab? tab}) async {
    final trimmed = input.trim();
    if (trimmed.startsWith(kInternalScheme)) {
      final id = internalIdOfUrl(trimmed);
      if (id != null) {
        openInternalPage(id);
        return;
      }
    }
    final target = tab ?? activeTab;
    if (target == null) return;
    final url = normalizeInput(input, settings.searchEngine);
    if (url.isEmpty) return;
    await _openInTab(target, url);
  }

  Future<void> _openInTab(BrowserTab tab, String url) async {
    tab.errorMessage = null;
    tab.errorDescription = null;
    tab.url = url;
    tab.progress = 0;
    notifyListeners();

    final controller = tab.webController;
    if (controller == null) {
      // WebView для вкладки ещё не создан — его создаст виджет с этим URL.
      return;
    }
    await controller.loadUrl(urlRequest: URLRequest(url: WebUri(url)));
  }

  Future<void> goBack() async {
    final tab = activeTab;
    final controller = tab?.webController;
    if (tab == null || controller == null) return;
    try {
      if (await controller.canGoBack()) {
        await controller.goBack();
      }
    } catch (_) {
      // история недоступна — остаёмся на месте
    }
    await _syncHistoryFlags(tab);
  }

  Future<void> goForward() async {    final tab = activeTab;
    final controller = tab?.webController;
    if (tab == null || controller == null) return;
    try {
      if (await controller.canGoForward()) {
        await controller.goForward();
      }
    } catch (_) {
      // история недоступна — остаёмся на месте
    }
    await _syncHistoryFlags(tab);
  }

  /// Обновляет доступность «Назад/Вперёд»: история меняется и без полной
  /// загрузки страницы (магазин расширений, SPA, редиректы).
  Future<void> _syncHistoryFlags(BrowserTab tab) async {
    final controller = tab.webController;
    if (controller == null) return;
    try {
      final back = await controller.canGoBack();
      final forward = await controller.canGoForward();
      if (tab.canGoBack != back || tab.canGoForward != forward) {
        tab.canGoBack = back;
        tab.canGoForward = forward;
        notifyListeners();
      }
    } catch (_) {
      // webview мог быть уничтожен
    }
  }

  /// Сайт вошёл в полноэкранный режим (видео YouTube и т. п.).
  void setContentFullscreen(BrowserTab tab, bool value) {
    if (tab.contentFullscreen == value) return;
    tab.contentFullscreen = value;
    notifyListeners();
    unawaited(WindowControls.setFullscreen(value));
  }

  /// Выход из полноэкранного режима сайта (Esc или кнопка в приложении).
  void exitContentFullscreen() {
    final tab = activeTab;
    if (tab == null || !tab.contentFullscreen) return;
    tab.contentFullscreen = false;
    notifyListeners();
    unawaited(WindowControls.setFullscreen(false));
    final web = tab.webController;
    if (web != null) {
      unawaited(web.evaluateJavascript(
        source: 'if (document.exitFullscreen && document.fullscreenElement) '
            'document.exitFullscreen();',
      ));
    }
  }

  Future<void> reload() async {
    final tab = activeTab;
    if (tab?.webController == null) return;
    await tab!.webController!.reload();
  }

  Future<void> stopLoading() async {
    final tab = activeTab;
    if (tab?.webController == null) return;
    await tab!.webController!.stopLoading();
  }

  Future<void> goHome() async {
    final tab = activeTab;
    if (tab == null) return;
    final home = settings.homePage.trim();
    if (home.isEmpty) {
      tab.reset();
      notifyListeners();
      return;
    }
    await _openInTab(tab, normalizeInput(home, settings.searchEngine));
  }

  Future<void> goHomeInNewTab() async {
    final home = settings.homePage.trim();
    if (home.isEmpty) {
      newTab();
      return;
    }
    newTab(url: normalizeInput(home, settings.searchEngine));
  }

  Future<void> clearTab(BrowserTab tab) async {
    final controller = tab.webController;
    tab.reset();
    notifyListeners();
    if (controller != null) {
      await controller.loadUrl(urlRequest: URLRequest(url: WebUri('about:blank')));
    }
  }

  // ---------------------------------------------------------- события WebView

  void onPageStarted(BrowserTab tab, WebUri? url) {
    tab.isLoading = true;
    tab.errorMessage = null;
    tab.errorDescription = null;
    if (url != null) tab.url = url.toString();
    notifyListeners();
    unawaited(_syncHistoryFlags(tab));
  }

  Future<void> onPageFinished(BrowserTab tab, WebUri? url) async {
    tab.isLoading = false;
    tab.progress = 1;
    if (url != null) {
      tab.url = url.toString();
    }
    final controller = tab.webController;
    if (controller != null) {
      tab.canGoBack = await controller.canGoBack();
      tab.canGoForward = await controller.canGoForward();
      final title = await controller.getTitle();
      if (title != null && title.trim().isNotEmpty) {
        tab.title = title;
      }
      final favicons = await controller.getFavicons();
      if (favicons.isNotEmpty) {
        tab.faviconUrl = favicons.last.url.toString();
      }
    }
    _recordHistory(tab);
    await _applyZoom(tab);
    notifyListeners();
    _persistSession();
  }

  // ---------------------------------------------------------------- масштаб

  Future<void> _applyZoom(BrowserTab tab) async {
    final controller = tab.webController;
    if (controller == null) return;
    try {
      await controller.evaluateJavascript(
        source: "document.documentElement.style.zoom='${tab.zoom}';",
      );
    } catch (_) {
      // страница могла не загрузиться — масштаб применится позже
    }
  }

  Future<void> setZoom(double value, {BrowserTab? tab}) async {
    final target = tab ?? activeTab;
    if (target == null) return;
    target.zoom = value.clamp(0.5, 2.0);
    notifyListeners();
    await _applyZoom(target);
  }

  Future<void> zoomIn() async {
    final tab = activeTab;
    if (tab == null) return;
    await setZoom(tab.zoom + 0.1, tab: tab);
  }

  Future<void> zoomOut() async {
    final tab = activeTab;
    if (tab == null) return;
    await setZoom(tab.zoom - 0.1, tab: tab);
  }

  Future<void> resetZoom() async {
    final tab = activeTab;
    if (tab == null) return;
    await setZoom(1.0, tab: tab);
  }

  // ------------------------------------------------------------- скриншот

  Future<File?> takePageScreenshot() async {
    final tab = activeTab;
    final controller = tab?.webController;
    if (tab == null || controller == null) return null;
    final bytes = await controller.takeScreenshot();
    if (bytes == null || bytes.isEmpty) return null;
    final directory = await downloadsDirectory();
    final host = hostOf(tab.url).replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final name =
        '${host.isEmpty ? 'page' : host}-${DateTime.now().millisecondsSinceEpoch}.png';
    final file = File('${directory.path}${Platform.pathSeparator}$name');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// Открывает перевод текущей страницы в Яндекс.Переводчике.
  void translateActivePage() {
    final url = activeTab?.url ?? '';
    if (url.isEmpty || url.startsWith('shubka://')) return;
    final target =
        'https://translate.yandex.ru/translate?url=${Uri.encodeComponent(url)}&lang=ru';
    newTab(url: target);
  }

  Future<void> onProgress(BrowserTab tab, int progress) async {
    tab.progress = (progress / 100).clamp(0.0, 1.0);
    tab.isLoading = progress < 100;
    notifyListeners();
  }

  void onTitle(BrowserTab tab, String? title) {
    if (title == null || title.trim().isEmpty) return;
    tab.title = title;
    notifyListeners();
  }

  void onUrlChanged(BrowserTab tab, WebUri? url) {
    if (url == null) return;
    tab.url = url.toString();
    tab.errorMessage = null;
    notifyListeners();
    unawaited(_syncHistoryFlags(tab));
  }

  /// Подключает JS-сниффер авторизации: перехватывает отправку формы с
  /// полем пароля и возвращает введённые логин/пароль в [Future].
  ///
  /// Внедряется после загрузки страницы. JS слушает событие отправки формы
  /// и изменение полей пароля, собирая данные в момент сабмита.
  Future<void> installLoginSniffer(BrowserTab tab, InAppWebViewController webController) async {
    const script = r'''
      (function(){
        if (window.__shubkaSniffer) return;
        window.__shubkaSniffer = window.__shubkaSniffer || {captured: null};
        function collect() {
          var pw = document.querySelector('input[type="password"]');
          if (!pw) return null;
          var form = pw.form;
          var userInput = null;
          if (form) {
            userInput = form.querySelector('input[type="email"], input[type="text"], input:not([type])');
          }
          var user = userInput ? userInput.value : '';
          if (!user) {
            var all = document.querySelectorAll('input[type="email"], input[type="text"], input:not([type])');
            if (all.length) user = all[0].value;
          }
          return {username: user || '', password: pw.value || ''};
        }
        function onCapture() {
          var data = collect();
          if (data && data.password) {
            window.flutter_inappwebview.callHandler('shubkaLogin', {username: data.username, password: data.password});
          }
        }
        document.addEventListener('submit', function(e){ setTimeout(onCapture, 50); }, true);
        // по нажатию на кнопку входа
        document.addEventListener('click', function(e){
          var btn = e.target;
          while (btn && btn.tagName !== 'BUTTON' && btn.tagName !== 'INPUT') btn = btn.parentElement;
          if (btn && (btn.type === 'submit' || btn.tagName === 'BUTTON')) {
            setTimeout(onCapture, 80);
          }
        }, true);
        window.__shubkaCapture = onCapture;
      })();
    ''';
    try {
      webController.addJavaScriptHandler(
        handlerName: 'shubkaLogin',
        callback: (arguments) {
          if (arguments.isEmpty) return;
          final raw = arguments.first;
          if (raw is Map && raw['password'] is String) {
            final username = (raw['username'] as String?) ?? '';
            final password = raw['password'] as String;
            if (password.isNotEmpty) {
              _pendingCredentials = (username, password, tab.url);
              notifyListeners();
            }
          }
        },
      );
      await webController.evaluateJavascript(source: script);
    } catch (_) {
      // снайпер не критичен — пропускаем
    }
  }

  void consumePendingCredentials() {
    _pendingCredentials = null;
    _credentialsHandled = true;
    notifyListeners();
  }

  void reenableCredentialsCapture() {
    _credentialsHandled = false;
  }

  /// На Windows колесо прокрутки WebView2 слишком быстрое — внедряем скрипт,
  /// который смягчает шаг прокрутки. Вызывается при создании WebView.
  Future<void> installScrollNormalizer(InAppWebViewController webController) async {
    final isDesktop = Platform.isWindows || Platform.isLinux || Platform.isMacOS;
    if (!isDesktop) return;
    const script = r'''
      (function(){
        if (window.__shubkaScroll) return;
        window.__shubkaScroll = true;
        document.addEventListener('wheel', function(e) {
          if (e.ctrlKey) return;
          var dir = e.deltaY > 0 ? 1 : (e.deltaY < 0 ? -1 : 0);
          if (dir === 0) return;
          var d = Math.abs(e.deltaY);
          if (d < 40) d = Math.round(d * 2.2);
          else d = Math.min(90, Math.round(d * 0.55));
          window.scrollBy(0, dir * d);
          e.preventDefault();
        }, { passive: false });
      })();
    ''';
    try {
      await webController.evaluateJavascript(source: script);
    } catch (_) {
      // смягчение прокрутки не критично
    }
  }

  void onError(BrowserTab tab, WebResourceError error, WebResourceRequest? request) {
    if (request != null && request.isForMainFrame == false) return;
    tab.errorMessage = 'Не удалось открыть страницу';
    tab.errorDescription = error.description;
    tab.isLoading = false;
    notifyListeners();
  }

  Future<void> onNewWindowRequest(BrowserTab tab, CreateWindowAction action) async {
    final url = action.request.url?.toString() ?? '';
    if (url.isEmpty) return;
    if (settings.openLinksInNewTab) {
      newTab(url: url);
    } else {
      await _openInTab(tab, url);
    }
  }

  /// Короткая виброотдача для действий интерфейса.
  void _tap() {
    if (settings.hapticFeedback && Platform.isAndroid) {
      HapticFeedback.selectionClick();
    }
  }

  // -------------------------------------------------------------- закладки

  void toggleBookmark() {
    final tab = activeTab;
    if (tab == null || tab.url.isEmpty) return;
    final index = bookmarks.indexWhere((item) => item.url == tab.url);
    if (index >= 0) {
      bookmarks.removeAt(index);
    } else {
      bookmarks.insert(
        0,
        Bookmark(
          url: tab.url,
          title: tab.displayTitle,
          createdAt: DateTime.now(),
        ),
      );
    }
    notifyListeners();
    unawaited(_store.saveBookmarks(bookmarks));
  }

  void addBookmark(String url, String title) {
    if (url.isEmpty) return;
    if (bookmarks.any((item) => item.url == url)) return;
    bookmarks.insert(
      0,
      Bookmark(url: url, title: title.isEmpty ? hostOf(url) : title, createdAt: DateTime.now()),
    );
    notifyListeners();
    unawaited(_store.saveBookmarks(bookmarks));
  }

  Future<void> removeBookmarksByUrl(String url) async {
    bookmarks.removeWhere((item) => item.url == url);
    notifyListeners();
    await _store.saveBookmarks(bookmarks);
  }

  // ------------------------------------------------ плитки быстрого доступа

  void _seedShortcuts() {
    shortcuts.clear();
    for (final preset in kDefaultTiles) {
      shortcuts.add(
        TileShortcut(
          id: 'tile-${DateTime.now().microsecondsSinceEpoch}-${shortcuts.length}',
          title: preset.title,
          url: preset.url,
        ),
      );
    }
  }

  Future<void> addShortcut({required String title, required String url}) async {
    final trimmedUrl = url.trim();
    if (trimmedUrl.isEmpty) return;
    final name = title.trim().isEmpty ? hostOf(trimmedUrl) : title.trim();
    shortcuts.add(
      TileShortcut(
        id: 'tile-${DateTime.now().microsecondsSinceEpoch}',
        title: name,
        url: trimmedUrl,
      ),
    );
    notifyListeners();
    await _store.saveShortcuts(shortcuts);
  }

  Future<void> removeShortcut(String id) async {
    shortcuts.removeWhere((item) => item.id == id);
    notifyListeners();
    await _store.saveShortcuts(shortcuts);
  }

  Future<void> restoreDefaultShortcuts() async {
    _seedShortcuts();
    notifyListeners();
    await _store.saveShortcuts(shortcuts);
  }

  // --------------------------------------------------------------- история

  void _recordHistory(BrowserTab tab) {
    if (tab.isPrivate || !settings.saveHistory) return;
    final url = tab.url;
    if (url.isEmpty || url.startsWith('about:') || url.startsWith('data:')) return;
    final now = DateTime.now();
    if (_lastHistoryUrl == url && now.difference(_lastHistoryTime).inSeconds < 20) {
      return;
    }
    _lastHistoryUrl = url;
    _lastHistoryTime = now;

    final existing = history.indexWhere((item) => item.url == url);
    if (existing >= 0) {
      final item = history.removeAt(existing);
      item.title = tab.displayTitle;
      item.visitedAt = now;
      item.visits += 1;
      history.insert(0, item);
    } else {
      history.insert(
        0,
        HistoryEntry(url: url, title: tab.displayTitle, visitedAt: now),
      );
    }
    if (history.length > 2000) {
      history.removeRange(2000, history.length);
    }
    unawaited(_store.saveHistory(history));
  }

  Future<void> deleteHistoryEntry(HistoryEntry entry) async {
    history.remove(entry);
    notifyListeners();
    await _store.saveHistory(history);
  }

  Future<void> clearHistory() async {
    history.clear();
    notifyListeners();
    await _store.saveHistory(history);
  }

  // -------------------------------------------------------------- загрузки

  Future<Directory> downloadsDirectory() async {
    Directory? downloads;
    try {
      downloads = await getDownloadsDirectory();
    } catch (_) {}
    downloads ??= await getApplicationDocumentsDirectory();
    if (!downloads.existsSync()) downloads.createSync(recursive: true);
    return downloads;
  }

  Future<void> startDownload(DownloadStartRequest request, {BrowserTab? tab}) async {
    final url = request.url.toString();
    if (url.isEmpty) return;

    var name = request.suggestedFilename?.trim() ?? '';
    if (name.isEmpty) {
      final path = Uri.tryParse(url)?.path ?? '';
      name = path.split('/').where((part) => part.isNotEmpty).lastOrNull ?? 'file';
    }
    name = _sanitizeFileName(decodeFullSafe(name));

    final dir = await downloadsDirectory();
    var path = '${dir.path}${Platform.pathSeparator}$name';
    var counter = 1;
    while (File(path).existsSync()) {
      final dot = name.lastIndexOf('.');
      final base = dot > 0 ? name.substring(0, dot) : name;
      final ext = dot > 0 ? name.substring(dot) : '';
      path = '${dir.path}${Platform.pathSeparator}$base ($counter)$ext';
      counter++;
    }

    final cancelToken = CancelToken();
    final item = DownloadItem(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      url: url,
      fileName: File(path).uri.pathSegments.last,
      path: path,
      createdAt: DateTime.now(),
      mimeType: request.mimeType,
      cancelToken: cancelToken,
    );
    downloads.insert(0, item);
    notifyListeners();
    await _store.saveDownloads(downloads);

    // Назад после загрузки не возвращаем: на сайтах вроде Chrome Web Store
    // это запускало повторную загрузку по кругу.

    final headers = <String, String>{
      'User-Agent': _userAgentFor(settings),
    };
    if (tab != null && tab.url.isNotEmpty) {
      headers['Referer'] = tab.url;
    }
    try {
      final cookies = await CookieManager.instance().getCookies(url: WebUri(url));
      if (cookies.isNotEmpty) {
        headers['Cookie'] = cookies.map((c) => '${c.name}=${c.value}').join('; ');
      }
    } catch (_) {
      // cookies недоступны — скачиваем без них
    }

    var lastNotify = DateTime.now();
    var lastNotification = DateTime.now();
    await DownloadNotifications.ensureReady();
    unawaited(DownloadNotifications.progress(
      id: item.id,
      name: item.fileName,
      received: 0,
      total: 0,
    ));
    try {
      await _dio.download(
        url,
        path,
        cancelToken: cancelToken,
        options: Options(headers: headers, followRedirects: true),
        onReceiveProgress: (received, total) {
          item.receivedBytes = received;
          if (total > 0) item.totalBytes = total;
          final now = DateTime.now();
          if (now.difference(lastNotify).inMilliseconds > 200) {
            lastNotify = now;
            notifyListeners();
          }
          if (now.difference(lastNotification).inMilliseconds > 400) {
            lastNotification = now;
            unawaited(DownloadNotifications.progress(
              id: item.id,
              name: item.fileName,
              received: received,
              total: total,
            ));
          }
        },
      );
      item.status = DownloadStatus.done;
      if (item.totalBytes == 0) {
        item.receivedBytes = File(path).lengthSync();
        item.totalBytes = item.receivedBytes;
      }
      unawaited(DownloadNotifications.complete(id: item.id, name: item.fileName));
      if (settings.autoOpenDownloads) {
        unawaited(openDownloadedFile(item.path));
      }
    } catch (error) {
      if (error is DioException && CancelToken.isCancel(error)) {
        item.status = DownloadStatus.canceled;
        final file = File(path);
        if (file.existsSync()) file.deleteSync();
        unawaited(DownloadNotifications.cancel(item.id));
      } else {
        item.status = DownloadStatus.failed;
        item.error = error.toString();
        unawaited(DownloadNotifications.failed(id: item.id, name: item.fileName));
      }
    }
    notifyListeners();
    await _store.saveDownloads(downloads);
  }

  void cancelDownload(DownloadItem item) {
    final token = item.cancelToken;
    if (token is CancelToken) token.cancel('canceled');
  }

  Future<void> removeDownload(DownloadItem item, {bool deleteFile = false}) async {
    if (deleteFile) {
      final file = File(item.path);
      if (file.existsSync()) {
        try {
          file.deleteSync();
        } catch (_) {}
      }
    }
    downloads.remove(item);
    notifyListeners();
    await _store.saveDownloads(downloads);
  }

  Future<void> clearDownloads({bool deleteFiles = true}) async {
    if (deleteFiles) {
      for (final item in downloads) {
        final file = File(item.path);
        if (file.existsSync()) {
          try {
            file.deleteSync();
          } catch (_) {}
        }
      }
    }
    downloads.clear();
    notifyListeners();
    await _store.saveDownloads(downloads);
  }

  String _sanitizeFileName(String name) {
    final cleaned = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    if (cleaned.isEmpty) return 'file';
    return cleaned.length > 120 ? cleaned.substring(0, 120) : cleaned;
  }

  Future<void> _pruneDownloads() async {
    final missing = downloads.where((item) => !File(item.path).existsSync()).toList();
    if (missing.isEmpty) return;
    for (final item in missing) {
      downloads.remove(item);
    }
    await _store.saveDownloads(downloads);
    notifyListeners();
  }

  // -------------------------------------------------------------- настройки

  // -------------------------------------------------------------- библиотека

  Future<Note> createNote({String title = '', String body = ''}) async {
    final now = DateTime.now();
    final note = Note(
      id: 'note-${now.microsecondsSinceEpoch}',
      title: title.trim(),
      body: body,
      createdAt: now,
      updatedAt: now,
    );
    notes.insert(0, note);
    notifyListeners();
    await _store.saveNotes(notes);
    return note;
  }

  Future<void> updateNote(Note note, {String? title, String? body}) async {
    if (title != null) note.title = title.trim();
    if (body != null) note.body = body;
    note.updatedAt = DateTime.now();
    notifyListeners();
    await _store.saveNotes(notes);
  }

  Future<void> toggleNotePin(Note note) async {
    note.pinned = !note.pinned;
    notifyListeners();
    await _store.saveNotes(notes);
  }

  Future<void> deleteNote(Note note) async {
    notes.remove(note);
    notifyListeners();
    await _store.saveNotes(notes);
  }

  List<Note> get sortedNotes {
    final list = [...notes];
    list.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return list;
  }

  Future<ArticlePayload?> extractArticle({BrowserTab? tab}) async {
    final target = tab ?? activeTab;
    final web = target?.webController;
    if (web == null) return null;
    try {
      final raw = await web.evaluateJavascript(source: articleScript);
      if (raw == null) return null;
      final decoded = jsonDecode(raw.toString());
      if (decoded is! Map<String, dynamic>) return null;
      final text = (decoded['text'] as String? ?? '').trim();
      if (text.isEmpty) return null;
      return ArticlePayload(
        title: (decoded['title'] as String? ?? '').trim(),
        byline: (decoded['byline'] as String? ?? '').trim(),
        text: text,
        url: target?.url ?? '',
      );
    } catch (_) {
      return null;
    }
  }

  Future<ReadingItem?> saveCurrentToReading({BrowserTab? tab}) async {
    final article = await extractArticle(tab: tab);
    if (article == null) return null;
    final existing = reading.where((item) => item.url == article.url).toList();
    if (existing.isNotEmpty) {
      existing.first
        ..title = article.title.isEmpty ? existing.first.title : article.title
        ..byline = article.byline
        ..text = article.text;
      notifyListeners();
      await _store.saveReading(reading);
      return existing.first;
    }
    final fallback = (tab ?? activeTab)?.displayTitle ?? article.url;
    final item = ReadingItem(
      id: 'read-${DateTime.now().microsecondsSinceEpoch}',
      url: article.url,
      title: article.title.isEmpty ? fallback : article.title,
      byline: article.byline,
      text: article.text,
      savedAt: DateTime.now(),
    );
    reading.insert(0, item);
    notifyListeners();
    await _store.saveReading(reading);
    return item;
  }

  Future<void> markReadingRead(ReadingItem item, {bool read = true}) async {
    item.read = read;
    notifyListeners();
    await _store.saveReading(reading);
  }

  Future<void> removeReading(ReadingItem item) async {
    reading.remove(item);
    notifyListeners();
    await _store.saveReading(reading);
  }

  Future<LinkCollection> createCollection(String name) async {
    final collection = LinkCollection(
      id: 'col-${DateTime.now().microsecondsSinceEpoch}',
      name: name.trim().isEmpty ? 'Коллекция' : name.trim(),
      createdAt: DateTime.now(),
    );
    collections.insert(0, collection);
    notifyListeners();
    await _store.saveCollections(collections);
    return collection;
  }

  Future<void> renameCollection(LinkCollection collection, String name) async {
    if (name.trim().isEmpty) return;
    collection.name = name.trim();
    notifyListeners();
    await _store.saveCollections(collections);
  }

  Future<void> deleteCollection(LinkCollection collection) async {
    collections.remove(collection);
    notifyListeners();
    await _store.saveCollections(collections);
  }

  Future<bool> addCurrentPageToCollection(
    LinkCollection collection, {
    BrowserTab? tab,
  }) async {
    final target = tab ?? activeTab;
    if (target == null || target.url.isEmpty) return false;
    if (collection.links.any((link) => link.url == target.url)) return false;
    collection.links
        .add(CollectionLink(url: target.url, title: target.displayTitle));
    notifyListeners();
    await _store.saveCollections(collections);
    return true;
  }

  Future<void> removeCollectionLink(
    LinkCollection collection,
    CollectionLink link,
  ) async {
    collection.links.remove(link);
    notifyListeners();
    await _store.saveCollections(collections);
  }

  // ------------------------------------------------------------- расширения

  /// Ставит расширение по ссылке или ID из Chrome Web Store.
  Future<String> installExtensionFromStore(String input) async {
    final folder = await ExtensionsService.installFromStore(input);
    final extension = await ExtensionsService.addFromFolder(folder);
    // WebView2 присваивает расширению свой ID, поэтому папку с распакованным
    // архивом переименовываем под него — иначе не найти иконку и закрепление.
    await ExtensionsService.adoptFolder(folder, extension.id);
    await refreshExtensions();
    return extension.name;
  }

  /// Возвращает ID расширения, если загрузка — это .crx из Chrome Web Store.
  String? crxExtensionId(
    String url, {
    String? suggestedFilename,
    String? mimeType,
  }) {
    final name = (suggestedFilename ?? '').toLowerCase();
    final mime = (mimeType ?? '').toLowerCase();
    final looksLikeCrx = url.contains('clients2.google.com/service/update2/crx') ||
        url.toLowerCase().endsWith('.crx') ||
        name.endsWith('.crx') ||
        mime.contains('chrome-extension');
    if (!looksLikeCrx) return null;
    // Сначала ищем ID в адресе (там он бывает в encoded-виде), затем
    // в имени файла: магазин называет файл «<id>.crx».
    for (final source in [Uri.decodeFull(url), suggestedFilename ?? '']) {
      final match = RegExp(r'[a-p]{32}').firstMatch(source);
      if (match != null) return match.group(0);
    }
    return null;
  }

  /// Установка расширения, начатая как загрузка .crx (магазин отдаёт файл).
  Future<void> startExtensionInstall(String id) async {
    try {
      final name = await installExtensionFromStore(id);
      _say('Расширение установлено: $name');
    } catch (error) {
      _say('Не удалось установить расширение: $error');
    }
  }

  /// Магазин не умеет ставить расширения вне Chrome, поэтому на странице
  /// расширения рисуем свою кнопку «Установить».
  Future<void> installStoreHelper(
    InAppWebViewController webController,
    String id,
  ) async {
    final script = _storeHelperScript.replaceAll('__EXT_ID__', id);
    try {
      await webController.evaluateJavascript(source: script);
    } catch (_) {
      // страница могла не догрузиться — кнопку просто не покажем
    }
  }

  static const String _storeHelperScript = r'''
(function(){
  var id = "__EXT_ID__";
  if (window.__shubkaStoreHelper === id) return;
  window.__shubkaStoreHelper = id;
  function build(){
    if (!document.body || document.getElementById('__shubka_install')) return;
    var box = document.createElement('div');
    box.id = '__shubka_install';
    box.style.cssText = 'position:fixed;right:16px;bottom:16px;z-index:2147483647;display:none;align-items:center;gap:10px;padding:10px 12px;border-radius:14px;background:rgba(24,20,44,0.94);box-shadow:0 10px 30px rgba(0,0,0,0.45);font:13px/1.3 "Segoe UI",Arial,sans-serif;color:#fff';
    var label = document.createElement('span');
    label.textContent = 'Установить в Shubka';
    var btn = document.createElement('button');
    btn.textContent = 'Установить';
    btn.style.cssText = 'cursor:pointer;border:0;border-radius:10px;padding:7px 14px;background:linear-gradient(135deg,#8b5cf6,#d946ef);color:#fff;font:600 13px "Segoe UI",Arial,sans-serif';
    var status = document.createElement('span');
    status.style.color = '#c4b5fd';
    btn.addEventListener('click', function(){
      btn.disabled = true;
      status.textContent = 'устанавливаем…';
      window.flutter_inappwebview.callHandler('shubkaInstallExtension', id).then(function(result){
        if (result === 'ok') {
          status.textContent = 'готово';
          setTimeout(function(){ box.remove(); }, 1500);
        } else {
          status.textContent = 'ошибка';
          btn.disabled = false;
        }
      }).catch(function(){
        status.textContent = 'ошибка';
        btn.disabled = false;
      });
    });
    box.appendChild(label);
    box.appendChild(btn);
    box.appendChild(status);
    document.body.appendChild(box);

    // Панель показывается только при наведении на ссылку или кнопку,
    // чтобы не мешать и не висеть в углу постоянно.
    var shown = false;
    function update(){
      var hit = false;
      try {
        var el = document.elementFromPoint(lastX, lastY);
        hit = !!(el && el.closest && el.closest('a[href], button, [role="button"]'));
      } catch (_) {}
      if (hit !== shown) {
        shown = hit;
        box.style.display = hit ? 'flex' : 'none';
      }
    }
    var lastX = -1;
    var lastY = -1;
    document.addEventListener('mousemove', function(e){
      lastX = e.clientX;
      lastY = e.clientY;
      update();
    }, true);
    document.addEventListener('mouseleave', function(){
      if (shown) { shown = false; box.style.display = 'none'; }
    }, true);
  }
  build();
  var tries = 0;
  var timer = setInterval(function(){
    build();
    if (document.getElementById('__shubka_install') || ++tries > 40) clearInterval(timer);
  }, 250);
})();
''';

  /// Прячет рекламные блоки на странице и возвращает их количество.
  Future<int> applyAdBlock(BrowserTab tab) async {
    if (!settings.adBlockEnabled) return 0;
    final web = tab.webController;
    if (web == null) return 0;
    try {
      final raw = await web.evaluateJavascript(source: adBlockScript);
      final count = int.tryParse(raw?.toString() ?? '') ?? 0;
      if (count > 0) {
        tab.adBlocked += count;
        notifyListeners();
      }
      return count;
    } catch (_) {
      return 0;
    }
  }

  Future<void> updateSettings(BrowserSettings value) async {
    settings = value;
    notifyListeners();
    await _store.saveSettings(settings);
  }

  /// Пометить, что первичная настройка (онбординг) завершена.
  Future<void> markOnboarded() => _store.setOnboarded();

  Future<void> clearBrowsingData({
    bool cookies = true,
    bool cache = true,
    bool history = false,
    bool downloads = false,
  }) async {
    if (cookies) {
      try {
        await CookieManager.instance().deleteAllCookies();
      } catch (_) {}
    }
    if (cache) {
      try {
        await InAppWebViewController.clearAllCache(includeDiskFiles: true);
      } catch (_) {}
    }
    if (history) await clearHistory();
    if (downloads) await clearDownloads();
    notifyListeners();
  }

  String _userAgentFor(BrowserSettings value) {
    switch (value.userAgentMode) {
      case UserAgentMode.custom:
        final custom = value.customUserAgent.trim();
        if (custom.isNotEmpty) return custom;
        return Platform.isAndroid ? kMobileUserAgent : kDesktopUserAgent;
      case UserAgentMode.desktop:
        return kDesktopUserAgent;
      case UserAgentMode.mobile:
        return kMobileUserAgent;
      case UserAgentMode.automatic:
        return Platform.isAndroid ? kMobileUserAgent : kDesktopUserAgent;
    }
  }

  InAppWebViewSettings webViewSettings() {
    final isDesktop = Platform.isWindows || Platform.isLinux || Platform.isMacOS;
    return InAppWebViewSettings(
      javaScriptEnabled: settings.javaScriptEnabled,
      javaScriptCanOpenWindowsAutomatically: true,
      supportMultipleWindows: true,
      domStorageEnabled: true,
      databaseEnabled: true,
      cacheEnabled: true,
      useShouldOverrideUrlLoading: true,
      useOnDownloadStart: true,
      mediaPlaybackRequiresUserGesture: !settings.autoplayAllowed,
      allowsInlineMediaPlayback: true,
      blockNetworkImage: !settings.imagesEnabled,
      thirdPartyCookiesEnabled: settings.thirdPartyCookies,
      safeBrowsingEnabled: settings.safeBrowsing && !isDesktop,
      transparentBackground: false,
      allowFileAccess: true,
      allowContentAccess: true,
      userAgent: _userAgentFor(settings),
      textZoom: (settings.textZoom * 100).round(),
      supportZoom: settings.zoomControls,
      builtInZoomControls: settings.zoomControls,
      displayZoomControls: false,
      isInspectable: settings.developerMode || kDebugMode,
      verticalScrollBarEnabled: false,
      horizontalScrollBarEnabled: false,
    );
  }

  void _persistSession() {
    if (!settings.restoreTabs) return;
    final urls = tabs
        .where((tab) => tab.url.isNotEmpty && !tab.isPrivate)
        .map((tab) => tab.url)
        .take(12)
        .toList();
    unawaited(_store.saveSessionTabs(urls));
  }

  Future<void> persistSession() async => _persistSession();

  @override
  void dispose() {
    _persistSession();
    if (settings.clearCacheOnExit || settings.clearCookiesOnExit) {
      unawaited(_cleanupOnExit());
    }
    super.dispose();
  }

  Future<void> _cleanupOnExit() async {
    try {
      if (settings.clearCookiesOnExit) {
        await CookieManager.instance().deleteAllCookies();
      }
      if (settings.clearCacheOnExit) {
        await InAppWebViewController.clearAllCache(includeDiskFiles: true);
      }
    } catch (_) {}
  }
}

/// Открывает скачанный файл системным приложением.
/// Для файлов .apk на Android открывается системный установщик пакетов.
Future<void> openDownloadedFile(String path) async {
  final isApk = path.toLowerCase().endsWith('.apk');
  await OpenFilex.open(
    path,
    type: isApk ? 'application/vnd.android.package-archive' : null,
  );
}
