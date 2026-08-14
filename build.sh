#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

BUNDLE_ID="com.wifisignal.monitor"
WIDGET_BUNDLE_ID="com.wifisignal.monitor.widget"
TARGET="arm64-apple-macos15.0"
SDK="$(xcrun --show-sdk-path)"
ROOT="$(pwd)"
BUILD="$ROOT/build"
APP="$BUILD/WifiSignalMonitor.app"
APPEX="$APP/Contents/PlugIns/WifiSignalWidget.appex"
MODCACHE="$ROOT/.modcache"
TMP="$ROOT/.tmp"

mkdir -p "$MODCACHE" "$TMP" "$BUILD"
export TMPDIR="$TMP"

echo "==> Generating app icon"
swift -module-cache-path "$MODCACHE" scripts/make_icon.swift "$BUILD" >/dev/null
iconutil -c icns "$BUILD/AppIcon.iconset" -o "$BUILD/AppIcon.icns"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APPEX/Contents/MacOS"

echo "==> Compiling app (swiftc)"
swiftc -target "$TARGET" -sdk "$SDK" -module-cache-path "$MODCACHE" -O   Sources/Shared/*.swift Sources/App/*.swift Sources/App/UI/*.swift   -framework AppKit -framework SwiftUI -framework CoreWLAN -framework CoreLocation   -framework Charts -framework WidgetKit   -o "$APP/Contents/MacOS/WifiSignalMonitor"

echo "==> Compiling widget extension (swiftc)"
swiftc -target "$TARGET" -sdk "$SDK" -module-cache-path "$MODCACHE" -O   Sources/Shared/*.swift Sources/Widget/*.swift   -framework AppKit -framework SwiftUI -framework Charts -framework WidgetKit   -o "$APPEX/Contents/MacOS/WifiSignalWidget"

cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/WidgetInfo.plist "$APPEX/Contents/Info.plist"
cp "$BUILD/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"

echo "==> Signing (ad-hoc)"
# The widget extension MUST carry the app-sandbox entitlement — PlugInKit
# rejects unsandboxed plug-ins, which keeps the widget out of the gallery.
codesign --force --sign - --entitlements Resources/WidgetEntitlements.plist "$APPEX"
codesign --force --sign - "$APP"

echo ""
echo "Built: $APP"
echo "Launch it, then add the "Wi-Fi Signal" widget via System Settings > Desktop & Dock > Widgets."
