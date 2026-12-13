#ifndef FLUTTER_INAPPWEBVIEW_PLUGIN_EXTENSIONS_BRIDGE_H_
#define FLUTTER_INAPPWEBVIEW_PLUGIN_EXTENSIONS_BRIDGE_H_

#include <flutter/method_channel.h>
#include <flutter/plugin_registrar_windows.h>
#include <WebView2.h>

namespace flutter_inappwebview_plugin
{
  /// РЈРїСЂР°РІР»РµРЅРёРµ СЂР°СЃС€РёСЂРµРЅРёСЏРјРё WebView2: РІРєР»СЋС‡РµРЅРёРµ РїРѕРґРґРµСЂР¶РєРё РІ РѕРєСЂСѓР¶РµРЅРёРё
  /// Рё РєР°РЅР°Р» "ru.shubka.browser/extensions" РґР»СЏ Dart.
  class ExtensionsBridge
  {
  public:
    static void Register(flutter::PluginRegistrarWindows* registrar);
    static void SetWebView(ICoreWebView2* webView);
  };
}

#endif  // FLUTTER_INAPPWEBVIEW_PLUGIN_EXTENSIONS_BRIDGE_H_
