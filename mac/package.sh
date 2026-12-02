#!/bin/sh
# Packages build/ into ../dist/Murmuration-<version>-mac.pkg: signed with Developer ID, notarized
# by Apple and stapled, so it opens on any Mac without a warning. Run through `./build.sh release`.
# The installer puts Murmuration.app in /Applications and the screensaver in /Library/Screen Savers.
set -eu
cd "$(dirname "$0")"
VERSION=$1
NAME=Murmuration-$VERSION-mac
OUT=../dist/$NAME.pkg
WORK=build/pkg
rm -rf "$WORK" "$OUT"
mkdir -p "$WORK/root/Applications" "$WORK/root/Library/Screen Savers" "$WORK/resources" ../dist

ditto --noextattr --noqtn build/Murmuration.app "$WORK/root/Applications/Murmuration.app"
ditto --noextattr --noqtn build/Murmuration.saver "$WORK/root/Library/Screen Savers/Murmuration.saver"
cp ../LICENSE "$WORK/resources/LICENSE.txt"

# Always install to the standard places, never "upgrade" a copy found elsewhere on the disk
pkgbuild --analyze --root "$WORK/root" "$WORK/components.plist" >/dev/null
i=0
while plutil -extract $i xml1 -o /dev/null "$WORK/components.plist" 2>/dev/null; do
    plutil -replace $i.BundleIsRelocatable -bool NO "$WORK/components.plist"
    i=$((i + 1))
done

pkgbuild --root "$WORK/root" --component-plist "$WORK/components.plist" --install-location / \
    --identifier com.github.charlie-f.Murmuration.pkg --version "$VERSION" "$WORK/Murmuration.pkg" >/dev/null

cat > "$WORK/distribution.xml" <<XML
<?xml version="1.0" encoding="utf-8"?>
<installer-gui-script minSpecVersion="2">
    <title>Murmuration $VERSION</title>
    <license file="LICENSE.txt"/>
    <options customize="never" require-scripts="false" hostArchitectures="arm64,x86_64"/>
    <domains enable_localSystem="true"/>
    <volume-check><allowed-os-versions><os-version min="13.0"/></allowed-os-versions></volume-check>
    <choices-outline><line choice="default"><line choice="murmuration"/></line></choices-outline>
    <choice id="default"/>
    <choice id="murmuration" visible="false"><pkg-ref id="com.github.charlie-f.Murmuration.pkg"/></choice>
    <pkg-ref id="com.github.charlie-f.Murmuration.pkg" version="$VERSION" onConclusion="none">Murmuration.pkg</pkg-ref>
</installer-gui-script>
XML

productbuild --distribution "$WORK/distribution.xml" --package-path "$WORK" --resources "$WORK/resources" \
    --sign "$MURMURATION_INSTALLER_SIGN" --timestamp "$OUT"
rm -rf "$WORK"

PROFILE=${MURMURATION_NOTARY:-notary}
echo "Sending $NAME.pkg to Apple for notarization (usually a few minutes)..."
RESULT=$(xcrun notarytool submit "$OUT" --keychain-profile "$PROFILE" --wait)
echo "$RESULT"
echo "$RESULT" | grep -q "status: Accepted" ||
    { echo "Notarization failed; see: xcrun notarytool log <id> --keychain-profile $PROFILE"; exit 1; }
xcrun stapler staple "$OUT"
spctl --assess --type install -v "$OUT"

echo "Packaged dist/$NAME.pkg"
shasum -a 256 "$OUT"
