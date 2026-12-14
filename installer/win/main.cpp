// Shubka Browser installer.
// Own GDI+ interface, admin manifest, payload stored after the executable.

#include <windows.h>
#include <windowsx.h>
#include <objidl.h>
#include <dwmapi.h>
#include <gdiplus.h>
#include <shlobj.h>
#include <shlwapi.h>
#include <shellapi.h>

#include <atomic>
#include <filesystem>
#include <string>
#include <thread>
#include <utility>

#include "miniz.h"

#pragma comment(lib, "gdiplus.lib")
#pragma comment(lib, "shell32.lib")
#pragma comment(lib, "shlwapi.lib")
#pragma comment(lib, "advapi32.lib")
#pragma comment(lib, "ole32.lib")
#pragma comment(lib, "dwmapi.lib")

using namespace Gdiplus;
namespace fs = std::filesystem;

namespace {

const wchar_t kTitle[] = L"Установка Shubka Browser";
const wchar_t kAppName[] = L"Shubka Browser";
const wchar_t kAppVersion[] = L"1.0.3";
const wchar_t kPayloadMagic[8] = {'S', 'H', 'B', 'K', 'P', 'A', 'Y', '1'};
const wchar_t kUninstallKey[] =
    L"SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\ShubkaBrowser";

const int kWidth = 780;
const int kHeight = 486;

enum class Phase { Idle, Working, Done, Failed };
enum class Action { None, Close, Browse, ToggleStartMenu, ToggleLaunch, Install, OpenFolder };

struct PayloadInfo {
  bool found = false;
  unsigned long long offset = 0;
  unsigned long long size = 0;
};

HWND g_hwnd = nullptr;
HWND g_edit = nullptr;
HBRUSH g_editBrush = nullptr;
HFONT g_uiFont = nullptr;

Phase g_phase = Phase::Idle;
float g_progress = 0.0f;
std::wstring g_status = L"Готов к установке";
std::wstring g_installDir;
std::wstring g_error;
bool g_shortcutStartMenu = true;
bool g_launchAfterInstall = true;
bool g_hoverInstall = false;
bool g_hoverBrowse = false;
bool g_hoverClose = false;
bool g_darkEdit = true;

PayloadInfo g_payload;

// ---------------------------------------------------------------- geometry

struct Layout {
  RECT close{};
  RECT edit{};
  RECT browse{};
  RECT checkStart{};
  RECT checkLaunch{};
  RECT install{};
  RECT progress{};
};

Layout g_layout;

int Scale(int value) {
  const UINT dpi = g_hwnd ? GetDpiForWindow(g_hwnd) : 96;
  return MulDiv(value, dpi > 0 ? dpi : 96, 96);
}

void UpdateLayout() {
  g_layout.close = {kWidth - 46, 16, kWidth - 18, 44};
  g_layout.edit = {320, 76, 650, 114};
  g_layout.browse = {660, 76, 752, 114};
  g_layout.checkStart = {320, 128, 752, 152};
  g_layout.checkLaunch = {320, 158, 752, 182};
  g_layout.install = {320, 200, 752, 254};
  g_layout.progress = {320, 284, 752, 292};
}

// ---------------------------------------------------------------- drawing

Color Accent1() { return Color(255, 87, 22, 255); }
Color Accent2() { return Color(255, 228, 57, 179); }
Color TextMain() { return Color(255, 245, 243, 255); }
Color TextMuted() { return Color(190, 169, 165, 196); }

void DrawRoundRect(Graphics& g, RectF rect, float radius, const Color& fill) {
  GraphicsPath path;
  const float d = radius * 2;
  path.AddArc(rect.X, rect.Y, d, d, 180, 90);
  path.AddArc(rect.GetRight() - d, rect.Y, d, d, 270, 90);
  path.AddArc(rect.GetRight() - d, rect.GetBottom() - d, d, d, 0, 90);
  path.AddArc(rect.X, rect.GetBottom() - d, d, d, 90, 90);
  path.CloseFigure();
  SolidBrush brush(fill);
  g.FillPath(&brush, &path);
}

void DrawRoundOutline(Graphics& g, RectF rect, float radius, const Color& color,
                      float width) {
  GraphicsPath path;
  const float d = radius * 2;
  path.AddArc(rect.X, rect.Y, d, d, 180, 90);
  path.AddArc(rect.GetRight() - d, rect.Y, d, d, 270, 90);
  path.AddArc(rect.GetRight() - d, rect.GetBottom() - d, d, d, 0, 90);
  path.AddArc(rect.X, rect.GetBottom() - d, d, d, 90, 90);
  path.CloseFigure();
  Pen pen(color, width);
  g.DrawPath(&pen, &path);
}

void DrawLabel(Graphics& g, const std::wstring& text, Font& font, RectF rect,
               const Color& color, StringAlignment align = StringAlignmentNear) {
  StringFormat format;
  format.SetAlignment(align);
  format.SetLineAlignment(StringAlignmentCenter);
  format.SetTrimming(StringTrimmingEllipsisCharacter);
  SolidBrush brush(color);
  g.DrawString(text.c_str(), -1, &font, rect, &format, &brush);
}

void DrawCheck(Graphics& g, RECT box, bool checked, const std::wstring& label,
               Font& font) {
  const float x = static_cast<float>(box.left);
  const float y = static_cast<float>(box.top + 2);
  RectF square(x, y, 18, 18);
  SolidBrush fill(checked ? Accent1() : Color(28, 255, 255, 255));
  g.FillRectangle(&fill, square);
  DrawRoundOutline(g, square, 4, checked ? Accent1() : Color(70, 255, 255, 255), 1.2f);
  if (checked) {
    Pen tick(Color(255, 255, 255), 2.0f);
    g.DrawLine(&tick, x + 4, y + 9, x + 7.5f, y + 13);
    g.DrawLine(&tick, x + 7.5f, y + 13, x + 14, y + 5);
  }
  DrawLabel(g, label, font, RectF(x + 28, y - 2, static_cast<float>(box.right - box.left - 30), 22), TextMain());
}

void DrawLogo(Graphics& g, float cx, float cy, float radius) {
  // Gradient ring + stylised "S" made of two arcs.
  LinearGradientBrush brush(PointF(cx - radius, cy - radius),
                            PointF(cx + radius, cy + radius), Accent1(), Accent2());
  g.FillEllipse(&brush, cx - radius, cy - radius, radius * 2, radius * 2);

  Pen white(Color(235, 255, 255, 255), radius * 0.18f);
  white.SetStartCap(LineCapRound);
  white.SetEndCap(LineCapRound);
  const float r = radius * 0.52f;
  g.DrawArc(&white, cx - r, cy - r, r * 2, r * 2, 40, 200);
  g.DrawArc(&white, cx - r, cy - r, r * 2, r * 2, 220, 200);
}

void Paint(HWND hwnd) {
  PAINTSTRUCT ps{};
  HDC dc = BeginPaint(hwnd, &ps);

  RECT client{};
  GetClientRect(hwnd, &client);

  Bitmap buffer(kWidth, kHeight, PixelFormat32bppARGB);
  Graphics g(&buffer);
  g.SetSmoothingMode(SmoothingModeAntiAlias);
  g.SetTextRenderingHint(TextRenderingHintAntiAlias);

  // Background.
  LinearGradientBrush background(PointF(0, 0), PointF((float)kWidth, (float)kHeight),
                                 Color(255, 12, 10, 22), Color(255, 20, 14, 38));
  g.FillRectangle(&background, 0, 0, kWidth, kHeight);

  // Soft glows.
  {
    GraphicsPath glow;
    SolidBrush pink(Color(26, 228, 57, 179));
    g.FillEllipse(&pink, 480, -140, 520, 420);
    SolidBrush violet(Color(30, 87, 22, 255));
    g.FillEllipse(&violet, -180, 250, 520, 460);
  }

  Font titleFont(L"Segoe UI", 22.0f, FontStyleBold, UnitPixel);
  Font brandFont(L"Segoe UI", 25.0f, FontStyleBold, UnitPixel);
  Font bodyFont(L"Segoe UI", 15.0f, UnitPixel);
  Font smallFont(L"Segoe UI", 13.0f, UnitPixel);
  Font tinyFont(L"Segoe UI", 12.0f, UnitPixel);

  // Close button.
  {
    RectF box(static_cast<float>(g_layout.close.left),
              static_cast<float>(g_layout.close.top),
              static_cast<float>(g_layout.close.right - g_layout.close.left),
              static_cast<float>(g_layout.close.bottom - g_layout.close.top));
    if (g_hoverClose) {
      SolidBrush hover(Color(40, 255, 255, 255));
      g.FillEllipse(&hover, box);
    }
    Pen pen(Color(200, 230, 228, 245), 1.8f);
    g.DrawLine(&pen, box.X + 6, box.Y + 6, box.X + box.Width - 6, box.Y + box.Height - 6);
    g.DrawLine(&pen, box.X + box.Width - 6, box.Y + 6, box.X + 6, box.Y + box.Height - 6);
  }

  // Left column.
  DrawLogo(g, 120, 96, 38);
  DrawLabel(g, kAppName, brandFont, RectF(48, 150, 250, 36), TextMain());
  DrawLabel(g, L"версия 1.0.3", smallFont, RectF(48, 188, 240, 22),
            Color(220, 169, 165, 196));

  DrawLabel(g, L"Быстрый браузер", bodyFont, RectF(48, 236, 240, 24), TextMain());
  DrawLabel(g, L"со встроенным движком", bodyFont, RectF(48, 258, 250, 24), TextMain());
  DrawLabel(g, L"Chromium", bodyFont, RectF(48, 280, 250, 24), TextMain());

  DrawLabel(g, L"Приватные вкладки", tinyFont, RectF(48, 330, 250, 20),
            TextMuted());
  DrawLabel(g, L"Расширения Chrome", tinyFont, RectF(48, 350, 250, 20),
            TextMuted());
  DrawLabel(g, L"Пароли AES-256", tinyFont, RectF(48, 370, 250, 20), TextMuted());

  // Right column.
  DrawLabel(g, L"Папка установки", smallFont, RectF(320, 48, 300, 22), TextMuted());

  // Edit background (the EDIT control itself is a child window).
  {
    RectF box(320, 76, 330, 38);
    SolidBrush fill(Color(26, 255, 255, 255));
    g.FillRectangle(&fill, box);
    DrawRoundOutline(g, box, 10, Color(60, 255, 255, 255), 1.2f);
  }

  // Browse button.
  {
    RectF box(660, 76, 92, 38);
    SolidBrush fill(g_hoverBrowse ? Color(40, 255, 255, 255) : Color(18, 255, 255, 255));
    g.FillRectangle(&fill, box);
    DrawRoundOutline(g, box, 10, Color(60, 255, 255, 255), 1.2f);
    DrawLabel(g, L"Обзор…", smallFont, box, TextMain(), StringAlignmentCenter);
  }

  DrawCheck(g, g_layout.checkStart, g_shortcutStartMenu,
            L"Создать ярлык в меню «Пуск»", bodyFont);
  DrawCheck(g, g_layout.checkLaunch, g_launchAfterInstall,
            L"Запустить браузер после установки", bodyFont);

  // Install button.
  {
    RectF box(320, 200, 432, 54);
    LinearGradientBrush brush(PointF(box.X, box.Y),
                              PointF(box.GetRight(), box.GetBottom()), Accent1(),
                              Accent2());
    if (g_hoverInstall && g_phase == Phase::Idle) {
      brush.SetBlendBellShape(1.0f, 0.1f);
    }
    g.FillRectangle(&brush, box);

    std::wstring caption = L"Установить";
    if (g_phase == Phase::Working) caption = L"Установка…";
    if (g_phase == Phase::Done) caption = L"Готово";
    if (g_phase == Phase::Failed) caption = L"Повторить";
    Font buttonFont(L"Segoe UI", 17.0f, FontStyleBold, UnitPixel);
    DrawLabel(g, caption, buttonFont, box, Color(255, 255, 255),
              StringAlignmentCenter);
  }

  // Progress.
  {
    RectF track(320, 284, 432, 8);
    SolidBrush trackBrush(Color(30, 255, 255, 255));
    g.FillRectangle(&trackBrush, track);
    const float width = track.Width * (g_progress < 0 ? 0 : g_progress);
    if (width > 1) {
      LinearGradientBrush fill(PointF(track.X, track.Y),
                               PointF(track.X + track.Width, track.Y), Accent1(),
                               Accent2());
      g.FillRectangle(&fill, RectF(track.X, track.Y, width, track.Height));
    }
  }

  const std::wstring status = g_error.empty() ? g_status : g_error;
  DrawLabel(g, status, smallFont, RectF(320, 302, 432, 46),
            g_error.empty() ? TextMuted() : Color(255, 255, 120, 120));

  if (g_phase == Phase::Done) {
    RectF box(320, 356, 432, 40);
    SolidBrush fill(Color(28, 74, 222, 128));
    g.FillRectangle(&fill, box);
    DrawRoundOutline(g, box, 10, Color(80, 74, 222, 128), 1.2f);
    DrawLabel(g, L"Shubka Browser установлен", smallFont, box, TextMain(),
              StringAlignmentCenter);
  }

  DrawLabel(g, L"Установка выполняется с правами администратора", tinyFont,
            RectF(320, 434, 432, 20), Color(150, 169, 165, 196));

  Graphics target(dc);
  target.DrawImage(&buffer, 0, 0, kWidth, kHeight);
  EndPaint(hwnd, &ps);
}

// ---------------------------------------------------------------- payload

bool ReadPayloadInfo(PayloadInfo& info) {
  wchar_t self[MAX_PATH]{};
  GetModuleFileNameW(nullptr, self, MAX_PATH);
  HANDLE file = CreateFileW(self, GENERIC_READ, FILE_SHARE_READ, nullptr,
                            OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (file == INVALID_HANDLE_VALUE) return false;

  LARGE_INTEGER size{};
  GetFileSizeEx(file, &size);
  const LONGLONG footerSize = 24;
  if (size.QuadPart <= footerSize) {
    CloseHandle(file);
    return false;
  }

  LARGE_INTEGER position{};
  position.QuadPart = size.QuadPart - footerSize;
  SetFilePointerEx(file, position, nullptr, FILE_BEGIN);

  unsigned char buffer[24]{};
  DWORD read = 0;
  ReadFile(file, buffer, sizeof(buffer), &read, nullptr);
  CloseHandle(file);
  if (read != sizeof(buffer)) return false;

  for (int i = 0; i < 8; ++i) {
    if (static_cast<wchar_t>(buffer[i]) != kPayloadMagic[i]) return false;
  }

  memcpy(&info.offset, buffer + 8, 8);
  memcpy(&info.size, buffer + 16, 8);
  info.found = info.size > 0 && info.offset + info.size <= static_cast<unsigned long long>(size.QuadPart);
  return info.found;
}

std::wstring ModuleDirectory() {
  wchar_t path[MAX_PATH]{};
  GetModuleFileNameW(nullptr, path, MAX_PATH);
  std::wstring full(path);
  const size_t slash = full.find_last_of(L"\\/");
  return slash == std::wstring::npos ? full : full.substr(0, slash);
}

bool CreateShortcut(const std::wstring& target, const std::wstring& workingDir,
                    const std::wstring& shortcutPath,
                    const std::wstring& description) {
  IShellLinkW* link = nullptr;
  if (FAILED(CoCreateInstance(CLSID_ShellLink, nullptr, CLSCTX_INPROC_SERVER,
                              IID_IShellLinkW, reinterpret_cast<void**>(&link)))) {
    return false;
  }
  link->SetPath(target.c_str());
  link->SetWorkingDirectory(workingDir.c_str());
  link->SetDescription(description.c_str());
  link->SetIconLocation(target.c_str(), 0);

  IPersistFile* file = nullptr;
  bool ok = false;
  if (SUCCEEDED(link->QueryInterface(IID_IPersistFile,
                                     reinterpret_cast<void**>(&file)))) {
    ok = SUCCEEDED(file->Save(shortcutPath.c_str(), TRUE));
    file->Release();
  }
  link->Release();
  return ok;
}

std::wstring StartMenuShortcutPath() {
  wchar_t path[MAX_PATH]{};
  if (FAILED(SHGetFolderPathW(nullptr, CSIDL_COMMON_PROGRAMS, nullptr,
                              SHGFP_TYPE_CURRENT, path))) {
    return std::wstring();
  }
  std::wstring shortcut(path);
  shortcut += L"\\";
  shortcut += kAppName;
  shortcut += L".lnk";
  return shortcut;
}

void WriteUninstallRegistry(const std::wstring& directory) {
  HKEY key = nullptr;
  if (RegCreateKeyExW(HKEY_LOCAL_MACHINE, kUninstallKey, 0, nullptr, 0,
                      KEY_WRITE, nullptr, &key, nullptr) != ERROR_SUCCESS) {
    return;
  }

  const std::wstring exe = directory + L"\\shubka_browser.exe";
  const std::wstring uninstaller = directory + L"\\uninstaller.exe";
  const std::wstring uninstallCommand = L"\"" + uninstaller + L"\"";
  const DWORD noModify = 1;

  auto setString = [key](const wchar_t* name, const std::wstring& value) {
    RegSetValueExW(key, name, 0, REG_SZ,
                   reinterpret_cast<const BYTE*>(value.c_str()),
                   static_cast<DWORD>((value.size() + 1) * sizeof(wchar_t)));
  };

  setString(L"DisplayName", kAppName);
  setString(L"DisplayVersion", kAppVersion);
  setString(L"Publisher", L"Shubka");
  setString(L"InstallLocation", directory);
  setString(L"DisplayIcon", exe);
  setString(L"UninstallString", uninstallCommand);
  RegSetValueExW(key, L"NoModify", 0, REG_DWORD,
                 reinterpret_cast<const BYTE*>(&noModify), sizeof(noModify));
  RegSetValueExW(key, L"NoRepair", 0, REG_DWORD,
                 reinterpret_cast<const BYTE*>(&noModify), sizeof(noModify));
  RegCloseKey(key);
}

void PostStatus(float progress, const std::wstring& text) {
  auto* payload = new std::pair<float, std::wstring>(progress, text);
  PostMessageW(g_hwnd, WM_APP + 1, 0, reinterpret_cast<LPARAM>(payload));
}

void LogLine(const std::string& text) {
  wchar_t temp[MAX_PATH]{};
  if (!GetTempPathW(MAX_PATH, temp)) return;
  std::wstring path = temp;
  path += L"shubka_setup.log";
  FILE* file = nullptr;
  _wfopen_s(&file, path.c_str(), L"a");
  if (!file) return;
  fprintf(file, "%s\n", text.c_str());
  fclose(file);
}

bool ExtractPayload(const std::wstring& directory) {
  wchar_t self[MAX_PATH]{};
  GetModuleFileNameW(nullptr, self, MAX_PATH);

  mz_zip_archive zip{};
  const char* pathUtf8 = nullptr;
  char narrow[MAX_PATH * 4]{};
  WideCharToMultiByte(CP_UTF8, 0, self, -1, narrow, sizeof(narrow), nullptr, nullptr);
  pathUtf8 = narrow;

  if (!mz_zip_reader_init_file_v2(&zip, pathUtf8, 0, g_payload.offset,
                                  g_payload.size)) {
      LogLine("init_file_v2 failed for " + std::to_string(g_payload.offset) + "/" + std::to_string(g_payload.size));
    PostStatus(0, L"Не удалось открыть архив установщика");
    return false;
  }

  const mz_uint total = mz_zip_reader_get_num_files(&zip);
  PostStatus(0.02f, L"Распаковка файлов…");

  for (mz_uint i = 0; i < total; ++i) {
    mz_zip_archive_file_stat stat{};
    if (!mz_zip_reader_file_stat(&zip, i, &stat)) continue;

    std::string name = stat.m_filename;
    // Drop the leading archive folder ("windows-portable/").
    const std::string prefix = "windows-portable/";
    if (name.compare(0, prefix.size(), prefix) == 0) {
      name = name.substr(prefix.size());
    }
    if (name.empty() || name.find("..") != std::string::npos) continue;

    std::wstring wide(name.begin(), name.end());
    for (auto& ch : wide) {
      if (ch == '/') ch = '\\';
    }
    const std::wstring target = directory + L"\\" + wide;

    if (stat.m_is_directory) {
      std::error_code ec;
      fs::create_directories(target, ec);
    } else {
      std::error_code ec;
      fs::create_directories(fs::path(target).parent_path(), ec);
      if (!mz_zip_reader_extract_to_file(&zip, i, 
              [&] {
                char buffer[MAX_PATH * 4]{};
                WideCharToMultiByte(CP_UTF8, 0, target.c_str(), -1, buffer,
                                    sizeof(buffer), nullptr, nullptr);
                return std::string(buffer);
              }().c_str(),
              0)) {
        mz_zip_reader_end(&zip);
        LogLine("extract failed");
        PostStatus(0, L"Ошибка распаковки: " + wide);
        return false;
      }
    }

    if ((i % 24) == 0 || i + 1 == total) {
      const float progress = 0.02f + 0.9f * (static_cast<float>(i + 1) / total);
      PostStatus(progress, L"Распаковка файлов… " +
                               std::to_wstring((i + 1) * 100 / (total ? total : 1)) +
                               L"%");
    }
  }

  mz_zip_reader_end(&zip);
  return true;
}

void InstallWorker(std::wstring directory) {
  const bool extracted = ExtractPayload(directory);
  if (!extracted) {
    PostMessageW(g_hwnd, WM_APP + 2, 0, 0);
    return;
  }

  PostStatus(0.94f, L"Создание ярлыков…");
  const std::wstring exe = directory + L"\\shubka_browser.exe";
  if (g_shortcutStartMenu) {
    const std::wstring shortcut = StartMenuShortcutPath();
    if (!shortcut.empty()) {
      CreateShortcut(exe, directory, shortcut, L"Shubka Browser");
    }
  }

  PostStatus(0.97f, L"Регистрация в системе…");
  WriteUninstallRegistry(directory);

  // Старый профиль рядом с .exe (мог появиться при запуске от администратора)
  // больше не используется — удаляем, чтобы не путать движок.
  std::error_code profile_error;
  fs::remove_all(directory + L"\\shubka_browser.exe.WebView2", profile_error);

  PostStatus(1.0f, L"Готово");
  PostMessageW(g_hwnd, WM_APP + 3, 0, 0);
}

// ---------------------------------------------------------------- actions

void StartInstall() {
  if (g_phase == Phase::Working) return;

  wchar_t buffer[MAX_PATH]{};
  GetWindowTextW(g_edit, buffer, MAX_PATH);
  std::wstring directory = buffer;
  if (directory.empty()) {
    g_error = L"Укажите папку установки";
    InvalidateRect(g_hwnd, nullptr, TRUE);
    return;
  }

  g_error.clear();
  g_phase = Phase::Working;
  g_progress = 0.0f;
  g_status = L"Подготовка…";
  InvalidateRect(g_hwnd, nullptr, TRUE);

  std::thread(InstallWorker, directory).detach();
}

void BrowseFolder() {
  BROWSEINFOW info{};
  info.hwndOwner = g_hwnd;
  info.lpszTitle = L"Выберите папку для установки Shubka Browser";
  info.ulFlags = BIF_RETURNONLYFSDIRS | BIF_NEWDIALOGSTYLE;
  LPITEMIDLIST item = SHBrowseForFolderW(&info);
  if (!item) return;
  wchar_t path[MAX_PATH]{};
  if (SHGetPathFromIDListW(item, path)) {
    SetWindowTextW(g_edit, path);
  }
  CoTaskMemFree(item);
}

bool PointIn(const RECT& rect, POINT point) {
  return point.x >= rect.left && point.x <= rect.right && point.y >= rect.top &&
         point.y <= rect.bottom;
}

LRESULT HandleHitTest(POINT screenPoint) {
  POINT client = screenPoint;
  ScreenToClient(g_hwnd, &client);
  if (PointIn(g_layout.close, client)) return HTCLIENT;
  // Allow dragging the window by its top strip and margins.
  if (client.y < 60 || client.x < 40 || client.x > kWidth - 40) return HTCAPTION;
  return HTCLIENT;
}

void ApplyFont() {
  if (!g_uiFont) {
    g_uiFont = CreateFontW(-15, 0, 0, 0, FW_NORMAL, FALSE, FALSE, FALSE,
                           DEFAULT_CHARSET, OUT_DEFAULT_PRECIS,
                           CLIP_DEFAULT_PRECIS, CLEARTYPE_QUALITY,
                           DEFAULT_PITCH | FF_DONTCARE, L"Segoe UI");
  }
  SendMessageW(g_edit, WM_SETFONT, reinterpret_cast<WPARAM>(g_uiFont), TRUE);
}

LRESULT CALLBACK WindowProc(HWND hwnd, UINT message, WPARAM wparam,
                            LPARAM lparam) {
  switch (message) {
    case WM_CREATE: {
      g_hwnd = hwnd;
      UpdateLayout();

      wchar_t programFiles[MAX_PATH]{};
      if (SUCCEEDED(SHGetFolderPathW(nullptr, CSIDL_PROGRAM_FILES, nullptr,
                                     SHGFP_TYPE_CURRENT, programFiles))) {
        g_installDir = std::wstring(programFiles) + L"\\" + kAppName;
      } else {
        g_installDir = L"C:\\Program Files\\" + std::wstring(kAppName);
      }

      g_edit = CreateWindowExW(0, L"EDIT", g_installDir.c_str(),
                               WS_CHILD | WS_VISIBLE | ES_AUTOHSCROLL, 326, 82,
                               318, 26, hwnd, nullptr, nullptr, nullptr);
      ApplyFont();
      g_editBrush = CreateSolidBrush(RGB(26, 26, 34));
      return 0;
    }

    case WM_APP + 1: {
      auto* payload = reinterpret_cast<std::pair<float, std::wstring>*>(lparam);
      g_progress = payload->first;
      g_status = payload->second;
      delete payload;
      InvalidateRect(hwnd, nullptr, FALSE);
      return 0;
    }

    case WM_APP + 2: {
      g_phase = Phase::Failed;
      if (g_error.empty()) g_error = L"Установка не завершена. Проверьте права и свободное место.";
      InvalidateRect(hwnd, nullptr, FALSE);
      return 0;
    }

    case WM_APP + 3: {
      g_phase = Phase::Done;
      g_progress = 1.0f;
      g_status = L"Установка завершена";
      InvalidateRect(hwnd, nullptr, FALSE);
      if (g_launchAfterInstall) {
        wchar_t buffer[MAX_PATH]{};
        GetWindowTextW(g_edit, buffer, MAX_PATH);
        std::wstring directory(buffer);
        std::wstring exe = directory + L"\\shubka_browser.exe";
        // Запускаем через проводник: он работает от имени пользователя, поэтому
        // браузер не получит права администратора от установщика.
        std::wstring command = L"\"" + exe + L"\"";
        ShellExecuteW(nullptr, L"open", L"explorer.exe", command.c_str(),
                      directory.c_str(), SW_SHOWNORMAL);
      }
      return 0;
    }

    case WM_PAINT:
      Paint(hwnd);
      return 0;

    case WM_ERASEBKGND:
      return 1;

    case WM_NCHITTEST: {
      POINT point{GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam)};
      return HandleHitTest(point);
    }

    case WM_MOUSEMOVE: {
      POINT point{GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam)};
      const bool hoverInstall = PointIn(g_layout.install, point) && g_phase != Phase::Working;
      const bool hoverBrowse = PointIn(g_layout.browse, point);
      const bool hoverClose = PointIn(g_layout.close, point);
      if (hoverInstall != g_hoverInstall || hoverBrowse != g_hoverBrowse ||
          hoverClose != g_hoverClose) {
        g_hoverInstall = hoverInstall;
        g_hoverBrowse = hoverBrowse;
        g_hoverClose = hoverClose;
        InvalidateRect(hwnd, nullptr, FALSE);
      }
      TRACKMOUSEEVENT track{sizeof(track), TME_LEAVE, hwnd, 0};
      TrackMouseEvent(&track);
      return 0;
    }

    case WM_MOUSELEAVE:
      g_hoverInstall = g_hoverBrowse = g_hoverClose = false;
      InvalidateRect(hwnd, nullptr, FALSE);
      return 0;

    case WM_LBUTTONDOWN: {
      POINT point{GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam)};
      if (PointIn(g_layout.close, point)) {
        PostMessageW(hwnd, WM_CLOSE, 0, 0);
      } else if (PointIn(g_layout.browse, point)) {
        BrowseFolder();
      } else if (PointIn(g_layout.checkStart, point)) {
        g_shortcutStartMenu = !g_shortcutStartMenu;
        InvalidateRect(hwnd, nullptr, FALSE);
      } else if (PointIn(g_layout.checkLaunch, point)) {
        g_launchAfterInstall = !g_launchAfterInstall;
        InvalidateRect(hwnd, nullptr, FALSE);
      } else if (PointIn(g_layout.install, point)) {
        StartInstall();
      }
      return 0;
    }

