#include "flutter_window.h"

#include <optional>
#include <dwmapi.h>

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include "flutter/generated_plugin_registrant.h"

void FlutterWindow::RegisterWindowChannel() {
  if (!flutter_controller_) {
    return;
  }
  auto engine = flutter_controller_->engine();
  const std::string channel_name = "ru.shubka.browser/window";
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      engine->messenger(), channel_name,
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    const std::string& method = call.method_name();
    HWND hwnd = GetHandle();
    if (method == "minimize") {
      ShowWindow(hwnd, SW_MINIMIZE);
      result->Success();
    } else if (method == "toggleMaximize") {
      if (IsZoomed(hwnd)) {
        ShowWindow(hwnd, SW_RESTORE);
      } else {
        ShowWindow(hwnd, SW_MAXIMIZE);
      }
      result->Success();
    } else if (method == "isMaximized") {
      result->Success(flutter::EncodableValue(IsZoomed(hwnd)));
    } else if (method == "maximize") {
      ShowWindow(hwnd, SW_MAXIMIZE);
      result->Success();
    } else if (method == "restore") {
      ShowWindow(hwnd, SW_RESTORE);
      result->Success();
    } else if (method == "close") {
      // Контроллер не обнуляем: окно успевает плавно погаснуть с последним кадром.
      PostMessage(hwnd, WM_CLOSE, 0, 0);
      result->Success();
    } else if (method == "setFullscreen") {
      bool fullscreen = false;
      if (const auto* value = std::get_if<bool>(call.arguments())) {
        fullscreen = *value;
      }
      static bool saved = false;
      static WINDOWPLACEMENT placement{};
      static LONG_PTR saved_style = 0;

      if (fullscreen) {
        if (!saved) {
          placement.length = sizeof(WINDOWPLACEMENT);
          GetWindowPlacement(hwnd, &placement);
          saved_style = GetWindowLongPtr(hwnd, GWL_STYLE);
          saved = true;
        }
        MONITORINFO info{};
        info.cbSize = sizeof(MONITORINFO);
        GetMonitorInfo(MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST), &info);
        SetWindowLongPtr(hwnd, GWL_STYLE, WS_POPUP | WS_VISIBLE);
        SetWindowPos(hwnd, HWND_TOP, info.rcMonitor.left, info.rcMonitor.top,
                     info.rcMonitor.right - info.rcMonitor.left,
                     info.rcMonitor.bottom - info.rcMonitor.top,
                     SWP_FRAMECHANGED | SWP_NOOWNERZORDER);
        SetWindowPos(hwnd, HWND_TOPMOST, 0, 0, 0, 0,
                     SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
      } else {
        SetWindowPos(hwnd, HWND_NOTOPMOST, 0, 0, 0, 0,
                     SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
        if (saved) {
          SetWindowLongPtr(hwnd, GWL_STYLE, saved_style);
          SetWindowPlacement(hwnd, &placement);
          SetWindowPos(hwnd, nullptr, 0, 0, 0, 0,
                       SWP_FRAMECHANGED | SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER);
          saved = false;
        }
      }
      result->Success();
    } else if (method == "startDrag") {
      ReleaseCapture();
      // Окно без системного заголовка: запускаем штатное перемещение.
      SendMessage(hwnd, WM_SYSCOMMAND, SC_MOVE | 0x0002, 0);
      result->Success();
    } else {
      result->NotImplemented();
    }
  });
}

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());
  RegisterWindowChannel();

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
