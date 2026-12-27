#!/usr/bin/env bash
# Get the recordings sounds.py cuts from, into assets/cache/wind (not committed).
# BigSoundBank.com, Joseph Sardin, CC0: chimes in the wind (2687), a swing (1817), a barn door (0539), a flag (1633).
set -euo pipefail
to="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/assets/cache/wind"
mkdir -p "$to"
for id in 2687 1817 0539 1633; do
  [ -s "$to/$id.ogg" ] || curl -fsSL --retry 3 -o "$to/$id.ogg" "https://bigsoundbank.com/UPLOAD/ogg/$id.ogg"
done
