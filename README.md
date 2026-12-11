# Linux Infrastructure Operations Lab (`company_onboarding-server_manager`)

A practical Linux systems administration and IT operations toolkit built for a ~100-employee organization. It automates user/group provisioning, service-line storage setup, permission audits, server health checks, verified backups, and log/report/backup cleanup.

## Problem & Solution

Manual user onboarding, ad-hoc folders, and unmonitored servers cause predictable issues as a team grows:
* **Access & permission drift:** Creating accounts and shared folders by hand leads to inconsistent group names, stale access for inactive staff, and files that aren't shared properly within a team.
* **Missed server issues:** Low disk space, memory pressure, zombie processes, or stopped services can go unnoticed until users report outages.
* **Unchecked backups & growing logs:** Backups without verification can fail silently, while old logs and reports slowly eat up disk space.

This toolkit keeps configuration in one place (`config/settings.conf`), uses shared logging and name normalization (`scripts/logger.sh`), writes logs under `logs/` and reports under `reports/`, and uses clear exit codes (`0` for pass/OK, `1` for failures or critical alerts).

## Architecture

```text
                +----------------------+

                | config/settings.conf |
                +----------+-----------+
                           |
                +----------v-----------+

                |  scripts/logger.sh   |  (log + normalize_name)
                +----------+-----------+
                           |
     +---------------------+---------------------+

     |                     |                     |
     v                     v                     v
[IAM & Storage]     [Audits & Health]     [Backup & Cleanup]
provision_users.sh  permission_audit.sh   backup.sh
setup_storage.sh    health_check.sh       cleanup.sh

     |                     |                     |
     v                     v                     v
/srv/company/       reports/*.txt         backups/*.tar.gz
(sl_*, shared)      logs/*.log            logs/*.log
```

### Project Layout

```text
company_onboarding-server_manager/
├── config/settings.conf          # Paths, thresholds, services, backup & retention settings
├── sample_data/employees.csv     # Employee input (username, full_name, email, service_line, sub_service_line, status)
├── scripts/
│   ├── logger.sh                 # Timestamped logging & POSIX name normalization
│   ├── provision_users.sh        # Creates sl_* / ssl_* groups and Active user accounts
│   ├── setup_storage.sh          # Creates /srv/company folders (2770) & mounts loop disk image
│   ├── permission_audit.sh       # Audits ownership, group assignment, and 2770 permissions
│   ├── health_check.sh           # Checks uptime, load, RAM, disk, zombies, services, and users
│   ├── backup.sh                 # Creates and verifies .tar.gz archives under \$BACKUP_DIR
│   └── cleanup.sh                # Removes expired logs, reports, and backups safely
├── docs/screenshots/             # Terminal verification captures
├── logs/
├── reports/
└── backups/
```

## Big 4 Service-Line IAM & Storage Model

The sample roster (`sample_data/employees.csv`) uses Big 4-style lines (`Assurance`, `Tax`, `Consulting`, `Strategy & Transactions`) and sub-lines (`Audit`, `Business Tax`, `Business Consulting`, `Infrastructure Advisory`, `Risk Consulting`, `Indirect Tax`).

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

## Screenshots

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

* **Bash (`set -euo pipefail`):** Strict error handling, traps, and associative arrays.
* **Linux user & group tools:** `groupadd`, `useradd`, `usermod`, `getent`, `id`.
* **Storage & permissions:** `chmod` (`2770` / `setgid`), `chown`, `stat`, `mkfs.ext4`, loop mounting, `df`.
* **Monitoring & backup:** `uptime`, `/proc/loadavg`, `free`, `ps`, `systemctl`, `who`, `tar`, `find`, `cron`.

## Caveats & Future Improvements

* **Privileges & mounts:** Read-only audit/health checks can run as a regular user, while user/group creation, `mount`, and `2770` changes on root-owned paths need `sudo`. Loop mounts created at runtime are not automatically re-mounted across reboots unless configured in `/etc/fstab`.
* **Next steps:** Move multi-host configuration to **Ansible**, provision cloud VMs and block volumes with **Terraform**, test in **Docker**, and send alerts from non-zero check exits to **Slack/email** or **Prometheus/CloudWatch**.
