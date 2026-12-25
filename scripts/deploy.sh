#!/usr/bin/env bash
#
# deploy.sh — one-shot release helper (web → Vercel, Android → Firebase, iOS → device).
#
# Project-agnostic: the Android app id is read from ./firebase.json and the log
# name from pubspec. Per-project settings live in a git-ignored scripts/deploy.env.
#
# Every run first bumps the version in pubspec.yaml (patch +1, carrying 9 -> 0
# into the next field, e.g. 0.1.9+19 -> 0.2.0+20), then runs the selected
# stage(s). It never stages or commits anything. When finished it prints the log-file path and
# the commit message to use: "Update version to <version> (<build>)".
#
# Stages (run all, or pick one):
#   web         Build Flutter web and deploy it to Vercel (prod).
#   distribute  Build a release Android APK and upload it to
#               Firebase App Distribution (tester group).
#   install     Install a development-signed IPA onto the "Bazooka" iPhone.
#   all         web + distribute + install
#   (default)   all on a Mac; web + distribute elsewhere, as iOS needs Xcode
#
# Usage:
#   scripts/deploy.sh                 # everything this computer can do
#   scripts/deploy.sh web             # just the Vercel web deploy
#   scripts/deploy.sh distribute install
#
# Config (env var, or put these in a git-ignored scripts/deploy.env to override):
#   FAD_GROUPS           Firebase App Distribution group(s)      [auto: firebase.json projectId, e.g. fefu]
#   FIREBASE_ACCOUNT     Google account to upload with            [the one logged in]
#   DEPLOY_DEVICE        device name/id to install onto          [Bazooka]
#   ANDROID_APP_ID       Firebase Android app id                 [auto from firebase.json]
#   ANDROID_FORMAT       apk, or aab (needs a link to Google Play)  [apk]
#   SERVER_SETTINGS      file with the server settings           [server.json]
#   DEPLOY_LOG           log file path                           [/tmp/<name>_deploy_<ts>.log]
#
# Prereqs: flutter, vercel, firebase CLIs on PATH; `firebase login` done. The
# Android build needs your signing key (README.md, "Sign the Android app"). The
# install stage additionally needs a paid Apple account + automatic signing in
# Xcode (it builds and side-loads an iOS IPA onto the device).

set -euo pipefail

# ── Locate repo root regardless of where the script is invoked from ──────────
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$REPO_ROOT"

# Optional local config (git-ignored) for overrides.
# shellcheck disable=SC1091
[ -f "$SCRIPT_DIR/deploy.env" ] && source "$SCRIPT_DIR/deploy.env"

# Mirror everything to a timestamped log file (path printed when we finish).
# Capture colour support against the real terminal *before* redirecting stdout.
[ -t 1 ] && COLOR=1 || COLOR=0
PROJECT="$(grep -E '^name:' pubspec.yaml | awk '{print $2}' | tr -d '\r')"
LOG="${DEPLOY_LOG:-/tmp/${PROJECT:-app}_deploy_$(date +%Y%m%d-%H%M%S).log}"
exec > >(tee "$LOG") 2>&1

# ── Constants ────────────────────────────────────────────────────────────────
# Android app id: use override, else parse the first android appId in firebase.json.
ANDROID_APP_ID="${ANDROID_APP_ID:-$(
  grep -oE '"appId":"1:[0-9]+:android:[a-z0-9]+"' firebase.json 2>/dev/null \
    | head -1 | sed -E 's/.*"(1:[^"]+)"/\1/'
)}"
# Tester group: override, else derive from the firebase.json projectId
# (e.g. "fefu-37eaf" -> fefu; group ids are lowercase).
FAD_GROUPS="${FAD_GROUPS:-$(
  grep -oE '"projectId":"[^"]+"' firebase.json 2>/dev/null | head -1 \
    | sed -E 's/.*"projectId":"([^-"]+).*/\1/' | tr '[:upper:]' '[:lower:]'
)}"
FIREBASE_PROJECT="$(
  grep -oE '"projectId":"[^"]+"' firebase.json 2>/dev/null | head -1 \
    | sed -E 's/.*"projectId":"([^"]+)"/\1/'
)"
FIREBASE_ACCOUNT="${FIREBASE_ACCOUNT:-}"
DEPLOY_DEVICE="${DEPLOY_DEVICE:-Bazooka}"                  # flutter matches name prefixes

# Release builds refuse to start without these (README.md, "Connect Supabase").
SERVER_SETTINGS="${SERVER_SETTINGS:-server.json}"

# Firebase takes an AAB only when the app is linked to Google Play.
ANDROID_FORMAT="${ANDROID_FORMAT:-apk}"

IPA_BUILT=""   # set once the IPA exists this run, so we only build it once
IPA_PATH=""
NEW_VERSION=""  # set by bump_version; used in the final commit-message hint
NEW_BUILD=""

