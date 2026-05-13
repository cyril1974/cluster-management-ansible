#!/bin/bash

USERNAME="root"
PASSWORD="P@ssw0rd"

usage() {
    echo "Usage: $0 <target>"
    echo
    echo "Available targets:"
    echo "  mi355xr-1 -> 192.168.22.21"
    echo "  mi355xr-2 -> 192.168.22.22"
    echo "  mi355xr-3 -> 192.168.22.23"
    echo "  mi355xr-4 -> 192.168.22.24"
    echo "  mi355xs-1 -> 192.168.21.105"
    exit 1
}

function clear_gpu_sel() {
 
    # Show Before Clear GPU EventLog
    sel_dump=$(curl -s -k -u $USERNAME:$PASSWORD https://$IP/redfish/v1/Systems/UBB/LogServices/EventLog/Entries)
    sel_count=$(echo "$sel_dump" | jq '.["Members@odata.count"]')
    opbel_dump=$(curl -s -k -u $USERNAME:$PASSWORD https://$IP/redfish/v1/Systems/UBB/LogServices/Dump/Entries)
    opbel_count=$(echo "$opbel_dump" | jq '.["Members@odata.count"]')
    echo "Before Clear: Collection of System Event Log：$sel_count"
    echo "Before Clear: Collection of Open BMC Dump Log：$opbel_count"
  
    # Clear GPU EventLog
    clear_sel_cmd=$(curl -s -k -X POST -u $USERNAME:$PASSWORD https://$IP/redfish/v1/Systems/UBB/LogServices/EventLog/Actions/LogService.ClearLog -H "Content-type:application/octet-stream" -d '{}' |jq)
  
    if [ "$(echo "$clear_sel_cmd" | grep -i 'Successfully' | wc -l)" -eq 1 ]; then
        echo "$clear_sel_cmd"
        echo "Clear GPU EventLog Successfully"
    else
        echo "Clear GPU EventLog Failed"
        exit 1
    fi
   
    # Clear GPU Open BMC EventLog
    clear_opbel_cmd=$(curl -s -k -X POST -u $USERNAME:$PASSWORD https://$IP/redfish/v1/Systems/UBB/LogServices/Dump/Actions/LogService.ClearLog -H "Content-type:application/octet-stream" -d '{}' |jq)
  
    if [ "$(echo "$clear_opbel_cmd" | grep -i 'Successfully' | wc -l)" -eq 1 ]; then
        echo "$clear_opbel_cmd"
        echo "Clear GPU Open BMC EventLog Successfully"
    else
        echo "Clear GPU Open BMC EventLog Failed"
        exit 1
    fi
  
    # Show After Clear GPU EventLog
    sel_dump=$(curl -s -k -u $USERNAME:$PASSWORD https://$IP/redfish/v1/Systems/UBB/LogServices/EventLog/Entries |jq)
    sel_count=$(echo "$sel_dump" | jq '.["Members@odata.count"]')
    opbel_dump=$(curl -s -k -u $USERNAME:$PASSWORD https://$IP/redfish/v1/Systems/UBB/LogServices/Dump/Entries |jq)
    opbel_count=$(echo "$opbel_dump" | jq '.["Members@odata.count"]')
    echo "$sel_dump"
    echo "$opbel_dump"
    echo "After Clear: Collection of System Event Log：$sel_count"
    echo "After Clear: Collection of Open BMC Dump Log：$opbel_count"
  
    if [ "$sel_count" -ne 1 ] && [ "$sel_count" -ne 2 ]; then
        echo "FAILED: clear GPU sel failed"
        exit 1
    else
        exit 0
    fi
}

if [[ -z "$1" ]]; then
    usage
fi

TARGET="$1"

case "$TARGET" in
    mi355xr-1) IP="192.168.22.21" ;;
    mi355xr-2) IP="192.168.22.22" ;;
    mi355xr-3) IP="192.168.22.23" ;;
    mi355xr-4) IP="192.168.22.24" ;;
    mi355xs-1) IP="192.168.21.105" ;;
    *)
        echo "Unknown target: $TARGET"
        exit 1
        ;;
esac

echo "Target: $TARGET"
echo "IP: $IP"

echo
echo "======================================================"
echo "                UBB All Log clear Start               "
echo "======================================================"
echo

clear_gpu_sel
