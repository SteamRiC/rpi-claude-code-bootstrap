# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Purpose

Makes a USB stick that boots a Raspberry Pi 5 without a screen and installs Claude Code by itself. Claude then helps to fix the Pi's storage or to install an OS on it. The README has the steps for the user.

## How it works

1. `make-stick.ps1` (Windows) flashes Raspberry Pi OS Lite with the command line mode of Raspberry Pi Imager, writes the first boot settings (`user-data`, `network-config`), and copies `bin`, `config` and `lib` to `claude-setup` on the boot partition.
2. `bin/0_first_boot.sh` runs once as root on the Pi, started by cloud-init. It copies the files to the user's home and runs `1_setup.sh`. Log: `/var/log/claude-setup.log`.
3. `bin/1_setup.sh` installs the disk tools and Claude Code, and copies `config/` to `~/.claude`.
4. `bin/2_auth.sh` logs in to Claude with two QR codes. It runs `claude auth login` in tmux. `lib/auth-server.py` takes the code from the phone.

`config/CLAUDE.md` and `config/settings.json` are for Claude on the stick, not for this repo.

## Good to know

- Flashing erases the disk. Check the name, size and contents of the disk, and confirm with the user first.
- Raspberry Pi Imager 1.x cannot set up the current Raspberry Pi OS. It skips the settings without an error.
- Raspberry Pi OS asks for a sudo password by default since April 2026. The stick turns that off, because Claude cannot type it.
- WiFi names must match exactly, with capital letters and spaces.
- `~/.local/bin/claude` starts without the `--effort high` alias. The alias only works in an interactive shell.

## Testing without a Pi

- `make-stick.ps1 -DiskNumber <n> -FilesOnly` updates the files on a flashed stick without erasing it.
- The scripts in `bin/` can run in WSL with a throwaway `HOME`. Put a fake `sudo` first in `PATH`.

## Code Style

- Indentation: 2 spaces (no tabs)
- No trailing whitespace
- Newline at EOF
- Bash: Use `set -e` for fail-fast behavior
- PowerShell: must work in Windows PowerShell 5.1, ASCII characters only
