#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
checks_dir=$(mktemp -d "${TMPDIR:-/tmp}/ividipoker-native.XXXXXX")
xcrun swiftc -parse-as-library -O -module-cache-path "$checks_dir/modules" \
  iVidiPoker/Core/Models.swift iVidiPoker/Core/PokerEngine.swift NativeChecks/Main.swift \
  -o "$checks_dir/checks"
"$checks_dir/checks"
