#!/bin/bash
# Rebuild the Windows ISO with unattended files on the boot media.
# Microsoft ARM ISOs are UDF, so the tree is copied from a loop mount.
# Rendered answer files stay on the hypervisor and are not stored in git.
set -euo pipefail

SRC_ISO="${SRC_ISO:?}"
OUT_ISO="${OUT_ISO:?}"
STAGE="${STAGE:?}"
MNT="$(mktemp -d)"

cleanup() {
  if mountpoint -q "$MNT"; then
    umount "$MNT" || true
  fi
  rmdir "$MNT" || true
}
trap cleanup EXIT

mount -o loop,ro "$SRC_ISO" "$MNT"

rm -f "$OUT_ISO"
xorriso -as mkisofs \
  -iso-level 3 \
  -full-iso9660-filenames \
  -joliet -joliet-long \
  -volid "WIN11ARM" \
  -eltorito-alt-boot \
  -e efi/microsoft/boot/efisys_noprompt.bin \
  -no-emul-boot \
  -graft-points \
  /="$MNT" \
  /autounattend.xml="$STAGE/autounattend.xml" \
  /unattend-install.cmd="$STAGE/unattend-install.cmd" \
  /SetupComplete.cmd="$STAGE/SetupComplete.cmd" \
  /oobe-unattend.xml="$STAGE/oobe-unattend.xml" \
  /authorized_keys="$STAGE/authorized_keys" \
  /OpenSSH-ARM64.zip="$STAGE/OpenSSH-ARM64.zip" \
  /VIRTIOARM.tag="$STAGE/VIRTIOARM.tag" \
  /viostor="$STAGE/drivers/viostor" \
  /vioscsi="$STAGE/drivers/vioscsi" \
  /NetKVM="$STAGE/drivers/NetKVM" \
  /\$WinPEDriver\$/viostor="$STAGE/drivers/viostor" \
  /\$WinPEDriver\$/vioscsi="$STAGE/drivers/vioscsi" \
  /\$WinPEDriver\$/NetKVM="$STAGE/drivers/NetKVM" \
  /sources/boot.wim="$STAGE/boot.wim" \
  -output "$OUT_ISO"

chmod 0640 "$OUT_ISO"
echo "Unattended ISO ready: $OUT_ISO"
