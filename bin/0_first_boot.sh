#!/bin/bash
# Runs once as root on first boot, started by cloud-init (see make-stick.ps1)
set -e

USER_NAME="$1"
SOURCE="$(cd "$(dirname "$0")/.." && pwd)"
TARGET="/home/$USER_NAME/rpi-claude-code-bootstrap"

exec > /var/log/claude-setup.log 2>&1

cp -r "$SOURCE" "$TARGET"
chmod +x "$TARGET"/bin/*.sh
chown -R "$USER_NAME:$USER_NAME" "$TARGET"

echo "Waiting for the internet connection..."
for i in {1..60}; do
  curl -fsS -m 10 -o /dev/null https://claude.ai/install.sh && break
  sleep 5
done

sudo -u "$USER_NAME" -H bash "$TARGET/bin/1_setup.sh" < /dev/null
echo "First boot setup finished"
