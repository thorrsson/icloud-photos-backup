#!/bin/bash

set -euo pipefail

readonly OSXPHOTOS_VERSION="0.76.1"

if [[ "$(uname -s)" != "Darwin" ]]; then
  printf 'install-dependencies.sh: macOS is required\n' >&2
  exit 1
fi

if command -v uv >/dev/null 2>&1; then
  uv tool install --python 3.13 "osxphotos==$OSXPHOTOS_VERSION"
elif command -v brew >/dev/null 2>&1; then
  brew tap RhetTbull/osxphotos
  brew install osxphotos
else
  cat >&2 <<'EOF'
Neither uv nor Homebrew is installed.

Install uv from https://docs.astral.sh/uv/ and rerun this script, or install
osxphotos using the instructions at https://github.com/RhetTbull/osxphotos.
EOF
  exit 1
fi

if ! command -v exiftool >/dev/null 2>&1; then
  if command -v brew >/dev/null 2>&1; then
    brew install exiftool
  else
    cat >&2 <<'EOF'
ExifTool is required for metadata sidecars.

Install it from https://exiftool.org/ or install Homebrew and rerun this
script.
EOF
    exit 1
  fi
fi

printf 'Installed osxphotos. Run: osxphotos --version\n'
printf 'Found ExifTool. Run: exiftool -ver\n'
