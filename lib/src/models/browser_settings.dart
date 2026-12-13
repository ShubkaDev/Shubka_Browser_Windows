import 'package:flutter/material.dart';

enum SearchEngine {
  yandex('Яндекс', 'https://yandex.ru/search/?text=%s', 'https://ya.ru'),
  google('Google', 'https://www.google.com/search?q=%s', 'https://www.google.com'),
  bing('Bing', 'https://www.bing.com/search?q=%s', 'https://www.bing.com'),
  duckduckgo('DuckDuckGo', 'https://duckduckgo.com/?q=%s', 'https://duckduckgo.com'),
  mailru('Mail.ru', 'https://go.mail.ru/search?q=%s', 'https://go.mail.ru');

  const SearchEngine(this.label, this.queryTemplate, this.homeUrl);

  final String label;
  final String queryTemplate;
  final String homeUrl;

  String searchUrl(String query) =>
      queryTemplate.replaceFirst('%s', Uri.encodeQueryComponent(query));

  static SearchEngine byName(String? name) {
    return SearchEngine.values.firstWhere(
      (engine) => engine.name == name,
      orElse: () => SearchEngine.yandex,
    );
  }
}

/// Акцентный цвет интерфейса.
enum AccentColor {
  violet('Фиолетовый', Color(0xFF6C4CF1)),
  azure('Лазурный', Color(0xFF2F7DF6)),
  magenta('Маджента', Color(0xFFE439B3)),
  emerald('Изумрудный', Color(0xFF16A085)),
  amber('Янтарный', Color(0xFFE39A2B)),
  graphite('Графит', Color(0xFF6B7280));

  const AccentColor(this.label, this.seed);

  final String label;
  final Color seed;

  static AccentColor byName(String? name) => AccentColor.values.firstWhere(
        (value) => value.name == name,
        orElse: () => AccentColor.violet,
      );
}

/// Вариант фона приложения.
enum BackgroundStyle {
  aurora('Аврора', 'Фирменный градиент'),
  midnight('Полночь', 'Тёмно-синий градиент'),
  sunset('Закат', 'Тёплый градиент'),
  mono('Монохром', 'Спокойный тёмный'),
  plain('Без градиента', 'Однотонный фон');

  const BackgroundStyle(this.label, this.description);

  final String label;
  final String description;

  static BackgroundStyle byName(String? name) =>
      BackgroundStyle.values.firstWhere(
        (value) => value.name == name,
        orElse: () => BackgroundStyle.aurora,
      );
}

/// Режим User-Agent.
enum UserAgentMode {
  automatic('Автоматически', 'Как у устройства'),
  desktop('Компьютер', 'Полные версии сайтов'),
  mobile('Мобильный', 'Мобильные версии сайтов'),
  custom('Свой', 'Собственная строка');

  const UserAgentMode(this.label, this.description);

  final String label;
  final String description;

  static UserAgentMode byName(String? name) =>
      UserAgentMode.values.firstWhere(
        (value) => value.name == name,
        orElse: () => UserAgentMode.automatic,
      );
}

@immutable
class BrowserSettings {
  const BrowserSettings({
    // Оформление
    this.themeMode = ThemeMode.system,
    this.accent = AccentColor.violet,
    this.backgroundStyle = BackgroundStyle.aurora,
    this.glassOpacity = 0.28,
    this.compactDensity = false,
    this.textScale = 1.0,
    // Поиск и домашняя страница
    this.searchEngine = SearchEngine.yandex,
    this.homePage = '',
    // Сайты
    this.javaScriptEnabled = true,
    this.imagesEnabled = true,
    this.autoplayAllowed = false,
    this.safeBrowsing = true,
    this.thirdPartyCookies = true,
    this.userAgentMode = UserAgentMode.automatic,
    this.customUserAgent = '',
    this.textZoom = 1.0,
    this.zoomControls = true,
    this.adBlockEnabled = true,
    // Вкладки и поведение
    this.openLinksInNewTab = true,
    this.restoreTabs = true,
    this.confirmBeforeExit = false,
    this.showTabStrip = true,
    this.showBottomBar = true,
    this.hapticFeedback = true,
    this.animationsEnabled = true,
    // История и приватность
    this.saveHistory = true,
    this.clearCacheOnExit = false,
    this.clearCookiesOnExit = false,
    // Стартовая страница
    this.startPageShortcuts = true,
    this.startPageRecent = true,
    this.startPageBookmarks = true,
    // Загрузки
    this.autoOpenDownloads = false,
    // Дополнительно
    this.developerMode = false,
    // Пароли
    this.vaultAutoLockMinutes = 5,
    this.vaultClipboardClearSeconds = 30,
    this.vaultGeneratorLength = 18,
  });

  final ThemeMode themeMode;
  final AccentColor accent;
  final BackgroundStyle backgroundStyle;
  final double glassOpacity;
  final bool compactDensity;
  final double textScale;