# ── Pretty logging ───────────────────────────────────────────────────────────
if [ "$COLOR" = 1 ]; then BOLD=$'\033[1m'; BLUE=$'\033[34m'; GREEN=$'\033[32m'; YELLOW=$'\033[33m'; RED=$'\033[31m'; RESET=$'\033[0m'
else BOLD=""; BLUE=""; GREEN=""; YELLOW=""; RED=""; RESET=""; fi
step() { printf '\n%s==> %s%s\n' "$BOLD$BLUE" "$1" "$RESET"; }
info() { printf '%s%s%s\n' "$GREEN" "$1" "$RESET"; }
warn() { printf '%s%s%s\n' "$YELLOW" "$1" "$RESET"; }
die()  { printf '%s%s%s\n' "$RED" "$1" "$RESET" >&2; exit 1; }

require() { command -v "$1" >/dev/null 2>&1 || die "Required tool '$1' not found on PATH."; }

# Release notes shared by App Distribution: version + commit.
release_notes() {
  local version sha subject
  version="$(grep -E '^version:' pubspec.yaml | awk '{print $2}' | tr -d '\r')"
  sha="$(git rev-parse --short HEAD 2>/dev/null || echo nogit)"
  subject="$(git log -1 --pretty=%s 2>/dev/null || echo '')"
  printf 'v%s (%s) — %s' "$version" "$sha" "$subject"
}

# ── Pre-flight: bump pubspec version ─────────────────────────────────────────
# patch +1, carrying a 9 into the next field (minor, then major); build always
# +1.  0.1.5+15 -> 0.1.6+16   |   0.1.9+19 -> 0.2.0+20
bump_version() {
  local line current semver build major minor patch new tmp
  line="$(grep -E '^version:' pubspec.yaml | tr -d '\r' || true)"
  [ -n "$line" ] || die "No 'version:' line in pubspec.yaml."
  current="${line#version:}"; current="${current// /}"   # 0.1.9+19
  semver="${current%%+*}"                                  # 0.1.9
  build="${current##*+}"                                   # 19
  IFS=. read -r major minor patch <<< "$semver"

  # Force base-10 so a leading zero is never read as octal.
  major=$((10#$major)); minor=$((10#$minor)); patch=$((10#$patch)); build=$((10#$build))
  build=$((build + 1))
  patch=$((patch + 1))
  if [ "$patch" -gt 9 ]; then patch=0; minor=$((minor + 1)); fi
  if [ "$minor" -gt 9 ]; then minor=0; major=$((major + 1)); fi

  NEW_VERSION="$major.$minor.$patch"
  NEW_BUILD="$build"
  new="$NEW_VERSION+$NEW_BUILD"

  # Rewrite via a temp file (portable; avoids GNU/BSD `sed -i` differences).
  tmp="$(mktemp)"
  sed -E "s/^version:[^\r]*/version: $new/" pubspec.yaml > "$tmp" && mv "$tmp" pubspec.yaml
  info "Version: $current -> $new"
}

prepare_release() {
  step "Bumping version in pubspec.yaml"
  bump_version
}

# android/app/build.gradle.kts stops a release build without the key. Notice it
# here, before the version is bumped or the web app goes live.
check_android_key() {
  local problem="" name
  [ -f upload.jks ] || problem="upload.jks is missing in the project folder"
  for name in KEYSTORE_PASSWORD KEY_ALIAS KEY_PASSWORD; do
    [ -n "$problem" ] && break
    grep -qE "^[[:space:]]*$name[[:space:]]*=[[:space:]]*[^[:space:]]" android/local.properties 2>/dev/null \
      || problem="android/local.properties has no $name"
  done
  [ -z "$problem" ] || die "$problem, so no Android release can be built.
README.md, \"Sign the Android app\", says what to do.
To deploy only the web app:   scripts/deploy.sh web"
}

# ── Stage: build + deploy web to Vercel ──────────────────────────────────────
deploy_web() {
  require flutter; require vercel

  step "Building Flutter web"
  # Flutter can reuse an old plugin list after a plugin was added.
  rm -rf .dart_tool/flutter_build
  flutter build web --release --dart-define-from-file="$SERVER_SETTINGS"

  # Carry a vercel.json (e.g. rewrites/proxies) into the output if the project
  # has one — optional, so skip silently when absent.
  [ -f vercel.json ] && cp vercel.json build/web/vercel.json

  # Reuse a persisted project link so `flutter clean` doesn't force a relink.
  if [ -d "$REPO_ROOT/.vercel" ]; then
    rm -rf build/web/.vercel
    cp -R "$REPO_ROOT/.vercel" build/web/.vercel
  else
    warn "No Vercel project linked yet — you'll be prompted to set one up once."
  fi

  step "Deploying to Vercel (prod)"
  ( cd build/web && vercel deploy --prod )

  # Persist the (possibly new) link back to the repo root for next time.
  if [ -d build/web/.vercel ]; then
    rm -rf "$REPO_ROOT/.vercel"
    cp -R build/web/.vercel "$REPO_ROOT/.vercel"
  fi
  info "Web deploy complete."
}

# ── Build the iOS IPA once, reused by distribute + install ───────────────────
ensure_ipa() {
  [ -n "$IPA_BUILT" ] && return 0
  require flutter

  step "Building development-signed iOS IPA"
  flutter build ipa --release --export-method development \
    --dart-define-from-file="$SERVER_SETTINGS"

  IPA_PATH="$(ls -t build/ios/ipa/*.ipa 2>/dev/null | head -1 || true)"
  [ -n "$IPA_PATH" ] || die "No IPA produced under build/ios/ipa/ (check Xcode signing)."
  IPA_BUILT=1
  info "Built $IPA_PATH"
}

# ── Firebase account ─────────────────────────────────────────────────────────
# The CLI, as FIREBASE_ACCOUNT when that is set.
fb() { firebase "$@" ${FIREBASE_ACCOUNT:+--account "$FIREBASE_ACCOUNT"}; }

# The CLI login is shared by every project on this computer, so make sure the
# account in use can see this project.
check_firebase_access() {
  require firebase
  step "Checking Firebase access to $FIREBASE_PROJECT"
  local projects
  projects="$(fb projects:list --json 2>/dev/null </dev/null || true)"
  grep -qF "\"$FIREBASE_PROJECT\"" <<< "$projects" && { info "OK"; return 0; }
  firebase login:list </dev/null || true
  die "This Firebase account cannot see $FIREBASE_PROJECT (or you are offline).
Add the right one:   firebase login:add
Then put this in scripts/deploy.env:   FIREBASE_ACCOUNT=you@example.com"
}

# ── Stage: build AAB/APK + upload to Firebase App Distribution ───────────────────
distribute_android() {
  require flutter; require firebase
  [ -n "$ANDROID_APP_ID" ] || die "ANDROID_APP_ID unset and not found in firebase.json."
  [ -n "$FAD_GROUPS" ] || die "FAD_GROUPS unset — add 'FAD_GROUPS=<group>' to scripts/deploy.env."

  local target file
  case "$ANDROID_FORMAT" in
    aab) target=appbundle; file="build/app/outputs/bundle/release/app-release.aab" ;;
    apk) target=apk;       file="build/app/outputs/flutter-apk/app-release.apk" ;;
  esac
  step "Building release $ANDROID_FORMAT"
  flutter build "$target" --release --dart-define-from-file="$SERVER_SETTINGS"
  [ -f "$file" ] || die "No file produced at $file."

  step "Uploading to Firebase App Distribution (groups: $FAD_GROUPS)"
  fb appdistribution:distribute "$file" \
    --app "$ANDROID_APP_ID" \
    --groups "$FAD_GROUPS" \
    --release-notes "$(release_notes)"
  info "App Distribution upload complete."
}

