# PADIT Community 1.8.3 RC1 — Release Notes

[Français](RELEASE_NOTES.fr.md) · [Home](README.md) · [Changelog](CHANGELOG.md)

**First release candidate of PADIT, derived from WAPT Community 1.8.2.7393.**

This RC1 marks a first step in resuming development of the community edition of WAPT. It aims to gather feedback from administrators on a modernized solution while maintaining compatibility with their existing installations. It is not yet a stable release, nor does it represent exhaustive qualification of every configuration.

## 1. Main new features

### A modernized server

- Debian 12 Bookworm amd64 and PostgreSQL 15.
- Standalone Python 2.7.18 runtime and modernization of the cryptographic stack to OpenSSL 3.5.9 LTS.
- Corrected PostgreSQL connection handling when exceptions occur, particularly Unicode errors and NUL characters in inventories.
- Improved web portal and language switching over HTTPS.
- Joint publication of the customized agent installer and its inventory, with consistency checks.

### A modernized Windows console

- Lazarus 4.8, Free Pascal 3.2.2 and Inno Setup 7.1.1 for the Windows x86 toolchain.
- Improvements to Windows version detection, context menus, editable grids, copy and paste, and CSV exports.
- Selection preserved during refreshes, MAC column visible by default, and improvements to advanced mode.
- New PADIT visual identity, with historical technical identifiers retained where necessary for compatibility.
- Since `777de952`, the native Pascal TLS handler uses OpenSSL 3.5.9. It replaces the legacy Indy TLS transport that depended on OpenSSL 1.0.2. Indy still handles HTTP. This resolves the HTTPS verification issue observed in 7808.
- Fix `407c3682` normalizes the embedded HTTPS certificate path under `{app}\ssl\server` when checking the agent inventory. The expected Inno code digest remains unchanged.
- Since `c87522a1`, conditional VC9 handling preserves PythonWin. Authenticode is optional in supported workflows and dmidecode comes from the GLPI project.

### Progressive migration from WAPT Community

- Backup and restore tools for transferring a WAPT Community installation on Debian 10 to PADIT on Debian 12, including PostgreSQL data, package repositories and host assignments.
- New **Tools → Generate a transition package…** command in the PADIT console. The resulting package must be imported into the legacy repository through the WAPT Community console, then deployed to the relevant hosts.
- New **Transition** column and **Not migrated**, **Migrated**, **Native** filter buttons, independent of connection status.
- Transition runs at the host's next natural startup, without a forced reboot, preserving the identity elements and local data covered by the engine.
- Confirmation of registration with the target server and progress tracking from the console.

The [full changelog](CHANGELOG.md) details the other changes, including usability fixes and dependency versions.

## 2. RC1 scope

| Component | Scope |
|---|---|
| Server | Debian 12 amd64 |
| Server migration | WAPT Community Debian 10 to PADIT Debian 12 |
| Windows console and agent | x86 binaries, usable on the tested x64 systems |
| Native Windows x64 | Out of scope |
| Unix agent (Linux/macOS) | Out of scope; pilot work not distributed |
| Python 3 | Future development |

**1.8.3.7812** (`release/1.8.3`, `407c3682`). Full revision `407c3682521df46a84169e230e9424eb93fb767c`. After milestone 7808 (`790f3933`), `fd1c3b2b` fixed backup directory initialization and host package preservation.

Setup 7812 checks whether the Microsoft Visual C++ 2008 x86 runtime (VC9) is needed. The redistributable is not bundled. If the prerequisite is missing, allow network access to Microsoft for the direct download of KB2538243. Setup verifies its SHA256 before installing it silently.

## 3. Security

The Dependabot export dated December 14, 2026 contains 195 historical alerts, of which 60 are `fixed` and 135 are `dismissed`, with no open alerts. The consolidated inventory documents 128 distinct CVEs and 15 GHSA advisories without a CVE, across all scopes, including build tools and Unix pilot work.

Remediation includes Python 2-compatible upgrades, backports, dependency removals, updates to trusted certificate authorities and non-applicability assessments. GitHub statuses do not independently establish that fixes are present in the distributed binaries.

Python 2.7.18 remains end-of-life. Closing alerts does not guarantee the absence of vulnerabilities. The [security report](SECURITY_FIXES.md) documents fixes, their scope and residual risks, with links to public GHSA advisories.

## 4. Available qualification results

