#!/usr/bin/env bash
#
# Keeps private details out of this public repository and its releases.
#
# Usage:
#   scripts/sensitive-gate.sh            checks every file git tracks or would add
#   scripts/sensitive-gate.sh FILE...    checks the given files
#   scripts/sensitive-gate.sh --filter   copies stdin to stdout without the lines that would fail
#
# A line fails when it holds any of:
#   - an e-mail address other than the one in ALLOWED_EMAIL
#   - a home or mount directory path
#   - an address in a private network range (10, 172.16 to 172.31, 192.168)
#   - a tracker key: capital letters, a dash and digits
#   - one of the private words in WORDS (any case)
# The patterns are written so that this file does not match itself.
#
# Check mode prints FILE:LINE and the rule for each failing line, never the line itself, as CI
# logs are public, and exits 1 when anything fails. Filter mode is for text from elsewhere, such
# as upstream's release notes, so it cannot block a release.

set -euo pipefail
. "$(dirname "$0")/lib.sh"

ALLOWED_EMAIL='evey@evey.cc'
ALLOWED_EMAIL_RE='evey@evey\.cc'
EMAIL='[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'
PATHS='/hom[e]/|/mn[t]/|/run/hos[t]'
PRIVATE_NET='(^|[^0-9.])(10\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}|172\.(1[6-9]|2[0-9]|3[01])\.[0-9]{1,3}\.[0-9]{1,3}|192\.16[8]\.[0-9]{1,3}\.[0-9]{1,3})([^0-9]|$)'
TRACKER_KEY='(^|[^A-Za-z0-9_])[A-Z]{2,}-[0-9]+([^0-9]|$)'
WORDS='heimdal[l]|vault4[2]|(^|[^a-z0-9])vs[h]([^a-z0-9]|$)'

if [ "${1:-}" = "--filter" ]; then
    placeholder='ALLOWED_ADDRESS_PLACEHOLDER'
    sed -E "s/$ALLOWED_EMAIL_RE/$placeholder/g" \
        | { grep -v -E "$EMAIL|$PATHS|$PRIVATE_NET|$TRACKER_KEY" || true; } \
        | { grep -v -i -E "$WORDS" || true; } \
        | sed "s/$placeholder/$ALLOWED_EMAIL/g"
    exit 0
fi

if [ "$#" -gt 0 ]; then
    files=("$@")
else
    mapfile -t files < <(git -C "$ROOT" ls-files --cached --others --exclude-standard)
    files=("${files[@]/#/$ROOT/}")
fi

failures=0
report() {
    local file="$1" rule="$2" lines="$3" line
    for line in $lines; do
        printf '%s:%s: %s\n' "${file#"$ROOT"/}" "$line" "$rule" >&2
        failures=$((failures + 1))
    done
}

for file in "${files[@]}"; do
    [ -f "$file" ] || continue
    report "$file" "e-mail address other than $ALLOWED_EMAIL" \
        "$( { grep -n -o -E "$EMAIL" "$file" || true; } | { grep -v -x -E "[0-9]+:$ALLOWED_EMAIL_RE" || true; } | cut -d: -f1 | sort -un)"
    report "$file" "home or mount path" "$( { grep -n -E "$PATHS" "$file" || true; } | cut -d: -f1)"
    report "$file" "private network address" "$( { grep -n -E "$PRIVATE_NET" "$file" || true; } | cut -d: -f1)"
    report "$file" "tracker key" "$( { grep -n -E "$TRACKER_KEY" "$file" || true; } | cut -d: -f1)"
    report "$file" "private word" "$( { grep -n -i -E "$WORDS" "$file" || true; } | cut -d: -f1)"
done

if [ "$failures" -gt 0 ]; then
    die "$failures line(s) hold private details, see above; nothing is published"
fi
log "sensitive gate: ${#files[@]} file(s) clean"
