#!/bin/bash
# The iOS package, proven in an app on the simulator (on a Mac, with xcodegen on PATH or in
# ~/cadaclysm-tools/xcodegen):
#
#   samples/mobile-sdk-ios/run.sh path/to/cadaclysm-<v>-ios[-formats].zip
#
# Unzips the package, generates the sample's project against its Swift package, and runs the
# sample's tests on the simulator: the reader opens the bundled STEP file, the View draws it
# in a UIView. IOS_SIMULATOR / IOS_RUNTIME pick the simulator (iPhone 17, iOS 26.5).
set -euo pipefail
zip="${1:?usage: run.sh path/to/cadaclysm-<v>-ios[-formats].zip}"
zip="$(cd "$(dirname "$zip")" && pwd)/$(basename "$zip")"
here="$(cd "$(dirname "$0")" && pwd)"
work="${CADACLYSM_SAMPLE_WORK:-$(mktemp -d)}"
export PATH="$HOME/cadaclysm-tools/xcodegen/bin:$PATH"
device="${IOS_SIMULATOR:-iPhone 17}"
runtime="${IOS_RUNTIME:-26.5}"

rm -rf "$work/package" "$work/derived" "$work/tests.xcresult"
mkdir -p "$work/package"
unzip -q "$zip" -d "$work/package"
pkg="$(find "$work/package" -mindepth 1 -maxdepth 1 -type d | head -1)"
[ -f "$pkg/Package.swift" ] || { echo "run.sh: $zip has no Package.swift (the kernel flavour has none)" >&2; exit 1; }

cd "$here"
CADACLYSM_PACKAGE="$pkg" xcodegen generate --quiet
xcodebuild -project CadaclysmSample.xcodeproj -scheme CadaclysmSample -configuration Debug \
    -sdk iphonesimulator -destination "platform=iOS Simulator,name=$device,OS=$runtime" \
    -derivedDataPath "$work/derived" -resultBundlePath "$work/tests.xcresult" \
    CODE_SIGNING_ALLOWED=NO test > "$work/test.log" 2>&1 \
    || { grep -E "error:|failed|XCTAssert|cadaclysm-sample" "$work/test.log" | head -40; exit 1; }
grep -E "cadaclysm-sample:|Executed" "$work/test.log" | head -10
echo "run.sh: the package's sample passed on $device (iOS $runtime)"
