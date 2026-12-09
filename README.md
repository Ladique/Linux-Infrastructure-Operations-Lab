# Linux Infrastructure Operations Lab (`company_onboarding-server_manager`)

A modular, configuration-driven Linux systems administration and IT operations toolkit designed for a ~100-employee enterprise environment. It automates employee Identity & Access Management (IAM), service-line storage provisioning, permission compliance auditing, server health monitoring, verified backups, and retention cleanup with structured logging and audit reporting.

---

## 1. Problem Statement

Manual user onboarding, ad-hoc folder creation, and unmonitored server maintenance create predictable operational failures as an organization scales past 50–100 employees:

* **Access Drift & Privilege Creep**: Creating Linux accounts and group memberships manually leads to inconsistent naming, forgotten offboarding (`Inactive` users retaining shell/group access), and broken team file sharing.
* **Insecure Shared Storage**: Department directories created without `setgid` (`2770`) permissions break team collaboration because new files default to the creator's primary group rather than the department group, or expose sensitive client work to `other` users.
* **Silent Storage & Service Degradation**: Disk exhaustion, memory pressure, zombie processes, or stopped services go unnoticed until users experience downtime.
* **Unverified Backups & Log Bloat**: Ad-hoc backups without integrity checks risk silent corruption, while unrotated logs and reports gradually fill root storage.

---

## 2. Solution Overview

`company_onboarding-server_manager` treats routine server administration as repeatable, auditable operations:

* **Single Source of Truth**: Centralized paths, thresholds, service lists, and retention windows in `config/settings.conf` (with safe environment overrides).
* **Idempotent Execution**: Re-running provisioning, storage setup, or audits converges the system to the desired state without duplicating users, groups, directories, or mounts.
* **Consistent Normalization**: Shared `normalize_name` logic maps HR/CSV service lines (e.g., `Strategy & Transactions`) cleanly into POSIX-safe Linux groups and directory names (`sl_strategy_transactions`).
* **Observability & Auditability**: Every script writes timestamped operational logs under `logs/` and human-readable reports under `reports/`, returning standard exit codes (`0` for healthy/clean, non-zero on failure/critical alerts) for `cron` or CI integration.

---

## 3. System Architecture

```text
+-----------------------------------------------------------------------------+
|                        config/settings.conf                                 |
|  (Paths, Storage Defaults, Health Thresholds, Services, Retention Policy)   |
+--------------------------------------+--------------------------------------+
                                       |
                                       v
+-----------------------------------------------------------------------------+
|                        scripts/logger.sh                                    |
|  - Structured timestamped logging -> logs/<module>_YYYY-MM-DD.log           |
|  - Shared POSIX name normalization (normalize_name)                         |
+---+---------------+---------------+---------------+---------------+---------+
    |               |               |               |               |
    v               v               v               v               v
+---------+   +-----------+   +-----------+   +-----------+   +-----------+
| Module 1|   | Module 2  |   | Module 3  |   | Module 4  |   | Module 5  |
|provision|   |  setup    |   |permission |   |  health   |   |  backup   |
|_users.sh|   |_storage.sh|   | _audit.sh |   | _check.sh |   |    .sh    |
+----+----+   +-----+-----+   +-----+-----+   +-----+-----+   +-----+-----+
     |              |               |               |               |
     v              v               v               v               v
sample_data/   /srv/company/   Audit Report    Health Report   backups/*.tar.gz
employees.csv  - sl_<line>/    (PASS/WARN/     (OK/WARN/CRIT)  (tar -tzf verified)
     |         - shared_storage FAIL)                               |
     v              ^               ^                               |
Linux Users &       |               |                               |
POSIX Groups  ------+---------------+                               |
(sl_*, ssl_*)                                                       |
                                                                    v
                                                            +---------------+
                                                            |   Module 6    |
                                                            |  cleanup.sh   |
                                                            | (Retention &  |
                                                            |  Safe Purge)  |
                                                            +---------------+
