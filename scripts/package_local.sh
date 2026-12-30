#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "${REPO_DIR}"

APP_NAME="ScratchCalc"
DMG_NAME="ScratchCalc-macOS.dmg"
STAGE_DIR="$(mktemp -d /tmp/ScratchCalc-pkg.XXXXXX)"
trap 'rm -rf "${STAGE_DIR}"' EXIT

APP_DIR="${STAGE_DIR}/${APP_NAME}.app"

echo "==> Building ${APP_NAME} (release, arm64)..."
TMPDIR=/tmp CLANG_MODULE_CACHE_PATH=/tmp/clang-cache swift build -c release --disable-sandbox --arch arm64

echo "==> Assembling ${APP_NAME}.app..."
mkdir -p "${APP_DIR}/Contents/MacOS"
mkdir -p "${APP_DIR}/Contents/Resources"

BIN_PATH="$(TMPDIR=/tmp CLANG_MODULE_CACHE_PATH=/tmp/clang-cache swift build -c release --disable-sandbox --arch arm64 --show-bin-path)/${APP_NAME}"
cp "${BIN_PATH}" "${APP_DIR}/Contents/MacOS/${APP_NAME}"
chmod +x "${APP_DIR}/Contents/MacOS/${APP_NAME}"

echo "==> Generating AppIcon.icns..."
TMPDIR=/tmp CLANG_MODULE_CACHE_PATH=/tmp/clang-cache swift scripts/generate_icon.swift "${APP_DIR}/Contents/Resources/AppIcon.icns"

cat > "${APP_DIR}/Contents/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>zh_CN</string>
  <key>CFBundleExecutable</key>
  <string>ScratchCalc</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleIdentifier</key>
  <string>io.github.ksafdsaf.scratchcalc</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>ScratchCalc</string>
  <key>CFBundleDisplayName</key>
  <string>ScratchCalc</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>15.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSPrincipalClass</key>
  <string>NSApplication</string>
</dict>
</plist>
EOF

echo "==> Ad-hoc signing ${APP_NAME}.app..."
xattr -cr "${APP_DIR}"
codesign --force --deep --sign - "${APP_DIR}"

echo "==> Packaging ${DMG_NAME}..."
mkdir -p "${STAGE_DIR}/dmg-staging"
cp -R "${APP_DIR}" "${STAGE_DIR}/dmg-staging/"
ln -s /Applications "${STAGE_DIR}/dmg-staging/Applications"

rm -rf build "${DMG_NAME}"
mkdir -p build
cp -R "${APP_DIR}" "build/${APP_NAME}.app"

hdiutil create -volname "${APP_NAME}" \
  -srcfolder "${STAGE_DIR}/dmg-staging" \
  -ov -format UDZO \
  "${STAGE_DIR}/${DMG_NAME}"

cp "${STAGE_DIR}/${DMG_NAME}" "${REPO_DIR}/${DMG_NAME}"

echo "==> Done!"
ls -lh "${REPO_DIR}/${DMG_NAME}"
