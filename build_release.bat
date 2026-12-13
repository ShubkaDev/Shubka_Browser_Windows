@echo off
chcp 65001 >nul
REM ============================================================
REM  Shubka Browser — сборка релизов (Android и Windows)
REM  Пакет: ru.shubka.browser
REM ============================================================
setlocal

set FLUTTER=C:\flutter\flutter\bin
set PATH=%FLUTTER%;%PATH%

echo === Shubka Browser: сборка ===
echo [1] Android APK (release, подписанный)
echo [2] Android app bundle (для Google Play)
echo [3] Windows (требует Visual Studio "Desktop development with C++")
set /p opt="Выберите [1/2/3]: "

if "%opt%"=="1" (
  flutter build apk --release
  if %errorlevel% neq 0 ( echo ОШИБКА сборки (проверьте FDK/ключи подписи) & goto :eof )
  echo.
  echo Готово: build\app\outputs\flutter-apk\app-release.apk
  goto :eof
)

if "%opt%"=="2" (
  flutter build appbundle --release
  echo Готово: build\app\outputs\bundle\release\app-release.aab
  goto :eof
)

if "%opt%"=="3" (
  flutter build windows --release
  echo Готово: build\windows\x64\runner\Release\shubka_browser.exe
  goto :eof
)

echo Неверный выбор.
endlocal