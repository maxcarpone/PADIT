[Français](CHANGELOG.fr.md) | **English**

# Changelog — PADIT Community 1.8.3 RC1

This document presents the changes since WAPT Community 1.8.2.7393 (`75a5de09`). It describes RC1 features and fixes, distinguishing historical or experimental work that is not part of the deliverables.

- RC1 reference binaries **1.8.3.7812** (`release/1.8.3`, `407c3682`).
- Previous milestone `1.8.3.7808` (`790f3933`). Fix `fd1c3b2b` initializes backup directories and preserves host packages during migration.
- Scope: Debian 12 amd64 server and Windows x86 agent/console (including tested x64 systems).
- History: [416 identified commits](https://github.com/maxcarpone/PADIT/compare/75a5de09...fd1c3b2b), also including intermediate work, merges and documentation.

Reference links point to fixed commits. Earlier milestones do not constitute qualification of the final version.

## Changes since 7808

- `c87522a1` preserves PythonWin with conditional VC9 x86 handling. Authenticode signing is optional where the workflow permits it. WAPT package signing remains separate.
- The same commit integrates the Windows port of dmidecode adapted by PADIT from [GLPI](https://github.com/glpi-project/dmidecode), mingw32 3.7 base, revision `547034108c8f7bd3935b860d8939282c04735a5a`.
- Since `777de952`, the native Pascal TLS handler uses OpenSSL 3.5.9. It replaces the legacy Indy TLS transport that depended on OpenSSL 1.0.2. Indy still handles HTTP. This resolves the HTTPS verification issue observed in 7808.
- Fix `407c3682` normalizes the embedded HTTPS certificate path under `{app}\ssl\server` when checking the agent inventory. The expected Inno code digest remains unchanged.

## Main changes

- Modernization of the server for Debian 12 and of the Windows runtime, with OpenSSL 3.5.9 and temporary retention of Python 2.7.18.
- Migration of the console to Lazarus 4.8 / FPC 3.2.2 and numerous usability fixes.
- Generation of transition packages from the Tools menu, migration at the next natural startup, and tracking through the Transition column and Not migrated / Migrated / Native filter.
- Backup and restore of the legacy server from Debian 10 to Debian 12, including host packages and assignments.
- Fixes to Socket.IO reconnection and PostgreSQL connection handling.
- Modernized build scripts, signing of deliverables and dependency remediation.

## Windows console, grids and interfaces

### Community console

Community build without Enterprise units, restoration of the WAPT-compatible SOGrid fork and expanded loading of read-only datasets. Corrected Lazarus dependencies.

References: [3882380d](https://github.com/maxcarpone/PADIT/commit/3882380d) [0ea123e0](https://github.com/maxcarpone/PADIT/commit/0ea123e0) [06f71f28](https://github.com/maxcarpone/PADIT/commit/06f71f28) [895cb759](https://github.com/maxcarpone/PADIT/commit/895cb759) ; History §4–5 and 17 ; SOGrid `e2fa563`/`540d181`.

### Community preferences

Hide Enterprise preferences according to edition and set default values for the WUA column. Persisted preferences are distinguished from the initial display.

References: [a0ce8f4f](https://github.com/maxcarpone/PADIT/commit/a0ce8f4f) [285509ee](https://github.com/maxcarpone/PADIT/commit/285509ee) ; checkpoint W33/RC2.

### SOGrid / compatibility

FPC 3.2.2 interface accessors and on-demand creation of Win32 menu handles to fix context menu exceptions. Restored translation of column captions.

References: [df53a3ae](https://github.com/maxcarpone/PADIT/commit/df53a3ae) [c28936d4](https://github.com/maxcarpone/PADIT/commit/c28936d4) [d58cb63f](https://github.com/maxcarpone/PADIT/commit/d58cb63f) ; SOGrid `04490d7`, `64cb5e3`, `e65c40f`.

### Host grid

Restored selection and focus after refresh. At initialization, the default display includes MAC Address. Loading saved preferences is retained. No change to MAC collection.

References: [e79b928e](https://github.com/maxcarpone/PADIT/commit/e79b928e) [790f3933](https://github.com/maxcarpone/PADIT/commit/790f3933) ; W109-333.

### Transition column

Integration into the layout, targeted migration of old layouts, Not migrated / Migrated / Native filter buttons independent of reachability, and column resizing through the native SOGrid handle. Widths remain managed by the grid's usual persistence mechanism.

References: [96e14617](https://github.com/maxcarpone/PADIT/commit/96e14617) [d406a388](https://github.com/maxcarpone/PADIT/commit/d406a388) [2d0c3eb7](https://github.com/maxcarpone/PADIT/commit/2d0c3eb7) [790f3933](https://github.com/maxcarpone/PADIT/commit/790f3933) ; W109-157, W109-333.

### Editable grids

Restored the Paste menu and Ctrl+V for callback-based grids, including dependencies and conflicts in the group editor. Ctrl+Delete invokes specific removal actions. Generic row deletion remains excluded.

References: [2eb476de](https://github.com/maxcarpone/PADIT/commit/2eb476de) ; SOGrid `2ac5f19` ; W109-88B14, test host PASS.

### SOGrid CSV export

Quoted headers and values, doubled internal quotation marks, support for missing/null/empty values. Tabs and UTF-8 are retained.

References: [018ac74b](https://github.com/maxcarpone/PADIT/commit/018ac74b) ; SOGrid `aa58bda` ; W109-88C, test host and ONLYOFFICE.

### SOGrid literal input

The string builder preserves quotation marks, backslashes and Unicode without JSON reinterpretation during input. Saving and reopening qualified on a test host.

References: [83b29296](https://github.com/maxcarpone/PADIT/commit/83b29296) ; SOGrid `c65abdf` ; W109-88D.

### Advanced mode

Decoupled toggle requests from control updates. Checkbox synchronization without reentrancy, persistent global state and review of editor behavior. Corrected Pascal declaration and compiled the actual project following the 7804 failure.

References: [92aef579](https://github.com/maxcarpone/PADIT/commit/92aef579) [69ecb87d](https://github.com/maxcarpone/PADIT/commit/69ecb87d) ; W109-307D, W109-313A.

### Generation from Tools

“Tools → Generate a transition package…” command to prepare a signed package for import into the legacy repository through the WAPT Community 1.8.2 console; icon and progress, passing named arguments between Pascal/Python, cancellation handling, local output and actionable Python messages in the dialogue.

References: [2d0c3eb7](https://github.com/maxcarpone/PADIT/commit/2d0c3eb7) [ebedc9af](https://github.com/maxcarpone/PADIT/commit/ebedc9af) [946e0d01](https://github.com/maxcarpone/PADIT/commit/946e0d01) [8cd2299c](https://github.com/maxcarpone/PADIT/commit/8cd2299c) [92aef579](https://github.com/maxcarpone/PADIT/commit/92aef579) ; checkpoint W109-163C/169A/175C.

### Translations and usability

Updated authentication labels, preferences, titles and dialogues, download links, About, icons and Self Service logo. On the server, removed the untranslated Polish catalogue and updated French. Windows catalogues are handled separately.

References: [5aeeb8b5](https://github.com/maxcarpone/PADIT/commit/5aeeb8b5) [40899442](https://github.com/maxcarpone/PADIT/commit/40899442) [654ac501](https://github.com/maxcarpone/PADIT/commit/654ac501) [401ff5f3](https://github.com/maxcarpone/PADIT/commit/401ff5f3) [c9082f81](https://github.com/maxcarpone/PADIT/commit/c9082f81) ; W109-163C.

### Self Service and waptexit

Adapted language switching to the new Lazarus libraries, adjusted dimensions, logos and About, and updated the French translation of waptexit.

References: [4dc0207d](https://github.com/maxcarpone/PADIT/commit/4dc0207d) [401ff5f3](https://github.com/maxcarpone/PADIT/commit/401ff5f3) [dd8a99fb](https://github.com/maxcarpone/PADIT/commit/dd8a99fb) [74bfc5ef](https://github.com/maxcarpone/PADIT/commit/74bfc5ef).

### Windows and portability

Detection of Windows 10/11 edition, commercial version and build in keyfinder. Unicode Windows API for executable versions and Unicode labels for network interface status. Replaced the obsolete SQLiteLibraryName API.

References: [d8a40179](https://github.com/maxcarpone/PADIT/commit/d8a40179) [5dae2abc](https://github.com/maxcarpone/PADIT/commit/5dae2abc) [7dc08e80](https://github.com/maxcarpone/PADIT/commit/7dc08e80) [11554bb2](https://github.com/maxcarpone/PADIT/commit/11554bb2).


## Windows agent, communications and installation

### Windows Socket.IO

Restored native wait, heartbeat, close and reconnection behavior in socketIO-client-2. Token renewed on opening, namespace acceptance checked, acknowledgements rejected after session changes, filtered output, a single worker pool and signed command verification retained.

References: [4b703bc3](https://github.com/maxcarpone/PADIT/commit/4b703bc3) [790f3933](https://github.com/maxcarpone/PADIT/commit/790f3933) ; W109-334A/B ; tests/test_socketio_reconnect.py.

### Logging and service

Selected Socket.IO steps are logged without payloads, sensitive URLs or tokens. The W109-334C observation about loglevel=info is a separate check. Task, HTTP inventory and WebSocket presence paths are distinguished.

References: [790f3933](https://github.com/maxcarpone/PADIT/commit/790f3933) ; W109-334C ; waptservice/service.py and waptservice/waptservice_socketio.py.

### Community installer

Migrated Inno Setup to 7.1.1 with an x64 compiler for Windows x86 deliverables, reduced bundled tools, corrected messages and retained AppId/installation history. The standard installer replaces processes and files using Inno mechanisms.

References: [15042999](https://github.com/maxcarpone/PADIT/commit/15042999) [d2cbbff3](https://github.com/maxcarpone/PADIT/commit/d2cbbff3) [96e14617](https://github.com/maxcarpone/PADIT/commit/96e14617) [70ad7903](https://github.com/maxcarpone/PADIT/commit/70ad7903) ; waptsetup/wapt.iss.

### Startup shortcuts

Inno creates PADIT shortcuts and specifically removes the two old WAPT tray and session-setup shortcuts when installing over WAPT. The rule also applies to the standard installation workflow.

References: [1b39904e](https://github.com/maxcarpone/PADIT/commit/1b39904e) [9ca15cec](https://github.com/maxcarpone/PADIT/commit/9ca15cec) ; W109-303B ; waptsetup/wapt.iss.

### VC9 x86

Setup 7812 checks whether the Microsoft Visual C++ 2008 x86 runtime (VC9) is needed. The redistributable is not bundled. If the prerequisite is missing, allow network access to Microsoft for the direct download of KB2538243. Setup verifies its SHA256 before installing it silently. Targeted removal of the three old private CRT DLLs and their manifest during upgrades. Inno distinguishes a prerequisite reboot from a successful installation that requires a reboot.

References: [92aef579](https://github.com/maxcarpone/PADIT/commit/92aef579) ; W109-309B, W109-310B ; W109-310B-QUALIFICATION.md. Update [c87522a1](https://github.com/maxcarpone/PADIT/commit/c87522a1).

### Native Windows OpenSSL

CPython 2.7.18 x86 retained. Private OpenSSL 3.5.9, rebuilt SSL/hashlib and cryptography modules, matched library checks, native X.509 return values and correct DLL selection during dynamic agent generation.

References: [9e7b5787](https://github.com/maxcarpone/PADIT/commit/9e7b5787) [69b81f61](https://github.com/maxcarpone/PADIT/commit/69b81f61) [5ee16327](https://github.com/maxcarpone/PADIT/commit/5ee16327) [837b772c](https://github.com/maxcarpone/PADIT/commit/837b772c) ; H66–H71.

### Application Python

Export from the product commit of scripts and resources that overlay the reused runtime. Removal of inherited application bytecode. In particular, prevents confirm-padit-upgrade from disappearing and old common.py/wapt-get.py files from being shipped.

References: [0eb3d1e0](https://github.com/maxcarpone/PADIT/commit/0eb3d1e0) [9ca15cec](https://github.com/maxcarpone/PADIT/commit/9ca15cec) ; W109-303A ; tools/03-build-windows-product.ps1.

### Local confirmation

FileVersion read from wapt-get.exe using native Windows helpers, handling of an empty local JSON response, and confirmation output/return code recorded in the log.

References: [9ca15cec](https://github.com/maxcarpone/PADIT/commit/9ca15cec) ; W109-303A ; wapt-get.py and wapttransition/transitionstate.pas.

### Local agent web interface

Rebranding of status and self-service pages, translated messages, retention of WAPT technical paths and compatibility with historical tools.

References: [7904515b](https://github.com/maxcarpone/PADIT/commit/7904515b) [7fe66e4a](https://github.com/maxcarpone/PADIT/commit/7fe66e4a) [502419d0](https://github.com/maxcarpone/PADIT/commit/502419d0) ; waptservice/templates.


## Transition between servers and agent publication

### Transition generator

Builds and signs a WAPT package from target repository inputs. Local disk preparation, validation, cooperative cancellation and final file export; compatibility with packages processed by WAPT Community 1.8.2.7393.

References: [f8bbc128](https://github.com/maxcarpone/PADIT/commit/f8bbc128) [803e272d](https://github.com/maxcarpone/PADIT/commit/803e272d) [2d0c3eb7](https://github.com/maxcarpone/PADIT/commit/2d0c3eb7) [aecbf070](https://github.com/maxcarpone/PADIT/commit/aecbf070) [8cd2299c](https://github.com/maxcarpone/PADIT/commit/8cd2299c) ; checkpoint W109-163C, 175C, 177, 181, 217.

### Authentication and HTTPS

Native WAPT package authentication, checks on inputs/checksums and transition program, installer signature verification in the configured workflow. HTTPS checks and Unicode paths, reuse of repository certificates and approved native settings. Privileged engine commands restricted to the appropriate context.

References: [82e81335](https://github.com/maxcarpone/PADIT/commit/82e81335) [ebb8edb6](https://github.com/maxcarpone/PADIT/commit/ebb8edb6) [f23e824e](https://github.com/maxcarpone/PADIT/commit/f23e824e) [946e0d01](https://github.com/maxcarpone/PADIT/commit/946e0d01) [70a9abc8](https://github.com/maxcarpone/PADIT/commit/70a9abc8) [70ad7903](https://github.com/maxcarpone/PADIT/commit/70ad7903) ; W109-179B/189/190/196/198F/237A.

### Simplified RC1 engine

Standard silent Inno installation at the next natural startup, using a single ONSTART task under SYSTEM, an execution lock and a maximum of three attempts. Startup, waptexit and GPO no longer drive transition. The boot GUID was removed from the decision criteria. The USER32 1074 prototype, full backup and automatic rollback were removed from the workflow.

References: [70ad7903](https://github.com/maxcarpone/PADIT/commit/70ad7903) [19d25f05](https://github.com/maxcarpone/PADIT/commit/19d25f05) ; W109-291A/B and 297A.

### Local preservation

Preserves identity and identification mode, keys/certificates, effective configuration, SQLite and required data. Target server settings applied before returning to service. Retries prioritize continued registration when Inno has already succeeded.

References: [70ad7903](https://github.com/maxcarpone/PADIT/commit/70ad7903) [9ca15cec](https://github.com/maxcarpone/PADIT/commit/9ca15cec) ; W109-291B/303A ; transitionstate.pas.

### Concurrency and deferral

Detects a relevant fullwaptupgrade task or a still-running legacy process. Defers without consuming an attempt in this case. A confirmed Inno prerequisite reboot has a separate deferral and guard counter; actual failures and retry exhaustion are logged and useful data is retained.

References: [78eb7bd8](https://github.com/maxcarpone/PADIT/commit/78eb7bd8) [560bce2d](https://github.com/maxcarpone/PADIT/commit/560bce2d) [70ad7903](https://github.com/maxcarpone/PADIT/commit/70ad7903) [92aef579](https://github.com/maxcarpone/PADIT/commit/92aef579) ; W109-283B/286D/310B.

### Registration and display

Validation of actual arrival on the target server, identity-bound confirmation, provenance retained in the host document and compatible ordinary inventory. Distinguishes legacy non-migrated, migrated and native hosts in classification and the grid.

References: [2d8a0647](https://github.com/maxcarpone/PADIT/commit/2d8a0647) [c45e607c](https://github.com/maxcarpone/PADIT/commit/c45e607c) [d406a388](https://github.com/maxcarpone/PADIT/commit/d406a388) [70ad7903](https://github.com/maxcarpone/PADIT/commit/70ad7903) [9ca15cec](https://github.com/maxcarpone/PADIT/commit/9ca15cec) ; waptserver/transition.py ; checkpoint W109-149/157B.

### Inno inventory and publishable agent

The effective recipe is analyzed to produce the inventory and bind it to the agent. PADIT/WAPT Startup directives recognized. If refused, publishable generation stops with the Python reason; an inconsistent, missing or unmarked EXE/JSON pair is rejected.

References: [9ca15cec](https://github.com/maxcarpone/PADIT/commit/9ca15cec) [92aef579](https://github.com/maxcarpone/PADIT/commit/92aef579) ; W109-307C/E ; tests/test_transition_inno.py.

### Joint publication

Historical /upload_waptsetup endpoint for the EXE/JSON pair, preliminary verification, SHA256-based repository generations, atomic switch of the current link under lock, download of the pinned generation and retention of historical URLs. Retention bounded by a 24-hour window and a maximum of eight generations, with explicit refusal if full.

References: [92aef579](https://github.com/maxcarpone/PADIT/commit/92aef579) [8a26f229](https://github.com/maxcarpone/PADIT/commit/8a26f229) ; waptserver/agent_publication.py and wapt.nginxconfig.template ; W109-310B.

### Historical signing

Fix 7807 removes the additional server-side Authenticode check and its settings after the CA chain diagnostic milestone. Atomic publication, EXE/JSON consistency, WAPT signing selected in the console and engine checks retained.

References: [9eee38f9](https://github.com/maxcarpone/PADIT/commit/9eee38f9) [8a26f229](https://github.com/maxcarpone/PADIT/commit/8a26f229) ; W109-317A then W109-323A.


## Debian server, restoration and operation

### Standalone server package

Python 2 build scripts for Buster, Bullseye and Bookworm; separation of tools and runtime, fresh installation and upgrades. Binaries and packages retain WAPT interoperability. Product and database version 1.8.3.0 introduced with schema migration checks.

References: [907d4e78](https://github.com/maxcarpone/PADIT/commit/907d4e78) [5da9f66b](https://github.com/maxcarpone/PADIT/commit/5da9f66b) [2377932b](https://github.com/maxcarpone/PADIT/commit/2377932b) [39c5e06c](https://github.com/maxcarpone/PADIT/commit/39c5e06c) [503d2cf3](https://github.com/maxcarpone/PADIT/commit/503d2cf3) [19787fcd](https://github.com/maxcarpone/PADIT/commit/19787fcd) [9e3678ba](https://github.com/maxcarpone/PADIT/commit/9e3678ba) ; History §21–26.

### Controlled Buster migration (historical milestones)

Precheck, verified backup, matched metadata and packages, preservation of waptserver.ini and post-upgrade checks. Historical pilots on a Buster clone, including client 7393.

References: [88170eee](https://github.com/maxcarpone/PADIT/commit/88170eee) [48894c48](https://github.com/maxcarpone/PADIT/commit/48894c48) [cc96ac9f](https://github.com/maxcarpone/PADIT/commit/cc96ac9f) [85a5bee5](https://github.com/maxcarpone/PADIT/commit/85a5bee5) [e2b65b26](https://github.com/maxcarpone/PADIT/commit/e2b65b26) ; WAPT_BUSTER_RELEASE.md.

### PostgreSQL DR and identity

Staged backup/restore, manifest and PostgreSQL dump verification, logical restoration, target safety backup, TLS and service checks. Selective preservation of historical identity, with the target certificate, TLS key and Nginx retained according to the procedure.

References: [226b2cc1](https://github.com/maxcarpone/PADIT/commit/226b2cc1) [faf4335b](https://github.com/maxcarpone/PADIT/commit/faf4335b) [c7f98b36](https://github.com/maxcarpone/PADIT/commit/c7f98b36) [cbc158fc](https://github.com/maxcarpone/PADIT/commit/cbc158fc) [74bbf2ae](https://github.com/maxcarpone/PADIT/commit/74bbf2ae) [bb05f691](https://github.com/maxcarpone/PADIT/commit/bb05f691) [50246dd1](https://github.com/maxcarpone/PADIT/commit/50246dd1) [2a0a424f](https://github.com/maxcarpone/PADIT/commit/2a0a424f) ; WAPT_DR_DEBIAN10.md.

### Repository and transport DR

Debian 10/11/12 backups, SSH/SCP --fetch retrieval, --work-dir directory, private paths and space/checksum checks. Repository preparation before PostgreSQL, atomic swap on ext4, old copy retained. Exclusion of the historical generated agent, preservation of target PADIT artifacts.

References: [38f6e315](https://github.com/maxcarpone/PADIT/commit/38f6e315) [7728bda8](https://github.com/maxcarpone/PADIT/commit/7728bda8) [fd8362e4](https://github.com/maxcarpone/PADIT/commit/fd8362e4) [060f360d](https://github.com/maxcarpone/PADIT/commit/060f360d) [96f590ed](https://github.com/maxcarpone/PADIT/commit/96f590ed) ; W109-116/121R/122.

### DR v7808 scripts

Creates the backup directory with restrictive permissions before df, handles explicit errors and makes wapt-host coverage mandatory for new backups. Includes files, signatures, any index, permissions and validation. `backup-no-repository` excludes the main repository and retains host packages. The `--check` and `--restore` modes reject archives without the host repository.

References: [fd1c3b2b](https://github.com/maxcarpone/PADIT/commit/fd1c3b2b) ; W109-338/338B ; tools/waptserver-backup.sh and tools/waptserver-restore.sh.

### Community repositories

Selected scope: wapt and wapt-host. In the historical database studied, groups are represented by packages already restored, and the wapt-group repository was empty. waptwua, waptdev and wapt-diff-repos are out of scope.

References: W109-338B ; WAPT_DR_DEBIAN10.md at [fd1c3b2b](https://github.com/maxcarpone/PADIT/commit/fd1c3b2b).

### PostgreSQL robustness

Correct connection release, Unicode exception diagnostics, removal of NUL characters in inventories and correction of RIGHT OUTER JOIN for Peewee. Preservation of /var/www ownership.

References: [c92ce270](https://github.com/maxcarpone/PADIT/commit/c92ce270) [7538c6a9](https://github.com/maxcarpone/PADIT/commit/7538c6a9) [bce41f7f](https://github.com/maxcarpone/PADIT/commit/bce41f7f) ; tests/test_waptserver_db_cleanup.py and tests/test_waptserver_inventory_nuls.py.

### Server portal

Home page, badge and download link, language button with HTTPS-compatible relative redirect, public root metadata and preservation of trust during DR. Optimized PE reading to reduce home page cost.

References: [17868311](https://github.com/maxcarpone/PADIT/commit/17868311) [fe42ac48](https://github.com/maxcarpone/PADIT/commit/fe42ac48) [ff5d62d8](https://github.com/maxcarpone/PADIT/commit/ff5d62d8) [d80d1c12](https://github.com/maxcarpone/PADIT/commit/d80d1c12) [05c60ccc](https://github.com/maxcarpone/PADIT/commit/05c60ccc) [3440d485](https://github.com/maxcarpone/PADIT/commit/3440d485) [0e30c59e](https://github.com/maxcarpone/PADIT/commit/0e30c59e) [a4b869ad](https://github.com/maxcarpone/PADIT/commit/a4b869ad) [666af59e](https://github.com/maxcarpone/PADIT/commit/666af59e) [953660ab](https://github.com/maxcarpone/PADIT/commit/953660ab) [50800ba5](https://github.com/maxcarpone/PADIT/commit/50800ba5).

### Server stacks and dependencies

Python 2-compatible M01–M10 updates (Flask-Babel, Click, WTForms, pefile, Huey, LDAP, MarkupSafe, Peewee, among others), consolidated tests, hardening and portable private OpenSSL 3.5.9 installed in the Bookworm runtime.

References: [14da06e8](https://github.com/maxcarpone/PADIT/commit/14da06e8) [de33ed9f](https://github.com/maxcarpone/PADIT/commit/de33ed9f) [adf886e6](https://github.com/maxcarpone/PADIT/commit/adf886e6) [56ce18b2](https://github.com/maxcarpone/PADIT/commit/56ce18b2) [5d7708fb](https://github.com/maxcarpone/PADIT/commit/5d7708fb) [f259d703](https://github.com/maxcarpone/PADIT/commit/f259d703) [97016d17](https://github.com/maxcarpone/PADIT/commit/97016d17) [23ed37e5](https://github.com/maxcarpone/PADIT/commit/23ed37e5) [eca7dc02](https://github.com/maxcarpone/PADIT/commit/eca7dc02) [5d1a7250](https://github.com/maxcarpone/PADIT/commit/5d1a7250) [227805c6](https://github.com/maxcarpone/PADIT/commit/227805c6) [c2278fa5](https://github.com/maxcarpone/PADIT/commit/c2278fa5).

### Pilot Unix agent (outside RC1)

Standalone build script, isolated Python 2 validation and backports, pilot Debian package, portable native libraries and H73 package with private OpenSSL 3.5.9. Validation scope distinct from the server product and Windows agent.

References: [27d530cc](https://github.com/maxcarpone/PADIT/commit/27d530cc) [7b652210](https://github.com/maxcarpone/PADIT/commit/7b652210) [2080c518](https://github.com/maxcarpone/PADIT/commit/2080c518) [f9d3c4f1](https://github.com/maxcarpone/PADIT/commit/f9d3c4f1) [42b3bdc5](https://github.com/maxcarpone/PADIT/commit/42b3bdc5) [337863c6](https://github.com/maxcarpone/PADIT/commit/337863c6) ; checkpoint H73/H74.


## Rebranding, building and signing

### Product identity

WAPT modernized under the PADIT brand: visual assets, status bar and tray, Inno wizard, PE metadata and Lazarus resources, titles and public Debian names. WAPT technical paths retained where they ensure compatibility.

References: [7ba59c35](https://github.com/maxcarpone/PADIT/commit/7ba59c35) [fc09cd62](https://github.com/maxcarpone/PADIT/commit/fc09cd62) [f60f90d7](https://github.com/maxcarpone/PADIT/commit/f60f90d7) [8f7d2ece](https://github.com/maxcarpone/PADIT/commit/8f7d2ece) [4b6461c3](https://github.com/maxcarpone/PADIT/commit/4b6461c3) [7e8921dc](https://github.com/maxcarpone/PADIT/commit/7e8921dc) [654a3a30](https://github.com/maxcarpone/PADIT/commit/654a3a30) [6876dddf](https://github.com/maxcarpone/PADIT/commit/6876dddf) [7904515b](https://github.com/maxcarpone/PADIT/commit/7904515b) [3d63a2b0](https://github.com/maxcarpone/PADIT/commit/3d63a2b0) [c9355052](https://github.com/maxcarpone/PADIT/commit/c9355052) [9e3678ba](https://github.com/maxcarpone/PADIT/commit/9e3678ba).

### Resource formatting and compatibility

Icons adapted to historical Lazarus and then renewed, setup details, logo, footer margin, translation and updated GitHub links. Updated license preamble and README.

References: [05965bb2](https://github.com/maxcarpone/PADIT/commit/05965bb2) [4abe0725](https://github.com/maxcarpone/PADIT/commit/4abe0725) [f21c6223](https://github.com/maxcarpone/PADIT/commit/f21c6223) [93fe7fc0](https://github.com/maxcarpone/PADIT/commit/93fe7fc0) [e49878a3](https://github.com/maxcarpone/PADIT/commit/e49878a3) [33123c07](https://github.com/maxcarpone/PADIT/commit/33123c07).

### Community independence

Removed implicit upstream template repositories and service dependencies, Community forks and pinned revisions. Lazarus packages added in an isolated profile, and only the required Community submodules loaded by the product build script.

References: [9cc639f8](https://github.com/maxcarpone/PADIT/commit/9cc639f8) [2ee19e47](https://github.com/maxcarpone/PADIT/commit/2ee19e47) [a5e88dfd](https://github.com/maxcarpone/PADIT/commit/a5e88dfd) [1a3d18af](https://github.com/maxcarpone/PADIT/commit/1a3d18af) [f7c2e592](https://github.com/maxcarpone/PADIT/commit/f7c2e592) [e3a7f881](https://github.com/maxcarpone/PADIT/commit/e3a7f881) ; History §45.

### Windows tools

Lazarus 4.8/FPC 3.2.2 Win32, Git 2.56.1, MSVC 2022 x86, controlled SDK and SignTool, portable Perl/NASM. Tool configuration, real-time diagnostics, project directory, build resumption and detached HEAD handled.

References: [3e2cdef0](https://github.com/maxcarpone/PADIT/commit/3e2cdef0) [85335c2d](https://github.com/maxcarpone/PADIT/commit/85335c2d) [04f054a2](https://github.com/maxcarpone/PADIT/commit/04f054a2) [9ad9cba8](https://github.com/maxcarpone/PADIT/commit/9ad9cba8) [665f1213](https://github.com/maxcarpone/PADIT/commit/665f1213) [b5764e15](https://github.com/maxcarpone/PADIT/commit/b5764e15) [3fd17044](https://github.com/maxcarpone/PADIT/commit/3fd17044) [30cc4997](https://github.com/maxcarpone/PADIT/commit/30cc4997) [0dd1b060](https://github.com/maxcarpone/PADIT/commit/0dd1b060).

### Reproducible toolchain

Three independent build scripts 01/02/03 and separation of kit, tools, runtime and product. Locked build sources and native compilation in an isolated temporary workspace. Separate build Python, GitPython removed from the distributed runtime, and controlled pip/packaging.

References: [25ded718](https://github.com/maxcarpone/PADIT/commit/25ded718) [0e4ae528](https://github.com/maxcarpone/PADIT/commit/0e4ae528) [70139496](https://github.com/maxcarpone/PADIT/commit/70139496) [144d3af2](https://github.com/maxcarpone/PADIT/commit/144d3af2) [6040550e](https://github.com/maxcarpone/PADIT/commit/6040550e) [1f98af81](https://github.com/maxcarpone/PADIT/commit/1f98af81) [e33b0da7](https://github.com/maxcarpone/PADIT/commit/e33b0da7) [309edbdf](https://github.com/maxcarpone/PADIT/commit/309edbdf) [f66ebecf](https://github.com/maxcarpone/PADIT/commit/f66ebecf).

### Versions and diagnostics

Natural build number derived from the Git count, version-full/revision.txt generation, Unicode version reading, compilation logs, deliverable checks and narrow retries for certain transient Lazarus access exceptions.

References: [2377932b](https://github.com/maxcarpone/PADIT/commit/2377932b) [128d55f8](https://github.com/maxcarpone/PADIT/commit/128d55f8) [5dae2abc](https://github.com/maxcarpone/PADIT/commit/5dae2abc) [665f1213](https://github.com/maxcarpone/PADIT/commit/665f1213) ; W109-85 ; Windows build component.

### Authenticode and package signing

Optional signing of binaries and the final installer, controlled SignTool, blocking failure if an expected signature is invalid, agent timestamping. WAPT package signing and Windows Authenticode trust have distinct roles and mechanisms.

References: [23c99510](https://github.com/maxcarpone/PADIT/commit/23c99510) [89248116](https://github.com/maxcarpone/PADIT/commit/89248116) [474d6611](https://github.com/maxcarpone/PADIT/commit/474d6611) [604c5b88](https://github.com/maxcarpone/PADIT/commit/604c5b88) [9f3737b4](https://github.com/maxcarpone/PADIT/commit/9f3737b4) [a38b4fe4](https://github.com/maxcarpone/PADIT/commit/a38b4fe4) [de9f0028](https://github.com/maxcarpone/PADIT/commit/de9f0028) [4cae1128](https://github.com/maxcarpone/PADIT/commit/4cae1128) [5d15c4d6](https://github.com/maxcarpone/PADIT/commit/5d15c4d6).

### PKI and publisher trust

Separate generation and renewal of the Windows signing key, signing PFX export without the root private key, public root on the portal, trust confirmation during interactive installation, root retained by DR.

References: [d4279c96](https://github.com/maxcarpone/PADIT/commit/d4279c96) [e00472bd](https://github.com/maxcarpone/PADIT/commit/e00472bd) [93bed1a9](https://github.com/maxcarpone/PADIT/commit/93bed1a9) [2b897fe6](https://github.com/maxcarpone/PADIT/commit/2b897fe6) [b2560fd2](https://github.com/maxcarpone/PADIT/commit/b2560fd2) [159d2319](https://github.com/maxcarpone/PADIT/commit/159d2319) [297a7242](https://github.com/maxcarpone/PADIT/commit/297a7242) ; WAPT_WINDOWS_SIGNING_PKI.md.

### Wake-on-LAN and backward compatibility

waptupgrade baseline reset after rebuilding, historical signatures/assignments retained according to the workflow, Wake-on-LAN tested at application level on Bookworm. Earlier versions and physical tests remain distinguished.

References: [6591839b](https://github.com/maxcarpone/PADIT/commit/6591839b) [3682891b](https://github.com/maxcarpone/PADIT/commit/3682891b) ; History §16, 21, 24.


## Declared dependency versions

Historical comparison of the 7393 and 7808 manifests. Declared Python versions remain distinct from the patched builds described in the TSV. `—` indicates no declaration in the manifest, including where a component was previously installed implicitly. Changes in manifest classification and version are part of the traceability record.

### requirements-agent.txt

| Dependency | WAPT 7393 | PADIT 7808 |
|---|---|---|
| appdirs | 1.4.3 | 1.4.4 |
| asn1crypto | 0.24.0 | 1.5.1 |
| astroid | 1.5.3 | — |
| beautifulsoup4 | 4.8.0 | 4.9.3 |
| certifi | 2021.5.30 | 2021.10.8 |
| cffi | 1.11.5 | 1.15.1 |
| click | 6.7 | 7.1.2 |
| colorama | 0.3.9 | 0.4.6 |
| configparser | 3.5.0 | 4.0.2 |
| cryptography | 2.5.0 | 3.3.2 |
| eventlet | 0.25.1 | 0.33.3 |
| flask | 1.1.1 | 1.1.4 |
| flask-login | 0.4.1 | 0.5.0 |
| future | 0.17.1 | 1.0.0 |
| gitdb | 0.6.4 | — |
| gitdb2 | 2.0.6 | — |
| gitpython | 2.1.14 | — |
| idna | 2.8; python_version <= '3.4' / 3.2; python_version > '3.5' | 2.10 |
| ipaddress | 1.0.22 | 1.0.23 |
| jinja2 | 2.10.1 | 2.11.3 |
| ldap3 | 2.7 | 2.9.1 |
| packaging | 16.8 | 20.9 |
| psutil | 3.4.2 | 6.1.1 |
| pyasn1 | — | 0.5.1 |
| pyasn1-modules | — | 0.3.0 |
| pylint | 1.7.4 | — |
| pyparsing | 2.2.0 | 2.4.7 |
| python-engineio | 3.10.0 | 3.11.2 |
| python-socketio | 4.3.1 | 4.4.0 |
| pytz | 2017.2 | 2025.2 |
| requests | 2.26.0 | 2.27.1 |
| rpyc | 4.0.2 | 4.1.5 |
| six | 1.11.0 | 1.16.0 |
| urllib3 | 1.26.7 | 1.26.20 |
| waitress | 1.4.3 | 1.4.4 |
| websocket-client | 0.56.0 | 0.59.0 |
| werkzeug | 0.16 | 1.0.1 |
| wrapt | 1.11.2  | 1.11.2 |
| wtforms | 2.1 | 2.3.3 |

### requirements-agent-windows.txt

| Dependency | WAPT 7393 | PADIT 7808 |
|---|---|---|
| dnspython | — | 1.16.0 |
| kerberos-sspi | 0.2  | 0.2 |
| monotonic | — | 1.6 |
| plumbum | — | 1.7.2 |
| pyad | 0.5.20 | 0.6.0 |
| pywin32 | — | 228 |
| ujson | 1.35 | 2.0.3 |
| winkerberos | 0.7.0  | 0.9.1 |
| winshell | 0.6  | 0.6 |
| wmi | 1.4.9 | 1.5.1 |

### requirements-server.txt

| Dependency | WAPT 7393 | PADIT 7808 |
|---|---|---|
| cffi | 1.11.5 | 1.15.1 |
| click | 6.7 | 7.1.2 |
| cryptography | 2.5.0 | 3.3.2 |
| eventlet | 0.25.1 | 0.33.3 |
| flask | 1.1.1 | 1.1.4 |
| flask-babel | 0.11.2 | 1.0.0 |
| flask-login | 0.4.1 | 0.5.0 |
| future | 0.16.0 | 1.0.0 |
| huey | 1.10.2 | 1.10.5 |
| iniparse | 0.4 | 0.5 |
| jinja2 | 2.10.1 | 2.11.3 |
| ldap3 | 2.7 | 2.9.1 |
| lxml | 4.1.1 | 5.0.2 |
| markupsafe | 1.0 | 1.1.1 |
| netifaces | 0.10.6 | 0.11.0 |
| passlib | 1.7.1 | 1.7.4 |
| peewee | 3.11.2 | 3.14.10 |
| pefile | 2016.3.28 | 2019.4.18 |
| psutil | 3.4.2 | 6.1.1 |
| pyparsing | 2.2.0 | 2.4.7 |
| python-engineio | 3.10.0 | 3.11.2 |
| python-socketio | 4.3.1 | 4.4.0 |
| pytz | 2017.2 | 2026.5 |
| requests | 2.26.0 | 2.27.1 |
| six | 1.11.0 | 1.17.0 |
| urllib3 | 1.26.7 | 1.26.20 |
| wakeonlan | 0.2.2 | 1.1.6 |
| werkzeug | 0.16 | 1.0.1 |
| wtforms | 2.1 | 2.3.3 |

## Security

The upgrades above represent only part of the work: several libraries retain their Python 2.7-compatible version number while incorporating backports. The Dependabot export provided on December 14, 2026 contains 195 alerts, of which 60 are `fixed` and 135 are `dismissed`, with no open alerts. Administrative closure does not mean that every vulnerability has been fixed. Details of remediation, scope and residual risks are covered in [SECURITY_FIXES.md](SECURITY_FIXES.md).

## RC1 qualification and limitations

With the server still on 7808, migration from WAPT Community 1.8.2.7393 to PADIT agent 7812 succeeded in one reboot without user logon. The host retained its identity and the console received the **Migrated** status. After an administrator resolved an identity collision, registration resumed automatically at the next startup. The subsequent Debian 12 Bookworm amd64 server upgrade from 7808 to 7812 passed (PASS), as did the post-upgrade API and service checks (PASS). Not all historical scenarios were repeated on 7812.

Remote deployment of `waptupgrade 1.8.3.7812-40` on one test host — PASS, green status confirmed in the console.

- Nominal transition from WAPT 1.8.2.7393: qualified on build 7806; the entire scenario was not repeated on 7808.
- Build 7808: standard upgrade, remote actions and reconnection after network link interruption validated on the relevant test machines; no prolonged fleet-scale qualification.
- Actual Debian 10 to Debian 12 restoration with the corrected scripts: PostgreSQL database, main repository, host repository and dependency display validated. The second restoration was performed on an already restored target; fleet DNS cutover was not performed.
- The project targets Windows 10 and 11 with x86 binaries. Testing did not cover every edition and version. Earlier Windows versions are outside RC1 qualification.
- Transition: no forced reboot, full backup or automatic rollback. Non-nominal scenarios are not all qualified.
- Pilot Unix agent, native Windows x64, Python 3, Debian 13: outside RC1 scope.
- Outstanding work includes dynamic task tracking, double-click auto-sizing of the Transition column, Socket.IO INFO logging and HTTPS certificate usability.
- BuildKit v1.1.0: private candidate; full rebuild from the pristine archive not tested.
- Retain notices and meet applicable requirements to provide corresponding source, including the dmidecode adaptations. Technical qualification does not constitute general legal clearance.

See also the [release notes](RELEASE_NOTES.md) and the [installation](INSTALL.md), [server migration](WAPT_DR_DEBIAN10.md) and [agent transition](TRANSITION.md) guides.

## Git traceability

The detailed history of the 416 commits is available in the [fixed Git comparison](https://github.com/maxcarpone/PADIT/compare/75a5de09...fd1c3b2b). The references in each section allow the corresponding changes to be located without reproducing all 416 commit subjects here.

The [additional comparison](https://github.com/maxcarpone/PADIT/compare/fd1c3b2b...407c3682) covers subsequent changes through RC1.
