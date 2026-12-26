#!/usr/bin/env bash
# Get the recordings sounds.py cuts from, into assets/cache/people (not committed).
# BigSoundBank.com, Joseph Sardin, CC0. And the sound of "Duck and Cover", 1951, made for the U.S. Federal
# Civil Defense Administration: public domain (archive.org, Prelinger Archives). Everything else here is made
# by the scripts.
set -euo pipefail
to="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/assets/cache/people"
mkdir -p "$to"
for id in 0024 0031 0654 1250 1407 2181 2183 2185 2189 2889; do
  [ -s "$to/$id.ogg" ] || curl -fsSL --retry 3 -o "$to/$id.ogg" "https://bigsoundbank.com/UPLOAD/ogg/$id.ogg"
done
[ -s "$to/duck.mp3" ] || curl -fsSL --retry 3 -o "$to/duck.mp3" "https://archive.org/download/DuckandC1951/DuckandC1951.mp3"
