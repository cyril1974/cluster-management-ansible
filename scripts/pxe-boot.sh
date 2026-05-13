#!/bin/bash
set -e

HOST="$1"

if [ -z "$HOST" ]; then
  echo "Usage: $0 <hostname>"
  exit 1
fi

# ----------------------------
# mapping: host -> IPMI IP
# ----------------------------
case "$HOST" in
  server01 | p01-r01-n01)
    IPMI_IP="10.99.236.29"
    ;;
  server02 | p01-r01-n02)
    IPMI_IP="10.99.236.63"
    ;;
  *)
    echo "[ERROR] Unknown host: $HOST"
    exit 1
    ;;
esac

# ----------------------------
# PXE boot
# ----------------------------
echo "Trigger PXE boot for $HOST ($IPMI_IP)"

sudo ipmitool -I lanplus -H "$IPMI_IP" -U admin -P MiTAC00123 chassis bootdev pxe options=efiboot
sudo ipmitool -I lanplus -H "$IPMI_IP" -U admin -P MiTAC00123 chassis power cycle
