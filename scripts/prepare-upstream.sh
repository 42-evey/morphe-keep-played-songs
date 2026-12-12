#!/usr/bin/env bash
#
# Checks out upstream at a release tag and applies our patch to it.
#
# Usage: scripts/prepare-upstream.sh TAG
#   TAG  upstream tag, such as v2.5.0
#
# Writes:
#   WORK_DIR/upstream            upstream at TAG with the patch applied (replaced if it exists)
#   WORK_DIR/failed-files.txt    when the patch does not apply: the files it failed on
# Prints the checkout's path to stdout. Runs git only, none of upstream's code.
#
# The patch is applied as is when it fits, else with a three-way merge against the files it was
# made from. When both fail, the script lists the files that did not apply and exits 1.

set -euo pipefail
. "$(dirname "$0")/lib.sh"

tag="${1:-}"
[ -n "$tag" ] || die "usage: scripts/prepare-upstream.sh TAG"

checkout="$WORK_DIR/upstream"
failed="$WORK_DIR/failed-files.txt"
patch="$ROOT/$PATCH_FILE"
mkdir -p "$WORK_DIR"
rm -rf "$checkout"
rm -f "$failed"

# Blobs are fetched on demand, which keeps the clone small and still lets a three-way merge
# read the files the patch was made from.
log "cloning $UPSTREAM_REPOSITORY at $tag"
git clone --quiet --filter=blob:none --no-checkout "https://github.com/$UPSTREAM_REPOSITORY.git" "$checkout"
git -C "$checkout" -c advice.detachedHead=false checkout --quiet "refs/tags/$tag"

errors="$WORK_DIR/apply-errors.txt"
if git -C "$checkout" apply --check "$patch" 2>"$errors"; then
    git -C "$checkout" apply "$patch"
    log "the patch applies cleanly to $tag"
elif git -C "$checkout" apply --3way "$patch" 2>>"$errors"; then
    log "the patch applies to $tag with a three-way merge"
else
    {
        sed -n -E \
            -e 's/^error: patch failed: (.*):[0-9]+$/\1/p' \
            -e 's/^error: ([^:]+): (does not exist in index|already exists in index|already exists in working directory|No such file or directory|patch does not apply)$/\1/p' \
            "$errors"
        git -C "$checkout" diff --name-only --diff-filter=U
    } | sort -u >"$failed"
    log "the patch does not apply to $tag. Files that did not apply:"
    if [ -s "$failed" ]; then
        sed 's/^/  /' "$failed" >&2
    else
        log "  (git named none; its messages follow)"
        sed 's/^/  /' "$errors" >&2
        echo "(see the job log)" >"$failed"
    fi
    exit 1
fi

printf '%s\n' "$checkout"
