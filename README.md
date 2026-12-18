<p align="center">
  <img src="arts/padit-logo-wide.png" alt="PADIT - Pack And Deploy IT" width="600">
</p>

**English** | [Français](README.fr.md)

# PADIT — Pack And Deploy IT

**Bringing WAPT Community back to life.**

PADIT is a free and open-source software deployment and Windows endpoint lifecycle management solution based on WAPT Community 1.8.2, originally developed by Tranquil IT.

## Why PADIT?

In 2021, Tranquil IT announced a change to its business model and the end of its contribution to the development of WAPT Community beyond version 1.8.2. Support for this community edition ended in April 2022.

Despite this, WAPT Community remains in use among administrators who value its features, flexibility and open-source model.

Having used WAPT Community for several years, I wanted to bring the project back to life. Significant advances in artificial intelligence, particularly in large language models (LLMs), have made it possible to undertake a modernization effort that would previously have been difficult to carry out alone.

This is how PADIT came into being.

The goal is not to reinvent WAPT, but to continue developing its community edition, gradually modernize its components, address identified issues and enable existing users to move their installations forward.

The project's priorities are:

- Preserve the free, open-source and community-driven nature of the software.
- Maintain compatibility with existing WAPT Community installations and packages.
- Gradually modernize technical components.
- Address security vulnerabilities and functional issues.
- Facilitate migration from legacy installations.
- Document and improve build reproducibility.

## Where PADIT fits

PADIT is not intended to compete with the WAPT software currently developed and marketed by Tranquil IT.

Since version 1.8.2, WAPT has evolved considerably and now offers a much broader range of features than PADIT.

PADIT has a different ambition: to offer continuity to organizations and administrators who still use WAPT Community 1.8.2 and wish to retain a free and open-source solution for software deployment and IT fleet management.

The primary goals are to sustain existing installations, improve their security, maintain compatibility with modern systems and allow this community edition to continue evolving.

## From WAPT Community to PADIT

At Tranquil IT's request, the project adopted a new identity to clearly distinguish this independent community initiative from the WAPT software currently marketed by the company.

Initially, this new identity takes the form of visual rebranding: the product name, logos, icons, graphical interfaces and installers.

To maintain compatibility with legacy installations, many technical identifiers, service names, file paths and configuration settings deliberately retain their original names.

A more comprehensive transition to PADIT identifiers may be considered in the future, subject to technical feasibility and without compromising compatibility with existing installations. Operational continuity takes precedence over changes to the technical identity.

## Features inherited from WAPT Community

- Silent installation, update and removal of software and configurations.
- Centralized endpoint administration and hardware and software inventories.
- Management of packages, groups and software assignments.
- System-level and user-level software configuration.
- Self Service catalog for authorized applications.
- Centralized deployment of software updates and reduced reliance on local administrator privileges.

## Major changes in PADIT 1.8.3 RC1

### Server and migration

- Debian 12 Bookworm amd64 server with PostgreSQL 15 compatibility.
- Backup and restore tools for migrating a WAPT Community server running Debian 10 to a new PADIT installation while preserving inventories, groups, packages and assignments.
- Preservation of the legacy logical identity and the target server's TLS identity.
- New mechanism for gradually transitioning agents to PADIT without forcing a restart, with migration status tracking in the console.
- Atomic publication of the agent installer and its associated inventory.
- Fixes for PostgreSQL connection release, Unicode exception handling and NUL characters in inventories.
- Web portal performance improvements and a fix for language switching over HTTPS.

### Windows and usability

- Modernization to Lazarus 4.8, FPC 3.2.2 and Inno Setup 7.1.1.
- Improved detection of Windows 10 and 11 editions, marketing versions and builds.
- Fixes for context menus, copy and paste, and removal shortcuts in editable grids.
- Fixes for CSV export and preservation of literal strings and Unicode text.
- Preservation of host selection during refreshes, default display of the MAC address column and introduction of the Transition column.
- New **Tools → Generate a transition package…** command: create and sign a package from the PADIT console, import it into the legacy WAPT Community repository using its original console, then deploy it to the endpoints to be migrated.
- New button-based filter in the host grid: **Not migrated**, **Migrated** and **Native**, allowing migration progress to be tracked independently of agent connectivity.
- Fixes for advanced mode and improvements to translations.
- Fixes for the Socket.IO authentication and reconnection lifecycle.
- Optional Authenticode signing in supported Windows workflows, separate from WAPT package signing.
- Since `777de952`, the native Pascal TLS handler uses OpenSSL 3.5.9. It replaces the legacy Indy TLS transport that depended on OpenSSL 1.0.2. Indy still handles HTTP. This resolves the HTTPS verification issue observed in 7808.
- Fix `407c3682` normalizes the embedded HTTPS certificate path under `{app}\ssl\server` when checking the agent inventory. The expected Inno code digest remains unchanged.