| Scenario | Result and limitations |
|---|---|
| Debian 12 server installation | Validated in the project's qualification environment |
| Debian 10 → Debian 12 server migration | Actual restoration of historical data on a validation server: PostgreSQL 9.6 → 15, inventories, groups, main and host repositories; final verification of assignments in the console |
| Windows installation and agent generation | Validated in the relevant test environments |
| Nominal transition from WAPT 1.8.2.7393 | Validated without manual intervention on milestone 7806; the full scenario was not repeated on 7808 |
| Standard upgrade and remote commands | Validated on the relevant test machines with 7808 |
| Socket.IO network reconnection | Automatic reconnection after network link interruption validated on a test machine with 7808; no prolonged fleet-scale qualification |
| Windows setup 7812 build and signing | PASS |
| Classic silent installation of 7812 | PASS |
| Agent generation with HTTPS verification enabled | PASS |
| Agent publication | PASS |
| Transition package creation | PASS |
| WAPT Community 1.8.2.7393 → PADIT agent 7812, server 7808 | PASS — one reboot without user logon |
| Host identity retained and **Migrated** status reported | PASS |
| Registration after administrative resolution of an identity collision | PASS — automatic recovery at the next startup |
| Subsequent Debian 12 server upgrade from 7808 to 7812 | PASS |
| Server API and services after upgrade | PASS |
| Remote deployment of `waptupgrade 1.8.3.7812-40` on one test host | PASS — green status confirmed in the console |

Not all historical scenarios were repeated on 7812.

The corrected restoration was performed on a validation environment already restored during an initial test. It does not constitute a second independent qualification on a clean server. Production fleet and DNS cutover were not performed as part of this test.

## 5. Known limitations and issues

- The project targets Windows 10 and 11 with x86 binaries. Testing did not cover every edition and version. Earlier Windows versions are outside RC1 qualification.
- No exhaustive matrix of Windows versions, antivirus products, AD/Kerberos configurations, HTTPS certificates and security policies.
- Transition: at most three installation attempts and three registration attempts. No full host backup or automatic rollback. Abrupt interruptions, atypical configurations and successive transitions require broader qualification.
- A legacy agent already damaged by an interrupted reinstallation is not repaired automatically by the transition engine.
- Migration archives lacking the `wapt-host` repository are rejected. An archive created without the main repository can be checked but does not support a full automated restore.
- Manual resizing of the Transition column works; automatic fitting by double-click still needs fixing.
- Dynamic tracking in the Tasks tab could prematurely display an idle state in WAPT 7393; reproduction and correction in PADIT remain pending.
- Socket.IO INFO logging was not observed in one test despite the intended setting. This diagnostic is separate from the reconnection fix.
- Retrieving the certificate may require elevation. Select its path manually if necessary and check it again in each new session. Improvements to retrieval, selection and path retention are deferred to RC2.
- No prolonged qualification under load representative of an entire fleet. Reproducibility from a pristine BuildKit archive has not been qualified.

## 6. Installation and migration

For a fresh installation, follow the [installation guide](INSTALL.md). For an existing installation, first follow the [server migration guide](WAPT_DR_DEBIAN10.md), then the [agent transition guide](TRANSITION.md).

Retain the legacy server and its backups during validation. Test agent generation and assignments on a pilot group before rolling out the migration broadly. Do not treat host transition as an automatically reversible operation.

The files actually published will be listed in [Releases](https://github.com/maxcarpone/PADIT/releases). The BuildKit is separate from the installers and is not intended for public distribution with this RC1.

### Debian packages and embedded Windows binaries

| File | SHA256 |
|---|---|
| `padit-waptserver-1.8.3.7812-407c3682-debian-12-amd64.deb` | `866fc94e8dd2bf14f92b2a78018047efd5929e1bc003523b42d2990eae80b8cf` |
| `padit-waptsetup-1.8.3.7812-407c3682-windows.deb` | `2023f9cb75bd99ab478252bc1f0035120067a3b7daf33dd29add21031c7177bd` |
| `waptsetup-tis.exe` | `1973e02324e2fefea13e2b7eeaf5624898bc8799e288d776978626c0d06cbacf` |
| `waptdeploy.exe` | `1a2e35ee454a1cefc9181def763cfd5e3475e891bc5c76a9974b0ed24bf41e46` |

Retain notices and meet applicable requirements to provide corresponding source, including the dmidecode adaptations. Technical qualification does not constitute general legal clearance.

## 7. Feedback and next steps

This release candidate is intended to gather practical feedback on installation, compatibility with existing packages, transitions, the console, and day-to-day server and agent operation.

Issues can be reported through [GitHub Issues](https://github.com/maxcarpone/PADIT/issues), specifying the exact version, operating system, scenario and relevant logs, after removing sensitive information. For a vulnerability, prefer confidential reporting rather than a public issue containing exploitable details.

Next steps include migration to Python 3, native Windows x64 builds, improvements to task tracking and diagnostics, and simplification of the build toolchains. This work is not part of the RC1 delivery commitments.

Thank you to the users who will participate in this first feedback phase, and to Tranquil IT for the original development of WAPT Community.
