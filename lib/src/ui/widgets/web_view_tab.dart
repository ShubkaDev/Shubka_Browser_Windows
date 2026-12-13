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
  };

  BrowserTab get tab => widget.tab;
  BrowserController get controller => widget.controller;

  Future<NavigationActionPolicy> _shouldOverrideUrlLoading(
    InAppWebViewController webController,
    NavigationAction action,
  ) async {
    final uri = action.request.url;
    if (uri == null) return NavigationActionPolicy.CANCEL;
    final scheme = uri.scheme.toLowerCase();
    if (scheme.isEmpty || _internalSchemes.contains(scheme)) {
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
              },
              onLoadStart: (webController, url) {
                controller.onPageStarted(tab, url);
              },
              onLoadStop: (webController, url) async {
                await controller.onPageFinished(tab, url);
                await controller.installLoginSniffer(tab, webController);
                await controller.applyAdBlock(tab);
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
                controller.startDownload(request, tab: tab);
              },
              onCreateWindow: (webController, action) async {
                await controller.onNewWindowRequest(tab, action);
                return true;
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
