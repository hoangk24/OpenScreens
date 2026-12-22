#!/bin/sh
# Build an unsigned iPhone/iPad IPA with the iPhoneOS SDK.
# Usage: scripts/build-ios-ipa.sh [Debug|Release]
set -eu

configuration=${1:-Release}
case "$configuration" in
    Debug|Release) ;;
    *) echo "Usage: $0 [Debug|Release]" >&2; exit 2 ;;
esac

cd "$(dirname "$0")/.."
output="${IOS_IPA_OUTPUT_DIR:-$PWD/dist}"
derived_data="${IOS_DERIVED_DATA_PATH:-$PWD/.build/ios-ipa}"
if [ -z "${DEVELOPER_DIR:-}" ] && [ -d /Applications/Xcode.app/Contents/Developer ]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
if ! xcrun --sdk iphoneos --show-sdk-path >/dev/null 2>&1; then
    echo "Install Xcode 27.2 or later with the iPhoneOS device SDK, or set DEVELOPER_DIR to that Xcode." >&2
    exit 1
fi

xcodebuild build \
    -project OpenScreens.xcodeproj -scheme "OpenScreens iOS" -configuration "$configuration" \
    -destination 'generic/platform=iOS' -derivedDataPath "$derived_data" \
    OPENSCREENS_BUNDLE_ID="${IOS_BUNDLE_ID:-com.hoangk24.openscreens}" \
    OPENSCREENS_IOS_UPDATE_REPOSITORY="${IOS_UPDATE_REPOSITORY:-hoangk24/OpenScreens}" \
    CODE_SIGNING_ALLOWED=NO

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/Payload" "$output"
ditto "$derived_data/Build/Products/$configuration-iphoneos/OpenScreens.app" \
    "$work/Payload/OpenScreens.app"
(
    cd "$work"
    zip -q -r -y OpenScreens-unsigned.ipa Payload
    unzip -tq OpenScreens-unsigned.ipa
)
mv -f "$work/OpenScreens-unsigned.ipa" "$output/OpenScreens-unsigned.ipa"
echo "IPA: $output/OpenScreens-unsigned.ipa"
