#!/usr/bin/env bash
# Double-click in Finder, or run `make dev` — builds and launches all three Kern IA
# daemons wired together, then opens the browser. See dev-stop.command to stop them.
set -euo pipefail
LAUNCHER_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$LAUNCHER_ROOT"
source scripts/lib.sh
resolve_repo_paths

bash scripts/check-prereqs.sh || true

DATA_DIR="$LAUNCHER_ROOT/data"
LOG_DIR="$DATA_DIR/logs"
mkdir -p "$DATA_DIR/kern-orch" "$DATA_DIR/kern-ui" "$DATA_DIR/kern-memory" "$LOG_DIR"

bash scripts/build-all.sh

KERN_ORCH_TOKEN="$(token_for "$DATA_DIR/.token-orch")"
KERN_UI_TOKEN="$(token_for "$DATA_DIR/.token-ui")"
KERN_MEMORY_TOKEN="$(token_for "$DATA_DIR/.token-memory")"

KERN_ORCH_ADDR="127.0.0.1:7070"
KERN_UI_ADDR="127.0.0.1:7777"
KERN_MEMORY_ADDR="127.0.0.1:7080"

ACCOUNTS_FILE="$DATA_DIR/kern-ui/accounts"
if [ ! -f "$ACCOUNTS_FILE" ]; then
  echo "No kern-ui account yet — creating the first one."
  read -rp "Username: " DEV_USER
  KERN_UI_ACCOUNTS="$ACCOUNTS_FILE" "$LAUNCHER_ROOT/bin/kern-ui" useradd "$DEV_USER"
fi

echo "starting kern-memory on $KERN_MEMORY_ADDR..."
KERN_MEMORY_ADDR="$KERN_MEMORY_ADDR" \
KERN_MEMORY_TOKEN="$KERN_MEMORY_TOKEN" \
KERN_MEMORY_DB="$DATA_DIR/kern-memory/kern-memory.db" \
KERN_MEMORY_OKF_DB="$DATA_DIR/kern-memory/kern-memory-okf.db" \
KERN_MEMORY_VECTOR_DB="$DATA_DIR/kern-memory/kern-memory-vector.db" \
  "$LAUNCHER_ROOT/bin/kern-memory" serve > "$LOG_DIR/kern-memory.log" 2>&1 &
echo $! > "$DATA_DIR/.pid-memory"

echo "starting kern-orch on $KERN_ORCH_ADDR..."
# Skills declare relative script paths (e.g. "python3 tool.py"), resolved against the
# daemon's own working directory, not KERN_SKILLS_DIR — so kern-orch must run with its
# cwd inside Kern-Orch, not inside kern-launcher.
(cd "$KERN_ORCH_REPO" && exec \
  env \
  KERN_ORCH_ADDR="$KERN_ORCH_ADDR" \
  KERN_ORCH_TOKEN="$KERN_ORCH_TOKEN" \
  KERN_SKILLS_DIR="$KERN_ORCH_REPO/skills" \
  KERN_CHECKPOINT_DB="$DATA_DIR/kern-orch/kern-orch.db" \
  KERN_ORCH_UPLOAD_DIR="$DATA_DIR/kern-orch/uploads" \
  KERN_MEMORY_URL="http://$KERN_MEMORY_ADDR" \
  KERN_MEMORY_TOKEN="$KERN_MEMORY_TOKEN" \
  KERN_REGISTRY_REPORT_URL="http://$KERN_UI_ADDR/api/v1/registry" \
  KERN_STEP_REPORT_URL="http://$KERN_UI_ADDR/api/v1/steps" \
  KERN_ACTIVITY_REPORT_URL="http://$KERN_UI_ADDR/api/v1/activity" \
  KERN_SINK_TOKEN="$KERN_UI_TOKEN" \
  "$LAUNCHER_ROOT/bin/kern-orch" serve) > "$LOG_DIR/kern-orch.log" 2>&1 &
echo $! > "$DATA_DIR/.pid-orch"

