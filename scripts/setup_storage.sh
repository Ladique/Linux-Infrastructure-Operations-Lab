#!/bin/bash
set -euo pipefail

source /home/developer/company_onboarding-server_manager/config/settings.conf
source "$BASE_DIR/scripts/logger.sh"

LOG_FILE="$LOG_DIR/storage_$(date +%F).log"
SHARED_MOUNT="$DEPT_BASE/shared_storage"
DISK_IMG="${DISK_IMG:-$BASE_DIR/disk.img}"
DISK_SIZE="${DISK_SIZE:-100M}"

mkdir -p "$LOG_DIR" "$DEPT_BASE" "$SHARED_MOUNT"

normalize() {
    local str="${1,,}"
    str="${str//$'\r'/}"
    str="${str// & /_}"
    str="${str// /_}"
    str="${str//[^a-z0-9_]/}"
    echo "${str:0:28}"
}

if [[ ! -f "$EMPLOYEE_CSV" ]]; then
    log "ERROR: Employee CSV not found at $EMPLOYEE_CSV"
    exit 1
fi

while IFS=',' read -r username full_name email service_line sub_service_line status || [[ -n "${username:-}" ]]; do
    # Skip CSV header and blank lines
    [[ "${username,,}" == "username" || -z "${service_line:-}" ]] && continue

    sl="sl_$(normalize "$service_line")"
    dir="$DEPT_BASE/$sl"

    if [[ ! -d "$dir" ]]; then
        sudo mkdir -p "$dir"
        log "Creating folder $sl"
    else
        log "Folder $sl already exists"
    fi

    if getent group "$sl" >/dev/null; then
        sudo chown "root:$sl" "$dir"
    else
        log "WARNING: Group $sl does not exist; leaving group ownership unchanged"
    fi

    # 2770 keeps the group (setgid) on new files created inside
    sudo chmod 2770 "$dir"
done < "$EMPLOYEE_CSV"

if [[ ! -f "$DISK_IMG" ]]; then
    log "Creating $DISK_SIZE disk image at $DISK_IMG"
    fallocate -l "$DISK_SIZE" "$DISK_IMG"
    mkfs.ext4 -F "$DISK_IMG"
else
    log "Disk image $DISK_IMG already exists"
fi

if ! mountpoint -q "$SHARED_MOUNT"; then
    log "Mounting $DISK_IMG to $SHARED_MOUNT"
    sudo mount -o loop "$DISK_IMG" "$SHARED_MOUNT"
else
    log "$SHARED_MOUNT is already mounted"
fi

sudo chown root:root "$SHARED_MOUNT"
sudo chmod 2770 "$SHARED_MOUNT"
