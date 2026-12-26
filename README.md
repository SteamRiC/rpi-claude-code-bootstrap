# rpi-claude-code-bootstrap

Sets up a USB stick with Claude Code that boots a Raspberry Pi, to fix its storage or install an OS on it.

## Requirements

- Raspberry Pi with 4 GB of RAM or more (made for the Pi 5)
- Windows PC with Raspberry Pi Imager 2.x (`winget install RaspberryPiFoundation.RaspberryPiImager`) and an SSH key in `~/.ssh/id_rsa.pub`
- USB stick. Everything on it gets erased

## Create the stick

No screen or keyboard is needed on the Pi.

1. Plug in the stick and list the USB disks:

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\make-stick.ps1
   ```

2. Make the stick, with the disk number from the list:

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\make-stick.ps1 -DiskNumber <number>
   ```

   This writes the current Raspberry Pi OS Lite (64-bit) and the first boot settings: SSH login with your key only, `sudo` without a password (Claude cannot type one), and USB boot with a 3A power supply.

   For WiFi, add `-WifiName <name> -WifiCountry <code>`. Write the name exactly as the network shows it, with the same capital letters and spaces. A box asks for the password. Without it, connect the Pi with a network cable. To add WiFi to a finished stick before its first boot, also add `-FilesOnly`.
3. Eject the stick, put it in the Pi and turn it on. The Pi connects to the network and installs Claude Code and disk tools (`smartmontools`, `nvme-cli`, `gdisk`, `testdisk`).
4. Connect with `ssh <user>@claude-stick.local`. The user is your Windows user name in small letters. To follow the installation: `sudo tail -f /var/log/claude-setup.log`. It ends with `First boot setup finished`.

   Do not restart the Pi before that. Use either WiFi or a cable, not both: with both, the Pi can rename itself to `claude-stick-2`.
5. Open a new SSH session and log in to Claude:

   ```bash
   rpi-claude-code-bootstrap/bin/2_auth.sh
   ```

   Scan the two QR codes with your phone. The phone must be on the same network as the Pi. The login expires after some time, then run the script again.

## Use the stick

Put it in a Pi, turn the Pi on, connect with `ssh <user>@claude-stick.local` and type `claude`. Run `sudo poweroff` before you pull the stick out.

Anyone who has the stick can use the Claude login on it, and read the WiFi password if you set one. If you lose it, log out that session in your claude.ai account settings.

## Claude settings

- Opus with high effort
- Permission prompts are off (`bypassPermissions`), so Claude runs commands without asking, also ones that erase disks

The settings are copied to `~/.claude` only if the files are not there yet. The high effort is set with an alias in `~/.bashrc`.

## Problems

**The Pi does not show up on the network.** Connect a network cable and wait 2 to 3 minutes. The cable works even if the WiFi settings are wrong.

**WiFi does not connect.** The WiFi settings on the stick are only read on the first boot. After that, fix them on the Pi over a cable:

```bash
nmcli dev wifi list
nmcli con show
sudo nmcli con modify "<connection>" 802-11-wireless.ssid "<exact name>"
sudo nmcli --ask con up "<connection>"
```

**`claude-stick.local` is not found.** Unplug the cable if WiFi works, then restart the Pi. Or use the IP address that your router shows.

**`claude` is missing.** The installation did not finish, for example because of a restart or no internet. Run `rpi-claude-code-bootstrap/bin/1_setup.sh` again.

**The Pi boots from another drive.** A Pi 5 tries its SD card and M.2 drive before USB. To try USB first, run this once on each Pi:

```bash
sudo rpi-eeprom-config --edit
```

Set `BOOT_ORDER=0xf164` (read from right to left: USB, M.2, SD card, start over), save and reboot. The `raspi-config` menu has no option for USB first.

## License

MIT
