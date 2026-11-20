#!/usr/bin/env zsh
set -e
setopt +o nomatch 2>/dev/null || true

killall "apps.mac" 2>/dev/null || true
killall AppsDotMac 2>/dev/null || true

export SDKROOT=$(xcrun --show-sdk-path)
if [[ "$SDKROOT" == *"/CommandLineTools/"* ]] && \
   [ ! -f "/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/libSwiftUIMacros.dylib" ] && \
   [ -d "/Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk" ]; then
    export SDKROOT="/Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk"
fi

BUILD_DIR="/tmp/appsdotmac-build"
echo "🔨 Building apps.mac (Release)..."
swift build -c release --build-path "$BUILD_DIR"

APP_NAME="apps.mac"
APP_DIR="${APP_NAME}.app"
CONTENTS_DIR="${APP_DIR}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"

echo "📦 Assembling ${APP_DIR}..."
rm -rf "${APP_DIR}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}/Fonts" "${RESOURCES_DIR}/Images"

cp "${BUILD_DIR}/release/AppsDotMac" "${MACOS_DIR}/${APP_NAME}"
chmod +x "${MACOS_DIR}/${APP_NAME}"

if [ -f "AppIcon.icns" ]; then
    cp "AppIcon.icns" "${RESOURCES_DIR}/AppIcon.icns"
fi

if [ -d "Resources/Fonts" ]; then
    cp -r Resources/Fonts/* "${RESOURCES_DIR}/Fonts/"
fi

if [ -d "Resources/Images" ]; then
    cp -r Resources/Images/* "${RESOURCES_DIR}/Images/"
fi

cat <<EOF > "${CONTENTS_DIR}/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>apps.mac</string>
    <key>CFBundleDisplayName</key>
    <string>apps.mac</string>
    <key>CFBundleIdentifier</key>
    <string>com.appsdotmac.launcher</string>
    <key>CFBundleVersion</key>
    <string>1.0.0</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleExecutable</key>
    <string>apps.mac</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
    <key>NSRequiresAquaSystemAppearance</key>
    <false/>
</dict>
</plist>
EOF

echo -n "APPL????" > "${CONTENTS_DIR}/PkgInfo"
codesign --force --deep --sign - "${APP_DIR}" 2>/dev/null || true

echo "✨ Successfully built ${APP_DIR} — run: open ${APP_DIR}"
