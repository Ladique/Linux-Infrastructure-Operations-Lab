#!/bin/bash
set -euo pipefail

source /home/developer/company_onboarding-server_manager/config/settings.conf
source "$BASE_DIR/scripts/logger.sh"

mkdir -p "$LOG_DIR" "$REPORT_DIR"

LOG_FILE="$LOG_DIR/health_check_$(date +%F).log"
REPORT_FILE="$REPORT_DIR/health_check_$(date +%F_%H%M%S).txt"

SERVICES="${SERVICES:-nginx ssh}"
DISK_WARN="${DISK_WARN:-80}"
DISK_CRIT="${DISK_CRIT:-90}"
MEM_WARN="${MEM_WARN:-80}"
MEM_CRIT="${MEM_CRIT:-90}"

OVERALL="OK"

set_status() {
    local level="$1"
    if [[ "$level" == "CRIT" ]]; then
        OVERALL="CRIT"
    elif [[ "$level" == "WARN" && "$OVERALL" != "CRIT" ]]; then
        OVERALL="WARN"
    fi
}

{
    echo "=========================================="
    echo "Server Health Report - $(date)"
    echo "Host: $(hostname)"
    echo "=========================================="
    echo ""

    echo "--- Uptime & Load ---"
    uptime -p
    read -r load1 load5 load15 _ < /proc/loadavg
    echo "Load average (1m / 5m / 15m): $load1 / $load5 / $load15"
    echo ""

    echo "--- Memory ---"
    free -h
    mem_used_pct=$(free | awk '/^Mem:/ { printf "%.0f", ($3/$2)*100 }')
    echo "Memory usage: ${mem_used_pct}%"
    if (( mem_used_pct >= MEM_CRIT )); then
        set_status "CRIT"
        echo "[CRIT] Memory usage at ${mem_used_pct}% (limit: ${MEM_CRIT}%)"
    elif (( mem_used_pct >= MEM_WARN )); then
        set_status "WARN"
        echo "[WARN] Memory usage at ${mem_used_pct}% (limit: ${MEM_WARN}%)"
    else
        echo "[OK] Memory usage normal"
    fi
    echo ""

    echo "--- Disk Usage & Mounts ---"
    df -h -x tmpfs -x devtmpfs -x iso9660 -x udf -x squashfs
    while read -r use_pct mount_point; do
        pct="${use_pct%%%}"
        if (( pct >= DISK_CRIT )); then
            set_status "CRIT"
            echo "[CRIT] $mount_point at ${pct}% (limit: ${DISK_CRIT}%)"
        elif (( pct >= DISK_WARN )); then
            set_status "WARN"
            echo "[WARN] $mount_point at ${pct}% (limit: ${DISK_WARN}%)"
        fi
    done < <(df -P -x tmpfs -x devtmpfs -x iso9660 -x udf -x squashfs | awk 'NR>1 { gsub(/%/,"",$5); print $5, $6 }')
    echo ""

    echo "--- Zombie Processes ---"
    zombies=$(ps -eo stat,pid,comm | awk '$1 ~ /^Z/ { count++ } END { print count+0 }')
    echo "Zombie count: $zombies"
    if (( zombies > 0 )); then
        set_status "WARN"
        echo "[WARN] Found $zombies zombie process(es)"
        ps -eo pid,ppid,stat,comm | awk '$1 ~ /^Z/'
    fi
    echo ""

    echo "--- Services ---"
    for svc in $SERVICES; do
        if systemctl is-active --quiet "$svc" 2>/dev/null; then
            echo "[OK] $svc is active"
        elif systemctl list-unit-files "${svc}.service" >/dev/null 2>&1 && systemctl list-unit-files "${svc}.service" | grep -q "${svc}.service"; then
            set_status "WARN"
            echo "[WARN] $svc is not active"
        else
            echo "[INFO] $svc service not installed on this host"
        fi
    done
    echo ""

    echo "--- Logged-In Users ---"
    who || true
    echo ""
    echo "=========================================="
    echo "Overall Status: $OVERALL"
    echo "=========================================="
} > "$REPORT_FILE"

cat "$REPORT_FILE"
log "Health check completed with status: $OVERALL (report: $REPORT_FILE)"

[[ "$OVERALL" != "CRIT" ]]