# ── Stage: install IPA onto the Bazooka iPhone ───────────────────────────────
install_ios() {
  require flutter
  ensure_ipa

  step "Installing onto '$DEPLOY_DEVICE'"
  flutter install -d "$DEPLOY_DEVICE" --use-application-binary="$IPA_PATH"
  info "Installed on $DEPLOY_DEVICE."
}

# ── Dispatch ─────────────────────────────────────────────────────────────────
run_stage() {
  case "$1" in
    web)        deploy_web ;;
    distribute) distribute_android ;;
    install)    install_ios ;;
    all)        deploy_web; distribute_android; install_ios ;;
    *) die "Unknown stage '$1'. Use: web | distribute | install | all" ;;
  esac
}

main() {
  local stages=("$@")
  if [ ${#stages[@]} -eq 0 ]; then
    if [ "$(uname -s)" = Darwin ]; then
      stages=(all)
    else
      stages=(web distribute)
      warn "Not a Mac: skipping the iOS install."
    fi
  fi

  case "$ANDROID_FORMAT" in aab|apk) ;; *) die "ANDROID_FORMAT must be aab or apk." ;; esac

  # Fail on a missing key or the wrong Firebase account before anything is
  # bumped or built.
  [ -f "$SERVER_SETTINGS" ] || die "$SERVER_SETTINGS is missing (README.md, \"Connect Supabase\")."
  for s in "${stages[@]}"; do
    case "$s" in distribute|all) check_android_key; check_firebase_access; break ;; esac
  done

  prepare_release                                   # bump version
  for s in "${stages[@]}"; do run_stage "$s"; done

  step "Done."
  info "Log file:       $LOG"
  info "Commit message: Update version to $NEW_VERSION ($NEW_BUILD)"
  printf 'Quick commit:   git commit pubspec.yaml -m "Update version to %s (%s)"\n' \
    "$NEW_VERSION" "$NEW_BUILD"
}

main "$@"
