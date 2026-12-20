#!/usr/bin/env bash
# Guard for the ASU TP lab: do not start a third VM and do not exhaust host RAM.
# Usage:
#   tools/vm_guard.sh status
#   tools/vm_guard.sh can-start alpha-lab
#   tools/vm_guard.sh start alpha-lab [--force]
#   tools/vm_guard.sh stop alpha-lab
set -euo pipefail

CONN="qemu:///system"
HOST_RESERVE_MB=4096
MAX_RUNNING=2

virsh_() { virsh -c "$CONN" "$@"; }

status() {
  echo "== host memory"
  free -h
  echo
  echo "== VMs"
  virsh_ list --all
  echo
  for vm in $(virsh_ list --state-running --name); do
    mem=$(virsh_ dominfo "$vm" | awk '/Max memory:/{print $3}')
    echo "$vm: $((mem / 1024)) MiB"
  done
}

can_start() {
  local vm=$1
  local avail maxkb need running
  avail=$(free -m | awk '/^Mem:/{print $7}')
  maxkb=$(virsh_ dominfo "$vm" | awk '/Max memory:/{print $3}')
  need=$((maxkb / 1024 + HOST_RESERVE_MB))
  running=$(virsh_ list --state-running --name | sed '/^$/d' | wc -l)

  echo "host available: ${avail} MiB"
  echo "vm max:         $((maxkb / 1024)) MiB"
  echo "need with reserve: ${need} MiB"
  echo "running VMs:    ${running}"

  if [ "$running" -ge "$MAX_RUNNING" ]; then
    echo "REFUSE: already ${running} VMs running (max ${MAX_RUNNING})."
    return 1
  fi
  if [ "$avail" -lt "$need" ]; then
    echo "REFUSE: not enough available RAM."
    return 1
  fi
  echo "OK: can start ${vm}"
  return 0
}

case "${1:-status}" in
  status) status ;;
  can-start) can_start "${2:?vm name}" ;;
  start)
    vm=${2:?vm name}
    if [ "${3:-}" = "--force" ]; then
      virsh_ start "$vm"
    else
      can_start "$vm" && virsh_ start "$vm"
    fi
    ;;
  stop)
    virsh_ shutdown "${2:?vm name}"
    ;;
  *)
    echo "usage: $0 {status|can-start <vm>|start <vm> [--force]|stop <vm>}" >&2
    exit 2
    ;;
esac
