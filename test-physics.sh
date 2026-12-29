#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
out="$(mktemp -d)"
trap 'rm -rf "$out"' EXIT
xcrun swiftc EndzoneFlick/Physics.swift Tests/ShotFixture.swift Tests/main.swift -o "$out/physics-tests"
"$out/physics-tests"
