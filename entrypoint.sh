#!/usr/bin/env bash
set -e

PERSIST_ROOT="/persist"
mkdir -p "$PERSIST_ROOT"

# Restore /persist from PostgreSQL if DATABASE_URL is set
if [ -n "${DATABASE_URL:-}" ]; then
  /pg_persist.py restore || true
fi

# 1. Persist /usr first so apt/dpkg binaries and libraries survive restarts
if [ ! -e "${PERSIST_ROOT}/usr" ]; then
  cp -a /usr "${PERSIST_ROOT}/usr"
fi
if [ ! -L "/usr" ]; then
  mv /usr /usr.bak
  /persist/usr/lib/x86_64-linux-gnu/ld-linux-x86-64.so.2 --library-path /persist/usr/lib/x86_64-linux-gnu /persist/usr/bin/ln -sfn "${PERSIST_ROOT}/usr" /usr
  rm -rf /usr.bak
fi

# 2. Persist remaining system/user directories
PERSIST_DIRS=(
  "/root"
  "/home"
  "/opt"
  "/var/lib/apt"
  "/var/lib/dpkg"
)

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

# 3. Restore /etc from /persist/etc (excluding Docker-managed network/host files)
if [ -d "${PERSIST_ROOT}/etc" ]; then
  tar -C "${PERSIST_ROOT}/etc" --exclude=resolv.conf --exclude=hostname --exclude=hosts -cf - . | tar -C /etc -xf -
fi

# Periodic background save every 3 hours (10800s)
if [ -n "${DATABASE_URL:-}" ]; then
  (
    while true; do
      sleep 10800
      /pg_persist.py save || true
    done
  ) &
fi

PORT="${PORT:-7681}"
exec /usr/bin/ttyd -p "$PORT" -W /bin/bash
