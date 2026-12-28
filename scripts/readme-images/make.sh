#!/bin/bash
# Makes the picture at the top of the README: builds the apps, takes one iPhone and one Watch
# screenshot in demo mode, and draws them in plain frames.
#
#   scripts/readme-images/make.sh [output folder]
#
# Needs Xcode with an iOS and a watchOS simulator of the same version as its SDKs. It makes its own
# simulators and deletes them afterwards. The result is lumifur.png in the output folder.

set -euo pipefail

root=$(cd "$(dirname "$0")/../.." && pwd)
mkdir -p "${1:-${TMPDIR:-/tmp}/lumifur-readme}"
out=$(cd "${1:-${TMPDIR:-/tmp}/lumifur-readme}" && pwd)
work="$out/work"
mkdir -p "$work"
tool="$work/tool"
simulator=""

# Runs a command and stops it after a number of seconds. macOS has no `timeout`.
limit() { perl -e 'alarm shift; exec @ARGV or exit 127' "$@"; }

# Runs a simulator command and prints how long it took. GitHub's runners can be many times
# slower than a Mac on a desk, so each limit is several times what a slow runner was seen to need.
# A step that reaches it is stuck, and the next try starts with a new simulator.
step() { # name, seconds, simctl arguments...
    local name=$1 seconds=$2 start=$SECONDS status=0
    shift 2
    limit "$seconds" xcrun simctl "$@" >/dev/null || status=$?
    case $status in
    0) echo "  $name: $((SECONDS - start)) s" ;;
    142) echo "  $name: stuck, stopped after $seconds s" >&2 ;; # 128 + SIGALRM
    *) echo "  $name: failed after $((SECONDS - start)) s (status $status)" >&2 ;;
    esac
    return "$status"
}

remove_simulator() {
    [ -n "$simulator" ] || return 0
    limit 60 xcrun simctl shutdown "$simulator" >/dev/null 2>&1 || true
    limit 60 xcrun simctl delete "$simulator" >/dev/null 2>&1 || true
    simulator=""
}
trap remove_simulator EXIT

build() { # scheme, platform
    echo "Building $1"
    if ! xcodebuild build -project "$root/LumiFur.xcodeproj" -scheme "$1" -configuration Debug \
        -destination "generic/platform=$2 Simulator" -derivedDataPath "$work/build" \
        ARCHS="$(uname -m)" CODE_SIGNING_ALLOWED=NO COMPILER_INDEX_STORE_ENABLE=NO >"$work/build-$2.log" 2>&1; then
        grep -E "error:" "$work/build-$2.log" | sort -u | head -20 >&2 || true
        echo "The build failed. The log is $work/build-$2.log" >&2
        return 1
    fi
}

# One try: a new simulator, the app, and a screenshot that passes the check.
# Called in an `if`, where `set -e` has no effect, so every step has its own `|| return`.
try_shot() { # iphone|watch, app, launch arguments...
    local kind=$1 app=$2 type runtime bundle end
    shift 2
    read -r type runtime <"$work/$kind.simulator" || return 1
    bundle=$(plutil -extract CFBundleIdentifier raw "$app/Info.plist") || return 1
    simulator=$(limit 300 xcrun simctl create "LumiFur README $kind" "$type" "$runtime") || return 1
    step "Boot" 240 boot "$simulator" || return 1
    step "Finish starting" 720 bootstatus "$simulator" || return 1
    if [ "$kind" = iphone ]; then
        step "Light appearance" 240 ui "$simulator" appearance light || return 1
        step "Status bar" 240 status_bar "$simulator" override --time 9:41 --batteryState discharging \
            --batteryLevel 100 --wifiBars 3 --cellularMode active --cellularBars 4 || return 1
    fi
    step "Install" 240 install "$simulator" "$app" || return 1
    # The first launch after installing is slow and can ignore the arguments that skip onboarding.
    # It only warms up the simulator, so carry on if it fails.
    step "First launch" 300 launch "$simulator" "$bundle" "$@" || true
    sleep 5
    step "Launch" 300 launch --terminate-running-process "$simulator" "$bundle" "$@" || return 1

    end=$((SECONDS + 300))
    while [ "$SECONDS" -lt "$end" ]; do
        sleep 3
        # A slow screenshot isn't final either: the loop tries again until its time is up.
        limit 120 xcrun simctl io "$simulator" screenshot "$work/$kind-new.png" >/dev/null 2>&1 || continue
        if "$tool" check "$kind" "$work/$kind-new.png" 2>"$work/$kind-check.txt"; then
            # Take it again once animations are over.
            sleep 3
            limit 120 xcrun simctl io "$simulator" screenshot "$work/$kind-new.png" >/dev/null 2>&1 || return 1
            "$tool" check "$kind" "$work/$kind-new.png" || return 1
            mv "$work/$kind-new.png" "$work/$kind.png"
            return 0
        fi
    done
    echo "  No good screenshot in time." >&2
    cat "$work/$kind-check.txt" >&2 || true
    return 1
}

shot() { # same arguments as try_shot
    local attempt
    for attempt in 1 2 3; do
        echo "Taking the $1 screenshot, try $attempt of 3"
        if try_shot "$@"; then
            remove_simulator
            return 0
        fi
        # Simulators sometimes shut down soon after starting. Try again with a new one.
        remove_simulator
        sleep 10
    done
    echo "No usable $1 screenshot." >&2
    return 1
}

xcrun --sdk macosx swiftc -O "$root/scripts/readme-images/tool.swift" -o "$tool"
xcodebuild -version
"$tool" pick iphone "$(xcrun --sdk iphonesimulator --show-sdk-version)" >"$work/iphone.simulator"
"$tool" pick watch "$(xcrun --sdk watchsimulator --show-sdk-version)" >"$work/watch.simulator"
cat "$work/iphone.simulator" "$work/watch.simulator"

build LumiFur iOS
build "LumiFurWatchOS Watch App" watchOS

phone_app="$work/build/Build/Products/Debug-iphonesimulator/LumiFur.app"
watch_app="$work/build/Build/Products/Debug-watchsimulator/LumiFurWatchOS Watch App.app"
app_version=$(plutil -extract CFBundleShortVersionString raw "$phone_app/Info.plist")
onboarding_version=$(sed -n 's/.*currentOnboardingVersion: String = "\([^"]*\)".*/\1/p' "$root/LumiFur/LumiFurApp.swift")
[ -n "$onboarding_version" ] || { echo "Can't find the onboarding version in LumiFurApp.swift." >&2; exit 1; }

demo=(-LumiFurDemo connected -tempUnit celsius -AppleLanguages "(en)" -AppleLocale en_US)
shot iphone "$phone_app" "${demo[@]}" -hasCompletedOnboarding YES \
    -completedOnboardingVersion "$onboarding_version" -lastAppVersion "$app_version"
shot watch "$watch_app" "${demo[@]}"

"$tool" compose "$work/iphone.png" "$work/watch.png" "$out/lumifur.png"
echo "Made $out/lumifur.png"
