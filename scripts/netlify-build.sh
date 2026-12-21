#!/usr/bin/env bash
# Builds the Flutter web app on Netlify.
#
# Netlify has no Flutter preinstalled, so this downloads the current stable
# Flutter SDK release archive (kept in Netlify's build cache between builds)
# and compiles the web app into build/web.
set -euo pipefail

RELEASES_URL=https://storage.googleapis.com/flutter_infra_release/releases/releases_linux.json
FLUTTER_DIR="${NETLIFY_CACHE_DIR:-$HOME}/flutter"
RELEASES_JSON="$(mktemp --suffix=.json)"

curl -fsSL "$RELEASES_URL" -o "$RELEASES_JSON"

if [ ! -x "$FLUTTER_DIR/bin/flutter" ]; then
  rm -rf "$FLUTTER_DIR"
  mkdir -p "$(dirname "$FLUTTER_DIR")"
  ARCHIVE_URL=$(node -e '
    const r = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"));
    const x = r.releases.find(e => e.hash === r.current_release.stable);
    console.log(r.base_url + "/" + x.archive);
  ' "$RELEASES_JSON")
  echo "Downloading $ARCHIVE_URL"
  curl -fsSL "$ARCHIVE_URL" | tar -xJ -C "$(dirname "$FLUTTER_DIR")"
fi

export PATH="$FLUTTER_DIR/bin:$PATH"
git config --global --add safe.directory '*'

# First run builds the Flutter tool itself.
flutter config --no-analytics >/dev/null

# Flutter normally works out its own version from git history, which this
# build environment does not allow, so it ends up as "0.0.0-unknown" and
# packages such as google_fonts refuse to install. Write the real version
# (looked up from the official release list by the SDK's commit) into the
# version file Flutter reads first.
node -e '
  const fs = require("fs");
  const [releasesPath, flutterDir, revision] = process.argv.slice(1);
  const r = JSON.parse(fs.readFileSync(releasesPath, "utf8"));
  const rel = r.releases.find(e => e.hash === revision && e.channel === "stable")
           || r.releases.find(e => e.hash === r.current_release.stable);
  const file = flutterDir + "/bin/cache/flutter.version.json";
  let v = {};
  try { v = JSON.parse(fs.readFileSync(file, "utf8")); } catch {}
  let engine = v.engineRevision;
  try { engine = engine || fs.readFileSync(flutterDir + "/bin/cache/engine.stamp", "utf8").trim(); } catch {}
  const date = rel.release_date.replace("T", " ").replace(/\.\d+Z$|Z$/, "");
  Object.assign(v, {
    frameworkVersion: rel.version,
    flutterVersion: rel.version,
    channel: "stable",
    repositoryUrl: "https://github.com/flutter/flutter.git",
    frameworkRevision: rel.hash,
    frameworkCommitDate: date,
    engineRevision: engine || rel.hash,
    dartSdkVersion: v.dartSdkVersion || rel.dart_sdk_version,
    devToolsVersion: v.devToolsVersion || "unknown",
  });
  fs.writeFileSync(file, JSON.stringify(v, null, 2));
  console.log("Using Flutter " + rel.version + " (stable)");
' "$RELEASES_JSON" "$FLUTTER_DIR" "$(cd "$FLUTTER_DIR" && git rev-parse HEAD 2>/dev/null || true)"

flutter --version
flutter pub get
flutter build web --release
