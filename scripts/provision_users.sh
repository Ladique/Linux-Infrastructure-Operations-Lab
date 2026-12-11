#!/bin/bash

source /home/developer/company_onboarding-server_manager/config/settings.conf
source "$BASE_DIR/scripts/logger.sh"

normalize() {
    local str="${1,,}"
    str="${str// & /_}"
    str="${str// /_}"
    echo "${str:0:28}"
}


ensure_group() {
    local grp="$1"
    if getent group "$grp" >/dev/null 2>&1; then
        log "Group $grp exists"
    else
        sudo groupadd "$grp"
        log "Created group $grp"
    fi
}

ensure_user() {
   local person="$1"
   if id "$username" >/dev/null 2>&1; then
      log "User $username exists"
      ((EXISTING++))
   else
      sudo useradd -m -s /bin/bash -c "$full_name <$email> | $sub_service_line" "$username"
      log "Created user $username"
      ((CREATED++))
   fi
   sudo usermod -aG "$sl_group,$ssl_group" "$username"
}

CREATED=0
EXISTING=0
SKIPPED=0
mkdir -p logs reports
LOG_FILE="logs/provision_$(date +%F).log"
REPORT_FILE="reports/provisioning_summary_$(date +%F).txt"

while IFS=',' read -r username full_name email service_line sub_service_line status; do
   [[ "$username" == "username" || -z "$username" ]] && continue
   if [[ "$status" != "Active" ]]; then
     log "Skipping inactive user: $username"
     ((SKIPPED++))
     continue
   fi


sl_group="sl_$(normalize "$service_line")"
ssl_group="ssl_$(normalize "$sub_service_line")"
ensure_group "$sl_group"
ensure_group "$ssl_group"
ensure_user "$username"
log "Processing $username ($service_line) - $status"
done < $EMPLOYEE_CSV

cat <<EOF > "$REPORT_FILE"
=== IT Operations Provisioning Report ($(date)) ===
New Users Created : $CREATED
Existing Verified : $EXISTING
Inactive Skipped  : $SKIPPED
EOF
cat "$REPORT_FILE"
