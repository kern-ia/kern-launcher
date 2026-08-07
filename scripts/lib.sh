#!/usr/bin/env bash
# Shared helpers for dev-launch.command, dev-stop.command, and build-all.sh.
# Not meant to be run directly — sourced.

# Resolves the four kern-* repos as siblings of this repo's parent directory.
# Overridable via env for CI or a non-standard checkout layout.
kern_launcher_root() {
  cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd
}

resolve_repo_paths() {
  local siblings
  siblings="$(dirname "$(kern_launcher_root)")"
  KERN_ORCH_REPO="${KERN_ORCH_REPO:-$siblings/Kern-Orch}"
  KERN_UI_REPO="${KERN_UI_REPO:-$siblings/Kern-UI}"
  KERN_MEMORY_REPO="${KERN_MEMORY_REPO:-$siblings/kern-memory}"
  KERN_LINK_REPO="${KERN_LINK_REPO:-$siblings/kern-link}"
  KERN_NOTIFY_REPO="${KERN_NOTIFY_REPO:-$siblings/kern-notify}"

  for repo in "$KERN_ORCH_REPO" "$KERN_UI_REPO" "$KERN_MEMORY_REPO"; do
    if [ ! -d "$repo" ]; then
      echo "error: expected repo not found at $repo — set KERN_ORCH_REPO/KERN_UI_REPO/KERN_MEMORY_REPO if your checkout layout differs" >&2
      exit 1
    fi
  done
}

# Generates a random hex token if $1 (a file path) doesn't already contain one, then prints it.
token_for() {
  local file="$1"
  if [ ! -f "$file" ]; then
    mkdir -p "$(dirname "$file")"
    openssl rand -hex 24 > "$file"
    chmod 600 "$file"
  fi
  cat "$file"
}

# Polls a TCP host:port until it accepts a connection, or times out.
wait_for_port() {
  local host="$1" port="$2" timeout="${3:-20}"
  local waited=0
  while ! nc -z "$host" "$port" >/dev/null 2>&1; do
    sleep 0.5
    waited=$((waited + 1))
    if [ "$waited" -gt $((timeout * 2)) ]; then
      echo "error: nothing answering on $host:$port after ${timeout}s" >&2
      return 1
    fi
  done
}
