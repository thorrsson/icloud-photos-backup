#!/bin/bash

set -euo pipefail

readonly ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly TOOL="$ROOT/bin/icloud-photo-backup"
readonly TEMP_ROOT="$(mktemp -d)"
trap 'rm -rf "$TEMP_ROOT"' EXIT

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

assert_contains() {
  local expected="$1"
  local file="$2"
  grep -Fqx -- "$expected" "$file" ||
    fail "expected argument '$expected' in $file"
}

mkdir -p "$TEMP_ROOT/bin" "$TEMP_ROOT/Photo Backup" "$TEMP_ROOT/Test.photoslibrary"
cat >"$TEMP_ROOT/bin/osxphotos" <<'EOF'
#!/bin/bash
set -euo pipefail
if [[ "${1:-}" == "--version" ]]; then
  printf 'osxphotos, version test\n'
  exit 0
fi
printf '%s\n' "$@" >>"$CAPTURE_FILE"
printf '%s\n' '--- command boundary ---' >>"$CAPTURE_FILE"
while [[ $# -gt 0 ]]; do
  if [[ "$1" == "--report" ]]; then
    printf '[]\n' >"$2"
    shift 2
  else
    shift
  fi
done
printf 'mock export complete\n'
EOF
chmod +x "$TEMP_ROOT/bin/osxphotos"
cat >"$TEMP_ROOT/bin/exiftool" <<'EOF'
#!/bin/bash
printf 'test\n'
EOF
chmod +x "$TEMP_ROOT/bin/exiftool"

export PHOTO_BACKUP_ALLOW_NON_MACOS=1
export OSXPHOTOS_BIN="$TEMP_ROOT/bin/osxphotos"
export CAPTURE_FILE="$TEMP_ROOT/arguments"
export PATH="$TEMP_ROOT/bin:$PATH"

"$TOOL" init "$TEMP_ROOT/Photo Backup" >/dev/null
[[ -f "$TEMP_ROOT/Photo Backup/.icloud-photo-backup-target" ]] ||
  fail "init did not create target marker"

"$TOOL" check "$TEMP_ROOT/Photo Backup" >/dev/null
"$TOOL" backup --dry-run --verbose --limit 3 \
--library "$TEMP_ROOT/Test.photoslibrary" "$TEMP_ROOT/Photo Backup"

readonly DESTINATION="$(cd "$TEMP_ROOT/Photo Backup" && pwd -P)"
readonly ALBUM_DESTINATION="$DESTINATION/Albums"

for argument in \
export \
"$DESTINATION" \
--directory \
"{created.year}/{created.mm}" \
--exportdb \
"$DESTINATION/.icloud-photo-backup/date-export.db" \
--ignore-exportdb \
--update \
  --download-missing \
  --touch-file \
  xmp \
  json \
  --ramdb \
  --checkpoint \
  250 \
  --library \
  "$TEMP_ROOT/Test.photoslibrary" \
  --dry-run \
  --limit \
  3 \
  --verbose; do
  assert_contains "$argument" "$CAPTURE_FILE"
done

assert_contains "$ALBUM_DESTINATION" "$CAPTURE_FILE"
assert_contains "{folder_album}" "$CAPTURE_FILE"
assert_contains --dry-run "$CAPTURE_FILE"
[[ "$(grep -c -- '^--- command boundary ---$' "$CAPTURE_FILE")" -eq 2 ]] ||
  fail "backup did not run both date and album exports"

mkdir -p "$TEMP_ROOT/Not Initialized"
if "$TOOL" backup "$TEMP_ROOT/Not Initialized" >/dev/null 2>&1; then
  fail "backup accepted an uninitialized destination"
fi

if "$TOOL" backup --limit 0 "$TEMP_ROOT/Photo Backup" >/dev/null 2>&1; then
  fail "backup accepted an invalid limit"
fi

[[ ! -e "$TEMP_ROOT/Photo Backup/.icloud-photo-backup/run.lock" ]] ||
  fail "backup lock was not cleaned up"

printf 'All tests passed\n'
