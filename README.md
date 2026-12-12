# Keep Played Songs Patches

A patch source for Morphe Manager. It publishes the YouTube and YouTube Music patches of
[Morphe Patches](https://github.com/MorpheApp/morphe-patches) with one patch added, Keep played
songs for YouTube Music. A new bundle is built automatically whenever upstream publishes a stable
release.

This is not a release of the Morphe project, which neither makes nor endorses it. Everything
except the one patch is upstream's work; report problems with these builds here, not upstream.

The scripts read this repository's path on GitHub from `REPOSITORY` in
[source.env](source.env) (and from GitHub itself when they run there).

## Adding it in Morphe Manager

Either of these:

- Under **Sources**, add a source and paste the repository's address,
  `https://github.com/42-evey/morphe-keep-played-songs`. The Manager reads the bundle file at the top of the `main`
  branch. The folder's address, `https://github.com/42-evey/morphe-keep-played-songs/tree/main/music-keep`, works too
  and reads the same bundle from the folder.
- On the phone, open `https://morphe.software/add-source?github=42-evey/morphe-keep-played-songs`. The Manager
  turns this into the repository address above. Such a link names a repository, not a folder.

The bundle shows up as "Keep Played Songs Patches". Turning on pre-releases for this source
changes nothing for now: there is only the stable channel, and the Manager falls back to it.

## The extra patch

**Keep played songs** (YouTube Music) adds a switch "Keep played songs" under
Settings > Morphe > Miscellaneous in YouTube Music:

- on: the song cache is never deleted, so songs you have played stay on the device;
- off: the cache is limited as usual, and the app deletes the oldest songs when it is full.

The switch takes effect without restarting the app. The change itself is
[music-keep/keep-played-songs.patch](music-keep/keep-played-songs.patch), a plain `git diff`
against upstream.

## How a release is made

The workflow [Follow upstream](.github/workflows/follow-upstream.yml) runs every day and can be
started by hand with an upstream tag. Each step is a script under [scripts/](scripts/):

1. `latest-upstream-tag.sh` finds upstream's newest stable release.
2. `plan-release.sh` compares it and the patch with
   [music-keep/upstream-release](music-keep/), what was published last. When both are the same,
   nothing happens.
3. `prepare-upstream.sh` checks out upstream at that tag and applies the patch. When the patch no
   longer applies, the run lists the files and opens one issue.
4. `build-bundle.sh` builds the bundle with `buildAndroid` (the only task that compiles it to the
   DEX the Manager loads), under our name and version, signed when a signing key is set.
5. `check-bundle.sh` refuses a bundle that lacks `classes.dex`, the patch or its extension class.
6. `write-notes.sh` writes the release notes, `record-release.sh` writes `patches-bundle.json`,
   `CHANGELOG.md` and `music-keep/upstream-release`, and `sensitive-gate.sh` checks every file
   before the release is created on GitHub and the files are pushed.

Versions are upstream's version with one more number: upstream 2.5.0 becomes 2.5.0.1, and a
rebuild of the same upstream release after the patch changes becomes 2.5.0.2. The Manager treats
each as newer than the last and none as a pre-release.

To run the steps by hand you need bash, git, curl, jq, unzip, a JDK 21 and the Android SDK, and
`GITHUB_ACTOR` and `GITHUB_TOKEN` set to a GitHub user and a token that can read packages, which
upstream's build needs. For example: `bash scripts/prepare-upstream.sh v2.5.0`, then
`bash scripts/build-bundle.sh work/upstream 2.5.0.1`. Everything is written under `work/`.

### Signing

Bundles are signed when the repository secret `MORPHE_SIGNING_KEY` holds a Base64 Ed25519 private
key (upstream's Gradle plugin makes one with `./gradlew generateSigningKey`). The Manager keeps the
key of the first signed bundle it installs from a source and refuses bundles signed otherwise, so
put the public key in `SIGNING_PUBLIC_KEY` in `source.env` and never change it.

## Licence

GNU General Public License version 3, see [LICENSE](LICENSE), with the additional terms of
upstream's notice. [NOTICE](NOTICE) says what is upstream's and what is ours.
