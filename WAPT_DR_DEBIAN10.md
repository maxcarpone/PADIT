# Migration from WAPT Community on Debian 10 to PADIT on Debian 12

[Français](WAPT_DR_DEBIAN10.fr.md) · [Home](README.md) · [Installation](INSTALL.md) · [Agent transition](TRANSITION.md)

## 1. Purpose and scope

This guide describes migration of a WAPT Community 1.8.2 server to PADIT 1.8.3 RC1 by backing up and restoring onto a new Debian 12 amd64 server. The reference scenario is WAPT 1.8.2.7393 on Debian 10 (PostgreSQL 9.6) to PADIT 1.8.3.7808 on Debian 12 (PostgreSQL 15).

Current target **1.8.3.7812** (`release/1.8.3`, `407c3682`). The restoration scenario documented below remains the one tested at milestone 7808.

This is neither an in-place Debian upgrade nor a clone of the legacy system. The new server is installed separately. This approach allows the legacy server to be retained while the new server is prepared and validated, before organizing the transition of Windows hosts.

> **Warning:** restoration replaces WAPT data on the target server. Do not run it on infrastructure containing data that must be retained without preparing an independent backup and recovery plan.

This procedure is intended for the Community edition. Enterprise features, particularly the WUA repository, are not covered. Transition of Unix agents is not included in this RC1.

## 2. Prepare the migration

### 2.1 Legacy server

Arrange administrative access to the Debian 10 server, access to PostgreSQL and the WAPT repositories, and a maintenance window appropriate to the fleet size. Avoid changes to packages, assignments and configuration during backup. A VM or system backup independent of the application archive is recommended.

Keep the package signing certificate and its private key, held by the administrator, separately. The package signing private key is not included in the server backup.

### 2.2 Target server

Install Debian 12 amd64 and PADIT according to the [installation guide](INSTALL.md). Perform initial configuration before restoring.

The target server must have the `tis-waptserver` and `tis-waptsetup` packages, active PostgreSQL, a `wapt` database owned by role `wapt`, a single online PostgreSQL cluster containing that database and owned by `postgres`, and initialized PADIT and Nginx configurations.

The hostname, IP address and HTTPS certificate of the new server may differ from those of the legacy server. Prepare a distinct FQDN, for example `padit.example.org`, and do not redirect production DNS at this stage. Restrict access to the new server to administrators and authorized pilot hosts.

### 2.3 Scripts and disk space

