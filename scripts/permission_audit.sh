#!/bin/bash
set -euo pipefail

source /home/developer/company_onboarding-server_manager/config/settings.conf
source "$BASE_DIR/scripts/logger.sh"

mkdir -p "$LOG_DIR" "$REPORT_DIR"

LOG_FILE="$LOG_DIR/permission_audit_$(date +%F).log"
REPORT_FILE="$REPORT_DIR/permission_audit_$(date +%F_%H%M%S).txt"

PASS=0
WARN=0
FAIL=0

normalize() {
    local str="${1,,}"
    str="${str//$'\r'/}"
    str="${str// & /_}"
    str="${str// /_}"
    str="${str//[^a-z0-9_]/}"
    echo "${str:0:28}"
}

record() {
    local status="$1"
    local msg="$2"
    log "[$status] $msg"
    echo "[$status] $msg" >> "$REPORT_FILE"
    [[ "$status" == "PASS" ]] && ((PASS++)) || true
    [[ "$status" == "WARN" ]] && ((WARN++)) || true
    [[ "$status" == "FAIL" ]] && ((FAIL++)) || true
}

check_dir() {
    local dir="$1"
    local expected_group="$2"

    if [[ ! -d "$dir" ]]; then
        record "FAIL" "$dir is missing"
        return
    fi

    local owner group mode
    read -r owner group mode < <(stat -c '%U %G %a' "$dir")

    [[ "$owner" == "root" ]] && record "PASS" "$dir owner is root" || record "FAIL" "$dir owner is $owner (expected root)"
    [[ "$group" == "$expected_group" ]] && record "PASS" "$dir group is $group" || record "WARN" "$dir group is $group (expected $expected_group)"
    [[ "$mode" == "2770" ]] && record "PASS" "$dir mode is $mode" || record "FAIL" "$dir mode is $mode (expected 2770)"
}

echo "Permission Audit - $(date)" > "$REPORT_FILE"
check_dir "$DEPT_BASE/shared_storage" "root"

declare -A seen
while IFS=',' read -r username full_name email service_line sub_service_line status || [[ -n "${username:-}" ]]; do
    [[ "${username,,}" == "username" || -z "${service_line:-}" ]] && continue
    sl="sl_$(normalize "$service_line")"
    [[ -n "${seen[$sl]:-}" ]] && continue
    seen["$sl"]=1
    check_dir "$DEPT_BASE/$sl" "$sl"
done < "$EMPLOYEE_CSV"

echo "" >> "$REPORT_FILE"
echo "Summary: PASS=$PASS WARN=$WARN FAIL=$FAIL" >> "$REPORT_FILE"
cat "$REPORT_FILE"

(( FAIL == 0 ))

