#!/bin/bash
# Build a FAT32 USB image with VirtIO drivers, unattended scripts, and the public key.
# The rendered answer file may contain a password and is copied from STAGE, never from git.
set -euo pipefail

VIRTIO_ISO="${VIRTIO_ISO:?}"
IMG="${IMG:?}"
STAGE="${STAGE:?}"
WORKDIR="$(mktemp -d)"
MNT="$(mktemp -d)"

cleanup() {
  if mountpoint -q "$MNT"; then
    umount "$MNT" || true
  fi
  if [[ -n "${LOOP:-}" ]]; then
    losetup -d "$LOOP" || true
  fi
  rm -rf "$WORKDIR" "$MNT"
}
trap cleanup EXIT

7z x -y -o"$WORKDIR" "$VIRTIO_ISO" viostor/w11/ARM64 vioscsi/w11/ARM64 NetKVM/w11/ARM64 >/dev/null

rm -f "$IMG"
dd if=/dev/zero of="$IMG" bs=1M count=256 status=none
sfdisk "$IMG" <<'EOF'
label: dos
unit: sectors
start=2048, type=c, bootable
EOF

LOOP="$(losetup -f --show -P "$IMG")"
mkfs.vfat -F 32 -n VIRTIOARM "${LOOP}p1"
mount "${LOOP}p1" "$MNT"

mkdir -p "$MNT/viostor" "$MNT/vioscsi" "$MNT/NetKVM" "$MNT/\$WinPEDriver\$/viostor" "$MNT/\$WinPEDriver\$/vioscsi" "$MNT/\$WinPEDriver\$/NetKVM"
cp -a "$WORKDIR/viostor/w11/ARM64/." "$MNT/viostor/"
cp -a "$WORKDIR/vioscsi/w11/ARM64/." "$MNT/vioscsi/"
cp -a "$WORKDIR/NetKVM/w11/ARM64/." "$MNT/NetKVM/"
cp -a "$WORKDIR/viostor/w11/ARM64/." "$MNT/\$WinPEDriver\$/viostor/"
cp -a "$WORKDIR/vioscsi/w11/ARM64/." "$MNT/\$WinPEDriver\$/vioscsi/"
cp -a "$WORKDIR/NetKVM/w11/ARM64/." "$MNT/\$WinPEDriver\$/NetKVM/"

for file in autounattend.xml unattend-install.cmd SetupComplete.cmd oobe-unattend.xml authorized_keys OpenSSH-ARM64.zip; do
  cp "$STAGE/$file" "$MNT/$file"
done
printf 'VIRTIOARM\n' > "$MNT/VIRTIOARM.tag"

# Windows setup scripts need CRLF.
for file in unattend-install.cmd SetupComplete.cmd; do
  sed -i 's/$/\r/' "$MNT/$file"
done

sync
echo "Unattended USB image ready: $IMG"
