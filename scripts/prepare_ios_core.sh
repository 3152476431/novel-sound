#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ "$(uname -s)" != Darwin ]]; then echo 'macOS with Xcode is required.' >&2; exit 1; fi
version="$(sed -n 's/^version:[[:space:]]*//p' "$ROOT/pubspec.yaml" | tr -d '\r')"
if [[ "$version" != '1.0.207+213' ]]; then
  echo "No verified iOS archives for App version $version" >&2; exit 1
fi
core="$ROOT/prebuilt/core"
# SHA256 from novel-core run 49477710954 (core b452316).
(
  cd "$core"
  shasum -a 256 -c <<'SUMS'
b0818efb73ed228451dca00c6a152884d87c1fb510531ee22d165fdcbbff7aa8  fqapi_core-1.0.207+213-ios-arm64.a
852b7ac2e94c110516afb11adb6e32d84bca5ed30bac5ccc91e12e9cf501f5de  fqapi_core-1.0.207+213-ios-sim-arm64.a
de5c44778653e5a886791ccff20bfd2d6c542a68eba20a1bc8a3a7c8d8d09e07  fqapi_core-1.0.207+213-ios-sim-x86_64.a
SUMS
)
device="$core/fqapi_core-$version-ios-arm64.a"
sim_arm="$core/fqapi_core-$version-ios-sim-arm64.a"
sim_intel="$core/fqapi_core-$version-ios-sim-x86_64.a"
xcrun lipo "$device" -verify_arch arm64
xcrun lipo "$sim_arm" -verify_arch arm64
xcrun lipo "$sim_intel" -verify_arch x86_64
mkdir -p "$ROOT/ios/Frameworks/iphoneos" "$ROOT/ios/Frameworks/iphonesimulator"
cp "$device" "$ROOT/ios/Frameworks/iphoneos/libfqapi_core.a"
# Only simulator slices may share a fat archive; device arm64 has a different platform.
xcrun lipo -create "$sim_arm" "$sim_intel" -output "$ROOT/ios/Frameworks/iphonesimulator/libfqapi_core.a"
xcrun lipo "$ROOT/ios/Frameworks/iphonesimulator/libfqapi_core.a" -verify_arch arm64 x86_64
