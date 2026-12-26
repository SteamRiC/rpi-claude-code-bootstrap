# Makes a USB stick that boots a Raspberry Pi and installs Claude Code on first boot.
# Run without parameters to list the USB disks.
param(
  [int]$DiskNumber = -1,
  [string]$HostName = 'claude-stick',
  [string]$UserName = $env:USERNAME.ToLower(),
  [string]$SshKey = "$env:USERPROFILE\.ssh\id_rsa.pub",
  [string]$WifiName,
  [string]$WifiCountry,
  [switch]$Yes,
  [switch]$FilesOnly
)

$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$imager = 'C:\Program Files\Raspberry Pi Ltd\Imager\rpi-imager.exe'
$osList = 'https://downloads.raspberrypi.com/os_list_imagingutility_v4.json'
$osName = 'Raspberry Pi OS Lite (64-bit)'

function Find-Image($items) {
  foreach ($item in $items) {
    if ($item.name -eq $osName) { return $item }
    if ($item.subitems) {
      $match = Find-Image $item.subitems
      if ($match) { return $match }
    }
  }
}

function Format-Yaml([string]$text) {
  '"' + $text.Replace('\', '\\').Replace('"', '\"') + '"'
}

if ($DiskNumber -lt 0) {
  Get-Disk | Where-Object BusType -eq 'USB' |
    Format-Table Number, FriendlyName, @{n = 'GB'; e = { [math]::Round($_.Size / 1GB, 1) } }
  Write-Host 'Run again with the number of the stick: make-stick.ps1 -DiskNumber <number>'
  exit
}

$disk = Get-Disk -Number $DiskNumber
if ($disk.BusType -ne 'USB' -or $disk.IsBoot -or $disk.IsSystem) {
  throw "Disk $DiskNumber ($($disk.FriendlyName)) is not a USB stick."
}

if ($WifiName) {
  if (-not $WifiCountry) { throw 'Set -WifiCountry too, for example EE.' }
  $wifi = Get-Credential -UserName $WifiName -Message 'WiFi name and password for the Pi'
  if (-not $wifi) { throw 'No WiFi password entered.' }
}

if (-not $FilesOnly) {
  if ($UserName -notmatch '^[a-z_][a-z0-9_-]*$') { throw "Not a valid Linux user name: $UserName" }
  $key = ((Get-Content $SshKey -TotalCount 1) -split ' ')[0..1] -join ' '

  $size = [math]::Round($disk.Size / 1GB, 1)
  Write-Host "This erases disk ${DiskNumber}: $($disk.FriendlyName), $size GB"
  if (-not $Yes -and (Read-Host 'Type yes to continue') -ne 'yes') { exit 1 }

  $temp = Join-Path $env:TEMP "make-stick-$PID"
  New-Item -ItemType Directory $temp | Out-Null
  try {
    $userData = @"
hostname: "$HostName"
manage_etc_hosts: true
manage_resolv_conf: false
apt:
  preserve_sources_list: true
  conf: |
    Acquire {
      Check-Date "false";
    };
user:
  name: "$UserName"
  shell: /bin/bash
  lock_passwd: true
  ssh_authorized_keys:
    - "$key"
  sudo: ALL=(ALL) NOPASSWD:ALL
ssh_pwauth: false
runcmd:
  - [ systemctl, enable, --now, ssh ]
  - [ sh, -c, "echo '$UserName ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/010_$UserName-nopasswd" ]
  - [ chmod, "0440", /etc/sudoers.d/010_$UserName-nopasswd ]
  - [ bash, /boot/firmware/claude-setup/bin/0_first_boot.sh, "$UserName" ]
"@
    [IO.File]::WriteAllText("$temp\user-data", $userData.Replace("`r`n", "`n") + "`n", $utf8)
    $arguments = @('--cli', '--disable-eject', '--cloudinit-userdata', "`"$temp\user-data`"")

    $image = Find-Image (Invoke-RestMethod $osList).os_list
    if (-not $image) { throw "$osName not found in the Raspberry Pi OS list." }
    Write-Host "Writing $($image.url)"
    Write-Host 'Click Yes if Windows asks for permission.'
    $arguments += '--sha256', $image.extract_sha256, $image.url, "\\.\PhysicalDrive$DiskNumber"
    $process = Start-Process $imager -ArgumentList $arguments -Wait -PassThru -NoNewWindow `
      -RedirectStandardOutput "$temp\out.txt" -RedirectStandardError "$temp\err.txt"
    if ($process.ExitCode -ne 0) {
      throw "Imager failed ($($process.ExitCode)): $(Get-Content "$temp\out.txt", "$temp\err.txt" -Tail 5)"
    }
  } finally {
    Remove-Item $temp -Recurse -Force
  }
}

Write-Host 'Copying the setup files...'
$root = $null
for ($i = 0; $i -lt 20 -and -not $root; $i++) {
  $volume = Get-CimInstance Win32_DiskPartition -Filter "DiskIndex=$DiskNumber" |
    Get-CimAssociatedInstance -ResultClassName Win32_LogicalDisk | Where-Object VolumeName -eq 'bootfs'
  if ($volume) { $root = "$($volume.DeviceID)\" } else { Start-Sleep 2 }
}
if (-not $root) {
  throw 'Windows does not show the bootfs drive. Plug the stick in again and run this with -FilesOnly.'
}
if (-not (Select-String -Path "${root}user-data" -Pattern '0_first_boot.sh' -Quiet)) {
  throw "${root}user-data has no first boot settings. Run this again without -FilesOnly."
}

if ($wifi) {
  $network = @"
network:
  version: 2
  ethernets:
    eth0:
      dhcp4: true
      dhcp6: true
      optional: true
  wifis:
    wlan0:
      dhcp4: true
      regulatory-domain: "$($WifiCountry.ToUpper())"
      access-points:
        $(Format-Yaml $wifi.UserName.TrimStart('\')):
          password: $(Format-Yaml $wifi.GetNetworkCredential().Password)
      optional: true
"@
  [IO.File]::WriteAllText("${root}network-config", $network.Replace("`r`n", "`n") + "`n", $utf8)
}

foreach ($folder in 'bin', 'config', 'lib') {
  New-Item -ItemType Directory -Force "${root}claude-setup\$folder" | Out-Null
  foreach ($file in Get-ChildItem (Join-Path $PSScriptRoot $folder) -File) {
    $text = [IO.File]::ReadAllText($file.FullName).Replace("`r`n", "`n")
    [IO.File]::WriteAllText("${root}claude-setup\$folder\$($file.Name)", $text, $utf8)
  }
}

$config = [IO.File]::ReadAllText("${root}config.txt")
if ($config -notmatch '(?m)^usb_max_current_enable=1') {
  [IO.File]::WriteAllText("${root}config.txt", $config.TrimEnd() + "`n`n[all]`nusb_max_current_enable=1`n", $utf8)
}

Write-Host "The stick is ready ($root). Eject it in Windows and boot the Pi from it."
Write-Host "Then connect with: ssh $UserName@$HostName.local"
