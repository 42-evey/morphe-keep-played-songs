#!/usr/bin/env bash
#
# Writes the release notes of a new bundle: what it is built from, our change, and upstream's
# notes for that release. The same text becomes the GitHub release body, the description in
# patches-bundle.json and the entry in CHANGELOG.md.
#
# Usage: scripts/write-notes.sh TAG PATCH_CHANGED [CHECKOUT]
#   TAG            upstream tag the bundle is built from, such as v2.5.0
#   PATCH_CHANGED  true when the patch differs from the last published one (from plan-release.sh)
#   CHECKOUT       upstream checkout whose CHANGELOG.md holds the notes of TAG (optional)
#
# Writes WORK_DIR/notes.md and prints its path to stdout.
#
# Upstream's notes are reduced to their headings and bullets and passed through
# scripts/sensitive-gate.sh --filter, so text from elsewhere cannot block a release.
# The bullet of our patch is scoped "YouTube Music - Keep played songs", which is how the
# Manager tells that installed YouTube Music apps have an update; it is only written when the
# patch changed, so a rebuild for a new upstream release does not flag apps without cause.

set -euo pipefail
. "$(dirname "$0")/lib.sh"

tag="${1:-}"
patch_changed="${2:-}"
checkout="${3:-}"
[ -n "$tag" ] && [ -n "$patch_changed" ] || die "usage: scripts/write-notes.sh TAG PATCH_CHANGED [CHECKOUT]"

base="$(upstream_version "$tag")"
notes="$WORK_DIR/notes.md"
mkdir -p "$WORK_DIR"

{
    printf 'Built from [Morphe Patches %s](https://github.com/%s/releases/tag/%s) with one patch added: Keep played songs for YouTube Music. ' \
        "$tag" "$UPSTREAM_REPOSITORY" "$tag"
    printf 'This build is not made or endorsed by the Morphe project.\n'

    if [ "$patch_changed" = "true" ]; then
        printf '\n### Keep played songs\n\n'
        printf '* **YouTube Music - Keep played songs:** The patch is new or changed in this build. It adds the switch Keep played songs under Settings > Morphe > Miscellaneous.\n'
    fi

    upstream_changelog="${checkout:+$checkout/CHANGELOG.md}"
    if [ -n "$upstream_changelog" ] && [ -f "$upstream_changelog" ]; then
        section="$(awk -v ver="$base" '
            /^##?#? / && /\([0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]\)/ {
                if (inside) exit
                if (index($0, "[" ver "]") || index($0, " " ver " ")) { inside = 1; next }
            }
            inside && /^#+ / { print ""; print; print ""; next }
            inside && /^[*-] / { print }
        ' "$upstream_changelog" | bash "$ROOT/scripts/sensitive-gate.sh" --filter)"
        if [ -n "$section" ]; then
            printf '\nUpstream changes in %s:\n%s\n' "$tag" "$section"
        fi
    fi
} >"$notes"

log "wrote $notes"
printf '%s\n' "$notes"
