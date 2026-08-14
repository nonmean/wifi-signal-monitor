#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

VERSION="1.0.0"
APP="WifiSignalMonitor.app"
DIST="$PWD/dist"
STAGE="$DIST/stage"

# Optional proper code signing (removes Gatekeeper warnings on other Macs):
#   DEVELOPER_ID="Developer ID Application: Your Name (TEAMID)" ./make-installer.sh
DEVELOPER_ID="${DEVELOPER_ID:-}"

echo "==> Building app"
./build.sh

if [ -n "$DEVELOPER_ID" ]; then
  echo "==> Re-signing with Developer ID: $DEVELOPER_ID"
  codesign --force --deep --sign "$DEVELOPER_ID" "build/$APP"
fi

echo "==> Staging installer contents"
rm -rf "$DIST"
mkdir -p "$STAGE"
cp -R "build/$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"

cat > "$STAGE/README.txt" <<EOF
WiFi Signal Monitor $VERSION

INSTALL
  Drag "WifiSignalMonitor.app" into the Applications folder
  (or install the .pkg variant — it installs to /Applications for you).

FIRST RUN
  Open the app once. It appears in the menu bar and starts recording signal
  history immediately. On first run it installs a login item (LaunchAgent) so
  monitoring keeps running after you log out or reboot. Toggle this under the
  menu bar popover: Start at login.

WIDGET
  System Settings -> Desktop & Dock -> Widgets -> search "Wi-Fi Signal" -> add.
  The widget needs the app to be running to feed it data.

GATEKEEPER (only if the file was downloaded from the internet)
  If macOS says the developer cannot be verified, right-click the app and
  choose Open -> Open, or run in a terminal:
      xattr -dr com.apple.quarantine /Applications/WifiSignalMonitor.app

UNINSTALL
      pkill -x WifiSignalMonitor || true
      rm -f ~/Library/LaunchAgents/com.wifisignal.monitor.plist
      rm -rf ~/Library/Application\ Support/WifiSignalMonitor
      rm -rf ~/Library/Containers/com.wifisignal.monitor.widget
      rm -rf /Applications/WifiSignalMonitor.app
EOF

DMG="$DIST/WiFiSignalMonitor-$VERSION.dmg"
PKG="$DIST/WiFiSignalMonitor-$VERSION.pkg"
ZIP="$DIST/WiFiSignalMonitor-$VERSION.zip"

echo "==> Creating DMG ($DMG)"
hdiutil create -volname "WiFi Signal Monitor" -srcfolder "$STAGE" -ov -format UDZO "$DMG"

echo "==> Creating installer package ($PKG)"
if [ -n "$DEVELOPER_ID" ]; then
  pkgbuild --component "build/$APP" --install-location /Applications \
    --identifier "com.wifisignal.monitor.pkg" --version "$VERSION" \
    --sign "$DEVELOPER_ID" "$PKG"
else
  pkgbuild --component "build/$APP" --install-location /Applications \
    --identifier "com.wifisignal.monitor.pkg" --version "$VERSION" "$PKG"
fi

echo "==> Creating ZIP fallback ($ZIP)"
ditto -c -k --keepParent "build/$APP" "$ZIP"

rm -rf "$STAGE"

echo "==> Verifying"
hdiutil verify "$DMG"
pkgutil --payload-files "$PKG" | sed -n '1,5p'
echo "---"
ls -lh "$DIST"
echo ""
echo "Installers ready:"
echo "  DMG (drag to /Applications): $DMG"
echo "  PKG (double-click installer): $PKG"
echo "  ZIP (plain archive): $ZIP"