### Security and builds

- Python 2.7.18, the final official Python 2 release.
- Modernization of the cryptographic stack to OpenSSL 3.5.9 LTS and updates to Python 2-compatible libraries.
- Numerous security backports and updates to trusted root certificates.
- Removal of unused or vulnerable dependencies from the distributed runtime.
- Separation of Windows build tools, runtime and product deliverables.

The [detailed changelog](CHANGELOG.md) distinguishes inherited functionality from improvements introduced by PADIT.

## Security

As of December 14, 2026, the project's GitHub Dependabot history contains 195 alerts: 60 with the `fixed` status and 135 with the `dismissed` status. No alerts were open in the export obtained on that date. Of these alerts, 4 are critical and 94 are high severity.

The consolidated security inventory covers 128 distinct CVEs and 15 GHSA advisories without a CVE identifier in the Dependabot export. This scope includes work on build tools and the pilot Unix agent; it is not a count of CVEs fixed exclusively in the RC1 binaries.

Manual dismissals include security backports that cannot be detected through version comparisons alone, as well as findings determined to be not applicable. Closing all alerts does not guarantee the absence of vulnerabilities.

This first release retains Python 2 for compatibility with existing installations. As Python 2 is no longer officially maintained, migration to Python 3 remains a future project goal.

The [security report](SECURITY_FIXES.md) details the vulnerabilities reviewed, their remediation, the affected scopes and residual risks.

## Compatibility and project status

PADIT 1.8.3 RC1 is a release candidate intended to gather user feedback before a stable release.

**1.8.3.7812** (`release/1.8.3`, `407c3682`). The project targets Windows 10 and 11 with x86 binaries. Testing did not cover every edition and version. Earlier Windows versions are outside RC1 qualification.

| Platform or migration path | RC1 scope |
|---|---|
| Debian 12 amd64 server | Qualified |
| WAPT Community server migration from Debian 10 to Debian 12 | Qualified in a validation environment using real legacy data |
| Windows x86 agent and console | Qualified in the tested environments, including x64 Windows |
| Agent transition | Milestone 7806 and network and console fixes in 7808. Migration from 7393 to 7812 validated with server 7808 in one reboot without user logon |
| Windows versions before Windows 10, including Windows 7 SP1, and Server 2008 R2 SP1 | Outside RC1 qualification |
| Native Windows x64, Linux and macOS agents | Out of scope |
| Python 3 | Future development |

The subsequent Debian 12 Bookworm amd64 server upgrade from 7808 to 7812 passed (PASS), as did the post-upgrade API and service checks (PASS). Not all historical scenarios were repeated on 7812.

See the [release notes](RELEASE_NOTES.md) for known limitations and qualification details. Validation on a pilot group of endpoints is recommended before any widespread deployment.

## Installation, migration and documentation

Distribution files are available in the [Releases](https://github.com/maxcarpone/PADIT/releases) section once a release has been published.

| Guide | Description |
|---|---|
| [Fresh installation](INSTALL.md) | Server preparation, console installation, agent generation and deployment |
| [Server migration](WAPT_DR_DEBIAN10.md) | Backing up WAPT Community on Debian 10 and restoring to PADIT on Debian 12 |
| [Agent transition](TRANSITION.md) | Gradual migration of legacy endpoints |
| [Changelog](CHANGELOG.md) | Fixes and improvements |
| [Security](SECURITY_FIXES.md) | CVE inventory and remediation |
| [Release notes](RELEASE_NOTES.md) | Scope, qualification and limitations |

The BuildKit is a separate build toolset, distinct from the installation files. It is not planned for public distribution with this RC1.

## License, history and acknowledgments

PADIT is an independent project, unaffiliated with Tranquil IT and distinct from the WAPT product currently marketed by the company. It is distributed under the GNU General Public License, version 3 or later. See [COPYING.txt](COPYING.txt). Third-party components remain subject to their respective licenses.

Special thanks go to the Tranquil IT teams for their work on WAPT Community, without which this project would not have been possible, and for the quality of their historical documentation.

Original resources:

- [WAPT repository](https://github.com/tranquilit/WAPT)
- [WAPT website](https://www.wapt.fr/)
- [Historical WAPT 1.8 documentation](https://www.wapt.fr/fr/archives/doc-1.8/)

The PADIT guides draw in particular on knowledge documented by Tranquil IT. Attribution and licensing terms for any adaptations are specified in the relevant documents.