echo "starting kern-ui on $KERN_UI_ADDR..."
KERN_UI_ADDR="$KERN_UI_ADDR" \
KERN_UI_TOKEN="$KERN_UI_TOKEN" \
KERN_UI_WEB_DIR="$LAUNCHER_ROOT/web-dist" \
KERN_UI_ACCOUNTS="$ACCOUNTS_FILE" \
KERN_ORCH_URL="http://$KERN_ORCH_ADDR" \
KERN_ORCH_TOKEN="$KERN_ORCH_TOKEN" \
KERN_MEMORY_URL="http://$KERN_MEMORY_ADDR" \
KERN_MEMORY_TOKEN="$KERN_MEMORY_TOKEN" \
  "$LAUNCHER_ROOT/bin/kern-ui" > "$LOG_DIR/kern-ui.log" 2>&1 &
echo $! > "$DATA_DIR/.pid-ui"

echo "waiting for all three to come up..."
wait_for_port 127.0.0.1 7080 20
wait_for_port 127.0.0.1 7070 20
wait_for_port 127.0.0.1 7777 20

echo "all three daemons are up. Logs: $LOG_DIR"

# kern-orch only pushes its skills catalogue once, at its own startup (by design — a
# dead sink must never block the server from listening, so it doesn't retry). It starts
# before kern-ui is listening, so that first push always fails; republish explicitly now
# that kern-ui is confirmed up, or the Grimoire stays empty for no visible reason.
(cd "$KERN_ORCH_REPO" && exec env \
  KERN_SKILLS_DIR="$KERN_ORCH_REPO/skills" \
  KERN_REGISTRY_REPORT_URL="http://$KERN_UI_ADDR/api/v1/registry" \
  KERN_SINK_TOKEN="$KERN_UI_TOKEN" \
  "$LAUNCHER_ROOT/bin/kern-orch" publish-skills)

open_browser() {
  if command -v open >/dev/null 2>&1; then
    open "$1"
  elif command -v xdg-open >/dev/null 2>&1; then
    xdg-open "$1"
  else
    echo "open $1 in your browser"
  fi
}

# kern-notify is optional and opt-in: create data/.env.notify with TELEGRAM_BOT_TOKEN
# and TELEGRAM_CHAT_ID to enable it. Undocumented elsewhere on purpose — a Telegram bot
# token is a real secret, never generated or guessed by this script.
NOTIFY_ENV="$DATA_DIR/.env.notify"
if [ -x "$LAUNCHER_ROOT/bin/kern-notify" ] && [ -f "$NOTIFY_ENV" ]; then
  source "$NOTIFY_ENV"
  if [ -n "${TELEGRAM_BOT_TOKEN:-}" ] && [ -n "${TELEGRAM_CHAT_ID:-}" ]; then
    NOTIFY_PASSWORD="$(token_for "$DATA_DIR/.token-notify-password")"
    if ! grep -q "^kern-notify:" "$ACCOUNTS_FILE" 2>/dev/null; then
      echo "creating the kern-notify bot account..."
      printf '%s\n' "$NOTIFY_PASSWORD" | \
        KERN_UI_ACCOUNTS="$ACCOUNTS_FILE" "$LAUNCHER_ROOT/bin/kern-ui" useradd kern-notify
    fi
    echo "starting kern-notify..."
    KERN_UI_URL="http://$KERN_UI_ADDR" \
    KERN_UI_ACCOUNT="kern-notify" \
    KERN_UI_PASSWORD="$NOTIFY_PASSWORD" \
    TELEGRAM_BOT_TOKEN="$TELEGRAM_BOT_TOKEN" \
    TELEGRAM_CHAT_ID="$TELEGRAM_CHAT_ID" \
      "$LAUNCHER_ROOT/bin/kern-notify" > "$LOG_DIR/kern-notify.log" 2>&1 &
    echo $! > "$DATA_DIR/.pid-notify"
  fi
else
  echo "kern-notify skipped (create $NOTIFY_ENV with TELEGRAM_BOT_TOKEN/TELEGRAM_CHAT_ID to enable it)"
fi

open_browser "http://$KERN_UI_ADDR"
