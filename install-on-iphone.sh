#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "$(uname -s)" != Darwin ]]; then echo "Run this on the Mac with Xcode."; exit 1; fi
command -v xcodebuild >/dev/null
command -v xcrun >/dev/null
if [[ $# -lt 2 ]]; then
  echo "Usage: ./install-on-iphone.sh YOUR_TEAM_ID YOUR_DEVICE_ID [BUNDLE_ID]"
  echo "Connected devices:"; xcrun devicectl list devices
  echo "Find your team ID in Xcode > Settings > Accounts or your existing project's Signing & Capabilities."
  exit 1
fi
TEAM="$1"; DEVICE="$2"; BUNDLE="${3:-com.midwestapplications.endzoneflick}"
builddir="$PWD/.build-device"
xcodebuild -project EndzoneFlick.xcodeproj -scheme EndzoneFlick -configuration Debug \
  -destination "platform=iOS,id=$DEVICE" -derivedDataPath "$builddir" \
  DEVELOPMENT_TEAM="$TEAM" PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE" \
  -allowProvisioningUpdates -allowProvisioningDeviceRegistration build
app="$builddir/Build/Products/Debug-iphoneos/EndzoneFlick.app"
test -d "$app"
xcrun devicectl device install app --device "$DEVICE" "$app"
xcrun devicectl device process launch --device "$DEVICE" "$BUNDLE"
