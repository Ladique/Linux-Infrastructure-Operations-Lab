#!/bin/bash

: "${LOG_DIR:=/home/developer/company_onboarding-server_manager/logs}"
: "${LOG_FILE:=$LOG_DIR/operations_$(date +%F).log}"

mkdir -p "$(dirname "$LOG_FILE")"

log() {
    local msg="$1"
    mkdir -p "$(dirname "$LOG_FILE")"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $msg" >> "$LOG_FILE"
}

normalize_name() {
    local str="${1,,}"
    str="${str//$'\r'/}"
    str="${str// & /_}"
    str="${str// /_}"
    str="${str//[^a-z0-9_]/}"
    echo "${str:0:28}"
}
