#!/usr/bin/env bash
# Builds the three Kern IA daemons into ./bin. Skips a binary whose source hasn't
# changed since the last build (mtime check) unless --force is passed.
set -euo pipefail
LAUNCHER_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$LAUNCHER_ROOT"
source scripts/lib.sh
resolve_repo_paths

FORCE="${1:-}"
mkdir -p "$LAUNCHER_ROOT/bin"

needs_build() {
  local bin="$1" src_dir="$2"
  [ "$FORCE" = "--force" ] && return 0
  [ ! -x "$bin" ] && return 0
  [ -n "$(find "$src_dir" -name '*.go' -newer "$bin" -print -quit 2>/dev/null)" ]
}

if needs_build "$LAUNCHER_ROOT/bin/kern-memory" "$KERN_MEMORY_REPO"; then
  echo "building kern-memory..."
  (cd "$KERN_MEMORY_REPO" && go build -o "$LAUNCHER_ROOT/bin/kern-memory" ./cmd/kern-memory)
else
  echo "kern-memory up to date, skipping"
fi

if needs_build "$LAUNCHER_ROOT/bin/kern-orch" "$KERN_ORCH_REPO"; then
  echo "building kern-orch..."
  (cd "$KERN_ORCH_REPO" && go build -o "$LAUNCHER_ROOT/bin/kern-orch" .)
else
  echo "kern-orch up to date, skipping"
fi

if needs_build "$LAUNCHER_ROOT/bin/kern-ui" "$KERN_UI_REPO"; then
  echo "building kern-ui (make build, includes the web frontend)..."
  (cd "$KERN_UI_REPO" && make build)
  cp "$KERN_UI_REPO/bin/kern-ui" "$LAUNCHER_ROOT/bin/kern-ui"
  rm -rf "$LAUNCHER_ROOT/web-dist"
  cp -R "$KERN_UI_REPO/internal/httpapi/dist" "$LAUNCHER_ROOT/web-dist"
else
  echo "kern-ui up to date, skipping"
fi

if [ -d "$KERN_LINK_REPO" ]; then
  if needs_build "$LAUNCHER_ROOT/bin/pi-ai" "$KERN_LINK_REPO"; then
    echo "building kern-link's pi-ai (not wired into kern-orch yet — kern-agent-cli adapter doesn't exist; see README)..."
    (cd "$KERN_LINK_REPO" && go build -o "$LAUNCHER_ROOT/bin/pi-ai" ./cmd/pi-ai)
  else
    echo "pi-ai up to date, skipping"
  fi
else
  echo "kern-link not found as a sibling repo, skipping (optional)"
fi

if [ -d "$KERN_NOTIFY_REPO" ]; then
  if needs_build "$LAUNCHER_ROOT/bin/kern-notify" "$KERN_NOTIFY_REPO"; then
    echo "building kern-notify..."
    (cd "$KERN_NOTIFY_REPO" && go build -o "$LAUNCHER_ROOT/bin/kern-notify" ./cmd/kern-notify)
  else
    echo "kern-notify up to date, skipping"
  fi
else
  echo "kern-notify not found as a sibling repo, skipping (optional)"
fi

echo "build complete: bin/kern-memory bin/kern-orch bin/kern-ui (+ bin/pi-ai, bin/kern-notify if present), web-dist/"
