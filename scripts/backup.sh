#!/bin/bash
set -euo pipefail

source /home/developer/company_onboarding-server_manager/config/settings.conf
source "$BASE_DIR/scripts/logger.sh"

mkdir -p "$LOG_DIR" "$BACKUP_DIR"

LOG_FILE="$LOG_DIR/backup_$(date +%F).log"
ARCHIVE_NAME="company_backup_$(date +%F_%H%M%S).tar.gz"
ARCHIVE_PATH="$BACKUP_DIR/$ARCHIVE_NAME"

# Optional extra directories (space-separated), e.g. "/srv/company"
EXTRA_BACKUP_DIRS="${EXTRA_BACKUP_DIRS:-}"

on_error() {
    local exit_code="$?"
    log "[FAIL] Backup failed creating $ARCHIVE_PATH (exit code: $exit_code)"
    rm -f "$ARCHIVE_PATH"
    exit "$exit_code"
}
trap 'on_error' ERR

log "Starting backup to $ARCHIVE_PATH"

# Build list of existing paths to include, skipping missing ones cleanly
TARGETS=()
for path in "$BASE_DIR/config" "$BASE_DIR/reports" "$BASE_DIR/logs" "$BASE_DIR/sample_data" $EXTRA_BACKUP_DIRS; do
    if [[ -n "$path" && -e "$path" ]]; then
        TARGETS+=("$path")
    fi
done

if (( ${#TARGETS[@]} == 0 )); then
    log "[FAIL] No valid backup targets found"
    exit 1
fi

# Exclude BACKUP_DIR so archives never recursively include older backups
tar --exclude="$BACKUP_DIR" -czf "$ARCHIVE_PATH" "${TARGETS[@]}"

# Verify archive integrity by listing contents
tar -tzf "$ARCHIVE_PATH" >/dev/null

ARCHIVE_SIZE="$(du -h "$ARCHIVE_PATH" | awk '{print $1}')"
log "[OK] Backup verified: $ARCHIVE_PATH ($ARCHIVE_SIZE)"
echo "Backup complete: $ARCHIVE_PATH ($ARCHIVE_SIZE)"
