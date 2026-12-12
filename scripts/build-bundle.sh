#!/usr/bin/env bash
#
# Builds the patch bundle Morphe Manager loads from a prepared upstream checkout.
#
# Usage: scripts/build-bundle.sh CHECKOUT VERSION
#   CHECKOUT  upstream with the patch applied, from scripts/prepare-upstream.sh
#   VERSION   version the bundle gets, from scripts/plan-release.sh, such as 2.5.0.1
#
# Environment:
#   GITHUB_ACTOR, GITHUB_TOKEN  required; upstream's build reads its libraries from GitHub
#                               Packages with them (a token that can read packages)
#   MORPHE_SIGNING_KEY          optional Base64 Ed25519 private key; when set, the bundle is signed
#   ANDROID_HOME                the Android SDK, which upstream's extensions are built with
#
# Writes CHECKOUT/patches/build/libs/patches-VERSION.mpp and prints its path to stdout.
#
# Only buildAndroid compiles the patches to DEX and puts classes.dex in the bundle; the plain
# build task writes a desktop-only file the Manager cannot load.
# This runs upstream's Gradle build, so it gets only the credentials that build needs.

set -euo pipefail
. "$(dirname "$0")/lib.sh"

checkout="${1:-}"
version="${2:-}"
[ -n "$checkout" ] && [ -n "$version" ] || die "usage: scripts/build-bundle.sh CHECKOUT VERSION"
[ -x "$checkout/gradlew" ] || die "$checkout is not an upstream checkout"
[ -n "${GITHUB_ACTOR:-}" ] || die "GITHUB_ACTOR is not set (the GitHub user the token belongs to)"
[ -n "${GITHUB_TOKEN:-}" ] || die "GITHUB_TOKEN is not set (a token that can read GitHub Packages)"

cd "$checkout"
# CHECKOUT may be relative to where this was called from; the paths below are used after the cd.
checkout=$(pwd)

# The bundle carries our version, so the Manager sees every rebuild as newer, also for apps
# patched with an earlier one. Set in the checkout's gradle.properties, which only this build reads.
grep -q -E '^version *=' gradle.properties || die "upstream's gradle.properties has no version line"
sed -i -E "s/^version *=.*/version = $version/" gradle.properties

# Upstream's public key would make the build refuse any other key, so it goes. Our bundle is signed
# with our key or not at all, and scripts/check-bundle.sh compares the key with the expected one.
rm -f morphe-signing.pub morphe-signing.key

if [ -n "${MORPHE_SIGNING_KEY:-}" ]; then
    log "building $version, signed"
else
    log "building $version, unsigned (MORPHE_SIGNING_KEY is not set)"
fi

# Gradle reports a registry that refuses the token as "plugin was not found", which hides the
# cause. So ask the registry for upstream's build plugin first and say what it answered.
plugin=$(sed -n -E 's/.*id\("app\.morphe\.patches"\) version "([^"]+)".*/\1/p' settings.gradle.kts | head -n 1)
[ -n "$plugin" ] || die "upstream's settings.gradle.kts names no app.morphe.patches plugin version"
marker="app/morphe/patches/app.morphe.patches.gradle.plugin/$plugin/app.morphe.patches.gradle.plugin-$plugin.pom"
answer=$(curl -s -o /dev/null -w '%{http_code}' -L -u "$GITHUB_ACTOR:$GITHUB_TOKEN" \
    "https://maven.pkg.github.com/MorpheApp/registry/$marker" || true)
[ "$answer" = 200 ] || die "the package registry answered HTTP $answer for build plugin $plugin (GITHUB_TOKEN cannot read it, or the version is not published)"
log "the package registry has build plugin $plugin"

./gradlew --no-daemon --stacktrace :patches:buildAndroid -PpatchesName="$BUNDLE_NAME" >&2

bundle="$checkout/patches/build/libs/patches-$version.mpp"
[ -f "$bundle" ] || die "the build wrote no $bundle"
printf '%s\n' "$bundle"
