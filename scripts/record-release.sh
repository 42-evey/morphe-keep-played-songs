#!/usr/bin/env bash
#
# Records a published release in the repository, which is what Morphe Manager reads.
#
# Usage: scripts/record-release.sh VERSION TAG PATCH_HASH NOTES CREATED_AT [PUBLIC_KEY]
#   VERSION     bundle version, such as 2.5.0.1; its release is tagged vVERSION
#   TAG         upstream tag it is built from
#   PATCH_HASH  git blob hash of the patch it is built with (from plan-release.sh)
#   NOTES       release notes file (from write-notes.sh)
#   CREATED_AT  release time in UTC, YYYY-MM-DDTHH:MM:SS
#   PUBLIC_KEY  Base64 key the bundle is signed with, empty for an unsigned bundle
#
# Writes:
#   BUNDLE_DIR/patches-bundle.json   the source as a folder link reads it
#   patches-bundle.json              the same file at the top, which a plain repository link and
#                                    an add-source link read
#   BUNDLE_DIR/upstream-release      the upstream tag, patch hash and version published last
#   CHANGELOG.md                     the notes as a new entry on top; the Manager reads this file
#                                    from the top of the branch, whichever folder the source is in

set -euo pipefail
. "$(dirname "$0")/lib.sh"

[ "$#" -ge 5 ] || die "usage: scripts/record-release.sh VERSION TAG PATCH_HASH NOTES CREATED_AT [PUBLIC_KEY]"
version="$1"
tag="$2"
patch_hash="$3"
notes="$4"
created_at="$5"
public_key="${6:-}"

download_url="https://github.com/$REPOSITORY/releases/download/v$version/patches-$version.mpp"

for output in "$ROOT/$BUNDLE_DIR/patches-bundle.json" "$ROOT/patches-bundle.json"; do
    bash "$ROOT/scripts/write-bundle-json.sh" "$output" "$version" "$download_url" "$created_at" "$notes" "$public_key"
done

cat >"$STATE_FILE" <<EOF
# Written by the release job: what the published bundle was built from.
tag=$tag
patch=$patch_hash
version=$version
EOF

changelog="$ROOT/CHANGELOG.md"
entry="$WORK_DIR/changelog-entry.md"
mkdir -p "$WORK_DIR"
{
    printf '## [%s](https://github.com/%s/releases/tag/v%s) (%s)\n\n' \
        "$version" "$REPOSITORY" "$version" "${created_at%%T*}"
    cat "$notes"
    printf '\n'
} >"$entry"

{
    printf '# Changelog\n\n'
    cat "$entry"
    if [ -f "$changelog" ]; then
        printf '\n'
        sed '1{/^# Changelog$/d}' "$changelog" | sed '/./,$!d'
    fi
} >"$changelog.new"
mv "$changelog.new" "$changelog"

log "recorded $version (built from $tag) in the repository"
