#!/usr/bin/env bash
#
# Decides whether an upstream release needs a new bundle, and which version that bundle gets.
#
# Usage: scripts/plan-release.sh TAG [--force]
#   TAG      upstream tag to build, vX.Y.Z (stable) or vX.Y.Z-dev.N (pre-release)
#   --force  plan a release even when TAG and the patch file are the ones already published
#
# Reads the upstream-release file in the bundle folder (what was published last) and the patch.
# Writes KEY=value lines to stdout, ready for GITHUB_OUTPUT:
#   build=true|false        whether there is anything to publish
#   tag=TAG
#   version=VERSION         the version of the new bundle (empty when build=false)
#   patch_changed=true|false  whether the patch differs from the one last published
#   patch=HASH              git blob hash of the patch file
#
# Version scheme: upstream's version with one more number, our revision. A new upstream release
# starts at revision 1 (2.5.0 -> 2.5.0.1); rebuilding the same upstream release, because the patch
# changed or on --force, adds one (2.5.0.1 -> 2.5.0.2). A pre-release vX.Y.Z-dev.N becomes
# X.Y.Z-dev.(N*100 + revision), as the Manager compares pre-releases by their last number only.

set -euo pipefail
. "$(dirname "$0")/lib.sh"

tag="${1:-}"
force="false"
[ "${2:-}" = "--force" ] && force="true"
[ -n "$tag" ] || die "usage: scripts/plan-release.sh TAG [--force]"

patch="$(git -C "$ROOT" hash-object "$ROOT/$PATCH_FILE")"
published_tag="$(state_value tag)"
published_patch="$(state_value patch)"
published_version="$(state_value version)"

patch_changed="true"
[ "$patch" = "$published_patch" ] && patch_changed="false"

emit() {
    printf 'build=%s\ntag=%s\nversion=%s\npatch_changed=%s\npatch=%s\n' \
        "$1" "$tag" "$2" "$patch_changed" "$patch"
}

if [ "$tag" = "$published_tag" ] && [ "$patch_changed" = "false" ] && [ "$force" = "false" ]; then
    log "$tag with this patch is already published as $published_version, nothing to do"
    emit false ""
    exit 0
fi

base="$(upstream_version "$tag")"
revision=1
if [ "$tag" = "$published_tag" ] && [ -n "$published_version" ]; then
    last="${published_version##*.}"
    [[ "$last" =~ ^[0-9]+$ ]] || die "cannot read the revision of the published version $published_version"
    if [[ "$published_version" == *-dev.* ]]; then
        revision=$(( last % 100 + 1 ))
    else
        revision=$(( last + 1 ))
    fi
fi

if [[ "$base" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    version="$base.$revision"
elif [[ "$base" =~ ^([0-9]+\.[0-9]+\.[0-9]+)-dev\.([0-9]+)$ ]]; then
    [ "$revision" -lt 100 ] || die "more than 99 rebuilds of $tag"
    version="${BASH_REMATCH[1]}-dev.$(( BASH_REMATCH[2] * 100 + revision ))"
else
    die "unsupported upstream tag '$tag', expected vX.Y.Z or vX.Y.Z-dev.N"
fi

if [ -n "$published_version" ]; then
    newest="$(printf '%s\n%s\n' "$published_version" "$version" | sort -V | tail -n 1)"
    if [ "$newest" != "$version" ] || [ "$version" = "$published_version" ]; then
        die "$version would not be newer than the published $published_version; the Manager would not offer it"
    fi
fi

log "publishing $tag as $version (patch changed: $patch_changed)"
emit true "$version"
