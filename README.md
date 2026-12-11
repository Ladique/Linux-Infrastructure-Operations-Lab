# Linux Infrastructure Operations Toolkit (`company_onboarding-server_manager`)

An automated Linux systems administration and IT operations toolkit that simulates infrastructure management for **~100 employees across four service lines and six sub-service lines**. It automates user/group provisioning, service-line storage setup with standardized Linux permissions, compliance audits, server health monitoring, verified backups, and safe retention cleanup.

![Toolkit Walkthrough Demo](docs/screenshots/demo.gif)

## Why I Built This

I built this project to move beyond isolated Bash exercises and practice how Linux systems are managed in a real organization. Rather than writing standalone scripts independently, I wanted to design a cohesive operations toolkit where provisioning, access control, monitoring, backups, and reporting work together as parts of a single, repeatable system.

## Problem & Solution

Manual user onboarding, ad-hoc folders, and unmonitored servers cause predictable issues as a team grows:
* **Access & permission drift:** Creating accounts and shared folders by hand leads to inconsistent group names, stale access for inactive staff, and files that aren't shared properly within a team.
* **Missed server issues:** Low disk space, memory pressure, zombie processes, or stopped services can go unnoticed until users report outages.
* **Unchecked backups & growing logs:** Backups without verification can fail silently, while old logs and reports slowly eat up disk space.

This toolkit centralizes configuration (`config/settings.conf`), enforces shared logging and POSIX name normalization (`scripts/logger.sh`), writes operational telemetry under `logs/` and `reports/`, and uses standardized exit codes (`0` for pass/OK, `1` for failures or critical alerts).

## Operational Architecture

```text
  config/settings.conf + sample_data/employees.csv (100 users, 4 lines, 6 sub-lines)
                                      │
                                      ▼
                     [1] Provision Users (provision_users.sh)
                                      │
                                      ▼
                     Linux Users & Service-Line Groups (sl_*, ssl_*)
                                      │
                                      ▼
                     [2] Storage Setup (setup_storage.sh)
                         └─ /srv/company (2770 SGID) + loop-mounted ext4
                                      │
                                      ▼
                     [3] Permission Audit (permission_audit.sh)
                                      │
                                      ▼
                     [4] Health Monitoring (health_check.sh)
                                      │
                                      ▼
                     [5] Backup & Verify (backup.sh)
                                      │
                                      ▼
                     [6] Retention Cleanup (cleanup.sh)
                                      │
                                      ▼
                     Timestamped Reports (reports/) & Logs (logs/)
```

### Project Layout

```text
company_onboarding-server_manager/
├── config/settings.conf          # Paths, thresholds, services, backup & retention settings
├── sample_data/employees.csv     # 100-employee roster (username, full_name, email, service_line, sub_service_line, status)
├── scripts/
│   ├── logger.sh                 # Timestamped logging & POSIX name normalization
│   ├── provision_users.sh        # Creates sl_* / ssl_* groups and Active user accounts
│   ├── setup_storage.sh          # Creates /srv/company folders (2770) & mounts loop disk image
│   ├── permission_audit.sh       # Audits ownership, group assignment, and 2770 permissions
│   ├── health_check.sh           # Checks uptime, load, RAM, disk, zombies, services, and users
│   ├── backup.sh                 # Creates and verifies .tar.gz archives under $BACKUP_DIR
│   └── cleanup.sh                # Removes expired logs, reports, and backups safely
├── docs/screenshots/             # Demo GIF and terminal verification captures
├── logs/
├── reports/
└── backups/
```

## Reliability & Engineering Design

Rather than treating Bash as quick glue code, this toolkit incorporates production-minded safeguards:
* **Strict Execution Mode (`set -euo pipefail`):** Fails fast on command errors, unset variables, or broken pipelines rather than continuing silently in a half-configured state.
* **Trap-Based Cleanup (`trap`):** Catches errors during archive creation to clean up partial/corrupted `.tar.gz` files automatically.
* **Archive Integrity Verification:** Every backup is validated immediately after creation using `tar -tzf` before marking the job successful.
* **Safe Deletion & Dry-Run Mode:** `cleanup.sh` validates target directory paths before deleting anything and supports `DRY_RUN=1` to preview removals safely.
* **Idempotent Provisioning:** User, group, directory, and loop-mount operations check existing state first so scripts can be re-run safely without errors.
* **Centralized Configuration & Logging:** Zero hardcoded paths or thresholds inside scripts; all execution events write structured timestamps to `logs/`.
* **Standardized Exit Codes:** Scripts exit `0` when healthy/compliant and `1` on failures or critical thresholds, enabling straightforward integration with cron, CI/CD, or alerting tools.

## Enterprise Service-Line IAM & Storage Model

