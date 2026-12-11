#!/bin/bash
set -euo pipefail

source /home/developer/company_onboarding-server_manager/config/settings.conf
source "$BASE_DIR/scripts/logger.sh"

mkdir -p "$LOG_DIR" "$REPORT_DIR" "$BACKUP_DIR"

LOG_FILE="$LOG_DIR/cleanup_$(date +%F).log"

# Retention in days (override in settings.conf or environment if needed)
LOG_RETENTION_DAYS="${LOG_RETENTION_DAYS:-14}"
REPORT_RETENTION_DAYS="${REPORT_RETENTION_DAYS:-30}"
BACKUP_RETENTION_DAYS="${BACKUP_RETENTION_DAYS:-14}"

# Set DRY_RUN=1 to preview what would be deleted without removing files
DRY_RUN="${DRY_RUN:-0}"

cleanup_dir() {
    local target_dir="$1"
    local retention_days="$2"
    local pattern="$3"

    # Guard against empty paths or root/top-level system paths
    if [[ -z "$target_dir" || "$target_dir" == "/" || "$target_dir" == "/home" || "$target_dir" == "/srv" ]]; then
        log "[ERROR] Refusing to run cleanup on unsafe path: '$target_dir'"
        return 1
    fi

    if [[ ! -d "$target_dir" ]]; then
        log "[WARN] Cleanup target does not exist, skipping: $target_dir"
        return 0
    fi

    local count=0
    while IFS= read -r -d '' file; do
        if [[ "$DRY_RUN" == "1" ]]; then
            log "[DRY-RUN] Would remove: $file"
            echo "[DRY-RUN] Would remove: $file"
        else
            rm -f "$file"
            log "[REMOVED] $file"
        fi
        ((count++)) || true
    done < <(find "$target_dir" -maxdepth 1 -type f -name "$pattern" -mtime "+${retention_days}" -print0)

    log "[DONE] $target_dir (pattern='$pattern', older than ${retention_days}d): $count file(s) processed"
}

log "Starting retention cleanup (DRY_RUN=$DRY_RUN, logs=${LOG_RETENTION_DAYS}d, reports=${REPORT_RETENTION_DAYS}d, backups=${BACKUP_RETENTION_DAYS}d)"

cleanup_dir "$LOG_DIR" "$LOG_RETENTION_DAYS" "*.log"
cleanup_dir "$REPORT_DIR" "$REPORT_RETENTION_DAYS" "*.txt"
cleanup_dir "$BACKUP_DIR" "$BACKUP_RETENTION_DAYS" "*.tar.gz"

log "Retention cleanup completed"
