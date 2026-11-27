#!/usr/bin/env bash
# ==============================================================================
# Kurichiyar Matrimony - Secure Production Release Build Script (Unix/CI)
#
# Enables:
# 1. Dart Code Obfuscation (--obfuscate)
# 2. Debug Symbol Stripping (--split-debug-info)
# 3. Android R8 / Proguard Resource Shrinking & Minification
# ==============================================================================

set -e

echo "==================================================="
echo "[Kurichiyar Matrimony] Starting Secure Release Build"
echo "==================================================="

DATE_TAG=$(date +"%Y%m%d_%H%M%S")
SYMBOLS_DIR="build/app/outputs/symbols/${DATE_TAG}"
mkdir -p "${SYMBOLS_DIR}/bundle" "${SYMBOLS_DIR}/apk"

echo "[1/3] Building Secure Obfuscated Android AppBundle..."
flutter build appbundle --release --obfuscate --split-debug-info="${SYMBOLS_DIR}/bundle"

echo "[2/3] Building Secure Obfuscated Android APK..."
flutter build apk --release --obfuscate --split-debug-info="${SYMBOLS_DIR}/apk"

echo "[3/4] Building Secure Web Bundle..."
flutter build web --release

if [[ "$OSTYPE" == "darwin"* ]]; then
  echo "[4/4] Building Secure Obfuscated iOS Archive..."
  mkdir -p "${SYMBOLS_DIR}/ipa"
  flutter build ipa --release --obfuscate --split-debug-info="${SYMBOLS_DIR}/ipa" --no-codesign || echo "Skipping iOS code signing"
fi

echo "==================================================="
echo "[SUCCESS] Secure builds created successfully!"
echo "Symbol files stored in: ${SYMBOLS_DIR}"
echo "==================================================="
