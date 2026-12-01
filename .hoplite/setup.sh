#!/usr/bin/env bash
# Installs the Food-Pandas toolchain: Flutter (web) and the Cloud Functions packages.
set -euo pipefail

FLUTTER_VERSION="3.47.9"
# Not FLUTTER_ROOT: developer shells and the Flutter tool point that at their own SDK.
FLUTTER_SDK="${HOPLITE_FLUTTER_ROOT:-/opt/flutter}"
FLUTTER_SDK="${FLUTTER_SDK%/}"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [ ! -x "$FLUTTER_SDK/bin/flutter" ]; then
  if [ -n "$(ls -A "$FLUTTER_SDK" 2>/dev/null)" ]; then
    echo "$FLUTTER_SDK is not empty and has no Flutter SDK; set HOPLITE_FLUTTER_ROOT to another path." >&2
    exit 1
  fi
  echo "Installing Flutter $FLUTTER_VERSION into $FLUTTER_SDK"
  mkdir -p "$(dirname "$FLUTTER_SDK")"
  # Extract beside the target and move it into place, so a failed download leaves no partial SDK.
  staging="$(mktemp -d "$FLUTTER_SDK.download.XXXXXX")"
  trap 'rm -rf "$staging"' EXIT
  curl -fsSL "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz" \
    | tar -xJf - -C "$staging" --strip-components=1
  rmdir "$FLUTTER_SDK" 2>/dev/null || true
  mv "$staging" "$FLUTTER_SDK"
  trap - EXIT
fi

# The Flutter tool reads its version from git, which rejects repositories owned by another user.
safe_dirs="$(git config --global --get-all safe.directory || true)"
if ! grep -qxF "$FLUTTER_SDK" <<<"$safe_dirs"; then
  git config --global --add safe.directory "$FLUTTER_SDK"
fi

# Never delete or overwrite an existing SDK of another version; that needs a human decision.
installed="$("$FLUTTER_SDK/bin/flutter" --version 2>/dev/null || true)"
if [[ "$installed" != *"Flutter $FLUTTER_VERSION "* ]]; then
  echo "$FLUTTER_SDK does not contain Flutter $FLUTTER_VERSION. Remove it or set HOPLITE_FLUTTER_ROOT to another path." >&2
  exit 1
fi
export PATH="$FLUTTER_SDK/bin:$PATH"
flutter config --no-analytics >/dev/null 2>&1 || true

cd "$REPO_ROOT/myapp"
flutter pub get
cd functions
npm ci --no-audit --no-fund
