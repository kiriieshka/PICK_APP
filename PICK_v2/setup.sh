#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
command -v flutter >/dev/null || { echo 'Flutter SDK not found in PATH. Install Flutter first.' >&2; exit 1; }
if [[ ! -d android || ! -d ios ]]; then
  temp_dir=$(mktemp -d)
  trap 'rm -rf "$temp_dir"' EXIT
  flutter create --no-pub --platforms=android,ios --org com.picktraining --project-name pick_app "$temp_dir/pick_app"
  for platform in android ios; do
    if [[ ! -d "$platform" ]]; then cp -R "$temp_dir/pick_app/$platform" "$platform"; fi
  done
  if [[ ! -f .metadata ]]; then cp "$temp_dir/pick_app/.metadata" .metadata; fi
fi
python3 tools/configure_native.py
flutter pub get
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter test
printf '\nReady: flutter run\n'
