#!/bin/bash
# Prints the developer folder of the newest installed Xcode that has an iOS and a watchOS simulator
# matching its SDKs. The newest Xcode on GitHub's runners can come without simulators of its own.

set -euo pipefail

folder=$(cd "$(dirname "$0")" && pwd)
tool=$(mktemp -d)/tool
xcrun --sdk macosx swiftc -O "$folder/tool.swift" -o "$tool"

while read -r version app; do
    export DEVELOPER_DIR="$app/Contents/Developer"
    if ios=$(xcrun --sdk iphonesimulator --show-sdk-version 2>/dev/null) &&
        watch=$(xcrun --sdk watchsimulator --show-sdk-version 2>/dev/null) &&
        "$tool" pick iphone "$ios" >&2 && "$tool" pick watch "$watch" >&2; then
        echo "Using Xcode $version" >&2
        echo "$DEVELOPER_DIR"
        exit 0
    fi
    echo "Skipping Xcode $version" >&2
done < <(for app in /Applications/Xcode*.app; do
    echo "$(plutil -extract CFBundleShortVersionString raw "$app/Contents/version.plist") $app"
done | sort -rV)

echo "No Xcode with matching iOS and watchOS simulators." >&2
exit 1
