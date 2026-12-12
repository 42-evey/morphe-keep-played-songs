#!/usr/bin/env bash
#
# Prints the tag of upstream's newest release on a channel, such as v2.5.0.
#
# Usage: scripts/latest-upstream-tag.sh [stable|dev]
#   stable (default)  the newest release GitHub marks as latest; it must be a plain vX.Y.Z tag
#   dev               the newest pre-release tagged vX.Y.Z-dev.N
#
# Reads the GitHub API, without a token or with GITHUB_TOKEN when it is set.
# Writes the tag to stdout and nothing else.

set -euo pipefail
. "$(dirname "$0")/lib.sh"

channel="${1:-stable}"

case "$channel" in
    stable)
        tag="$(github_api "repos/$UPSTREAM_REPOSITORY/releases/latest" | jq -r '.tag_name // empty')"
        [[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] \
            || die "upstream's latest release has the tag '$tag', which is not a stable vX.Y.Z tag"
        ;;
    dev)
        tag="$(github_api "repos/$UPSTREAM_REPOSITORY/releases?per_page=30" \
            | jq -r '[.[] | select(.draft | not) | select(.tag_name | test("^v[0-9]+\\.[0-9]+\\.[0-9]+-dev\\.[0-9]+$"))][0].tag_name // empty')"
        [ -n "$tag" ] || die "no upstream pre-release tagged vX.Y.Z-dev.N among the last 30 releases"
        ;;
    *)
        die "unknown channel '$channel', expected stable or dev"
        ;;
esac

printf '%s\n' "$tag"
