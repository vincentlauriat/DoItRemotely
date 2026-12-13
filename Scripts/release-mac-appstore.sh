#!/bin/bash
# release-mac-appstore.sh — archive the Mac App Store build of Do It Remotely (target DoItRemotelyAppStore, no
# Sparkle), export a signed .pkg, check it, upload it to App Store Connect (TestFlight for Mac, then
# review). The Developer ID DMG with Sparkle stays Scripts/release.sh.
#
#   ./Scripts/release-mac-appstore.sh --dry-run     archive, export and check; nothing leaves this Mac
#   ./Scripts/release-mac-appstore.sh               the same, then upload to App Store Connect
#   ./Scripts/release-mac-appstore.sh --build 7     override CURRENT_PROJECT_VERSION for this archive only
#
# Version and build come from project.yml (DoItRemotelyAppStore). The Mac and iOS apps share one App Store
# Connect record but each platform has its own build numbers.
#
# Credentials and profile: as release-ios.sh (API key in ~/.config/notarytool/api-key.env;
# Scripts/asc_profile.py reuses the MAC_APP_STORE profile "Do It Remotely Mac App Store"). The .pkg is signed
# with the "3rd Party Mac Developer Installer" identity, which must be in the login keychain.
#
# Output: build/macappstore/DoItRemotely.xcarchive and release/macappstore/DoItRemotely.pkg (git-ignored).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

PROJECT="DoItRemotely.xcodeproj"
SCHEME="DoItRemotelyAppStore"
BUNDLE_ID="fr.vincentlauriat.remotedeck"
ARCHIVE="build/macappstore/DoItRemotely.xcarchive"
EXPORT_DIR="release/macappstore"
DERIVED="build/DerivedDataAppStore"
EXPORT_OPTIONS="Scripts/ExportOptions-MacAppStore.plist"

DRY_RUN=0
BUILD_OVERRIDE=""
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY_RUN=1 ;;
    --build) shift; BUILD_OVERRIDE="${1:?--build needs a number}" ;;
    -h|--help) sed -n 2,18p "$0"; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 64 ;;
  esac
  shift
done
if [ -n "$BUILD_OVERRIDE" ] && ! [[ "$BUILD_OVERRIDE" =~ ^[0-9]+$ ]]; then
  echo "--build must be a whole number" >&2; exit 64
fi

step() { printf '\n==> %s\n' "$*"; }
fail() { printf '\nerror: %s\n' "$*" >&2; exit 1; }

# --- Credentials ----------------------------------------------------------------------------------
KEY_ENV="${NOTARY_ENV_FILE:-$HOME/.config/notarytool/api-key.env}"
if [ -z "${NOTARY_KEY_ID:-}" ] && [ -f "$KEY_ENV" ]; then . "$KEY_ENV"; fi
[ -n "${NOTARY_KEY_ID:-}" ] && [ -n "${NOTARY_ISSUER_ID:-}" ] && [ -n "${NOTARY_KEY_PATH:-}" ] \
  || fail "App Store Connect API key not configured (NOTARY_KEY_ID / NOTARY_ISSUER_ID / NOTARY_KEY_PATH, or $KEY_ENV)"
KEY_PATH="${NOTARY_KEY_PATH/#\~/$HOME}"
[ -f "$KEY_PATH" ] || fail "API key file not found: $KEY_PATH"
# The archive is signed for development; the key lets -allowProvisioningUpdates fetch that profile.
AUTH=(-authenticationKeyPath "$KEY_PATH" -authenticationKeyID "$NOTARY_KEY_ID" -authenticationKeyIssuerID "$NOTARY_ISSUER_ID")

# --- Xcode ------------------------------------------------------------------------------------------
XCODE_DIR="$(xcode-select -p)"
case "$XCODE_DIR" in
  *beta*|*Beta*) fail "the selected Xcode is a beta ($XCODE_DIR): App Store Connect refuses beta builds" ;;
esac
step "Xcode: $(xcodebuild -version | head -1) ($XCODE_DIR)"

step "Generate the Xcode project"
xcodegen generate --quiet

BUILD_SETTING_ARGS=()
[ -n "$BUILD_OVERRIDE" ] && BUILD_SETTING_ARGS+=("CURRENT_PROJECT_VERSION=$BUILD_OVERRIDE")

