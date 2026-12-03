#!/usr/bin/env bash
set -e

PERSIST_ROOT="/persist"

# 1. Persist /usr first so apt/dpkg binaries and libraries survive restarts
if [ -d "$PERSIST_ROOT" ] && [ -w "$PERSIST_ROOT" ]; then
  if [ ! -e "${PERSIST_ROOT}/usr" ]; then
    cp -a /usr "${PERSIST_ROOT}/usr"
  fi
  if [ ! -L "/usr" ]; then
    mv /usr /usr.bak
    /persist/usr/lib/x86_64-linux-gnu/ld-linux-x86-64.so.2 --library-path /persist/usr/lib/x86_64-linux-gnu /persist/usr/bin/ln -sfn "${PERSIST_ROOT}/usr" /usr
    rm -rf /usr.bak
  fi

  # 2. Persist remaining system/user directories (excluding /etc which has Docker-mounted resolv.conf/hosts/hostname)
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
fi

PORT="${PORT:-7681}"
exec /usr/bin/ttyd -p "$PORT" -W /bin/bash
