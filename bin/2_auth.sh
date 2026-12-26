#!/bin/bash
set -e

SESSION="claude-auth"
PORT="${AUTH_PORT:-8888}"
SERVER_PID=""
CLAUDE_BIN="$HOME/.local/bin/claude"

cleanup() {
  if [ -n "$SERVER_PID" ]; then
    kill "$SERVER_PID" 2>/dev/null || true
  fi
  tmux kill-session -t "$SESSION" 2>/dev/null || true
}
trap cleanup EXIT

capture_screen() {
  tmux capture-pane -t "$SESSION" -p 2>/dev/null | grep -v "^$" || true
}

echo "=== Claude Code Login ==="
echo ""
echo "You need to scan two QR codes with your phone."
echo "The phone must be on the same network as this Pi."
echo ""
read -p "Press ENTER to start..."

if [ ! -x "$CLAUDE_BIN" ]; then
  echo "Error: Claude Code not found. Run bin/1_setup.sh first."
  exit 1
fi

tmux kill-session -t "$SESSION" 2>/dev/null || true
# Wide window, so the login URL stays on one line
tmux new-session -d -s "$SESSION" -x 2000 -y 50 \
  "$CLAUDE_BIN auth login; echo \"LOGIN_EXIT=\$?\"; sleep 600"

echo ""
echo "Waiting for login URL..."
OAUTH_URL=""
for i in {1..30}; do
  OAUTH_URL=$(capture_screen | grep -o "https://[^ ]*" | head -1)
  [ -n "$OAUTH_URL" ] && break
  sleep 1
done

if [ -z "$OAUTH_URL" ]; then
  echo "No login URL found. Claude shows:"
  capture_screen
  echo ""
  echo "Try to log in by hand: claude auth login"
  exit 1
fi

echo ""
echo "========================================="
echo "STEP 1: Scan this QR code and log in"
echo "========================================="
echo ""
echo "$OAUTH_URL" | qrencode -t UTF8
echo ""
echo "URL: $OAUTH_URL"
echo ""
read -p "Copy the code you get on the phone, then press ENTER here..."

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMUX_SESSION="$SESSION" AUTH_PORT="$PORT" python3 "$SCRIPT_DIR/lib/auth-server.py" &
SERVER_PID=$!
sleep 2

IP=$(hostname -I | awk '{print $1}')
WEB_URL="http://${IP}:${PORT}"

echo ""
echo "========================================="
echo "STEP 2: Scan this QR code and paste the code"
echo "========================================="
echo ""
echo "$WEB_URL" | qrencode -t UTF8
echo ""
echo "URL: $WEB_URL"
echo ""
echo "Waiting for the code..."

wait "$SERVER_PID" 2>/dev/null || true
SERVER_PID=""

echo "Waiting for Claude to finish the login..."
for i in {1..30}; do
  capture_screen | grep -q "LOGIN_EXIT=" && break
  sleep 1
done

echo ""
if capture_screen | grep -q "LOGIN_EXIT=0" && "$CLAUDE_BIN" auth status > /dev/null; then
  echo "Login successful!"
  "$CLAUDE_BIN" auth status --text
  echo ""
  echo "Start Claude with: claude"
else
  echo "Login failed. Claude shows:"
  capture_screen | grep -v "https://" || true
  echo ""
  echo "Run bin/2_auth.sh again to get a new code."
  exit 1
fi
