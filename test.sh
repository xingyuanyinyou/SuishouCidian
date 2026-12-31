#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build/tests
xcrun swiftc -module-cache-path "$PWD/build/tests/ModuleCache" \
  Sources/{Convert,Calculator,Rates}.swift Tests/main.swift -o build/tests/run-tests
build/tests/run-tests
