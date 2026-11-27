@echo off
REM ============================================================================
REM Kurichiyar Matrimony - Secure Production Release Build Script
REM
REM Enables:
REM 1. Dart Code Obfuscation (--obfuscate)
REM 2. Debug Symbol Stripping (--split-debug-info)
REM 3. Android R8 / Proguard Resource Shrinking & Minification
REM 4. Target ABI Filtering
REM ============================================================================

setlocal enabledelayedexpansion

echo ===================================================
echo [Kurichiyar Matrimony] Starting Secure Release Build
echo ===================================================

set SYMBOLS_DIR=build\app\outputs\symbols\%date:~-4,4%%date:~-10,2%%date:~-7,2%
if not exist "%SYMBOLS_DIR%" mkdir "%SYMBOLS_DIR%"

echo [1/3] Building Secure Obfuscated Android AppBundle (Play Store)...
call flutter build appbundle --release --obfuscate --split-debug-info="%SYMBOLS_DIR%\bundle"
if %ERRORLEVEL% neq 0 (
    echo [ERROR] Failed to build AppBundle!
    exit /b %ERRORLEVEL%
)

echo [2/3] Building Secure Obfuscated Android APK (Direct Release)...
call flutter build apk --release --obfuscate --split-debug-info="%SYMBOLS_DIR%\apk"
if %ERRORLEVEL% neq 0 (
    echo [ERROR] Failed to build APK!
    exit /b %ERRORLEVEL%
)

echo [3/3] Building Secure Web Bundle...
call flutter build web --release
if %ERRORLEVEL% neq 0 (
    echo [ERROR] Failed to build Web bundle!
    exit /b %ERRORLEVEL%
)

echo ===================================================
echo [SUCCESS] Secure builds created successfully!
echo Symbol files stored in: %SYMBOLS_DIR%
echo Android APK: build\app\outputs\flutter-apk\app-release.apk
echo Android AppBundle: build\app\outputs\bundle\release\app-release.aab
echo ===================================================

endlocal
