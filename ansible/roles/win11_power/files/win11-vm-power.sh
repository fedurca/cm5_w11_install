#!/bin/bash
set -euo pipefail
VM="win11"
DISK="/var/lib/libvirt/images/win11.qcow2"
SHUTDOWN_TIMEOUT=180
log() { echo "win11-vm-power: $*"; }
wait_libvirt() {
  local i
  for i in $(seq 1 60); do
    virsh uri >/dev/null 2>&1 && return 0
    sleep 1
  done
  log "libvirt is not available"
  return 1
}
vm_state() { virsh domstate "$VM" 2>/dev/null || echo missing; }
start_vm() {
  wait_libvirt
  [[ -f "$DISK" ]] || { log "disk is not available: $DISK"; return 1; }
  local state; state="$(vm_state)"
  if [[ "$state" == "running" ]]; then
    log "$VM is already running"
    return 0
  fi
  log "starting $VM"
  virsh start "$VM"
}
stop_vm() {
  wait_libvirt
  local state; state="$(vm_state)"
  if [[ "$state" != "running" && "$state" != "paused" && "$state" != "in shutdown" ]]; then
    log "$VM is not running ($state)"
    return 0
  fi
  log "requesting ACPI shutdown of $VM"
  virsh shutdown "$VM" || true
  local i
  for i in $(seq 1 "$SHUTDOWN_TIMEOUT"); do
    state="$(vm_state)"
    if [[ "$state" != "running" && "$state" != "paused" && "$state" != "in shutdown" ]]; then
      log "$VM stopped"
      return 0
    fi
    sleep 1
  done
  log "$VM did not shut down within ${SHUTDOWN_TIMEOUT}s, forcing off"
  virsh destroy "$VM" || true
}
case "${1:-}" in
  start) start_vm ;;
  stop) stop_vm ;;
  *) echo "Usage: $0 start|stop" >&2; exit 2 ;;
esac
