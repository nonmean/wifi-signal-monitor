# WiFi Signal Monitor

A native macOS **menu-bar app** (with an optional desktop widget) that
monitors your Wi-Fi signal strength (RSSI), records it continuously, and keeps
**4 weeks** of history — with live charts (24 hours / 7 days / 4 weeks) in the
menu-bar popover and in the widget.

Built entirely with the Command Line Tools — **no Xcode required**.

## Features

- **Continuous monitoring** — samples RSSI / noise / channel / link rate via
  CoreWLAN (default every 5 s, configurable 1–60 s).
- **4-week history** — per-day JSONL files, pruned automatically after 28 days; survives
  reboots because the app starts at login via a LaunchAgent.
- **Readable charts** — every chart is annotated with color-coded quality
  bands and words (**Poor / Fair / Good / Excellent**) next to the dBm axis.
- **Menu bar (top bar) widget** — colored 4-bar signal icon
  (green/yellow/orange/red), optional dBm readout, popover with live stats +
  7-day / 24-hour chart.
- **Desktop widget (optional)** — WidgetKit extension showing current signal
  plus a 7-day history chart (small / medium / large). The app refreshes the
  widget's timeline while it runs. *Note: on macOS 26 the widget gallery only
  accepts extensions that are signed with an Apple-issued certificate, so the
  widget may not appear unless the app is built with Xcode / a Developer ID;
  the menu bar tool always works.*
- **Also headless-capable** — the menu bar icon can be hidden with
  `--set-menu-bar off`; the app then runs invisibly (LaunchAgent) and is
  managed via the CLI (`--show` opens the chart window).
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

The app appears in the menu bar as a Wi-Fi bars icon; click it to open the
popover with live stats and the history chart. On first launch it installs a
LaunchAgent so monitoring keeps running after login.

## Resource usage & sampling rate

Measured on this machine (macOS 26, arm64) with the bundled benchmark
(`scripts/bench.swift`; run it yourself with `scripts/bench.sh`):

| Operation (per sample) | Cost |
| --- | --- |
| Wi-Fi snapshot (CoreWLAN) | ~7 ms |
| History append (JSONL) | ~95 µs |
| `current.json` write | ~250 µs |
| 7-day summary reload + aggregate (once a minute, background queue) | ~366 ms at 5 s sampling · ~30 ms at 60 s |

> The SSID `networksetup` fallback used to spawn a subprocess (~66 ms) on
> every sample; it is now gated behind *Show network name* and cached for a
> minute, so the default build never pays that cost.

Estimated steady-state cost by rate (sampling + the once-a-minute summary):

| Rate | Samples/day | Disk/day | CPU (est.) | Notes |
| --- | --- | --- | --- | --- |
| 1 s | 86,400 | ~9.5 MB | ~3–4 % | overkill unless you want 1-second charts |
| 5 s (default) | 17,280 | ~1.9 MB | ~0.7 % | best detail for the 24-hour chart |
| 15 s | 5,760 | ~0.6 MB | ~0.25 % | good laptop / battery balance |
| 30 s | 2,880 | ~0.3 MB | ~0.15 % | recommended on battery |
| 60 s | 1,440 | ~0.16 MB | ~0.06 % | minimal cost; 24-hour chart gets coarse |
| 3 min | 480 | ~0.05 MB | ~0.02 % | light; long-term trends |
| 5 min | 288 | ~0.03 MB | ~0.01 % | very light |
| 10 min | 144 | ~0.02 MB | ~0.01 % | minimal footprint; long-term only |

Things that affect the numbers:

- The **widget's 7-day chart uses 30-minute buckets**, so it looks identical at
  any rate; only the popover's 24-hour chart (1-minute buckets) benefits from
  faster sampling — at 60 s+ rates it shows one point per minute or less.
- The once-a-minute **summary reload cost scales with history size**, which is
  why 1 s sampling is expensive: it re-decodes ~600k samples per minute.
- **Energy:** every timer tick wakes the CPU. At 1–5 s the CPU rarely idles
  deeply; at 30–60 s the Mac can sleep between samples (better battery life on
  laptops).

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

### Managing the background agent (CLI)

The app binary doubles as a small CLI:

| Command | Effect |
| --- | --- |
| `... --status` | JSON: running state, current signal, history, settings |
| `... --show` | Open the chart/settings window (on the running instance) |
| `... --quit` | Stop the background app (until next login/launch) |
| `... --set-interval <secs>` | Change sampling rate (1–600) |
| `... --set-login on\|off` | Install/remove the launch-at-login agent |
| `... --set-menu-bar on\|off` | Show/hide the legacy menu bar icon |

Example:

```bash
APP=/Applications/WifiSignalMonitor.app/Contents/MacOS/WifiSignalMonitor
"$APP" --status
"$APP" --set-interval 30
"$APP" --show
```

### Add the widget

1. Keep the app running (it feeds the widget).
2. Open **System Settings → Desktop & Dock → Widgets** (or Notification Center
   edit mode).
3. Search for **Wi-Fi Signal** and add it; place it on the desktop.

> If the widget doesn't appear, the reason is code signing: macOS 26's widget
> system only caches widgets from apps with an Apple-issued certificate
> (Xcode/Developer ID builds). The ad-hoc-signed build in `dist/` registers
> with the system but the widget daemon refuses to cache it. Building the
> project with Xcode (or signing with a Developer ID via
> `DEVELOPER_ID="..." ./make-installer.sh`) makes the widget appear.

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

- History: `~/Library/Application Support/WifiSignalMonitor/history/history-YYYY-MM-DD.jsonl` (28-day retention)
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