read -r VERSION BUILD < <(
  xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Release -destination 'generic/platform=macOS' \
    -showBuildSettings -json ${BUILD_SETTING_ARGS[@]+"${BUILD_SETTING_ARGS[@]}"} 2>/dev/null |
  python3 -I -c '
import json, sys
for target in json.load(sys.stdin):
    s = target["buildSettings"]
    if s.get("TARGET_NAME") == "DoItRemotelyAppStore":
        print(s["MARKETING_VERSION"], s["CURRENT_PROJECT_VERSION"]); break
else:
    sys.exit("DoItRemotelyAppStore build settings not found")'
)
[ -n "${VERSION:-}" ] && [ -n "${BUILD:-}" ] || fail "could not read MARKETING_VERSION / CURRENT_PROJECT_VERSION"
step "Do It Remotely for the Mac App Store $VERSION ($BUILD)"

# --- Archive ----------------------------------------------------------------------------------------
step "Archive (Release, generic macOS)"
rm -rf "$ARCHIVE"
mkdir -p "$(dirname "$ARCHIVE")"
xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Release \
  -destination 'generic/platform=macOS' -derivedDataPath "$DERIVED" -archivePath "$ARCHIVE" \
  -allowProvisioningUpdates "${AUTH[@]}" ${BUILD_SETTING_ARGS[@]+"${BUILD_SETTING_ARGS[@]}"} \
  archive -quiet

# --- Export -----------------------------------------------------------------------------------------
step "App Store provisioning profile"
read -r PROFILE_UUID SIGNING_SHA1 < <(
  NOTARY_KEY_ID="$NOTARY_KEY_ID" NOTARY_ISSUER_ID="$NOTARY_ISSUER_ID" NOTARY_KEY_PATH="$KEY_PATH" \
    python3 -I Scripts/asc_profile.py "$BUNDLE_ID" "Do It Remotely Mac App Store" MAC_APP_STORE
)
[ -n "${PROFILE_UUID:-}" ] && [ -n "${SIGNING_SHA1:-}" ] || fail "no App Store profile"
echo "  profile $PROFILE_UUID, certificate $SIGNING_SHA1"

step "Export for App Store Connect"
rm -rf "$EXPORT_DIR"
mkdir -p "$EXPORT_DIR"
OPTIONS_DIR="$(mktemp -d)"
OPTIONS="$OPTIONS_DIR/ExportOptions.plist"
cp "$EXPORT_OPTIONS" "$OPTIONS"
plutil -replace signingCertificate -string "$SIGNING_SHA1" "$OPTIONS"
plutil -replace provisioningProfiles -json "{\"$BUNDLE_ID\": \"$PROFILE_UUID\"}" "$OPTIONS"
xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportPath "$EXPORT_DIR" \
  -exportOptionsPlist "$OPTIONS" -quiet
rm -rf "$OPTIONS_DIR"
PKG="$(find "$EXPORT_DIR" -maxdepth 1 -name '*.pkg' | head -1)"
[ -n "$PKG" ] && [ -s "$PKG" ] || fail "no .pkg in $EXPORT_DIR"
[ "$PKG" = "$EXPORT_DIR/DoItRemotely.pkg" ] || mv "$PKG" "$EXPORT_DIR/DoItRemotely.pkg"
PKG="$EXPORT_DIR/DoItRemotely.pkg"

# --- Check what will be uploaded --------------------------------------------------------------------
step "Check the .pkg"
PKG_SIGNATURE="$(pkgutil --check-signature "$PKG" 2>&1 || true)"
grep -q "3rd Party Mac Developer Installer" <<<"$PKG_SIGNATURE" \
  || fail "the .pkg is not signed with the 3rd Party Mac Developer Installer identity"
CHECK_DIR="$(mktemp -d)"
trap 'rm -rf "$CHECK_DIR"' EXIT
pkgutil --expand-full "$PKG" "$CHECK_DIR/pkg" >/dev/null
APP="$(find "$CHECK_DIR/pkg" -maxdepth 4 -name 'Do It Remotely.app' -type d | head -1)"
[ -n "$APP" ] || fail "no Do It Remotely.app in the .pkg"
codesign --verify --strict --deep "$APP" || fail "codesign --verify failed"
codesign -d --entitlements :- "$APP" 2>/dev/null > "$CHECK_DIR/entitlements.plist"
security cms -D -i "$APP/Contents/embedded.provisionprofile" > "$CHECK_DIR/profile.plist" 2>/dev/null \
  || fail "cannot read embedded.provisionprofile"
