import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';

import '../design.dart';
import '../models/browser_tab.dart';
import '../models/internal_page.dart';
import '../models/url_utils.dart';
import '../models/vault_entry.dart';
import '../state/browser_controller.dart';
import '../state/vault_controller.dart';
import '../services/system_actions.dart';
import '../services/extensions_service.dart';
import '../services/window_controls.dart';
import 'navigation.dart';
import 'pages/bookmarks_page.dart';
import 'pages/downloads_page.dart';
import 'pages/extensions_page.dart';
import 'pages/history_page.dart';
import 'pages/library_page.dart';
import 'pages/settings_page.dart';
import 'pages/vault_page.dart';
import 'tabs_overview.dart';
import 'widgets/address_bar.dart';
import 'widgets/download_ticker.dart';
import 'widgets/extension_icon.dart';
import 'widgets/glass_panel.dart';
import 'widgets/side_rail.dart';
import 'widgets/tab_strip.dart';
import 'widgets/web_view_tab.dart';
import 'widgets/window_controls_bar.dart';

class BrowserPage extends StatefulWidget {
  const BrowserPage({
    super.key,
    required this.controller,
    required this.vault,
  });

  final BrowserController controller;
  final VaultController vault;

  @override
  State<BrowserPage> createState() => _BrowserPageState();
}

class _BrowserPageState extends State<BrowserPage> with WidgetsBindingObserver {
  /// Расширение, чьё всплывающее окно сейчас открыто под иконкой.
  BrowserExtension? _extensionPopup;
  final GlobalKey<AddressBarState> _addressKey = GlobalKey<AddressBarState>();

