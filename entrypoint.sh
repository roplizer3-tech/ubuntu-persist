#!/usr/bin/env bash
set -e

PERSIST_ROOT="/persist"

# Directories to persist across container restarts/redeploys
PERSIST_DIRS=(
  "/root"
  "/home"
  "/opt"
  "/usr/local"
  "/etc"
  "/var/lib/apt"
  "/var/lib/dpkg"
)

if [ -d "$PERSIST_ROOT" ] && [ -w "$PERSIST_ROOT" ]; then
  for dir in "${PERSIST_DIRS[@]}"; do
    target="${PERSIST_ROOT}${dir}"
    if [ ! -e "$target" ]; then
      mkdir -p "$(dirname "$target")"
      if [ -d "$dir" ] && [ ! -L "$dir" ]; then
        cp -a "$dir" "$target"
      else
        mkdir -p "$target"
      fi
    fi
    if [ ! -L "$dir" ]; then
      rm -rf "$dir"
      mkdir -p "$(dirname "$dir")"
      ln -sfn "$target" "$dir"
    fi
  done
fi

PORT="${PORT:-7681}"
exec /usr/bin/ttyd -p "$PORT" -W /bin/bash