# Read the whole output first: `grep -q` stops early, and under pipefail codesign's SIGPIPE fails the check.
SIGNING="$(codesign -dvv "$APP" 2>&1)"
grep -q '^Authority=Apple Distribution' <<<"$SIGNING" \
  || fail "the app is not signed with an Apple Distribution identity"
[ ! -e "$APP/Contents/Frameworks/Sparkle.framework" ] || fail "Sparkle.framework is in the App Store build"
# Capture first: a failing otool must fail the check, not let an empty pipe pass it.
LINKS="$(otool -L "$APP/Contents/MacOS/Do It Remotely")" || fail "otool could not read the App Store binary"
if grep -qi sparkle <<<"$LINKS"; then
  fail "the App Store binary links Sparkle"
fi
if find "$APP/Contents" -iname '*sparkle*' | grep -q .; then
  fail "a Sparkle file is in the App Store build"
fi

python3 -I - "$APP/Contents/Info.plist" "$CHECK_DIR/entitlements.plist" "$CHECK_DIR/profile.plist" \
  "$BUNDLE_ID" "$VERSION" "$BUILD" "$PROFILE_UUID" <<'PY'
import plistlib, sys
info_path, ent_path, prof_path, bundle_id, version, build, profile_uuid = sys.argv[1:]
info = plistlib.load(open(info_path, "rb"))
ent = plistlib.load(open(ent_path, "rb"))
prof = plistlib.load(open(prof_path, "rb"))
problems = []
def expect(label, actual, wanted):
    ok = actual == wanted
    print(f"  {'ok ' if ok else 'BAD'} {label}: {actual!r}" + ("" if ok else f" (expected {wanted!r})"))
    if not ok: problems.append(label)
expect("CFBundleIdentifier", info.get("CFBundleIdentifier"), bundle_id)
expect("CFBundleDisplayName (the store name)", info.get("CFBundleDisplayName"), "Do It Remotely")
expect("CFBundleShortVersionString", info.get("CFBundleShortVersionString"), version)
expect("CFBundleVersion", info.get("CFBundleVersion"), build)
expect("ITSAppUsesNonExemptEncryption", info.get("ITSAppUsesNonExemptEncryption"), False)
expect("app sandbox", ent.get("com.apple.security.app-sandbox"), True)
expect("aps-environment", ent.get("com.apple.developer.aps-environment"), "production")
expect("no Sparkle mach-lookup exceptions",
       "com.apple.security.temporary-exception.mach-lookup.global-name" in ent, False)
expect("no SUFeedURL", "SUFeedURL" in info, False)
expect("LSApplicationCategoryType", bool(info.get("LSApplicationCategoryType")), True)
# Absent means Production for a distribution-signed app; Development would point at the dev database.
env = ent.get("com.apple.developer.icloud-container-environment", "Production")
expect("iCloud container environment", env, "Production")
expect("iCloud containers", ent.get("com.apple.developer.icloud-container-identifiers"),
       ["iCloud.fr.vincentlauriat.remotedeck"])
expect("get-task-allow", ent.get("com.apple.security.get-task-allow", False), False)
expect("profile lists no devices (App Store)", "ProvisionedDevices" in prof, False)
expect("profile is not for all devices (not Developer ID / Enterprise)", prof.get("ProvisionsAllDevices", False), False)
expect("embedded profile UUID", prof.get("UUID"), profile_uuid)
groups = ent.get("keychain-access-groups") or []
ok = any(g.endswith(".fr.vincentlauriat.remotedeck") for g in groups)
print(f"  {'ok ' if ok else 'BAD'} keychain group: {groups!r}")
if not ok: problems.append("keychain group")
if problems:
    sys.exit("refusing to upload: " + ", ".join(problems))
PY
ls -l "$PKG"

if [ "$DRY_RUN" = 1 ]; then
  step "Dry run: $PKG checked, nothing uploaded"
  exit 0
fi

# --- Upload -----------------------------------------------------------------------------------------
step "Upload to App Store Connect"
xcrun altool --upload-package "$PKG" --type macos --api-key "$NOTARY_KEY_ID" --api-issuer "$NOTARY_ISSUER_ID" \
  --p8-file-path "$KEY_PATH"
step "Uploaded $VERSION ($BUILD). Processing takes a few minutes; then App Store Connect › TestFlight (macOS), and install from the TestFlight app on the Mac."
