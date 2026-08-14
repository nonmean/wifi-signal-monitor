#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export TMPDIR="$PWD/.tmp"
mkdir -p .tmp .modcache
swiftc -O -parse-as-library -module-cache-path .modcache -sdk "$(xcrun --show-sdk-path)" \
  -o .tmp/bench \
  Sources/Shared/Models.swift Sources/Shared/Paths.swift Sources/Shared/Aggregation.swift \
  Sources/Shared/HistoryStore.swift Sources/App/WifiMonitor.swift scripts/bench.swift \
  -framework CoreWLAN
.tmp/bench
