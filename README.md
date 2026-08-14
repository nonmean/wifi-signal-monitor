# WiFi Signal Monitor

A native macOS menu-bar app **and** desktop widget that monitors your Wi-Fi
signal strength (RSSI), records it continuously, and keeps **7 days** of
history — with a live chart in both the menu-bar popover and the widget.

Built entirely with the Command Line Tools — **no Xcode required**.

## Features

- **Continuous monitoring** — samples RSSI / noise / channel / link rate via
  CoreWLAN (default every 5 s, configurable 1–60 s).
- **7-day history** — per-day JSONL files, pruned automatically; survives
  reboots because the app starts at login via a LaunchAgent.
- **Menu bar widget** — colored 4-bar signal icon (green/yellow/orange/red),
  optional dBm readout, popover with live stats + 7-day / 24-hour chart.
- **Desktop / Notification Center widget** — WidgetKit extension showing
  current signal plus a 7-day history chart (small / medium / large /
  accessory sizes). The app refreshes the widget's timeline while it runs.
- **No sandbox headaches** — the app is unsandboxed and mirrors a small JSON
  summary into the widget's own container, which is the only place a sandboxed
  widget may read.

## Requirements

- macOS 15 or later (arm64; built and tested on macOS 26)
- Xcode Command Line Tools (`xcode-select --install`)

## Build & Run

```bash
./build.sh          # compiles and ad-hoc signs build/WifiSignalMonitor.app
open build/WifiSignalMonitor.app
```

The app appears in the menu bar (a Wi-Fi bars icon). Click it to open the
popover. On first launch it installs a LaunchAgent so monitoring keeps running
after login (toggle in the popover).

## Installer

`./make-installer.sh` produces three distribution files in `dist/`:

| File | What it is | Use |
| --- | --- | --- |
| `WiFiSignalMonitor-1.0.0.dmg` | Disk image with the app + an `Applications` shortcut | Copy to the other Mac, double-click, drag the app into **Applications** |
| `WiFiSignalMonitor-1.0.0.pkg` | macOS Installer package | Copy to the other Mac, double-click — installs to `/Applications` automatically |
| `WiFiSignalMonitor-1.0.0.zip` | Plain archive | Copy over network/USB and unzip anywhere |

On the target machine:

1. Install the app (DMG drag, PKG double-click, or unzip).
2. Open the app once — it appears in the menu bar, starts recording, and
   installs its login item (LaunchAgent) so history is kept across reboots.
3. Add the **Wi-Fi Signal** widget: **System Settings → Desktop & Dock →
   Widgets**.

> **Gatekeeper.** The app is ad-hoc signed (no Apple Developer ID), so if the
> files were downloaded from the internet the first launch may be blocked.
> Right-click the app → **Open** → **Open**, or run:
> ```bash
> xattr -dr com.apple.quarantine /Applications/WifiSignalMonitor.app
> ```
> To distribute without warnings, sign with your Developer ID and re-run the
> installer script:
> ```bash
> DEVELOPER_ID="Developer ID Application: Your Name (TEAMID)" ./make-installer.sh
> ```

### Add the widget

1. Keep the app running (it feeds the widget).
2. Open **System Settings → Desktop & Dock → Widgets** (or Notification Center
   edit mode).
3. Search for **Wi-Fi Signal** and add it; place it on the desktop.

The widget shows "No data yet" until the app has written at least one summary
(within the first minute of running). It refreshes every ~30 minutes, and the
app triggers a refresh every 15 minutes while it is running.

## How it works

| Piece | Role |
| --- | --- |
| `Sources/App` | menu-bar app: `WifiMonitor` (CoreWLAN) → `Sampler` → `HistoryStore` |
| `Sources/Shared` | models, per-day JSONL store (7-day retention), aggregation, shared SwiftUI views |
| `Sources/Widget` | WidgetKit `TimelineProvider` + widget views |
| `build.sh` | compiles both targets with `swiftc`, assembles the `.app` bundle, ad-hoc signs |

Data locations:

- History: `~/Library/Application Support/WifiSignalMonitor/history/history-YYYY-MM-DD.jsonl`
- Current snapshot: `…/WifiSignalMonitor/current.json`
- Widget payload mirror: `~/Library/Containers/com.wifisignal.monitor.widget/Data/Library/Application Support/WifiSignalMonitor/summary.json`
- LaunchAgent: `~/Library/LaunchAgents/com.wifisignal.monitor.plist`
- Logs: `…/WifiSignalMonitor/logs/`

## Privacy

Signal strength is read locally and never leaves your Mac. The Wi-Fi **network
name** is hidden by default: since macOS 15, reading the SSID requires Location
permission, so it is only fetched if you enable **Show network name** in the
popover (a system prompt will appear once).

## Troubleshooting

- **Widget says "No data yet"** — the app must run at least once and the
  widget needs its first timeline refresh; right-click the widget and choose
  *Update Widget*, or wait up to 30 minutes.
- **Widget data looks stale** — the app writes a fresh summary every minute;
  if the app is quit, sampling stops (re-enable *Start at login*).
- **SSID shows "—"** — enable *Show network name* in the popover and grant
  Location permission in System Settings → Privacy & Security → Location
  Services.
- **Moved the app?** — the LaunchAgent points at the old path; toggle *Start
  at login* off/on in the popover to re-install it.

## Uninstall

```bash
pkill -x WifiSignalMonitor || true
rm -f ~/Library/LaunchAgents/com.wifisignal.monitor.plist
rm -rf ~/Library/Application Support/WifiSignalMonitor
rm -rf ~/Library/Containers/com.wifisignal.monitor.widget
rm -rf build
```
