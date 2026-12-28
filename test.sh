#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
TMP=$(mktemp -d /private/tmp/faxina-test.XXXXXX)
trap 'chmod -R u+rwx "$TMP" 2>/dev/null || true; rm -rf "$TMP"' EXIT
mkdir -p "$TMP/home"
BIN="$TMP/testes"
swiftc -parse-as-library Sources/Engine.swift Sources/Catalog.swift Sources/ProjetosScanner.swift Tests/Testes.swift -o "$BIN"
HOME="$TMP/home" "$BIN"
