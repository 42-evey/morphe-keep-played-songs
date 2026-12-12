# shellcheck shell=bash
#
# Shared helpers, sourced by the other scripts; not run on its own.
#
# Sets:
#   ROOT        the repository's top directory
#   WORK_DIR    scratch directory, ./work unless WORK_DIR is set (ignored by git)
#   everything in source.env, with REPOSITORY taken from GITHUB_REPOSITORY when that is set
# Defines:
#   die MESSAGE...      prints to stderr and exits 1
#   log MESSAGE...      prints to stderr
#   github_api PATH     GET https://api.github.com/PATH, with GITHUB_TOKEN when it is set
#   state_value KEY     a value of the upstream-release file of the bundle folder, or nothing
#   upstream_version TAG   TAG without its leading v

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# shellcheck source=../source.env
. "$ROOT/source.env"

REPOSITORY="${GITHUB_REPOSITORY:-$REPOSITORY}"
WORK_DIR="${WORK_DIR:-$ROOT/work}"
STATE_FILE="$ROOT/$BUNDLE_DIR/upstream-release"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

log() {
    printf '%s\n' "$*" >&2
}

github_api() {
    local path="$1"
    local -a auth=()
    if [ -n "${GITHUB_TOKEN:-}" ]; then
        auth=(-H "Authorization: Bearer $GITHUB_TOKEN")
    fi
    curl --fail --silent --show-error --location \
        -H 'Accept: application/vnd.github+json' \
        -H 'X-GitHub-Api-Version: 2022-11-28' \
        "${auth[@]}" \
        "https://api.github.com/$path"
}

state_value() {
    local key="$1"
    [ -f "$STATE_FILE" ] || return 0
    sed -n -E "s/^${key}=(.*)$/\\1/p" "$STATE_FILE" | tail -n 1
}

upstream_version() {
    printf '%s\n' "${1#v}"
}
