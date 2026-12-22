#!/bin/bash
# Launch the unattended installer from the Windows Setup boot image.
# WinPE can read files inside boot.wim even when grafted ISO root files are hidden.
set -euo pipefail

BOOT_WIM="${BOOT_WIM:?}"
INSTALL_CMD="${INSTALL_CMD:?}"
MNT="$(mktemp -d)"

cleanup() {
  if mountpoint -q "$MNT"; then
    wimlib-imagex unmount "$MNT" --commit || true
  fi
  rmdir "$MNT" || true
}
trap cleanup EXIT

wimlib-imagex mountrw "$BOOT_WIM" 2 "$MNT"
cp "$INSTALL_CMD" "$MNT/Windows/System32/unattend-install.cmd"
sed -i 's/$/\r/' "$MNT/Windows/System32/unattend-install.cmd"

cat > "$MNT/Windows/System32/unattend-launch.cmd" <<'EOF'
@echo off
wpeinit
for /l %%n in (1,1,40) do (
  if exist X:\Windows\System32\unattend-install.cmd (
    call X:\Windows\System32\unattend-install.cmd
    goto :eof
  )
  ping -n 3 127.0.0.1 >nul
)
EOF
sed -i 's/$/\r/' "$MNT/Windows/System32/unattend-launch.cmd"

cat > "$MNT/Windows/System32/winpeshl.ini" <<'EOF'
[LaunchApps]
%SYSTEMROOT%\System32\cmd.exe, /c %SYSTEMROOT%\System32\unattend-launch.cmd
EOF
sed -i 's/$/\r/' "$MNT/Windows/System32/winpeshl.ini"

wimlib-imagex unmount "$MNT" --commit
echo "Patched $BOOT_WIM"