Use the scripts in the [tools directory at revision 407c3682](https://github.com/maxcarpone/PADIT/tree/407c3682/tools).

- `waptserver-backup.sh`: run on the legacy server;
- `waptserver-restore.sh`: run on the target server.

[Fix fd1c3b2b](https://github.com/maxcarpone/PADIT/commit/fd1c3b2b) initializes backup directories and preserves the host package repository. Do not reuse older scripts that omitted this repository.

On each of the two servers, create a working directory in the logged-in user's home directory, without prior elevation:

```bash
mkdir -p "$HOME/padit-migration"
cd "$HOME/padit-migration"
```

Place the appropriate script in this directory. Before execution, compare its checksum against a trusted reference for this revision. If a `SHA256SUMS` manifest covers the scripts, verify the relevant entries. Only privileged operations require `sudo`.

Allow sufficient space on the source for staging copies of the repositories, the final archive, the database and metadata. On the target, allow space for the received archive, its extraction, the active repositories and their replacement, and the safety backup. Do not assume that two paths under `/var/www` are on the same filesystem.

```bash
df -h /var/www /var/www/wapt /var/www/wapt-host
```

The scripts perform their own capacity checks. Do not bypass an insufficient disk space refusal.

## 3. Back up the legacy server

Run the following commands on **Debian 10**, with root privileges (or via `sudo`).

### 3.1 Precheck

```bash
cd "$HOME/padit-migration"
sudo bash ./waptserver-backup.sh precheck
```

Wait for `PRECHECK PASSED`. If the precheck fails, resolve the reported problem before continuing. Backup mode also performs its own prechecks.

### 3.2 Full backup

```bash
sudo bash ./waptserver-backup.sh backup
```

The script produces a TAR archive and its SHA256 checksum file in `/var/www/padit-backups`:

```text
wapt-dr-<hostname>-<timestamp>.tar
wapt-dr-<hostname>-<timestamp>.tar.sha256
```

Wait for `BACKUP PASSED` and record the exact archive path. Check that both repositories are included.

The full backup includes, in particular:

| Item | Role |
|---|---|
| PostgreSQL database | Hosts, inventories, groups, users and package statuses |
| Historical configuration | Logical server identity and settings necessary for continuity |
| Historical server certificates and keys | Client identity and backed-up TLS assets |
| `/var/www/wapt` | Software packages, signatures and index |
| `/var/www/wapt-host` | Host packages and individual assignments |
| Manifests and checksums | Archive and repository integrity verification |

The `wapt-host` repository is essential, even if it is empty. An older archive that does not contain this repository is rejected by the RC1 scripts: recreate the backup rather than trying to reconstruct its contents artificially.

The archive contains sensitive information, including private keys and authentication settings. Keep it in a protected location, restrict access to authorized administrators and use a secure transfer method. Never publish it on GitHub.

### 3.3 Mode without the main repository

```bash
sudo bash ./waptserver-backup.sh backup-no-repository
```

This mode excludes only the main `wapt` repository. The `wapt-host` repository and manifests remain included. Such an archive can be checked with `--check`, but it does not support a full automated restore with `--restore`. For the migration described here, use `backup` mode.

## 4. Transfer the archive to Debian 12

The remaining steps take place on **the target server**. Keep the archive and its `.tar.sha256` file together.

### 4.1 Integrated SSH retrieval

The `--fetch` mode retrieves the archive from the legacy server. It requires authorized SSH access to the protected files. Before using it, establish trust in the SSH host key by verifying its fingerprint through an independent channel. Example with root access already authorized on the legacy server:

```bash
sudo ssh root@wapt-old.example.org true
```

Do not enable remote root access merely to bypass a security policy. If necessary, use your organization's authorized administrative transfer method.

```bash
cd "$HOME/padit-migration"
sudo bash ./waptserver-restore.sh --fetch
```

Enter the legacy server, SSH account and absolute archive path when the script prompts for them. These arguments can also be supplied directly (replace the examples with actual values):

```bash
sudo bash ./waptserver-restore.sh --fetch \
  wapt-old.example.org root \
  /var/www/padit-backups/wapt-dr-source-YYYYMMDD-HHMMSS.tar
```

SSH authentication may be requested more than once for the two files. Record the local path displayed after transfer. The working directory can be chosen according to available space; do not place the archive in a directory publicly served by Nginx.

### 4.2 Manual transfer

The two files can also be transferred via another secure channel and placed in a protected directory on the target. For example, `/var/www/padit-transfer` with root-only permissions. Do not rename the archive without updating its checksum file.

## 5. Check the archive without modifying the target

On Debian 12, enter the path actually returned by the transfer:

```bash
cd "$HOME/padit-migration"
archive='/actual/path/wapt-dr-source-YYYYMMDD-HHMMSS.tar'
sudo bash ./waptserver-restore.sh --check "$archive"
```

If necessary, select a working directory with sufficient space:

```bash
sudo bash ./waptserver-restore.sh --check --work-dir /var/www "$archive"
```

The check validates, among other things, the external checksum, internal manifests, repositories and readability of the PostgreSQL dump. It does not modify WAPT data on the target. Wait for `CHECK PASSED`. If validation is refused, do not start restoration.

## 6. Restore data onto PADIT

> **Destructive operation for the target.** Confirm that you are on Debian 12, not the legacy server. Retain an independent backup and do not open access to the production fleet.

```bash
sudo bash ./waptserver-restore.sh --restore "$archive"
```

If a specific working directory was used for the check, retain that choice:

```bash
sudo bash ./waptserver-restore.sh --restore --work-dir /var/www "$archive"
```

These two commands are alternatives: run only the one appropriate to your configuration.

The script repeats archive validation before the destructive phase. It checks the target, creates a safety backup of its existing data, stops the WAPT application services during operations and leaves PostgreSQL active. It restores the historical database, applies the necessary adaptations for the target and replaces the repositories while retaining the old directories in a protected recovery area.

Do not interrupt the script or stop PostgreSQL manually. Duration depends in particular on repository size and SHA256 operations.

### 6.1 What is retained or replaced

| Item | Expected result |
|---|---|
| Historical WAPT database and data | Restored and adapted to the target schema |
| `server_uuid` and logical identity | Historical identity preserved |
| Client CA and associated key | Restored according to the historical configuration |
| Software and host packages | Restored, with signatures and contents preserved |
| Repository owners | Adapted to the target's `wapt:www-data` accounts |
| Nginx configuration and Debian runtime | Target configuration retained |
| Target server HTTPS certificate | Retained; do not automatically replace it with the old certificate |
| PADIT installer and distribution components | Retain target distribution components; regenerate the customized agent |

The target safety backup is retained in `/var/www/padit-backups`. The old repositories are retained in the `.wapt-dr-repository` area under `/var/www` in the reference scenario. Record the paths displayed in the log; do not remove these items until the migration is accepted.

### 6.2 Expected result

Wait for the restore success message and read the verification summary. Technical success does not authorize reconnection of all agents. If the script reports an error, retain logs and backups; do not force a restart or blindly rerun a destructive restore.

## 7. Validate the restored server

On Debian 12:

```bash
systemctl is-active postgresql nginx waptserver wapttasks
```

The services present must be active after successful restoration. Check the web portal on the target FQDN and the following two resources:

- `https://padit.example.org/ping`: JSON response with `success: true` and the expected version;
- `https://padit.example.org/wapt/Packages`: download of the package index.

An HTTP 403 response on `/wapt/` alone may be normal if directory listing is prohibited. These checks do not by themselves prove that TLS trust is properly established.

Configure the console using the [installation guide](INSTALL.md). Enable HTTPS verification and check the path to the trusted certificate or bundle for the target server.

Compare with the legacy server:

- Number of hosts, groups and associations;
- Hardware and software inventories;
- Private repository, package versions and signatures;
- Host dependencies and direct assignments;
- Assignments inherited from groups;
- Server identity and package prefix;
- Availability of the package signing certificate and its private key on the administrator side.

Imported hosts may be visible without being connected: this does not mean that their agents have migrated.

## 8. Prepare the agent transition

Do not distribute the old agent recovered from the historical data as the PADIT agent. From the target console, select the authorized signing certificates, generate the customized agent for the target FQDN and publish the pair produced by the generator. Check the published version and its availability before any deployment.

RC1 provides a dedicated transition mechanism from the legacy server. From the PADIT console, use **Tools → Generate a transition package…**, then import the package into the legacy repository through the WAPT Community console and assign it to a pilot host.

The process, signing requirements, natural host restart and tracking through the Not migrated, Migrated and Native states are described in [TRANSITION.md](TRANSITION.md).

Avoid simultaneously deploying an incompatible legacy upgrade to a host prepared for transition. Do not globally redirect the historical DNS to the target as a substitute for agent migration.

## 9. Organize production rollout

After validating the target, plan a cutover window consistent with changes made since the backup. A restoration is a snapshot of the data at the time of backup; subsequent changes on the legacy server are not synchronized automatically.

Before broader rollout:

- Validate restored data and retain independent backups;
- Check network access, DNS and HTTPS trust policy;
- Qualify a transition on a pilot host;
- Verify its registration, inventories, assignments and execution of a remote action;
- Confirm its Migrated classification in PADIT;
- Progressively extend deployment to the selected host groups;
- Retain the legacy server until the migration is accepted.

The server backup and old repositories are not an automatic rollback mechanism for migrated hosts. The RC1 transition engine does not perform automatic rollback. Prepare the recovery plan before broader rollout, including restoring the legacy server to service and managing hosts that have already switched.

## 10. Certificates: distinguish their roles

| Certificate | Use |
|---|---|
| Server TLS/HTTPS | Server authentication and establishment of the HTTPS channel |
| WAPT client CA | Agent identity within the WAPT/PADIT infrastructure |
| Package signing | Verification of package origin and integrity; administrator private key must be backed up separately |
| Authenticode | Windows executable signing, distinct from WAPT signing and TLS |

The target server's TLS certificate must match its own FQDN. Retaining the logical WAPT identity does not mean both servers must share their HTTPS certificate. The PADIT publisher's public certificate replaces neither the trusted HTTPS CA nor the package signing certificate.

## 11. Qualification and limitations

On December 14, 2026, a full backup of a WAPT Community 1.8.2.7393 server on Debian 10 was checked and then restored onto a PADIT 1.8.3.7808 server on Debian 12. The scenario included PostgreSQL 9.6 to 15, 676 hosts, 3,056 host/group associations, 869 files in the main repository and 677 files in the host repository. The full archive was approximately 14.1 GB.

Integrity checks, restoration, service restart and verification of direct and group dependencies in the console succeeded. The corrected restoration was performed on a test target already populated by a first attempt. It does not constitute a second qualification on a clean target or a DNS cutover of the production fleet.

Agent 7812 migration tests used server 7808. The subsequent Debian 12 Bookworm amd64 server upgrade from 7808 to 7812 passed (PASS), as did the post-upgrade API and service checks (PASS). Not all historical scenarios were repeated on 7812.

Abrupt interruptions, other filesystems, other WAPT editions and other Debian versions are not covered by this qualification. Broader rollout to the fleet remains the administrator's responsibility.

## 12. References

- [Installation guide](INSTALL.md)
- [Agent transition guide](TRANSITION.md)
- [Release notes](RELEASE_NOTES.md)
- [Security report](SECURITY_FIXES.md)
- [Historical migration script fix, fd1c3b2b](https://github.com/maxcarpone/PADIT/tree/fd1c3b2b/tools)

This guide continues the work and historical WAPT Community documentation of Tranquil IT. Historical technical paths and names are retained for compatibility.
