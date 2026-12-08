#!/usr/bin/env bash
# Download, verify and extract the PRISM-2026 dataset.
#
#   ./scripts/download.sh                    # everything (33 days + view trees + manifests)
#   ./scripts/download.sh W5 W6              # whole weekly blocks (W2 .. W8)
#   ./scripts/download.sh 2026.11.03         # single days
#   NO_VIEWS=1 ./scripts/download.sh W8      # sessions only, skip view trees and manifests
#
# The data lives in this repository's GitHub Release assets, not in the git tree.
# Override with environment variables:
#   REPO  target repository (default illiard1209/PRISM-2026-Dataset)
#   TAG   release tag       (default v2.0.0)
#   DEST  download location (default ./data)
set -euo pipefail

REPO="${REPO:-illiard1209/PRISM-2026-Dataset}"
TAG="${TAG:-v2.0.0}"
BASE="https://github.com/${REPO}/releases/download/${TAG}"
DEST="${DEST:-./data}"
ROOT="PRISM_2026"

declare -A WEEKS=(
  [W2]="2026.07.10 2026.07.11 2026.07.12"
  [W3]="2026.07.20 2026.07.21 2026.07.22 2026.07.23 2026.07.24"
  [W4]="2026.07.27 2026.07.28 2026.07.29 2026.07.30 2026.07.31"
  [W5]="2026.10.27 2026.10.28 2026.10.29 2026.10.30 2026.10.31"
  [W6]="2026.11.03 2026.11.04 2026.11.05 2026.11.06 2026.11.07"
  [W7]="2026.11.10 2026.11.11 2026.11.12 2026.11.13 2026.11.14"
  [W8]="2026.11.17 2026.11.18 2026.11.19 2026.11.20 2026.11.21"
)

command -v curl >/dev/null || { echo "curl is required." >&2; exit 1; }
command -v zstd >/dev/null || { echo "zstd is required: apt install zstd" >&2; exit 1; }

DATES=()
if [ $# -eq 0 ]; then
  for w in W2 W3 W4 W5 W6 W7 W8; do DATES+=(${WEEKS[$w]}); done
else
  for a in "$@"; do
    a="${a^^}"
    if [ -n "${WEEKS[$a]:-}" ]; then DATES+=(${WEEKS[$a]})
    elif [[ "$a" =~ ^2026\.[0-9]{2}\.[0-9]{2}$ ]]; then DATES+=("$a")
    else echo "unknown day or block: $a (use W2..W8 or YYYY.MM.DD)" >&2; exit 1; fi
  done
fi

mkdir -p "$DEST"; cd "$DEST"

fetch_and_extract() {
  local f="$1"
  if [ -f "$f" ]; then
    echo "==> $f already present — skipping download"
  else
    echo "==> downloading $f"
    curl -fL --retry 3 -C - -o "$f" "${BASE}/${f}"
  fi
  echo "==> verifying $f"
  grep " ${f}\$" SHA256SUMS | sha256sum -c - || {
    echo "checksum mismatch for $f — delete it and download again" >&2; exit 1; }
  echo "==> extracting $f"
  tar -I zstd -xf "$f"
}

echo "==> SHA256SUMS"
curl -fL --retry 3 -o SHA256SUMS "${BASE}/SHA256SUMS"

# Session archives: a day is one file or several parts (2 GiB limit per Release asset).
# The file names are taken from SHA256SUMS; each part extracts independently.
for d in "${DATES[@]}"; do
  files=$(awk '{print $2}' SHA256SUMS | grep -E "^PRISM_sessions_${d//./\\.}(_part[0-9]+)?\.tar\.zst$" | sort -V || true)
  [ -n "$files" ] || { echo "no session archive for $d" >&2; exit 1; }
  for f in $files; do fetch_and_extract "$f"; done
done

# The view trees are relative symlinks into sessions/, so they must be extracted last.
if [ "${NO_VIEWS:-}" != "1" ]; then
  for d in "${DATES[@]}"; do fetch_and_extract "PRISM_views_${d}.tar.zst"; done
  fetch_and_extract "PRISM_manifests.tar.zst"
fi

echo
echo "Done: $(pwd)/$ROOT"
echo "  sessions          : $(find "$ROOT/sessions" -name '*.pcap' 2>/dev/null | wc -l) sessions"
if [ -d "$ROOT/byproduct" ]; then
  broken=$(find "$ROOT/byproduct" "$ROOT/byproduct_process" -xtype l 2>/dev/null | wc -l)
  echo "  byproduct         : $(find "$ROOT/byproduct" -name '*.pcap' 2>/dev/null | wc -l) (application view)"
  echo "  byproduct_process : $(find "$ROOT/byproduct_process" -name '*.pcap' 2>/dev/null | wc -l) (process view)"
  if [ "$broken" -gt 0 ]; then
    echo
    echo "  Warning: $broken dangling symlinks."
    echo "  On a filesystem without symlink support, materialize them as real files:"
    echo "    python3 scripts/materialize_views.py $(pwd)/$ROOT --mode hardlink --skip-missing"
  fi
fi
