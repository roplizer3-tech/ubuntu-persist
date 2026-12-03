#!/usr/bin/env python3
import os
import sys
import subprocess
import psycopg2

DATABASE_URL = os.environ.get("DATABASE_URL")
PERSIST_DIR = "/persist"
CHUNK_SIZE = 8 * 1024 * 1024  # 8 MB chunks

def get_conn():
    return psycopg2.connect(DATABASE_URL)

def ensure_table(cur):
    cur.execute("""
        CREATE TABLE IF NOT EXISTS persist_chunks (
            id INTEGER PRIMARY KEY,
            data BYTEA NOT NULL
        );
    """)

def sync_etc_to_persist():
    etc_persist = os.path.join(PERSIST_DIR, "etc")
    os.makedirs(etc_persist, exist_ok=True)
    subprocess.run(
        "tar -C /etc --exclude=resolv.conf --exclude=hostname --exclude=hosts -cf - . | tar -C /persist/etc -xf -",
        shell=True,
        check=False,
    )

def restore():
    if not DATABASE_URL:
        return
    conn = get_conn()
    cur = conn.cursor()
    ensure_table(cur)
    conn.commit()
    cur.execute("SELECT COUNT(*) FROM persist_chunks;")
    count = cur.fetchone()[0]
    if count == 0:
        print("[pg_persist] No saved state in database.", flush=True)
        cur.close()
        conn.close()
        return

    print(f"[pg_persist] Restoring {count} chunks from PostgreSQL...", flush=True)
    os.makedirs(PERSIST_DIR, exist_ok=True)
    proc = subprocess.Popen(["tar", "-I", "zstd", "-xf", "-", "-C", PERSIST_DIR], stdin=subprocess.PIPE)
    cur.execute("SELECT data FROM persist_chunks ORDER BY id ASC;")
    for (chunk,) in cur:
        proc.stdin.write(bytes(chunk))
    proc.stdin.close()
    rc = proc.wait()
    cur.close()
    conn.close()
    if rc == 0:
        print("[pg_persist] Restore complete.", flush=True)
    else:
        print(f"[pg_persist] Restore tar exited with {rc}", flush=True)

def save():
    if not DATABASE_URL or not os.path.isdir(PERSIST_DIR):
        return
    sync_etc_to_persist()
    print("[pg_persist] Saving /persist to PostgreSQL...", flush=True)
    proc = subprocess.Popen(
        ["tar", "-I", "zstd", "-cf", "-", "-C", PERSIST_DIR, "."],
        stdout=subprocess.PIPE
    )
    conn = get_conn()
    cur = conn.cursor()
    ensure_table(cur)
    cur.execute("DELETE FROM persist_chunks;")
    idx = 0
    while True:
        chunk = proc.stdout.read(CHUNK_SIZE)
        if not chunk:
            break
        cur.execute(
            "INSERT INTO persist_chunks (id, data) VALUES (%s, %s);",
            (idx, psycopg2.Binary(chunk))
        )
        idx += 1
    rc = proc.wait()
    if rc == 0:
        conn.commit()
        print(f"[pg_persist] Saved {idx} chunks to PostgreSQL.", flush=True)
    else:
        conn.rollback()
        print(f"[pg_persist] Save failed (tar rc={rc}).", flush=True)
    cur.close()
    conn.close()

if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(1)
    cmd = sys.argv[1]
    if cmd == "restore":
        restore()
    elif cmd == "save":
        save()
