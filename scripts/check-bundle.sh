#!/usr/bin/env bash
#
# Refuses a built bundle unless it is one Morphe Manager can load and it holds our patch.
#
# Usage: scripts/check-bundle.sh BUNDLE VERSION [PUBLIC_KEY]
#   BUNDLE      the .mpp file from scripts/build-bundle.sh
#   VERSION     the version it must carry in its manifest
#   PUBLIC_KEY  Base64 key the bundle must be signed with. Defaults to SIGNING_PUBLIC_KEY in
#               source.env, else the public_key of the published patches-bundle.json: once a
#               source has published a signed bundle, the Manager refuses any other signer.
#
# Checks: the file is a whole zip archive; it holds classes.dex (only buildAndroid adds it);
# the DEX holds the patch class KeepPlayedSongsPatchKt; the YouTube Music extension holds the
# class KeepPlayedSongsPatch; the manifest names our version and bundle name; and, with
# PUBLIC_KEY, the signature comment names that key.
#
# Writes WORK_DIR/check/ (scratch) and prints the public key the bundle is signed with to stdout,
# or an empty line when it is unsigned. It does not verify the signature itself; the Manager does.

set -euo pipefail
. "$(dirname "$0")/lib.sh"

bundle="${1:-}"
version="${2:-}"
expected_key="${3:-}"
[ -n "$bundle" ] && [ -n "$version" ] || die "usage: scripts/check-bundle.sh BUNDLE VERSION [PUBLIC_KEY]"
[ -f "$bundle" ] || die "$bundle does not exist"

published_json="$ROOT/$BUNDLE_DIR/patches-bundle.json"
if [ -z "$expected_key" ]; then
    expected_key="$SIGNING_PUBLIC_KEY"
fi
if [ -z "$expected_key" ] && [ -f "$published_json" ]; then
    expected_key="$(jq -r '.public_key // empty' "$published_json")"
fi

patch_class='Lapp/morphe/patches/music/misc/cache/KeepPlayedSongsPatchKt;'
extension_class='Lapp/morphe/extension/music/patches/KeepPlayedSongsPatch;'
extension_entry='extensions/music.mpe'

scratch="$WORK_DIR/check"
rm -rf "$scratch"
mkdir -p "$scratch"

unzip -tqq "$bundle" >/dev/null 2>&1 || die "$bundle is not a whole zip archive"
unzip -Z1 "$bundle" >"$scratch/entries.txt"

grep -q -x 'classes.dex' "$scratch/entries.txt" \
    || die "$bundle has no classes.dex; it was not built with buildAndroid and the Manager cannot load it"

unzip -qq -o "$bundle" 'classes*.dex' 'META-INF/MANIFEST.MF' -d "$scratch/bundle"
grep -a -q -F "$patch_class" "$scratch"/bundle/classes*.dex \
    || die "the DEX of $bundle has no ${patch_class}; the patch is not in this build"

grep -q -x -F "$extension_entry" "$scratch/entries.txt" || die "$bundle has no $extension_entry"
unzip -qq -o "$bundle" "$extension_entry" -d "$scratch/bundle"
extension="$scratch/bundle/$extension_entry"
if unzip -Z1 "$extension" >"$scratch/extension-entries.txt" 2>/dev/null; then
    unzip -qq -o "$extension" '*.dex' -d "$scratch/extension"
    found="$(grep -a -l -F "$extension_class" "$scratch"/extension/*.dex || true)"
else
    found="$(grep -a -l -F "$extension_class" "$extension" || true)"
fi
[ -n "$found" ] || die "$extension_entry in $bundle has no ${extension_class}; the extension half of the patch is missing"

# Manifest lines are at most 72 bytes and continue on lines starting with a space.
manifest_value() {
    tr -d '\r' <"$scratch/bundle/META-INF/MANIFEST.MF" \
        | awk -v key="$1" '
            /^ / { if (found) value = value substr($0, 2); next }
            { if (found) exit; found = 0 }
            index($0, key ": ") == 1 { found = 1; value = substr($0, length(key) + 3) }
            END { if (found) print value }'
}
[ "$(manifest_value Version)" = "$version" ] \
    || die "the manifest of $bundle names version '$(manifest_value Version)', expected $version"
[ "$(manifest_value Name)" = "$BUNDLE_NAME" ] \
    || die "the manifest of $bundle names the bundle '$(manifest_value Name)', expected $BUNDLE_NAME"

# A signed bundle ends with the zip comment "MorpheSig1 <public key> <signature>".
signer="$(unzip -z "$bundle" 2>/dev/null \
    | sed -n -E 's/^MorpheSig1 ([A-Za-z0-9+\/=]+) [A-Za-z0-9+\/=]+$/\1/p' | head -n 1)"

if [ -n "$expected_key" ]; then
    [ -n "$signer" ] || die "$bundle is not signed, but bundles of this source must be signed by $expected_key"
    [ "$signer" = "$expected_key" ] \
        || die "$bundle is signed by $signer, but bundles of this source must be signed by $expected_key"
fi

log "$bundle passed: classes.dex, the patch, the extension, version $version, ${signer:+signed by $signer}${signer:-unsigned}"
printf '%s\n' "$signer"