  final SearchEngine searchEngine;
  final String homePage;

  final bool javaScriptEnabled;
  final bool imagesEnabled;
  final bool autoplayAllowed;
  final bool safeBrowsing;
  final bool thirdPartyCookies;
  final UserAgentMode userAgentMode;
  final String customUserAgent;
  final double textZoom;
  final bool zoomControls;
  final bool adBlockEnabled;

  final bool openLinksInNewTab;
  final bool restoreTabs;
  final bool confirmBeforeExit;
  final bool showTabStrip;
  final bool showBottomBar;
  final bool hapticFeedback;
  final bool animationsEnabled;

  final bool saveHistory;
  final bool clearCacheOnExit;
  final bool clearCookiesOnExit;

  final bool startPageShortcuts;
  final bool startPageRecent;
  final bool startPageBookmarks;

  final bool autoOpenDownloads;
  final bool developerMode;

  final int vaultAutoLockMinutes;
  final int vaultClipboardClearSeconds;
  final int vaultGeneratorLength;

  BrowserSettings copyWith({
    ThemeMode? themeMode,
    AccentColor? accent,
    BackgroundStyle? backgroundStyle,
    double? glassOpacity,
    bool? compactDensity,
    double? textScale,
    SearchEngine? searchEngine,
    String? homePage,
    bool? javaScriptEnabled,
    bool? imagesEnabled,
    bool? autoplayAllowed,
    bool? safeBrowsing,
    bool? thirdPartyCookies,
    UserAgentMode? userAgentMode,
    String? customUserAgent,
    double? textZoom,
    bool? zoomControls,
    bool? adBlockEnabled,
    bool? openLinksInNewTab,
    bool? restoreTabs,
    bool? confirmBeforeExit,
    bool? showTabStrip,
    bool? showBottomBar,
    bool? hapticFeedback,
    bool? animationsEnabled,
    bool? saveHistory,
    bool? clearCacheOnExit,
    bool? clearCookiesOnExit,
    bool? startPageShortcuts,
    bool? startPageRecent,
    bool? startPageBookmarks,
    bool? autoOpenDownloads,
    bool? developerMode,
    int? vaultAutoLockMinutes,
    int? vaultClipboardClearSeconds,
    int? vaultGeneratorLength,
  }) {
    return BrowserSettings(
      themeMode: themeMode ?? this.themeMode,
      accent: accent ?? this.accent,
      backgroundStyle: backgroundStyle ?? this.backgroundStyle,
      glassOpacity: glassOpacity ?? this.glassOpacity,
      compactDensity: compactDensity ?? this.compactDensity,
      textScale: textScale ?? this.textScale,
      searchEngine: searchEngine ?? this.searchEngine,
      homePage: homePage ?? this.homePage,
      javaScriptEnabled: javaScriptEnabled ?? this.javaScriptEnabled,
      imagesEnabled: imagesEnabled ?? this.imagesEnabled,
      autoplayAllowed: autoplayAllowed ?? this.autoplayAllowed,
      safeBrowsing: safeBrowsing ?? this.safeBrowsing,
      thirdPartyCookies: thirdPartyCookies ?? this.thirdPartyCookies,
      userAgentMode: userAgentMode ?? this.userAgentMode,
      customUserAgent: customUserAgent ?? this.customUserAgent,
      textZoom: textZoom ?? this.textZoom,
      zoomControls: zoomControls ?? this.zoomControls,
      adBlockEnabled: adBlockEnabled ?? this.adBlockEnabled,
      openLinksInNewTab: openLinksInNewTab ?? this.openLinksInNewTab,
      restoreTabs: restoreTabs ?? this.restoreTabs,
      confirmBeforeExit: confirmBeforeExit ?? this.confirmBeforeExit,
      showTabStrip: showTabStrip ?? this.showTabStrip,
      showBottomBar: showBottomBar ?? this.showBottomBar,
      hapticFeedback: hapticFeedback ?? this.hapticFeedback,
      animationsEnabled: animationsEnabled ?? this.animationsEnabled,
      saveHistory: saveHistory ?? this.saveHistory,
      clearCacheOnExit: clearCacheOnExit ?? this.clearCacheOnExit,
      clearCookiesOnExit: clearCookiesOnExit ?? this.clearCookiesOnExit,
      startPageShortcuts: startPageShortcuts ?? this.startPageShortcuts,
      startPageRecent: startPageRecent ?? this.startPageRecent,
      startPageBookmarks: startPageBookmarks ?? this.startPageBookmarks,
      autoOpenDownloads: autoOpenDownloads ?? this.autoOpenDownloads,
      developerMode: developerMode ?? this.developerMode,
      vaultAutoLockMinutes: vaultAutoLockMinutes ?? this.vaultAutoLockMinutes,
      vaultClipboardClearSeconds:
          vaultClipboardClearSeconds ?? this.vaultClipboardClearSeconds,
      vaultGeneratorLength: vaultGeneratorLength ?? this.vaultGeneratorLength,
    );
  }

