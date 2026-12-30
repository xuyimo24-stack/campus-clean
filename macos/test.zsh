#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
nice -n 15 swiftc -target "$(uname -m)-apple-macosx14.0" -swift-version 5 -parse-as-library Sources/Core.swift Sources/Tests.swift -o build/tests -framework AppKit
nice -n 15 ./build/tests