  BrowserController get controller => widget.controller;
  bool get isDesktop =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      controller.persistSession();
    }
  }

  void _cycleTab() {
    if (controller.tabs.length < 2) return;
    controller.selectTab((controller.activeIndex + 1) % controller.tabs.length);
  }

  /// Esc сначала выходит из полноэкранного видео, иначе останавливает загрузку.
  void _handleEscape() {
    if (_extensionPopup != null) {
      setState(() => _extensionPopup = null);
      return;
    }
    final tab = controller.activeTab;
    if (tab != null && tab.contentFullscreen) {
      controller.exitContentFullscreen();
      return;
    }
    controller.stopLoading();
  }

  Future<void> _handleBack() async {
    final tab = controller.activeTab;
    final webController = tab?.webController;
    if (webController != null && await webController.canGoBack()) {
      await webController.goBack();
      return;
    }
    if (controller.tabs.length > 1) {
      controller.closeActiveTab();
      return;
    }
    if (controller.settings.confirmBeforeExit) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Закрыть браузер?'),
          content: const Text('Вкладки будут восстановлены при следующем запуске.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Закрыть'),
            ),
          ],
        ),
      );
      if (leave != true) return;
    }
    if (Platform.isAndroid) {
      await SystemNavigator.pop();
    }
  }

  Future<void> _openExternally() async {
    final url = controller.activeTab?.url ?? '';
    if (url.isEmpty) return;
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      if (!mounted) return;
      _toast('Не удалось открыть системный браузер');
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showFindSheet() async {
    final tab = controller.activeTab;
    if (tab?.webController == null) {
      _toast('Сначала откройте страницу');
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _FindInPageSheet(controller: controller),
    );
  }

  Future<void> _showMainMenu() async {
    final tab = controller.activeTab;
    final hasUrl = tab != null && tab.url.isNotEmpty;
    final opacity = (controller.settings.glassOpacity + 0.35).clamp(0.4, 0.9);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        void close() => Navigator.of(sheetContext).pop();
        return Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
          child: GlassPanel(
            opacity: opacity,
            radius: ShubkaDesign.rXl,
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 42,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: ShubkaDesign.onGlass(Theme.of(context).brightness, alpha: 0.25),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.add_rounded),
                      title: const Text('Новая вкладка'),
                      trailing: isDesktop
                          ? Text('Ctrl+T', style: TextStyle(fontSize: 11, color: ShubkaDesign.onGlass(Theme.of(context).brightness, alpha: 0.5)))
                          : null,
                      onTap: () {
                        close();
                        controller.newTab();
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.visibility_off_rounded),
                      title: const Text('Приватная вкладка'),
                      onTap: () {
                        close();
                        controller.newTab(isPrivate: true);
                      },
                    ),
                    if (hasUrl) ...[
                      ListTile(
                        leading: Icon(tab.isLoading
                            ? Icons.close_rounded
                            : Icons.refresh_rounded),
                        title: Text(tab.isLoading ? 'Остановить' : 'Обновить'),
                        onTap: () {
                          close();
                          tab.isLoading ? controller.stopLoading() : controller.reload();
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.content_copy_rounded),
                        title: const Text('Копировать ссылку'),
                        onTap: () {
                          copyToClipboard(context, tab.url, 'Ссылка скопирована');
                          close();
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.search_rounded),
                        title: const Text('Найти на странице'),
                        onTap: () {
                          close();
                          _showFindSheet();
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.zoom_in_rounded),
                        title: const Text('Масштаб страницы'),
                        subtitle: Text(
                          '${((tab.zoom) * 100).round()}%',
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Уменьшить',
                              visualDensity: VisualDensity.compact,
                              onPressed: () => controller.zoomOut(),
                              icon: const Icon(Icons.remove_rounded, size: 19),
                            ),
                            IconButton(
                              tooltip: 'Увеличить',
                              visualDensity: VisualDensity.compact,
                              onPressed: () => controller.zoomIn(),
                              icon: const Icon(Icons.add_rounded, size: 19),
                            ),
                          ],
                        ),
                        onTap: () => controller.resetZoom(),
                      ),
                      ListTile(
                        leading: const Icon(Icons.translate_rounded),
                        title: const Text('Перевести страницу'),
                        onTap: () {
                          close();
                          controller.translateActivePage();
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.photo_camera_rounded),
                        title: const Text('Скриншот страницы'),
                        onTap: () async {
                          close();
                          final file = await controller.takePageScreenshot();
                          if (context.mounted) {
                            _toast(
                              file == null
                                  ? 'Не удалось сделать скриншот'
                                  : 'Скриншот сохранён: ${file.path}',
                            );
                          }
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.open_in_browser_rounded),
                        title: const Text('Открыть в системе'),
                        onTap: () {
                          close();
                          _openExternally();
                        },
                      ),
                    ],
                    Divider(color: ShubkaDesign.onGlass(Theme.of(context).brightness, alpha: 0.08)),
                    ListTile(
                      leading: const Icon(Icons.key_rounded),
                      title: const Text('Пароли'),
                      subtitle: const Text('Зашифрованное хранилище'),
                      onTap: () {
                        close();
                        openVault(context, controller, widget.vault);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.star_outline_rounded),
                      title: const Text('Закладки'),
                      onTap: () {
                        close();
                        openBookmarks(context, controller);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.history_rounded),
                      title: const Text('История'),
                      onTap: () {
                        close();
                        openHistory(context, controller);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.download_rounded),
                      title: const Text('Загрузки'),
                      onTap: () {
                        close();
                        openDownloads(context, controller);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.local_library_rounded),
                      title: const Text('Библиотека'),
                      subtitle: Text(
                        '${controller.reading.length} статьи · '
                        '${controller.collections.length} коллекции · '
                        '${controller.notes.length} заметки',
                        style: const TextStyle(fontSize: 12),
                      ),
                      onTap: () {
                        close();
                        openLibrary(context, controller);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.extension_rounded),
                      title: const Text('Расширения'),
                      subtitle: const Text('Установка из Chrome Web Store'),
                      onTap: () {
                        close();
                        openExtensions(context, controller);
                      },
                    ),
                    if ((controller.activeTab?.url.isNotEmpty ?? false))
                      ListTile(
                        leading: const Icon(Icons.auto_stories_rounded),
                        title: const Text('Сохранить в чтение'),
                        onTap: () async {
                          close();
                          final item = await controller.saveCurrentToReading();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  item == null
                                      ? 'Не удалось извлечь текст со страницы'
                                      : 'Статья сохранена — откройте «Библиотеку»',
                                ),
                              ),
                            );
                          }
                        },
                      ),
                    ListTile(
                      leading: Icon(
                        controller.settings.adBlockEnabled
                            ? Icons.shield_rounded
                            : Icons.shield_outlined,
                      ),
                      title: Text(
                        controller.settings.adBlockEnabled
                            ? 'Блокировщик рекламы включён'
                            : 'Блокировщик рекламы выключен',
                      ),
                      subtitle: Text(
                        'Скрыто блоков на странице: ${controller.activeTab?.adBlocked ?? 0}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      onTap: () async {
                        await controller.updateSettings(
                          controller.settings.copyWith(
                            adBlockEnabled: !controller.settings.adBlockEnabled,
                          ),
                        );
                        await controller.reload();
                        close();
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.settings_rounded),
                      title: const Text('Настройки'),
                      onTap: () {
                        close();
                        openSettings(context, controller, widget.vault);
                      },
                    ),
                    if (controller.tabs.length > 1)
                      ListTile(
                        leading: const Icon(Icons.tab_unselected_rounded),
                        title: const Text('Закрыть вкладку'),
                        onTap: () {
                          close();
                          controller.closeActiveTab();
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return isDesktop ? _buildDesktopLayout(context) : _buildMobileLayout(context);
  }

  Widget _buildMobileLayout(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final tab = controller.activeTab;
        final settings = controller.settings;
        final duration = settings.animationsEnabled
            ? const Duration(milliseconds: 180)
            : Duration.zero;

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) {
            if (didPop) return;
            _handleBack();
          },
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.keyT, control: true):
                    () => controller.newTab(),
                const SingleActivator(
                  LogicalKeyboardKey.keyT,
                  control: true,
                  shift: true,
                ): () => controller.newTab(isPrivate: true),
                const SingleActivator(LogicalKeyboardKey.keyW, control: true):
                    controller.closeActiveTab,
                const SingleActivator(LogicalKeyboardKey.keyL, control: true):
                    () => _addressKey.currentState?.focusAddress(),
                const SingleActivator(LogicalKeyboardKey.keyR, control: true):
                    controller.reload,
                const SingleActivator(LogicalKeyboardKey.f5): controller.reload,
                const SingleActivator(LogicalKeyboardKey.keyD, control: true):
                    controller.toggleBookmark,
                const SingleActivator(LogicalKeyboardKey.keyH, control: true):
                    () => openHistory(context, controller),
                const SingleActivator(LogicalKeyboardKey.keyJ, control: true):
                    () => openDownloads(context, controller),
                const SingleActivator(LogicalKeyboardKey.tab, control: true):
                    _cycleTab,
                const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true):
                    controller.goBack,
                const SingleActivator(LogicalKeyboardKey.arrowRight, alt: true):
                    controller.goForward,
                const SingleActivator(LogicalKeyboardKey.escape): _handleEscape,
              },
              child: Focus(
                autofocus: true,
                child: SafeArea(
                  bottom: !isDesktop,
                  child: Column(
                    children: [
                      // Верхняя панель (на десктопе — ограничена по центру)
                      Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: isDesktop ? 1200 : 720),
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              isDesktop ? 10 : 8,
                              8,
                              isDesktop ? 10 : 8,
                              4,
                            ),
                            child: GlassPanel(
                              opacity: settings.glassOpacity,
                              radius: ShubkaDesign.rLg,
                              padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                              child: GestureDetector(
                                behavior: HitTestBehavior.translucent,
                                onPanStart: isDesktop
                                    ? (_) => WindowControls.startDrag()
                                    : null,
                                child: Column(
                                children: [
                              if (isDesktop && settings.showTabStrip)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: TabStrip(controller: controller),
                                ),
                              Row(
                                children: [
                                  if (isDesktop) ...[
                                    _NavButton(
                                      icon: Icons.arrow_back_rounded,
                                      tooltip: 'Назад (Alt+←)',
                                      onPressed: (tab?.canGoBack ?? false)
                                          ? controller.goBack
                                          : null,
                                    ),
                                    _NavButton(
                                      icon: Icons.arrow_forward_rounded,
                                      tooltip: 'Вперёд (Alt+→)',
                                      onPressed: (tab?.canGoForward ?? false)
                                          ? controller.goForward
                                          : null,
                                    ),
                                    _NavButton(
                                      icon: tab?.isLoading ?? false
                                          ? Icons.close_rounded
                                          : Icons.refresh_rounded,
                                      tooltip: (tab?.isLoading ?? false)
                                          ? 'Остановить'
                                          : 'Обновить',
                                      onPressed: (tab?.isLoading ?? false)
                                          ? controller.stopLoading
                                          : controller.reload,
                                    ),
                                    _NavButton(
                                      icon: Icons.home_rounded,
                                      tooltip: 'Домой (новая вкладка)',
                                      onPressed: controller.goHomeInNewTab,
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  if (isDesktop || !(tab?.showStartPage ?? true))
                                    Expanded(
                                      child: AddressBar(
                                        key: _addressKey,
                                        controller: controller,
                                      ),
                                    ),
                                  const SizedBox(width: 4),
                                  if (isDesktop || !(tab?.showStartPage ?? true))
                                  IconButton(
                                    tooltip: 'Пароли',
                                    onPressed: () =>
                                        openVault(context, controller, widget.vault),
                                    icon: Badge(
                                      isLabelVisible: !widget.vault.unlocked,
                                      backgroundColor: Theme.of(context).colorScheme.primary,
                                      child: const Icon(Icons.key_rounded, size: 21),
                                    ),
                                  ),
                                  if (isDesktop || !(tab?.showStartPage ?? true))
                                  IconButton(
                                    tooltip: 'Меню',
                                    onPressed: _showMainMenu,
                                    icon: const Icon(Icons.more_vert_rounded),
                                  ),
if (isDesktop)
                                    const WindowControlsBar(),
                                ],
                              ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (tab?.isLoading ?? false)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: (tab?.progress ?? 0) > 0 &&
                                      (tab?.progress ?? 0) < 1
                                  ? tab!.progress
                                  : null,
                              minHeight: 3,
                            ),
                          ),
                        ),
                      const SizedBox(height: 4),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(ShubkaDesign.rLg),
                          ),
                          child: Container(
                            decoration: const BoxDecoration(
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(ShubkaDesign.rLg),
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: IndexedStack(
                              index: controller.activeIndex,
                              children: [
                                for (final item in controller.tabs)
                                  _tabView(item),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (!controller.credentialsHandled &&
                          controller.pendingCredentials != null)
                        _SaveLoginPrompt(
                          controller: controller,
                          vault: widget.vault,
                        ),
                      DownloadTicker(controller: controller),
                      if (!isDesktop && settings.showBottomBar)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                          child: GlassPanel(
                            opacity: settings.glassOpacity + 0.06,
                            radius: ShubkaDesign.rLg,
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                _NavButton(
                                  icon: Icons.arrow_back_rounded,
                                  tooltip: 'Назад',
                                  onPressed: (tab?.canGoBack ?? false)
                                      ? controller.goBack
                                      : null,
                                ),
                                _NavButton(
                                  icon: Icons.arrow_forward_rounded,
                                  tooltip: 'Вперёд',
                                  onPressed: (tab?.canGoForward ?? false)
                                      ? controller.goForward
                                      : null,
                                ),
                                _NavButton(
                                  icon: Icons.home_rounded,
                                  tooltip: 'Домой (новая вкладка)',
                                  onPressed: controller.goHomeInNewTab,
                                ),
                                _TabsButton(
                                  count: controller.tabs.length,
                                  onPressed: () => openTabs(context, controller),
                                ),
                                _NavButton(
                                  icon: Icons.more_horiz_rounded,
                                  tooltip: 'Меню',
                                  onPressed: _showMainMenu,
                                ),
                              ],
                            ),
                          ),
                        ),
                      SizedBox(height: isDesktop ? 0 : (duration.inMilliseconds == 0 ? 0 : 0)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Map<ShortcutActivator, VoidCallback> _shortcutBindings(BuildContext context) {
    return {
      const SingleActivator(LogicalKeyboardKey.keyT, control: true):
          () => controller.newTab(),
      const SingleActivator(
        LogicalKeyboardKey.keyT,
        control: true,
        shift: true,
      ): () => controller.newTab(isPrivate: true),
      const SingleActivator(LogicalKeyboardKey.keyW, control: true):
          controller.closeActiveTab,
      const SingleActivator(LogicalKeyboardKey.keyL, control: true):
          () => _addressKey.currentState?.focusAddress(),
      const SingleActivator(LogicalKeyboardKey.keyR, control: true):
          controller.reload,
      const SingleActivator(LogicalKeyboardKey.f5): controller.reload,
      const SingleActivator(LogicalKeyboardKey.keyD, control: true):
          controller.toggleBookmark,
      const SingleActivator(LogicalKeyboardKey.keyH, control: true):
          () => openHistory(context, controller),
      const SingleActivator(LogicalKeyboardKey.keyJ, control: true):
          () => openDownloads(context, controller),
      const SingleActivator(LogicalKeyboardKey.tab, control: true): _cycleTab,
      const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true):
          controller.goBack,
      const SingleActivator(LogicalKeyboardKey.arrowRight, alt: true):
          controller.goForward,
      const SingleActivator(LogicalKeyboardKey.escape): _handleEscape,
      const SingleActivator(LogicalKeyboardKey.equal, control: true):
          controller.zoomIn,
      const SingleActivator(LogicalKeyboardKey.minus, control: true):
          controller.zoomOut,
      const SingleActivator(LogicalKeyboardKey.digit0, control: true):
          controller.resetZoom,
    };
  }

  Widget _tabView(BrowserTab tab) {
    final internalId = internalIdOfUrl(tab.url);
    if (internalId == null) {
      return WebViewTab(
        key: ValueKey('tabview-${tab.id}'),
        tab: tab,
        controller: controller,
        onOpenMenu: _showMainMenu,
      );
    }
    return KeyedSubtree(
      key: ValueKey('page-${tab.id}'),
      child: _internalPage(internalId),
    );
  }

  Widget _internalPage(String id) {
    switch (id) {
      case 'settings':
        return SettingsPage(controller: controller, vault: widget.vault);
      case 'downloads':
        return DownloadsPage(controller: controller);
      case 'bookmarks':
        return BookmarksPage(controller: controller);
      case 'history':
        return HistoryPage(controller: controller);
      case 'library':
        return LibraryPage(controller: controller);
      case 'passwords':
        return VaultPage(controller: controller, vault: widget.vault);
      case 'extensions':
        return ExtensionsPage(controller: controller);
      case 'tabs':
        return TabsOverviewPage(controller: controller);
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildDesktopLayout(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final tab = controller.activeTab;
        final contentFullscreen = tab?.contentFullscreen ?? false;
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) {
            if (didPop) return;
            _handleBack();
          },
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: CallbackShortcuts(
              bindings: _shortcutBindings(context),
              child: Focus(
                autofocus: true,
                child: SafeArea(
                  bottom: false,
                  child: Stack(
                    children: [
                      Column(
                        children: [
                      // Панели не удаляем из дерева, а скрываем: иначе WebView
                      // пересоздаётся и страница перезагружается.
                      Visibility(
                        visible: !contentFullscreen,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildDesktopTabBar(context),
                            _buildDesktopToolbar(context, tab),
                            if (tab?.isLoading ?? false)
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: (tab?.progress ?? 0) > 0 &&
                                          (tab?.progress ?? 0) < 1
                                      ? tab!.progress
                                      : null,
                                  minHeight: 2,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Visibility(
                              visible: !contentFullscreen,
                              child: SideRail(
                                controller: controller,
                                vault: widget.vault,
                                onOpenMenu: _showMainMenu,
                              ),
                            ),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: contentFullscreen
                                    ? BorderRadius.zero
                                    : BorderRadius.only(
                                        topLeft: Radius.circular(
                                          (tab?.showStartPage ?? true)
                                              ? 0
                                              : ShubkaDesign.rLg,
                                        ),
                                      ),
                                child: IndexedStack(
                                  index: controller.activeIndex,
                                  children: [
                                    for (final item in controller.tabs)
                                      _tabView(item),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Visibility(
                        visible: !contentFullscreen,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (!controller.credentialsHandled &&
                                controller.pendingCredentials != null)
                              _SaveLoginPrompt(
                                controller: controller,
                                vault: widget.vault,
                              ),
                            DownloadTicker(controller: controller),
                          ],
                        ),
                      ),
                    ],
                  ),
                      if (_extensionPopup != null)
                        Positioned(
                          top: 96,
                          right: 16,
                          child: _extensionPopupPanel(_extensionPopup!),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Всплывающее окно расширения под иконкой — как в обычном браузере.
  Widget _extensionPopupPanel(BrowserExtension extension) {
    final brightness = Theme.of(context).brightness;
    final popupFile =
        '${extension.folderPath}${Platform.pathSeparator}'
        '${extension.popupPath!.replaceAll('/', Platform.pathSeparator)}';
    return Material(
      color: Colors.transparent,
      child: Container(
        width: 380,
        height: 520,
        decoration: BoxDecoration(
          color: brightness == Brightness.dark
              ? const Color(0xFF1B1730)
              : Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(color: Color(0x66000000), blurRadius: 28, offset: Offset(0, 12)),
          ],
          border: Border.all(
            color: ShubkaDesign.onGlass(brightness, alpha: 0.16),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            Container(
              height: 40,
              padding: const EdgeInsets.only(left: 10, right: 4),
              color: ShubkaDesign.onGlass(brightness, alpha: 0.06),
              child: Row(
                children: [
                  ExtensionIcon(extension: extension, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      extension.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Закрыть',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() => _extensionPopup = null),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),
            ),
            Expanded(
              child: InAppWebView(
                key: ValueKey('ext-popup-${extension.id}'),
                initialUrlRequest: URLRequest(url: WebUri(Uri.file(popupFile).toString())),
                initialSettings: InAppWebViewSettings(
                  javaScriptEnabled: true,
                  isInspectable: false,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopTabBar(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: brightness == Brightness.dark
            ? Colors.black.withValues(alpha: 0.22)
            : Colors.white.withValues(alpha: 0.32),
        border: Border(
          bottom: BorderSide(
            color: ShubkaDesign.onGlass(brightness, alpha: 0.08),
          ),
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (event) {
                if (event.buttons != kPrimaryButton) return;
                WindowControls.startDrag();
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 3, 6, 3),
            child: Row(
              children: [
                Expanded(child: TabStrip(controller: controller)),
                const SizedBox(width: 8),
                Tooltip(
                  message: 'Профиль и меню',
                  child: InkWell(
                    onTap: _showMainMenu,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        gradient: ShubkaDesign.buttonGradient,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.asset(
                        'assets/icon/app_icon.png',
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.person_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                const WindowControlsBar(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopToolbar(BuildContext context, BrowserTab? tab) {
    final scheme = Theme.of(context).colorScheme;
    final textColor = ShubkaDesign.onGlass(Theme.of(context).brightness);

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 10, 12, 8),
      child: Row(
        children: [
          _NavButton(
            icon: Icons.arrow_back_rounded,
            tooltip: 'Назад (Alt+←)',
            onPressed: (tab?.canGoBack ?? false) ? controller.goBack : null,
          ),
          _NavButton(
            icon: Icons.arrow_forward_rounded,
            tooltip: 'Вперёд (Alt+→)',
            onPressed:
                (tab?.canGoForward ?? false) ? controller.goForward : null,
          ),
          _NavButton(
            icon: (tab?.isLoading ?? false)
                ? Icons.close_rounded
                : Icons.refresh_rounded,
            tooltip: (tab?.isLoading ?? false) ? 'Остановить' : 'Обновить',
            onPressed: (tab?.isLoading ?? false)
                ? controller.stopLoading
                : controller.reload,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: AddressBar(
              key: _addressKey,
              controller: controller,
            ),
          ),
          const SizedBox(width: 8),
          for (final extension in controller.pinnedExtensions) ...[
            // WebView2 не умеет открывать всплывающие окна расширений,
            // поэтому по клику показываем меню действий с иконкой.
            MenuAnchor(
              menuChildren: [
                MenuItemButton(
                  onPressed: () => controller.toggleExtensionPin(extension.id),
                  child: const Text('Открепить от панели'),
                ),
                MenuItemButton(
                  onPressed: () async {
                    await controller.removeExtension(extension.id);
                  },
                  child: const Text('Удалить расширение'),
                ),
                MenuItemButton(
                  onPressed: () => controller.openInternalPage('extensions'),
                  child: const Text('Все расширения'),
                ),
              ],
              builder: (context, menu, child) {
                return Tooltip(
                  message: extension.name,
                  child: InkWell(
                    onTap: () {
                      if (extension.popupPath != null &&
                          extension.folderPath != null) {
                        setState(() {
                          _extensionPopup = _extensionPopup?.id == extension.id
                              ? null
                              : extension;
                        });
                        return;
                      }
                      menu.isOpen ? menu.close() : menu.open();
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 30,
                      height: 30,
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      alignment: Alignment.center,
                      child: ExtensionIcon(extension: extension, size: 18),
                    ),
                  ),
                );
              },
            ),
          ],
          IconButton(
            tooltip: 'Загрузки',
            visualDensity: VisualDensity.compact,
            color: textColor,
            onPressed: () => openDownloads(context, controller),
            icon: const Icon(Icons.download_rounded, size: 21),
          ),
          IconButton(
            tooltip: 'Пароли',
            visualDensity: VisualDensity.compact,
            color: textColor,
            onPressed: () => openVault(context, controller, widget.vault),
            icon: Badge(
              isLabelVisible: !widget.vault.unlocked,
              backgroundColor: scheme.primary,
              child: const Icon(Icons.key_rounded, size: 21),
            ),
          ),
          IconButton(
            tooltip: 'Меню',
            visualDensity: VisualDensity.compact,
            color: textColor,
            onPressed: _showMainMenu,
            icon: const Icon(Icons.more_vert_rounded, size: 21),
          ),
        ],
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final Future<void> Function()? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed == null ? null : () => onPressed!(),
      icon: Icon(icon, size: 21),
      visualDensity: VisualDensity.compact,
      color: ShubkaDesign.onGlass(Theme.of(context).brightness),
      disabledColor: ShubkaDesign.onGlass(Theme.of(context).brightness, alpha: 0.28),
    );
  }
}

class _TabsButton extends StatelessWidget {
  const _TabsButton({required this.count, required this.onPressed});

  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          border: Border.all(color: ShubkaDesign.onGlass(Theme.of(context).brightness, alpha: 0.7), width: 1.6),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          '$count',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: ShubkaDesign.onGlass(Theme.of(context).brightness),
          ),
        ),
      ),
    );
  }
}

class _FindInPageSheet extends StatefulWidget {
  const _FindInPageSheet({required this.controller});

  final BrowserController controller;

  @override
  State<_FindInPageSheet> createState() => _FindInPageSheetState();
}

class _FindInPageSheetState extends State<_FindInPageSheet> {
  final TextEditingController _text = TextEditingController();

  @override
  void dispose() {
    widget.controller.activeTab?.webController?.clearMatches();
    _text.dispose();
    super.dispose();
  }

  Future<void> _find(String value, {bool forward = true}) async {
    final webController = widget.controller.activeTab?.webController;
    if (webController == null) return;
    if (value.isEmpty) {
      await webController.clearMatches();
      return;
    }
    await webController.findAllAsync(find: value);
    if (!forward) {
      await webController.findNext(forward: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 12,
        right: 12,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 12,
      ),
      child: GlassPanel(
        opacity: 0.55,
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _text,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: (value) => _find(value),
                onSubmitted: (value) => _find(value),
                decoration: const InputDecoration(
                  hintText: 'Найти на странице',
                  prefixIcon: Icon(Icons.search_rounded),
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Предыдущее',
              onPressed: () => _find(_text.text, forward: false),
              icon: const Icon(Icons.keyboard_arrow_up_rounded),
            ),
            IconButton(
              tooltip: 'Следующее',
              onPressed: () => _find(_text.text),
              icon: const Icon(Icons.keyboard_arrow_down_rounded),
            ),
            IconButton(
              tooltip: 'Закрыть',
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

class _SaveLoginPrompt extends StatefulWidget {
  const _SaveLoginPrompt({required this.controller, required this.vault});

  final BrowserController controller;
  final VaultController vault;

  @override
  State<_SaveLoginPrompt> createState() => _SaveLoginPromptState();
}

class _SaveLoginPromptState extends State<_SaveLoginPrompt> {
  bool _saving = false;

  VaultController get vault => widget.vault;

  bool get _vaultReadyForSave {
    // хранилище существует и разблокировано
    return vault.hasVault && vault.unlocked;
  }

  Future<void> _save() async {
    final creds = widget.controller.pendingCredentials;
    if (creds == null) return;
    setState(() => _saving = true);

    final (username, password, url) = creds;
    final host = hostOf(url);
    final title = host.isEmpty ? 'Сохранённый вход' : host;

    final entry = VaultEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: title,
      url: url,
      username: username,
      password: password,
    );

    // Сохраняем всегда: если хранилище разблокировано — сразу в него,
    // иначе — в защищённое отложенное хранилище (Keystore), которое
    // перенесётся в основное при следующей разблокировке.
    await vault.saveCredentialWhileLocked(entry);

    if (!mounted) return;
    setState(() => _saving = false);
    widget.controller.consumePendingCredentials();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          vault.unlocked
              ? 'Аккаунт сохранён в хранилище'
              : 'Аккаунт сохранён — попадёт в хранилище после разблокировки',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final creds = widget.controller.pendingCredentials;
    final scheme = Theme.of(context).colorScheme;
    final wasSignedIn = widget.controller.credentialsHandled;

    if (creds == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: GlassPanel(
        opacity: 0.6,
        radius: ShubkaDesign.rMd,
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                gradient: ShubkaDesign.buttonGradient,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.save_alt_rounded, color: Colors.white, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Сохранить аккаунт?',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  Text(
                    '${creds.$1} · ${hostOf(creds.$3)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: ShubkaDesign.onGlass(Theme.of(context).brightness, alpha: 0.65),
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () => widget.controller.consumePendingCredentials(),
              child: const Text('Нет'),
            ),
            const SizedBox(width: 4),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Сохранить'),
            ),
          ],
        ),
      ),
    );
  }
}
