#!/bin/sh
# Builds the iPhone and iPad app and uploads it to App Store Connect, where
# it becomes available to TestFlight testers once Apple has processed it.
#
#   scripts/release-ios.sh
#
# Signing and the upload go through the Apple ID that Xcode is signed in
# with, for the team in Config/Signing.xcconfig. The app record has to exist
# in App Store Connect already.
#
# An App Store Connect API key can stand in for the Apple ID, which is what a
# machine nobody is signed in on needs, and what gets a release out when
# Xcode has forgotten its account:
#
#   APP_STORE_CONNECT_KEY=/path/to/AuthKey_<key id>.p8 \
#   APP_STORE_CONNECT_ISSUER=<issuer id> scripts/release-ios.sh
#
# To export an IPA for registered devices, set IOS_DISTRIBUTION=ad-hoc
# and set IOS_EXPORT_PATH to an absolute path for the export directory.
set -eu

. "$(dirname "$0")/lib/api-key.sh"
cd "$(dirname "$0")/.."
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

[ -f Config/Signing.xcconfig ] || {
    echo "Set up Config/Signing.xcconfig using Config/Signing.example.xcconfig first." >&2; exit 1; }
TEAM=$(sed -n 's/^DEVELOPMENT_TEAM *= *//p' Config/Signing.xcconfig | head -1)
[ -n "$TEAM" ] || { echo "Set DEVELOPMENT_TEAM in Config/Signing.xcconfig first." >&2; exit 1; }

case "${IOS_DISTRIBUTION:-testflight}" in
    testflight)
        method=app-store-connect
        destination=upload
        export_path="$WORK/upload"
        manage_build_number=true
        ;;
    ad-hoc)
        method=release-testing
        destination=export
        export_path="${IOS_EXPORT_PATH:?Set IOS_EXPORT_PATH to an absolute export directory}"
        case "$export_path" in
            /*) ;;
            *) echo "IOS_EXPORT_PATH must be absolute." >&2; exit 1 ;;
        esac
        manage_build_number=false
        ;;
    *) echo "IOS_DISTRIBUTION must be testflight or ad-hoc." >&2; exit 1 ;;
esac

echo "Archiving..."
xcodebuild archive \
    -project OpenScreens.xcodeproj -scheme "OpenScreens iOS" -configuration Release \
    -destination "generic/platform=iOS" \
    -archivePath "$WORK/OpenScreens.xcarchive" \
    -allowProvisioningUpdates "$@" -quiet

cat > "$WORK/export.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key><string>$method</string>
    <key>destination</key><string>$destination</string>
    <key>signingStyle</key><string>automatic</string>
    <key>teamID</key><string>$TEAM</string>
    <key>manageAppVersionAndBuildNumber</key><$manage_build_number/>
    <key>uploadSymbols</key><true/>
</dict>
</plist>
PLIST

echo "Distributing with Xcode ($method)..."
xcodebuild -exportArchive \
    -archivePath "$WORK/OpenScreens.xcarchive" \
    -exportOptionsPlist "$WORK/export.plist" -exportPath "$export_path" \
    -allowProvisioningUpdates "$@"

if [ "$destination" = upload ]; then
    echo "Uploaded. The build appears in TestFlight once Apple has processed it."
else
    echo "Exported to $export_path."
fi
