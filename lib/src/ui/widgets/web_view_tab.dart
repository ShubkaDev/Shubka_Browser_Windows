import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/browser_tab.dart';
import '../../state/browser_controller.dart';
import 'error_view.dart';
import 'start_page.dart';

class WebViewTab extends StatefulWidget {
  const WebViewTab({
    super.key,
    required this.tab,
    required this.controller,
    this.onOpenMenu,
  });

  final BrowserTab tab;
  final BrowserController controller;
  final VoidCallback? onOpenMenu;

  @override
  State<WebViewTab> createState() => _WebViewTabState();
}

class _WebViewTabState extends State<WebViewTab> {
  static const Set<String> _internalSchemes = {
    'http',
    'https',
    'file',
    'about',
    'data',
    'javascript',
    'blob',
    'chrome',
    'chrome-extension',
  };

  BrowserTab get tab => widget.tab;
  BrowserController get controller => widget.controller;

  void _notify(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  /// Chrome Web Store в WebView2 не умеет ставить расширения сам, поэтому
  /// на странице расширения мы показываем свою кнопку, а установку делаем
  /// через [BrowserController.installExtensionFromStore].
  static String? _storeExtensionId(WebUri? url) {
    if (url == null) return null;
    if (url.host.toLowerCase() != 'chromewebstore.google.com') return null;
    final match = RegExp(r'[a-p]{32}').firstMatch(url.path);
    return match?.group(0);
  }

  Future<void> _installFromStore(String id) async {
    try {
      final name = await controller.installExtensionFromStore(id);
      _notify('Расширение установлено: $name');
    } catch (error) {
      _notify('Не удалось установить расширение: $error');
    }
  }

  Future<NavigationActionPolicy> _shouldOverrideUrlLoading(
    InAppWebViewController webController,
    NavigationAction action,
  ) async {
    final uri = action.request.url;
    if (uri == null) return NavigationActionPolicy.CANCEL;
    final scheme = uri.scheme.toLowerCase();
    if (scheme.isEmpty || _internalSchemes.contains(scheme)) {
      // Кнопка «Установить» в Chrome Web Store ведёт на .crx —
      // скачиваем его сами и сразу ставим расширение.
      final extensionId = controller.crxExtensionId(uri.toString());
      if (extensionId != null) {
        controller.startExtensionInstall(extensionId);
        return NavigationActionPolicy.CANCEL;
      }
      return NavigationActionPolicy.ALLOW;
    }
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // внешнее приложение не найдено — просто игнорируем
    }
    return NavigationActionPolicy.CANCEL;
  }

  @override
  Widget build(BuildContext context) {
    final hasWebView = tab.webController != null || tab.url.isNotEmpty;
    final initialUrl = tab.url.isEmpty ? 'about:blank' : tab.url;

    return Stack(
      children: [
        if (hasWebView)
          Positioned.fill(
            child: InAppWebView(
              key: ValueKey('webview-${tab.id}'),
              initialUrlRequest: URLRequest(url: WebUri(initialUrl)),
              initialSettings: controller.webViewSettings(),
              shouldOverrideUrlLoading: _shouldOverrideUrlLoading,
              onWebViewCreated: (webController) {
                tab.webController = webController;
                controller.installScrollNormalizer(webController);
                webController.addJavaScriptHandler(
                  handlerName: 'shubkaCrxReady',
                  callback: (args) async {
                    final path = args.isNotEmpty ? '${args.first}' : '';
                    if (path.isEmpty) return 'bad-path';
                    await controller.installExtensionFromCrxFile(path);
                    return 'ok';
                  },
                );
                webController.addJavaScriptHandler(
                  handlerName: 'shubkaInstallExtension',
                  callback: (args) async {
                    final id = args.isNotEmpty ? '${args.first}'.trim() : '';
                    if (id.isEmpty) return 'bad-id';
                    try {
                      final name = await controller.installExtensionFromStore(id);
                      _notify('Расширение установлено: $name');
                      return 'ok';
                    } catch (error) {
                      _notify('Не удалось установить расширение: $error');
                      return 'error';
                    }
                  },
                );
              },
              onLoadStart: (webController, url) {
                controller.onPageStarted(tab, url);
              },
              onLoadStop: (webController, url) async {
                await controller.onPageFinished(tab, url);
                await controller.installLoginSniffer(tab, webController);
                await controller.applyAdBlock(tab);
                final storeId = _storeExtensionId(url);
                if (storeId != null) {
                  await controller.installStoreHelper(webController, storeId);
                }
              },
              onProgressChanged: (webController, progress) {
                controller.onProgress(tab, progress);
              },
              onTitleChanged: (webController, title) {
                controller.onTitle(tab, title);
              },
              onUpdateVisitedHistory: (webController, url, isReload) {
                controller.onUrlChanged(tab, url);
              },
              onReceivedError: (webController, request, error) {
                controller.onError(tab, error, request);
              },
              onDownloadStartRequest: (webController, request) {
                // Chrome Web Store отдаёт .crx как обычную загрузку —
                // такой файл ставим как расширение, а не сохраняем на диск.
                final id = controller.crxExtensionId(
                  request.url.toString(),
                  suggestedFilename: request.suggestedFilename,
                  mimeType: request.mimeType,
                );
                if (id != null) {
                  controller.startExtensionInstall(id);
                  return;
                }
                controller.startDownload(request, tab: tab);
              },
              onCreateWindow: (webController, action) async {
                await controller.onNewWindowRequest(tab, action);
                return true;
              },
              onEnterFullscreen: (webController) {
                controller.setContentFullscreen(tab, true);
              },
              onExitFullscreen: (webController) {
                controller.setContentFullscreen(tab, false);
              },
            ),
          ),
        if (tab.showStartPage)
          Positioned.fill(
            child: StartPage(controller: controller, tab: tab, onOpenMenu: widget.onOpenMenu),
          ),
        if (tab.errorMessage != null && !tab.showStartPage && !tab.isLoading)
          Positioned.fill(
            child: ErrorView(
              title: tab.errorMessage!,
              description: tab.errorDescription ?? tab.url,
              onRetry: controller.reload,
              onHome: () async {
                await controller.goHome();
              },
            ),
          ),
      ],
    );
  }
}
