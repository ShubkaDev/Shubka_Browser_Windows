// Shubka Browser uninstaller.
// Removes the installed files, shortcuts and registry entries.

#include <windows.h>
#include <shellapi.h>
#include <shlobj.h>
#include <shlwapi.h>
#include <string>

#pragma comment(lib, "shell32.lib")
#pragma comment(lib, "shlwapi.lib")
#pragma comment(lib, "advapi32.lib")

namespace {

const wchar_t kAppName[] = L"Shubka Browser";
const wchar_t kUninstallKey[] =
    L"SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\ShubkaBrowser";

std::wstring ModuleDirectory() {
  wchar_t path[MAX_PATH]{};
  GetModuleFileNameW(nullptr, path, MAX_PATH);
  std::wstring full(path);
  const size_t slash = full.find_last_of(L"\\/");
  return slash == std::wstring::npos ? full : full.substr(0, slash);
}

std::wstring StartMenuShortcut() {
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

std::wstring DesktopShortcut() {
  wchar_t path[MAX_PATH]{};
  if (FAILED(SHGetFolderPathW(nullptr, CSIDL_COMMON_DESKTOPDIRECTORY, nullptr,
                              SHGFP_TYPE_CURRENT, path))) {
    return std::wstring();
  }
  std::wstring shortcut(path);
  shortcut += L"\\";
  shortcut += kAppName;
  shortcut += L".lnk";
  return shortcut;
}

void DeleteShortcut(const std::wstring& path) {
  if (!path.empty() && PathFileExistsW(path.c_str())) {
    DeleteFileW(path.c_str());
  }
}

void RemoveRegistry() {
  RegDeleteKeyW(HKEY_LOCAL_MACHINE, kUninstallKey);
  RegDeleteKeyW(HKEY_LOCAL_MACHINE, L"SOFTWARE\\Shubka");
}

// Schedules the current executable for deletion after it exits.
void ScheduleSelfDelete(const std::wstring& self) {
  std::wstring command = L"/c ping 127.0.0.1 -n 3 > nul & del /f /q \"";
  command += self;
  command += L"\"";
  ShellExecuteW(nullptr, L"open", L"cmd.exe", command.c_str(), nullptr,
                SW_HIDE);
}

}  // namespace

int WINAPI wWinMain(HINSTANCE, HINSTANCE, PWSTR, int) {
  const int answer = MessageBoxW(
      nullptr,
      L"Удалить Shubka Browser с этого компьютера?\n\n"
      L"Браузер, ярлыки и записи в системе будут удалены. "
      L"Ваши закладки, история и пароли сохранятся в профиле пользователя.",
      L"Удаление Shubka Browser", MB_ICONQUESTION | MB_YESNO | MB_DEFBUTTON2);
  if (answer != IDYES) return 0;

  const std::wstring directory = ModuleDirectory();

  DeleteShortcut(StartMenuShortcut());
  DeleteShortcut(DesktopShortcut());
  RemoveRegistry();

  // Remove installed files (skip the running uninstaller itself).
  wchar_t self[MAX_PATH]{};
  GetModuleFileNameW(nullptr, self, MAX_PATH);

  WIN32_FIND_DATAW data{};
  HANDLE find = FindFirstFileW((directory + L"\\*").c_str(), &data);
  if (find != INVALID_HANDLE_VALUE) {
    do {
      if (wcscmp(data.cFileName, L".") == 0 || wcscmp(data.cFileName, L"..") == 0)
        continue;
      const std::wstring item = directory + L"\\" + data.cFileName;
      if (_wcsicmp(item.c_str(), self) == 0) continue;
      if (data.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) {
        // Recursive removal of subfolders.
        std::wstring command = L"/c rmdir /s /q \"";
        command += item;
        command += L"\"";
        ShellExecuteW(nullptr, L"open", L"cmd.exe", command.c_str(), nullptr,
                      SW_HIDE);
      } else {
        SetFileAttributesW(item.c_str(), FILE_ATTRIBUTE_NORMAL);
        DeleteFileW(item.c_str());
      }
    } while (FindNextFileW(find, &data));
    FindClose(find);
  }

  // Remove the folder itself once files are gone, then the uninstaller.
  std::wstring cleanup = L"/c ping 127.0.0.1 -n 3 > nul & rmdir /s /q \"";
  cleanup += directory;
  cleanup += L"\"";
  ShellExecuteW(nullptr, L"open", L"cmd.exe", cleanup.c_str(), nullptr, SW_HIDE);

  MessageBoxW(nullptr,
              L"Shubka Browser удалён.\n\nСпасибо, что пользовались браузером!",
              L"Удаление завершено", MB_ICONINFORMATION | MB_OK);
  return 0;
}
