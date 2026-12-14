#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>
#include <cwctype>

#include <string>

#include "flutter_window.h"
#include "utils.h"

namespace {

constexpr wchar_t kRuntimeFolder[] = L"\\webview2";
constexpr wchar_t kRuntimeExecutable[] = L"\\webview2\\msedgewebview2.exe";

std::wstring ExecutableDirectory() {
  wchar_t buffer[MAX_PATH];
  const DWORD length = ::GetModuleFileNameW(nullptr, buffer, MAX_PATH);
  if (length == 0 || length >= MAX_PATH) {
    return std::wstring();
  }
  std::wstring path(buffer, length);
  const size_t separator = path.find_last_of(L"\\/");
  if (separator == std::wstring::npos) {
    return std::wstring();
  }
  return path.substr(0, separator);
}

bool IsRegularFile(const std::wstring& path) {
  const DWORD attributes = ::GetFileAttributesW(path.c_str());
  return attributes != INVALID_FILE_ATTRIBUTES &&
         (attributes & FILE_ATTRIBUTE_DIRECTORY) == 0;
}

bool IsDirectoryWritable(const std::wstring& directory) {
  const std::wstring probe = directory + L"\\.shubka-write-probe";
  HANDLE handle = ::CreateFileW(
      probe.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS,
      FILE_ATTRIBUTE_TEMPORARY | FILE_FLAG_DELETE_ON_CLOSE, nullptr);
  if (handle == INVALID_HANDLE_VALUE) {
    return false;
  }
  ::CloseHandle(handle);
  return true;
}

std::wstring LocalAppDataDirectory() {
  wchar_t buffer[MAX_PATH];
  const DWORD length =
      ::GetEnvironmentVariableW(L"LOCALAPPDATA", buffer, MAX_PATH);
  if (length == 0 || length >= MAX_PATH) {
    return std::wstring();
  }
  return std::wstring(buffer, length);
}

std::wstring EnvironmentPath(const wchar_t* name) {
  wchar_t buffer[MAX_PATH];
  const DWORD length = ::GetEnvironmentVariableW(name, buffer, MAX_PATH);
  if (length == 0 || length >= MAX_PATH) {
    return std::wstring();
  }
  return std::wstring(buffer, length);
}

std::wstring Lower(std::wstring value) {
  for (auto& ch : value) {
    ch = static_cast<wchar_t>(::towlower(ch));
  }
  return value;
}

bool IsUnderDirectory(const std::wstring& path, const std::wstring& base) {
  if (base.empty() || path.empty()) return false;
  const std::wstring normalized_path = Lower(path);
  std::wstring normalized_base = Lower(base);
  if (normalized_base.back() != L'\\') normalized_base += L'\\';
  return normalized_path.compare(0, normalized_base.size(), normalized_base) == 0;
}

bool IsRunningElevated() {
  HANDLE token = nullptr;
  if (!::OpenProcessToken(::GetCurrentProcess(), TOKEN_QUERY, &token)) {
    return false;
  }
  TOKEN_ELEVATION elevation{};
  DWORD size = sizeof(elevation);
  bool elevated = false;
  if (::GetTokenInformation(token, TokenElevation, &elevation,
                            sizeof(elevation), &size)) {
    elevated = elevation.TokenIsElevated != 0;
  }
  ::CloseHandle(token);
  return elevated;
}

// Браузерный движок поставляется вместе с приложением: Chromium из папки
// webview2 рядом с .exe. Системный WebView2 при этом не используется.
void ConfigureEmbeddedWebView2() {
  const std::wstring executable_directory = ExecutableDirectory();
  if (executable_directory.empty()) {
    return;
  }

  if (IsRegularFile(executable_directory + kRuntimeExecutable)) {
    const std::wstring runtime_directory =
        executable_directory + kRuntimeFolder;
    ::SetEnvironmentVariableW(L"WEBVIEW2_BROWSER_EXECUTABLE_FOLDER",
                              runtime_directory.c_str());
  }

  // Профиль (куки, кэш, история) для переносимой сборки живёт рядом с .exe.
  // Для установленной копии (Program Files) и при запуске с правами
  // администратора пишем в LOCALAPPDATA: иначе движок не сможет создать
  // или открыть каталог данных.
  const bool in_program_files =
      IsUnderDirectory(executable_directory, EnvironmentPath(L"ProgramFiles")) ||
      IsUnderDirectory(executable_directory, EnvironmentPath(L"ProgramFiles(x86)")) ||
      IsUnderDirectory(executable_directory, EnvironmentPath(L"ProgramW6432"));
  const bool use_per_user_profile =
      in_program_files || !IsDirectoryWritable(executable_directory) ||
      IsRunningElevated();

  if (use_per_user_profile) {
    const std::wstring local_app_data = LocalAppDataDirectory();
    if (!local_app_data.empty()) {
      const std::wstring profile =
          local_app_data + L"\\ShubkaBrowser\\WebView2";
      ::SetEnvironmentVariableW(L"WEBVIEW2_USER_DATA_FOLDER",
                                profile.c_str());
    }
  }
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  ConfigureEmbeddedWebView2();

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1360, 860);
  if (!window.Create(L"Shubka Browser", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