  Map<String, dynamic> toJson() => {
        'themeMode': themeMode.name,
        'accent': accent.name,
        'backgroundStyle': backgroundStyle.name,
        'glassOpacity': glassOpacity,
        'compactDensity': compactDensity,
        'textScale': textScale,
        'searchEngine': searchEngine.name,
        'homePage': homePage,
        'js': javaScriptEnabled,
        'images': imagesEnabled,
        'autoplay': autoplayAllowed,
        'safeBrowsing': safeBrowsing,
        'thirdPartyCookies': thirdPartyCookies,
        'userAgentMode': userAgentMode.name,
        'customUserAgent': customUserAgent,
        'textZoom': textZoom,
        'zoomControls': zoomControls,
        'adBlock': adBlockEnabled,
        'openLinksInNewTab': openLinksInNewTab,
        'restoreTabs': restoreTabs,
        'confirmBeforeExit': confirmBeforeExit,
        'showTabStrip': showTabStrip,
        'showBottomBar': showBottomBar,
        'haptic': hapticFeedback,
        'animations': animationsEnabled,
        'saveHistory': saveHistory,
        'clearCacheOnExit': clearCacheOnExit,
        'clearCookiesOnExit': clearCookiesOnExit,
        'startShortcuts': startPageShortcuts,
        'startRecent': startPageRecent,
        'startBookmarks': startPageBookmarks,
        'autoOpenDownloads': autoOpenDownloads,
        'developerMode': developerMode,
        'vaultAutoLock': vaultAutoLockMinutes,
        'vaultClipboard': vaultClipboardClearSeconds,
        'vaultLength': vaultGeneratorLength,
      };

  factory BrowserSettings.fromJson(Map<String, dynamic> json) {
    double asDouble(Object? value, double fallback) {
      if (value is num) return value.toDouble();
      if (value is String) return double.tryParse(value) ?? fallback;
      return fallback;
    }

    return BrowserSettings(
      themeMode: ThemeMode.values.firstWhere(
        (mode) => mode.name == json['themeMode'],
        orElse: () => ThemeMode.system,
      ),
      accent: AccentColor.byName(json['accent'] as String?),
      backgroundStyle: BackgroundStyle.byName(json['backgroundStyle'] as String?),
      glassOpacity: asDouble(json['glassOpacity'], 0.28).clamp(0.1, 0.6),
      compactDensity: json['compactDensity'] as bool? ?? false,
      textScale: asDouble(json['textScale'], 1.0).clamp(0.85, 1.3),
      searchEngine: SearchEngine.byName(json['searchEngine'] as String?),
      homePage: json['homePage'] as String? ?? '',
      javaScriptEnabled: json['js'] as bool? ?? true,
      imagesEnabled: json['images'] as bool? ?? true,
      autoplayAllowed: json['autoplay'] as bool? ?? false,
      safeBrowsing: json['safeBrowsing'] as bool? ?? true,
      thirdPartyCookies: json['thirdPartyCookies'] as bool? ?? true,
      userAgentMode: UserAgentMode.byName(json['userAgentMode'] as String?),
      customUserAgent: json['customUserAgent'] as String? ?? '',
      textZoom: asDouble(json['textZoom'], 1.0).clamp(0.8, 2.0),
      zoomControls: json['zoomControls'] as bool? ?? true,
      adBlockEnabled: json['adBlock'] as bool? ?? true,
      openLinksInNewTab: json['openLinksInNewTab'] as bool? ?? true,
      restoreTabs: json['restoreTabs'] as bool? ?? true,
      confirmBeforeExit: json['confirmBeforeExit'] as bool? ?? false,
      showTabStrip: json['showTabStrip'] as bool? ?? true,
      showBottomBar: json['showBottomBar'] as bool? ?? true,
      hapticFeedback: json['haptic'] as bool? ?? true,
      animationsEnabled: json['animations'] as bool? ?? true,
      saveHistory: json['saveHistory'] as bool? ?? true,
      clearCacheOnExit: json['clearCacheOnExit'] as bool? ?? false,
      clearCookiesOnExit: json['clearCookiesOnExit'] as bool? ?? false,
      startPageShortcuts: json['startShortcuts'] as bool? ?? true,
      startPageRecent: json['startRecent'] as bool? ?? true,
      startPageBookmarks: json['startBookmarks'] as bool? ?? true,
      autoOpenDownloads: json['autoOpenDownloads'] as bool? ?? false,
      developerMode: json['developerMode'] as bool? ?? false,
      vaultAutoLockMinutes: (json['vaultAutoLock'] as num?)?.toInt() ?? 5,
      vaultClipboardClearSeconds:
          (json['vaultClipboard'] as num?)?.toInt() ?? 30,
      vaultGeneratorLength: (json['vaultLength'] as num?)?.toInt() ?? 18,
    );
  }
}
