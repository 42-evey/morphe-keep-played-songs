#!/usr/bin/env bash
#
# Writes a patches-bundle.json in the shape Morphe Manager reads a source from.
#
# Usage: scripts/write-bundle-json.sh OUTPUT VERSION DOWNLOAD_URL CREATED_AT DESCRIPTION_FILE [PUBLIC_KEY]
#   OUTPUT            the file to write, such as music-keep/patches-bundle.json
#   VERSION           the bundle version, such as 2.5.0.1 (no leading v)
#   DOWNLOAD_URL      where the .mpp is downloaded from
#   CREATED_AT        release time in UTC, YYYY-MM-DDTHH:MM:SS
#   DESCRIPTION_FILE  Markdown file whose text becomes the description
#   PUBLIC_KEY        Base64 key the bundle is signed with; left out of the file when empty
#
# Fields: version, download_url, created_at, description, page_url (the release page of
# VERSION in this repository) and, for a signed bundle, public_key. The Manager downloads again
# whenever version or created_at changes, so both stay fixed once a release is published.

set -euo pipefail
. "$(dirname "$0")/lib.sh"

[ "$#" -ge 5 ] || die "usage: scripts/write-bundle-json.sh OUTPUT VERSION DOWNLOAD_URL CREATED_AT DESCRIPTION_FILE [PUBLIC_KEY]"
output="$1"
version="$2"
download_url="$3"
created_at="$4"
description_file="$5"
public_key="${6:-}"

[[ "$version" =~ ^[0-9] ]] || die "version '$version' must start with a digit, without a leading v"
[[ "$created_at" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}$ ]] \
    || die "created_at '$created_at' must be YYYY-MM-DDTHH:MM:SS in UTC"
[ -f "$description_file" ] || die "$description_file does not exist"

mkdir -p "$(dirname "$output")"
jq -n \
    --arg version "$version" \
    --arg download_url "$download_url" \
    --arg created_at "$created_at" \
    --rawfile description "$description_file" \
    --arg page_url "https://github.com/$REPOSITORY/releases/tag/v$version" \
    --arg public_key "$public_key" \
    '{
        version: $version,
        download_url: $download_url,
        created_at: $created_at,
        description: ($description | sub("\\s+$"; "")),
        page_url: $page_url
    } + (if $public_key == "" then {} else {public_key: $public_key} end)' \
    >"$output"

log "wrote $output for $version"