    case WM_CTLCOLOREDIT: {
      HDC dc = reinterpret_cast<HDC>(wparam);
      SetTextColor(dc, RGB(245, 243, 255));
      SetBkColor(dc, RGB(26, 26, 34));
      return reinterpret_cast<LRESULT>(g_editBrush);
    }

    case WM_CLOSE:
      if (g_phase == Phase::Working) {
        const int answer = MessageBoxW(
            hwnd, L"Установка ещё не завершена. Прервать?", L"Shubka Browser",
            MB_ICONQUESTION | MB_YESNO);
        if (answer != IDYES) return 0;
      }
      DestroyWindow(hwnd);
      return 0;

    case WM_DESTROY:
      PostQuitMessage(0);
      return 0;
  }
  return DefWindowProcW(hwnd, message, wparam, lparam);
}

}  // namespace

int WINAPI wWinMain(HINSTANCE instance, HINSTANCE, PWSTR commandLine, int) {
  if (!ReadPayloadInfo(g_payload)) {
    MessageBoxW(nullptr,
                L"Файл установщика повреждён: не найден пакет с файлами браузера.",
                L"Shubka Browser", MB_ICONERROR | MB_OK);
    return 1;
  }

  // Hidden automation path: extract payload into a given folder and exit.
  if (commandLine && wcsstr(commandLine, L"--extract-to") != nullptr) {
    std::wstring target(commandLine);
    const size_t pos = target.find(L"--extract-to");
    target = target.substr(pos + wcslen(L"--extract-to"));
    while (!target.empty() && (target.front() == L' ' || target.front() == L'"')) {
      target.erase(target.begin());
    }
    while (!target.empty() && (target.back() == L' ' || target.back() == L'"')) {
      target.pop_back();
    }
    std::error_code ec;
    fs::create_directories(target, ec);
    const bool ok = ExtractPayload(target);
    return ok ? 0 : 2;
  }

  GdiplusStartupInput gdiplusInput;
  ULONG_PTR gdiplusToken = 0;
  GdiplusStartup(&gdiplusToken, &gdiplusInput, nullptr);

  CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  WNDCLASSEXW windowClass{sizeof(windowClass)};
  windowClass.lpfnWndProc = WindowProc;
  windowClass.hInstance = instance;
  windowClass.hCursor = LoadCursor(nullptr, IDC_ARROW);
  windowClass.lpszClassName = L"ShubkaBrowserSetupWindow";
  windowClass.hIcon = LoadIconW(instance, MAKEINTRESOURCEW(101));
  windowClass.hIconSm = windowClass.hIcon;
  RegisterClassExW(&windowClass);

  RECT workArea{};
  SystemParametersInfoW(SPI_GETWORKAREA, 0, &workArea, 0);
  const int x = workArea.left + ((workArea.right - workArea.left) - kWidth) / 2;
  const int y = workArea.top + ((workArea.bottom - workArea.top) - kHeight) / 2;

  HWND hwnd = CreateWindowExW(WS_EX_APPWINDOW, L"ShubkaBrowserSetupWindow",
                              kTitle, WS_POPUP | WS_MINIMIZEBOX | WS_SYSMENU,
                              x, y, kWidth, kHeight, nullptr, nullptr, instance,
                              nullptr);
  if (!hwnd) {
    GdiplusShutdown(gdiplusToken);
    return 1;
  }

  // Rounded window corners (Windows 11) plus classic region fallback.
  const DWORD cornerPreference = 2;  // DWMWCP_ROUND
  DwmSetWindowAttribute(hwnd, 33, &cornerPreference, sizeof(cornerPreference));

  ShowWindow(hwnd, SW_SHOW);
  UpdateWindow(hwnd);

  MSG message{};
  while (GetMessageW(&message, nullptr, 0, 0)) {
    TranslateMessage(&message);
    DispatchMessageW(&message);
  }

  CoUninitialize();
  GdiplusShutdown(gdiplusToken);
  return 0;
}

