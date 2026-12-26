#!/bin/bash
set -e

PACKAGES="curl qrencode tmux smartmontools nvme-cli gdisk testdisk"

echo "========================================="
echo "Claude Code Bootstrap"
echo "========================================="
echo ""

ARCH=$(uname -m)
if [[ "$ARCH" != "aarch64" && "$ARCH" != "arm64" ]]; then
  echo "Warning: This script is designed for ARM64 architecture."
  echo "Detected: $ARCH"
  read -p "Continue anyway? (y/N) " -n 1 -r
  echo
  if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    exit 1
  fi
fi

echo "[1/3] Installing packages ($PACKAGES)..."
sudo apt-get update -qq
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends $PACKAGES

if [ -x "$HOME/.local/bin/claude" ]; then
  echo "[2/3] Claude Code already installed, updating..."
  "$HOME/.local/bin/claude" update
else
  echo "[2/3] Installing Claude Code..."
  curl -fsSL https://claude.ai/install.sh -o /tmp/claude-install.sh
  bash /tmp/claude-install.sh
  rm /tmp/claude-install.sh
fi

echo "[3/3] Copying configuration..."
if ! grep -q "# Claude Code" ~/.bashrc; then
  echo "" >> ~/.bashrc
  echo "# Claude Code" >> ~/.bashrc
  echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
  echo "alias claude='claude --effort high'" >> ~/.bashrc
fi

SCRIPT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
CLAUDE_DIR="$HOME/.claude"
mkdir -p "$CLAUDE_DIR"

for FILE in CLAUDE.md settings.json; do
  if [ -f "$CLAUDE_DIR/$FILE" ]; then
    echo "$CLAUDE_DIR/$FILE already exists, keeping it"
  else
    cp "$SCRIPT_DIR/config/$FILE" "$CLAUDE_DIR/$FILE"
    echo "Copied $FILE to $CLAUDE_DIR"
  fi
done

echo ""
echo "========================================="
echo "Installation complete!"
echo "========================================="
echo ""
echo "Log in with:"
echo "  bin/2_auth.sh"
echo ""
echo "Starting new shell session..."
sleep 1

exec bash
