#!/bin/bash

INVENTORY="../inventories/prod/hosts.ini"

# ----------------------------
# timestamp logger
# ----------------------------
log() {
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"
}

# ----------------------------
# GROUP source (STRICTLY YOUR METHOD)
# ----------------------------
get_groups() {
  grep -E '^\[[^:]+\]' "$INVENTORY" | sed 's/[][]//g'
}

# ----------------------------
# get hosts from group
# ----------------------------
get_hosts() {
  local group="$1"

  awk -v g="$group" '
  $0 ~ "\\["g"\\]" {flag=1; next}
  flag && $0 ~ "^\\[" {flag=0}
  flag && $1 !~ /^#/ && NF {print $1}
  ' "$INVENTORY"
}

# ----------------------------
# wait for ping + ssh (900s timeout, 5s interval)
# ----------------------------
wait_ready() {
  local host="$1"

  local timeout=1800
  local interval=5
  local elapsed=0

  while [ "$elapsed" -lt "$timeout" ]; do

    # ping check first
    if ping -c 1 -W 2 "$host" >/dev/null 2>&1; then

      # ssh check after ping success
      if ssh -o BatchMode=yes -o ConnectTimeout=3 "mctadmin@$host" "echo" >/dev/null 2>&1; then
        log "[OK] $host is ready"
        return 0
      else
        log "[$host] ssh not ready..."
      fi
    else
      log "[$host] ping not ready..."
    fi

    sleep "$interval"

    elapsed=$((elapsed + interval))
  done

  log "[FAIL] $host not ready within ${timeout}s"
  return 1
}

# ----------------------------
# main runner
# ----------------------------
run_group() {
  local group="$1"

  log "Starting PXE readiness check..."
  log "=============================="
  log "Processing SKU: $group"
  log "=============================="

  hosts=$(get_hosts "$group")

  for host in $hosts; do
    log "[INFO] PXE boot node: $host"
    ./pxe-boot.sh "$host"
  done

  sleep 5

  for host in $hosts; do
    log "[INFO] Checking node: $host"
    wait_ready "$host"
  done

  log "ALL SKUs READY"
}

# ----------------------------
# entry point
# ----------------------------
for group in $(get_groups); do
  run_group "$group"
done

# Start to use ansible-playbook to install and setup nodes.
log "Ansible deployment starting..."
cd ..
ansible-playbook -i inventories/prod/hosts.ini playbooks/G8825Z5.yml --vault-password-file ~/.vault_pass
cd -
log "[OK] Ansible deployment is done"
