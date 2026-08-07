#!/usr/bin/env bash
# Stops the three daemons started by dev-launch.command.
set -euo pipefail
LAUNCHER_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DATA_DIR="$LAUNCHER_ROOT/data"

for name in memory orch ui notify; do
  pidfile="$DATA_DIR/.pid-$name"
  if [ -f "$pidfile" ]; then
    pid="$(cat "$pidfile")"
    if kill -0 "$pid" 2>/dev/null; then
      kill "$pid"
      echo "stopped kern-$name (pid $pid)"
    fi
    rm -f "$pidfile"
  fi
done
