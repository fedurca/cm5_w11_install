#!/bin/bash
# Build a partitioned FAT32 USB image with ARM64 VirtIO drivers and install scripts.
# Windows Setup often ignores an unpartitioned FAT image, so this creates an MBR partition.
set -euo pipefail

VIRTIO_ISO="${VIRTIO_ISO:-/var/lib/libvirt/images/virtio-win.iso}"
IMG="${IMG:-/var/lib/libvirt/images/virtio-arm64.img}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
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

if [[ ! -f "$VIRTIO_ISO" ]]; then
  echo "Missing VirtIO ISO: $VIRTIO_ISO" >&2
  exit 1
fi

for cmd in 7z sfdisk losetup mkfs.vfat; do
  if ! command -v "$cmd" >/dev/null; then
    echo "Missing command: $cmd" >&2
    exit 1
  fi
done

7z x -y -o"$WORKDIR" "$VIRTIO_ISO" viostor/w11/ARM64 vioscsi/w11/ARM64 NetKVM/w11/ARM64 >/dev/null

rm -f "$IMG"
dd if=/dev/zero of="$IMG" bs=1M count=64 status=none
sfdisk "$IMG" <<'EOF'
label: dos
unit: sectors
start=2048, type=c, bootable
EOF

LOOP="$(losetup -f --show -P "$IMG")"
mkfs.vfat -F 32 -n VIRTIOARM "${LOOP}p1"
mount "${LOOP}p1" "$MNT"

mkdir -p "$MNT/viostor" "$MNT/vioscsi" "$MNT/NetKVM"
cp -a "$WORKDIR/viostor/w11/ARM64/." "$MNT/viostor/"
cp -a "$WORKDIR/vioscsi/w11/ARM64/." "$MNT/vioscsi/"
cp -a "$WORKDIR/NetKVM/w11/ARM64/." "$MNT/NetKVM/"
cp "$SCRIPT_DIR/parts.txt" "$MNT/parts.txt"
cp "$SCRIPT_DIR/install.cmd" "$MNT/install.cmd"
sync

echo "Driver USB image ready: $IMG"
ls -la "$MNT" "$MNT/viostor"
