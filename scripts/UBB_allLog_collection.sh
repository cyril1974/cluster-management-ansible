#!/bin/bash

USERNAME="root"
PASSWORD="P@ssw0rd"

INTERVAL=60
RETRY_MAX=3
retry=0
progress=0

# Progress bar
print_progress() {
    local p=$1 w=50
    (( p<0 )) && p=0
    (( p>100 )) && p=100
    local fill=$(( p*w/100 ))
    local bar
    bar=$(printf "%0.s#" $(seq 1 $fill))
    printf "\r\033[2KCollecting logs [%-*s] %3d%%" "$w" "$bar" "$p"
}

advance_progress() {
    if (( progress < 90 ));
    then
    	progress=$((progress+10))
    	(( progress>90 )) && progress=90
    else
    	progress=$((progress+1))
    	(( progress>99 )) && progress=99  
    fi
    print_progress "$progress"
}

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
echo "             UBB All Log collection Start             "
echo "======================================================"
echo

    # Create Task
    ret=$(curl -u "${USERNAME}:${PASSWORD}" -ks -H "Content-Type: application/json" -X POST https://${IP}/redfish/v1/Systems/UBB/LogServices/DiagLogs/Actions/LogService.CollectDiagnosticData -d '{"DiagnosticDataType":"OEM", "OEMDiagnosticDataType":"AllLogs"}')
    task_path=$(echo "$ret" | jq -r '.["@odata.id"]')
    # Check create success
    if [ -z "$task_path" ] || [ "$task_path" = "null" ]; then
    	echo "ERROR: No task id in response"
    	echo "$ret"
    	exit 1
    fi
    
    # Get Entry ID
    entry_ret=$(curl -u "${USERNAME}:${PASSWORD}" -ks -X GET https://${IP}/redfish/v1/Systems/UBB/LogServices/DiagLogs/Entries)
    entry_id=$(echo "$entry_ret" | jq -r '(.Members // []) | sort_by([.Created, (.Id // "0"|tonumber)]) | last | .Id // empty')
    
    if [ -z "$entry_id" ] || [ "$entry_id" = "null" ]; then
    	echo "ERROR: cannot determine latest entry ID"; exit 1
    fi
    echo "Latest entry ID = $entry_id"
    
    print_progress "$progress"
    # Check task is complete
    while :; do
    	size=$(curl -u "${USERNAME}:${PASSWORD}" -ksf https://${IP}/redfish/v1/Systems/UBB/LogServices/DiagLogs/Entries/$entry_id | jq -r '.AdditionalDataSizeBytes // 0 | tonumber' 2>/dev/null)
    	case "$size" in
            ''|*[!0-9]*) 
        		retry=$((retry+1))
        		echo "[error] invalid AdditionalDataSizeBytes: '$size' (attempt $retry/$RETRY_MAX)"
        		if [ "$retry" -ge "$RETRY_MAX" ]; then
        			echo "[error] exceeded max retries; stopping."
        			exit 3
        		fi
        		advance_progress
        		sleep "$INTERVAL"
        		continue
        		;;
    	esac
    
    	if [ "$size" -ne 0 ];
    	then
    		progress=100
    		print_progress "$progress"
        	break
    	fi
    
    	advance_progress
    	retry=0
    	sleep "$INTERVAL"
    done
    
    # Dump all log
    curl -u "${USERNAME}:${PASSWORD}" -ks https://${IP}/redfish/v1/Systems/UBB/LogServices/DiagLogs/Entries/$entry_id/attachment > ./all_logs.tar.gz
    echo
    echo "Done!"
    		
echo
echo "======================================================"
echo "              UBB All Log collection End              "
echo "======================================================"
echo
