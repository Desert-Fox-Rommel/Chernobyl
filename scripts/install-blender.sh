#!/usr/bin/env bash
# Install Blender on Linux. Safe to run repeatedly: nothing is downloaded when
# it is already there.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/env.sh
. "$here/env.sh"

log() { printf '[install-blender] %s\n' "$*" >&2; }

# --- 0. Tools ---------------------------------------------------------------
# Checked before anything is fetched: the download is large.
required=()
if [ ! -x "$BLENDER_BIN" ]; then
  required+=(curl tar xz sha256sum)
fi
missing_tools=()
for tool in "${required[@]}"; do
  command -v "$tool" >/dev/null 2>&1 || missing_tools+=("$tool")
done
if [ ${#missing_tools[@]} -gt 0 ]; then
  log "ERROR: required but not installed: ${missing_tools[*]}"
  exit 1
fi

# --- 1. Blender -------------------------------------------------------------
if [ -x "$BLENDER_BIN" ]; then
  log "Blender already installed at $BLENDER_HOME"
else
  series="${BLENDER_VERSION%.*}"
  url="https://download.blender.org/release/Blender${series}/blender-${BLENDER_VERSION}-linux-x64.tar.xz"
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT
  log "Downloading $url"
  curl -fsSL --retry 4 --retry-delay 2 -o "$tmp/blender.tar.xz" "$url"
  log "Verifying checksum"
  echo "${BLENDER_SHA256}  $tmp/blender.tar.xz" | sha256sum -c - >&2
  log "Extracting to $BLENDER_HOME"
  mkdir -p "$tmp/extract"
  tar -xJf "$tmp/blender.tar.xz" -C "$tmp/extract" --strip-components=1
  mkdir -p "$(dirname "$BLENDER_HOME")"
  rm -rf "$BLENDER_HOME"
  mv "$tmp/extract" "$BLENDER_HOME"
fi

# Put `blender` on PATH when we are allowed to.
if [ -w /usr/local/bin ] && [ "$(readlink -f /usr/local/bin/blender 2>/dev/null)" != "$BLENDER_BIN" ]; then
  ln -sf "$BLENDER_BIN" /usr/local/bin/blender
fi

# Blender is a desktop application; say plainly what is missing rather than
# failing later with a cryptic loader error.
missing="$(ldd "$BLENDER_BIN" 2>/dev/null | awk '/not found/ {print $1}' | sort -u | tr '\n' ' ')"
if [ -n "$missing" ]; then
  log "ERROR: system libraries missing for Blender: $missing"
  exit 1
fi

log "Done: Blender ${BLENDER_VERSION}"
