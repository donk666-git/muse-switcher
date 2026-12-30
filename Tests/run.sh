#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
arch="$(uname -m)-apple-macos12.0"
xcrun swiftc -target "$arch" -typecheck Accounts.swift Layout.swift Switching.swift Bar.swift main.swift
xcrun swiftc -target "$arch" Accounts.swift Layout.swift Tests/Checks.swift -o "$temp/checks"
"$temp/checks"
