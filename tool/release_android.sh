#!/bin/bash
# Builds the signed App Bundle for Google Play on this machine, checks it and,
# with --upload, sends it to a Play track (werkbank upload-play) with the
# release notes store/android/play-notes.txt (werkbank notes).
# The Android counterpart of tool/archive_ios.sh: releases are built locally
# only, CI just validates (docs/development.md "CI minutes").
#
# Usage: tool/release.sh android phone|wear [--upload <track>] [--metadata]
#                                  [--completed]
#   (on an up to date main; tool/release.sh calls this script)
#
#   phone|wear   the phone and tablet bundle, or the Wear OS one for the
#                watch's own wear: tracks
#   --upload     internal, alpha, beta or production; without it nothing
#                leaves the machine
#   --metadata   then upload the store texts, icon and screenshots too
#                (fastlane metadata lane, android/fastlane)
#   --completed  release at once instead of as a draft (Play accepts only
#                drafts until the app was released once)
#
# Needs android/key.properties (upload key, see android/key.properties.example)
# and, for --upload, the service account key at
# android/play-service-account.json or PLAY_JSON_KEY. The versionCode is the
# number of commits (tool/werkbank/STANDARD.md, Version), plus 100000 for the
# watch.

set -euo pipefail

usage() {
  printf 'usage: %s phone|wear [--upload <track>] [--metadata] [--completed]\n' "$0" >&2
  exit 2
}

form_factor="${1:-}"
case "$form_factor" in
  phone | wear) shift ;;
  *) usage ;;
esac
track=""
metadata=0
status=draft
while [ $# -gt 0 ]; do
  case "$1" in
    --upload)
      track="${2:-}"
      case "$track" in internal | alpha | beta | production) ;; *) usage ;; esac
      shift 2
      ;;
    --metadata) metadata=1; shift ;;
    --completed) status=completed; shift ;;
    *) usage ;;
  esac
done

# Version, keytool and the signature check come from the werkbank.
cd "$(dirname "$0")/.."
# shellcheck source=tool/werkbank/lib/common.sh
. tool/werkbank/lib/common.sh
wb_enter_repo
wb_load_conf

name=$(wb_version name)
number=$(wb_version build)
# shellcheck source=tool/release_env.sh
. tool/release_env.sh
build_args=("${release_defines[@]}" "--build-number=$number")
[ "$form_factor" = "wear" ] && build_args+=(--android-project-arg=wear=true)

step() { printf '\n== %s\n' "$*"; }
fail() { printf 'error: %s\n' "$*" >&2; exit 1; }

# Without it Gradle signs with the debug key, and Play refuses the bundle.
[ -f android/key.properties ] || fail "android/key.properties is missing, see android/key.properties.example"

step "$form_factor bundle $name ($number)"
flutter build appbundle --release "${build_args[@]}"
bundle=build/app/outputs/bundle/release/app-release.aab
[ -f "$bundle" ] || fail "no bundle at $bundle"

step "checks"
# Signed, and not with the debug key (a keytool that really runs: the one in
# /usr/bin is a stub on macOS).
wb_check_signature "$bundle"
# Env falls back to the live project; a glued define would show here.
[ "$(unzip -p "$bundle" base/lib/arm64-v8a/libapp.so | strings | release_url_count)" -gt 0 ] ||
  fail "the bundle does not carry $release_supabase_url as a plain string"
echo "signature, Supabase URL: ok"

target="build/release/$WB_APP-$form_factor-$name-$number.aab"
mkdir -p build/release
cp "$bundle" "$target"
echo "$target"

if [ -z "$track" ]; then
  step "done"
  echo "Upload it with --upload internal (or alpha, beta, production)."
  exit 0
fi

step "upload $form_factor $name ($number) to the $track track as $status"
play_track=$track
[ "$form_factor" = "wear" ] && play_track="wear:$track"
WB_PLAY_STATUS=$status
wb_upload_play "$target" "$play_track"

if [ "$metadata" = "1" ]; then
  step "store listing"
  (cd android && PLAY_JSON_KEY="$WB_PLAY_KEY" FASTLANE_SKIP_UPDATE_CHECK=1 \
    FASTLANE_OPT_OUT_USAGE=1 LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8 \
    bundle exec fastlane metadata)
fi

step "done"
echo "Uploaded. A draft still has to be released in the Play Console."
