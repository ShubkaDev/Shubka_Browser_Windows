#include "extensions_bridge.h"

#include <flutter/encodable_value.h>
#include <flutter/standard_method_codec.h>
#include <wil/com.h>
#include <wil/wrl.h>

#include <cstdio>
#include <memory>
#include <string>

#include <windows.h>

#include "../utils/log.h"
#include "../utils/strconv.h"

namespace flutter_inappwebview_plugin
{
  using namespace Microsoft::WRL;

  namespace
  {
    wil::com_ptr<ICoreWebView2Profile7> g_profile;
    std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> g_channel;

    std::string string_arg(const flutter::EncodableMap& args, const char* key)
    {
      const auto it = args.find(flutter::EncodableValue(key));
      if (it == args.end()) return std::string();
      const auto* value = std::get_if<std::string>(&it->second);
      return value ? *value : std::string();
    }

    flutter::EncodableValue extension_to_value(ICoreWebView2BrowserExtension* extension)
    {
      wil::unique_cotaskmem_string id;
      wil::unique_cotaskmem_string name;
      BOOL enabled = FALSE;
      extension->get_Id(&id);
      extension->get_Name(&name);
      extension->get_IsEnabled(&enabled);
      return flutter::EncodableValue(flutter::EncodableMap{
        {"id", flutter::EncodableValue(id ? wide_to_utf8(id.get()) : std::string())},
        {"name", flutter::EncodableValue(name ? wide_to_utf8(name.get()) : std::string())},
        {"enabled", flutter::EncodableValue(enabled != FALSE)},
      });
    }

    void complete_list(std::shared_ptr<flutter::MethodResult<flutter::EncodableValue>> result,
                       HRESULT hr,
                       ICoreWebView2BrowserExtensionList* collection)
    {
      if (failedAndLog(hr) || !collection) {
        result->Error("extensions_failed", "Cannot read extension list");
        return;
      }
      UINT count = 0;
      collection->get_Count(&count);
      flutter::EncodableList list;
      for (UINT index = 0; index < count; index++) {
        wil::com_ptr<ICoreWebView2BrowserExtension> extension;
        if (SUCCEEDED(collection->GetValueAtIndex(index, &extension)) && extension) {
          list.push_back(extension_to_value(extension.get()));
        }
      }
      result->Success(flutter::EncodableValue(list));
    }
  }

  void ExtensionsBridge::SetWebView(ICoreWebView2* webView)
  {
    if (!webView) return;

    wil::com_ptr<ICoreWebView2_13> webView13;
    if (failedAndLog(webView->QueryInterface(IID_PPV_ARGS(&webView13)))) return;

    wil::com_ptr<ICoreWebView2Profile> profile;
    if (failedAndLog(webView13->get_Profile(&profile)) || !profile) return;

    wil::com_ptr<ICoreWebView2Profile7> profile7;
    if (failedAndLog(profile->QueryInterface(IID_PPV_ARGS(&profile7))) || !profile7) {
      debugLog("WebView2 extensions API is not available");
      return;
    }

    g_profile = std::move(profile7);
  }

  void ExtensionsBridge::Register(flutter::PluginRegistrarWindows* registrar)
  {
    g_channel = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      registrar->messenger(), "ru.shubka.browser/extensions",
      &flutter::StandardMethodCodec::GetInstance());

    g_channel->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> raw_result)
      {
        auto result = std::shared_ptr<flutter::MethodResult<flutter::EncodableValue>>(std::move(raw_result));
        const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
        const flutter::EncodableMap empty_args;
        const auto& map = args ? *args : empty_args;

        if (!g_profile) {
          result->Error("not_ready", "Engine is not ready: open any page first");
          return;
        }
        const auto method = call.method_name();

        if (method == "list") {
          g_profile->GetBrowserExtensions(
            Callback<ICoreWebView2ProfileGetBrowserExtensionsCompletedHandler>(
              [result](HRESULT hr, ICoreWebView2BrowserExtensionList* collection) -> HRESULT
              {
                complete_list(result, hr, collection);
                return S_OK;
              }).Get());
          return;
        }

        if (method == "add") {
          const auto path = string_arg(map, "path");
          if (path.empty()) {
            result->Error("bad_args", "Extension path is empty");
            return;
          }
          g_profile->AddBrowserExtension(
            utf8_to_wide(path).c_str(),
            Callback<ICoreWebView2ProfileAddBrowserExtensionCompletedHandler>(
              [result](HRESULT hr, ICoreWebView2BrowserExtension* extension) -> HRESULT
              {
                if (failedAndLog(hr) || !extension) {
                  result->Error("add_failed", "WebView2 cannot load this extension");
                  return S_OK;
                }
                result->Success(extension_to_value(extension));
                return S_OK;
              }).Get());
          return;
        }

        if (method == "remove") {
          const auto extension_id = string_arg(map, "id");
          g_profile->GetBrowserExtensions(
            Callback<ICoreWebView2ProfileGetBrowserExtensionsCompletedHandler>(
              [result, extension_id](HRESULT hr, ICoreWebView2BrowserExtensionList* collection) -> HRESULT
              {
                if (failedAndLog(hr) || !collection) {
                  result->Error("extensions_failed", "Cannot read extension list");
                  return S_OK;
                }
                UINT count = 0;
                collection->get_Count(&count);
                const auto wanted = utf8_to_wide(extension_id);
                for (UINT index = 0; index < count; index++) {
                  wil::com_ptr<ICoreWebView2BrowserExtension> extension;
                  if (FAILED(collection->GetValueAtIndex(index, &extension)) || !extension) continue;
                  wil::unique_cotaskmem_string id;
                  extension->get_Id(&id);
                  if (id && wanted == id.get()) {
                    extension->Remove(
                      Callback<ICoreWebView2BrowserExtensionRemoveCompletedHandler>(
                        [result](HRESULT remove_hr) -> HRESULT
                        {
                          if (failedAndLog(remove_hr)) {
                            result->Error("remove_failed", "Cannot remove extension");
                          } else {
                            result->Success();
                          }
                          return S_OK;
                        }).Get());
                    return S_OK;
                  }
                }
                result->Error("not_found", "Extension not found");
                return S_OK;
              }).Get());
          return;
        }

        result->NotImplemented();
      });
  }
}
