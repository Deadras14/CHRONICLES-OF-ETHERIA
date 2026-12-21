#!/usr/bin/env bash
set -euo pipefail
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:${PATH:-}"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LOG_DIR="$ROOT_DIR/logs"
PID_DIR="$ROOT_DIR/logs/pids"
mkdir -p "$LOG_DIR" "$PID_DIR"

BACKEND_PID="$PID_DIR/backend.pid"
GAME_PID="$PID_DIR/gameserver.pid"
GODOT_BIN="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"

is_running() {
  local pf="$1"
  [[ -f "$pf" ]] || return 1
  local pid
  pid="$(cat "$pf" 2>/dev/null || true)"
  [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null
}

start_backend() {
  if is_running "$BACKEND_PID" || pgrep -f "backend/backend" >/dev/null 2>&1; then
    echo "Backend already running — duplicate start prevented."
    return 0
  fi
  echo "Starting Chronicles of Etheria backend..."
  (
    cd "$ROOT_DIR"
    TLS_ENABLED="${TLS_ENABLED:-true}" \
    TLS_CERT_FILE="${TLS_CERT_FILE:-config/dev_tls/cert.pem}" \
    TLS_KEY_FILE="${TLS_KEY_FILE:-config/dev_tls/key.pem}" \
    PORT="${PORT:-8443}" \
    ./backend/backend >>"$LOG_DIR/backend.stdout.log" 2>>"$LOG_DIR/backend.stderr.log" &
    echo $! >"$BACKEND_PID"
  )
}

start_gameserver() {
  if is_running "$GAME_PID" || pgrep -f "dedicated_server.tscn" >/dev/null 2>&1; then
    echo "Game server already running — duplicate start prevented."
    return 0
  fi
  echo "Starting Chronicles of Etheria dedicated headless game server..."
  (
    cd "$ROOT_DIR"
    "$GODOT_BIN" --headless --path "$ROOT_DIR" res://scenes/server/dedicated_server.tscn \
      >>"$LOG_DIR/gameserver.stdout.log" 2>>"$LOG_DIR/gameserver.stderr.log" &
    echo $! >"$GAME_PID"
  )
}

stop_proc() {
  local name="$1"
  local pf="$2"
  if is_running "$pf"; then
    local pid
    pid="$(cat "$pf")"
    echo "Gracefully stopping $name (PID $pid)..."
    kill -TERM "$pid" 2>/dev/null || true
    for _ in {1..15}; do
      kill -0 "$pid" 2>/dev/null || break
      sleep 0.2
    done
    rm -f "$pf"
  fi
}

status_all() {
  echo "=== Chronicles of Etheria Service Status ==="
  if is_running "$BACKEND_PID"; then
    echo "Backend PID: $(cat "$BACKEND_PID") (RUNNING)"
  else
    echo "Backend: STOPPED (check launchd or port 8443)"
  fi
  if is_running "$GAME_PID"; then
    echo "Game Server PID: $(cat "$GAME_PID") (RUNNING)"
  else
    echo "Game Server: STOPPED"
  fi
  echo -n "Health (/api/health): "
  curl -sk --max-time 3 https://127.0.0.1:8443/api/health || echo "UNREACHABLE"
  echo ""
}

case "${1:-status}" in
  start)
    start_backend
    start_gameserver
    ;;
  stop)
    stop_proc "gameserver" "$GAME_PID"
    stop_proc "backend" "$BACKEND_PID"
    ;;
  restart)
    "$0" stop
    "$0" start
    ;;
  status)
    status_all
    ;;
  install-launchd)
    mkdir -p "$HOME/Library/LaunchAgents"
    cp "$ROOT_DIR/deploy/launchd/com.etheria.backend.plist" "$HOME/Library/LaunchAgents/"
    cp "$ROOT_DIR/deploy/launchd/com.etheria.gameserver.plist" "$HOME/Library/LaunchAgents/"
    launchctl unload "$HOME/Library/LaunchAgents/com.etheria.backend.plist" 2>/dev/null || true
    launchctl unload "$HOME/Library/LaunchAgents/com.etheria.gameserver.plist" 2>/dev/null || true
    launchctl load "$HOME/Library/LaunchAgents/com.etheria.backend.plist"
    launchctl load "$HOME/Library/LaunchAgents/com.etheria.gameserver.plist"
    echo "Installed and loaded macOS launchd agents."
    ;;
  uninstall-launchd)
    launchctl unload "$HOME/Library/LaunchAgents/com.etheria.gameserver.plist" 2>/dev/null || true
    launchctl unload "$HOME/Library/LaunchAgents/com.etheria.backend.plist" 2>/dev/null || true
    rm -f "$HOME/Library/LaunchAgents/com.etheria.backend.plist" "$HOME/Library/LaunchAgents/com.etheria.gameserver.plist"
    echo "Uninstalled macOS launchd agents."
    ;;
  *)
    echo "Usage: $0 {start|stop|restart|status|install-launchd|uninstall-launchd}"
    exit 1
    ;;
esac