The sample roster (`sample_data/employees.csv`) models **~100 employees** across **4 service lines** (`Assurance`, `Tax`, `Consulting`, `Strategy & Transactions`) and **6 sub-service lines** (`Audit`, `Business Tax`, `Business Consulting`, `Infrastructure Advisory`, `Risk Consulting`, `Indirect Tax`).

* **Normalization (`normalize_name`):** Lowercases names, strips `\r`, replaces `&` and spaces with `_`, strips non-`[a-z0-9_]` characters, and trims to 28 characters—producing `sl_<service_line>` and `ssl_<sub_service_line>` groups.
* **Users & groups:** `Active` users get `/bin/bash` accounts with home directories and are added to their `sl_*` and `ssl_*` groups; `Inactive` users are skipped.
* **Shared & service-line storage (`/srv/company`):** Directories use mode `2770` (`rwxrws---`). The `2` (`setgid`) bit makes new files inherit the directory's group, while `770` gives access to `root` and the matching group without exposing files to other users. `shared_storage` uses a loop-mounted `ext4` image (`disk.img`, `100M` default).

## Modules & Usage

Make scripts executable first:

```bash
chmod +x /home/developer/company_onboarding-server_manager/scripts/*.sh
```

* **User & group provisioning (`sudo scripts/provision_users.sh`):** Creates missing `sl_*` and `ssl_*` groups, provisions `Active` users, skips `Inactive` users, and writes a summary report.
* **Storage setup (`sudo scripts/setup_storage.sh`):** Creates `shared_storage` and `sl_*` folders under `/srv/company`, sets ownership and `2770` permissions, and creates/formats/mounts `disk.img`.
* **Permission audit (`scripts/permission_audit.sh`):** Checks `/srv/company` directories for `root` ownership, expected group, and `2770` mode, writing a report and exiting `1` on any `FAIL`.
* **Health check (`scripts/health_check.sh`):** Reports uptime, load average, memory, disk usage (excluding virtual/ISO/snap mounts), zombie processes, configured services, and logged-in users with `OK`, `WARN`, or `CRIT` status.
* **Backup (`scripts/backup.sh`):** Archives key project directories (plus any `EXTRA_BACKUP_DIRS`) into `backups/company_backup_YYYY-MM-DD_HHMMSS.tar.gz`, verifies with `tar -tzf`, and cleans up failed archive files on error.
* **Retention cleanup (`scripts/cleanup.sh`):** Deletes old `.log`, `.txt`, and `.tar.gz` files past their day limits, with path safety checks and `DRY_RUN=1` support.

## Verification Outputs

### 1. Server Health Report (`health_check.sh`)
![Server Health Report](docs/screenshots/health_check.png)

### 2. Permission & Setgid Compliance Audit (`permission_audit.sh`)
![Permission Audit Report](docs/screenshots/permission_audit.png)

### 3. User Provisioning & Service-Line Storage (`ls -ld /srv/company/*`)
![Service-Line Storage Permissions](docs/screenshots/provisioning_storage.png)

## Scheduling (`cron`)

`crontab -e` edits the crontab for the current user (or `sudo crontab -e` for `root`). Set `SHELL` and `PATH` at the top so `cron` finds standard system binaries:

```cron
SHELL=/bin/bash
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

# Health check every 6 hours
0 */6 * * * /home/developer/company_onboarding-server_manager/scripts/health_check.sh >/dev/null 2>&1

# Daily backup at midnight
0 0 * * * /home/developer/company_onboarding-server_manager/scripts/backup.sh >/dev/null 2>&1

# Weekly cleanup on Sunday at 02:00
0 2 * * 0 /home/developer/company_onboarding-server_manager/scripts/cleanup.sh >/dev/null 2>&1
```

Check status and logs with:

```bash
systemctl is-active cron || systemctl is-active crond
crontab -l
grep -iE "health_check|backup|cleanup|permission_audit" /var/log/syslog 2>/dev/null || journalctl -u cron -n 50 --no-pager
```

## Technologies Used

* **Bash (`set -euo pipefail`):** Strict error handling, `trap` cleanup handlers, and associative arrays.
* **Linux user & group tools:** `groupadd`, `useradd`, `usermod`, `getent`, `id`.
* **Storage & permissions:** `chmod` (`2770` / `setgid`), `chown`, `stat`, `mkfs.ext4`, loop mounting, `df`.
* **Monitoring & backup:** `uptime`, `/proc/loadavg`, `free`, `ps`, `systemctl`, `who`, `tar`, `find`, `cron`.

## Caveats & Future Improvements
* **Privileges & mounts:** Read-only audit/health checks can run as a regular user, while user/group creation, `mount`, and `2770` changes on root-owned paths need `sudo`. Loop mounts created at runtime are not automatically re-mounted across reboots unless configured in `/etc/fstab`.
* **Next steps:** Move multi-host configuration to **Ansible**, provision cloud VMs and block volumes with **Terraform**, test in **Docker**, and send alerts from non-zero check exits to **Slack/email** or **Prometheus/CloudWatch**.

