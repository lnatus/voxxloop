#!/bin/sh
# Builds a signed and notarized voxxloop release: the DMG, the Sparkle appcast and the
# Homebrew cask. Nothing is published; the commands for that are printed at the end.
#
#   make release VERSION=1.0.0
#
# Needs once on this Mac, see docs/RELEASING.md:
#   - RELEASE_TEAM_ID in Local.mk: the team ID of baseloop GmbH
#   - its "Developer ID Application" certificate in the login Keychain
#   - notarytool credentials saved as the profile "voxxloop-notary"
#   - the Sparkle private key in the login Keychain (Sparkle's generate_keys)
set -eu

version="${1:-}"
team="${RELEASE_TEAM_ID:-}"
profile="${NOTARY_PROFILE:-voxxloop-notary}"
repo="baseloop-gmbh/voxxloop"
feed="https://github.com/$repo/releases/latest/download/appcast.xml"

cd "$(dirname "$0")/.."
derived=build/DerivedData
sparkle=$derived/SourcePackages/artifacts/sparkle/Sparkle/bin
out=build/release/$version
updates=build/release/updates

fail() {
    echo "release: $*" >&2
    exit 1
}
step() {
    echo
    echo "==> $*"
}

# --- Checks before anything is built -------------------------------------------------

echo "$version" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$' || fail "usage: make release VERSION=1.2.3"
[ -n "$team" ] || fail "set RELEASE_TEAM_ID in Local.mk (see docs/RELEASING.md)"
git diff --quiet HEAD -- . || fail "commit your changes first: a release is built from a commit"
git rev-parse -q --verify "refs/tags/v$version" >/dev/null && fail "tag v$version exists already"

identity=$(security find-identity -v -p codesigning |
    sed -n "s/.*\"\(Developer ID Application: .*($team)\)\"/\1/p" | head -n 1)
[ -n "$identity" ] || fail "no Developer ID Application certificate for team $team in the Keychain"

xcrun notarytool history --keychain-profile "$profile" >/dev/null 2>&1 ||
    fail "no notarytool credentials named $profile (see docs/RELEASING.md)"

make --no-print-directory gen
[ -x "$sparkle/generate_keys" ] || make --no-print-directory build >/dev/null
public_key=$("$sparkle/generate_keys" -p 2>/dev/null) ||
    fail "no Sparkle key in the Keychain (see docs/RELEASING.md); never create a second one"

# --- Build, sign, notarize -----------------------------------------------------------

rm -rf "$out"
mkdir -p "$out" "$updates"
build_number=$(git rev-list --count HEAD)

step "Archiving voxxloop $version ($build_number)"
xcodebuild -project Voxxloop.xcodeproj -scheme Voxxloop -configuration Release \
    -destination 'generic/platform=macOS' -derivedDataPath "$derived" \
    -onlyUsePackageVersionsFromResolvedFile -archivePath "$out/voxxloop.xcarchive" -quiet archive \
    MARKETING_VERSION="$version" CURRENT_PROJECT_VERSION="$build_number" \
    CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="$identity" DEVELOPMENT_TEAM="$team" \
    OTHER_CODE_SIGN_FLAGS=--timestamp SPARKLE_PUBLIC_KEY="$public_key" \
    CLANG_ENABLE_CODE_COVERAGE=NO  # the scheme gathers coverage for tests only

step "Exporting with Developer ID"
cat >"$out/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>method</key><string>developer-id</string>
	<key>teamID</key><string>$team</string>
	<key>signingStyle</key><string>manual</string>
	<key>signingCertificate</key><string>Developer ID Application</string>
</dict>
</plist>
PLIST
xcodebuild -exportArchive -archivePath "$out/voxxloop.xcarchive" -exportPath "$out/export" \
    -exportOptionsPlist "$out/ExportOptions.plist" -quiet
app="$out/export/voxxloop.app"
codesign --verify --deep --strict "$app"
if nm "$app/Contents/MacOS/voxxloop" | grep -q llvm_profile; then
    fail "the app was built with coverage instrumentation"
fi

notarize() {
    result=$(xcrun notarytool submit "$1" --keychain-profile "$profile" --wait --output-format json)
    echo "$result" | grep -q '"status":"Accepted"' ||
        fail "notarization of $1 was not accepted: $result (details: xcrun notarytool log <id> --keychain-profile $profile)"
}

step "Notarizing the app"
ditto -c -k --keepParent "$app" "$out/voxxloop-notarize.zip"
notarize "$out/voxxloop-notarize.zip"
xcrun stapler staple -q "$app"

step "Building the DMG"
dmg="$out/voxxloop-$version.dmg"
mkdir "$out/dmg"
cp -R "$app" "$out/dmg/"
ln -s /Applications "$out/dmg/Applications"
hdiutil create -quiet -volname voxxloop -srcfolder "$out/dmg" -fs APFS -format ULFO -ov "$dmg"
codesign --sign "$identity" --timestamp "$dmg"

step "Notarizing the DMG"
notarize "$dmg"
xcrun stapler staple -q "$dmg"
spctl --assess --type open --context context:primary-signature "$dmg"
# The same file under a fixed name, for the website's download link.
cp "$dmg" "$out/voxxloop.dmg"

# --- Appcast and cask ----------------------------------------------------------------

step "Updating the appcast"
# Updates get a copy of their own, so that GitHub's download counts tell updates apart
# from Homebrew installs (voxxloop-x.y.z.dmg) and website downloads (voxxloop.dmg).
# A rerun for a version that was never published replaces its earlier files.
update="$updates/voxxloop-$version-update.dmg"
rm -f "$updates/voxxloop-$version.dmg" "$update"
cp "$dmg" "$update"
# generate_appcast takes the release notes from a file named like the archive.
if [ -f "$updates/voxxloop-$version.md" ]; then
    cp "$updates/voxxloop-$version.md" "$updates/voxxloop-$version-update.md"
fi
# Earlier versions stay in the feed; the first release has none yet.
curl -fsL "$feed" -o "$updates/appcast.xml" 2>/dev/null || rm -f "$updates/appcast.xml"
# Embedded: as a separate file the notes would have to be uploaded and linked per release.
"$sparkle/generate_appcast" --embed-release-notes --download-url-prefix "https://github.com/$repo/releases/download/v$version/" "$updates"

# Versions below 1.0 are betas: the title says so, but the release must not be marked
# as a pre-release, or releases/latest skips it and the update feed and download break.
case "$version" in
0.*) title="voxxloop $version (Beta)" ;;
*) title="voxxloop $version" ;;
esac

step "Writing the Homebrew cask"
sha=$(shasum -a 256 "$dmg" | cut -d ' ' -f 1)
# The comment lines above `cask` describe the template, not the published cask.
sed -e '1,/^cask /{/^#/d;}' -e "s/@VERSION@/$version/" -e "s/@SHA256@/$sha/" \
    packaging/homebrew/voxxloop.rb >"$out/voxxloop.rb"

cat <<DONE

Release $version is ready in $out. Check it, then publish:

  git tag -a v$version -m "voxxloop $version" && git push origin v$version
  gh release create v$version "$dmg" "$out/voxxloop.dmg" "$update" "$updates/appcast.xml" --repo $repo --title "$title" --notes "..."
  cp "$out/voxxloop.rb" <homebrew-tap>/Casks/voxxloop.rb   # then commit and push the tap

Release notes for the update dialog: put them in $updates/voxxloop-$version.md before running this.
DONE
