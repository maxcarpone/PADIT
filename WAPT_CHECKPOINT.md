# PADIT / WAPT — Active Technical Checkpoint

**Updated:** 2026-10-13
**Status:** authoritative active checkpoint.
**Historical evidence:** preserve the existing 9,818-line checkpoint unchanged as `WAPT_HISTORY.md`; historical sections are evidence, **not current instructions**.

## 1. Mission and non-negotiable decisions

- Modernize WAPT Community 1.8.2 as **PADIT**, preserving real migration paths from historical WAPT 1.8.2.7393 deployments (nine servers). Python 2.7.18 is a **transitional compatibility runtime**, not the target architecture; Python 3 modernization is later.
- Main development branch: `release/1.8.3`; Waptworm working repository: `/git/paditdev`; VM106 Windows working repository: `C:\git\waptdev`.
- Preserve natural Git commit-count versioning and historical validated release artifacts. The first consolidated autonomous release milestone is planned as **1.8.3.1** following the earlier 1.8.3 validation line; do not claim a new release merely because the source count advanced.
- Do not rewrite Git authorship/history; do not silently change legacy package/signing trust semantics or historical migration evidence.
- Scope security work separately: Bookworm **server**, Windows agent, Unix agent. Fixing one scope does not close findings in another.

## 2. Frozen historical milestones (do not repeat without regression evidence)

| Area | Validated baseline | Reference |
|---|---|---|
| Windows 1.8.2 | 7402 Community console/installer; migration from real 7393 client | Historical checkpoint §§11–19 |
| Debian 10 / Buster | Historical DB migration, clean install, production-clone DR and client compatibility | Historical §§21–43; `WAPT_DR_DEBIAN10.md` |
| Buster DR tooling | Backup V1.0 and Restore V1.0 validated, distinct signing/trust and service identity | `WAPT_DR_DEBIAN10.md` |
| Windows 1.8.3 | Autonomous numbered 01/02/03 build workflow, clean VM107 proof, internal signing/Root CA work | Historical §§45–47 |
| Debian 11 / Bullseye | Server/setup packaging, services, publication and branding | Historical §48 |
| Debian 12 / Bookworm | Earlier installed server/setup baseline: PostgreSQL 15, nginx/HTTPS/API, console connection, agent publication | Historical §49 |

**Boundary:** the historical Bookworm package/deployment PASS does **not** mean the *new* M01–M03 runtime has passed Debian packaging, installation, or migration testing. Keep this as a separate validation milestone.

## 3. Current server source and runtime — 2026-10-09

- Host: **Waptworm**, repository `/git/paditdev`, branch `release/1.8.3`.
- Last confirmed source HEAD: **`eca7dc02`** (M10).
- Builder: `tools/build-python2-runtime-bookworm.sh`.
- Runtime: `build/python2-runtime-server-bookworm`.
- Runtime platform: Python **2.7.18**, OpenSSL **3.0.22**, Debian 12 Bookworm.
- Consolidated M01–M07 rebuild: PASS, exit 0, 2026-10-09.
- Consolidated M08–M10 rebuild: new versions installed and verified.
- All ten permanent regression tests **M01–M10 PASS**.
- `pip check`: **No broken requirements found**.
- Final M08–M10 validation initially failed only because a manual test
  invocation omitted the repository root from `PYTHONPATH`.
  Retesting with `PYTHONPATH="$PWD"`: **10/10 PASS**.
- Build log: `/tmp/padit-bookworm-m08-m10-build.log`.
- M07 runtime backup: `build/python2-runtime-server-bookworm-pre-m08`.
- This runtime validation does **not** establish a new Debian package,
  installed-server validation or migration validation.

### Server security

- Last recorded Dependabot review (2026-10-08):
  zero OPEN findings for `requirements-server.txt`.
- Retain all validated server CVE backports and regression tests.
- Server, Windows agent and Unix agent are separate security scopes.
- Never close an agent finding merely because the server was corrected.

## 4. Server dependency modernization — M01–M10

| Lot | Dependencies | Commit | Status |
|---|---|---|---|
| M01 | six, pyparsing, iniparse | `14da06e8` | PASS |
| M02 | passlib, netifaces, Flask-Login | `de33ed9f` | PASS |
| M03 | pytz, future, wakeonlan | `de33ed9f` | PASS |
| M04 | Flask-Babel | `adf886e6` | PASS |
| M05 | click, WTForms | `56ce18b2` | PASS |
| M06 | pefile | `5d7708fb` | PASS |
| M07 | huey | `f259d703` | PASS |
| M08 | ldap3 2.7 -> 2.9.1 | `97016d17` | PASS |
| M09 | MarkupSafe 1.0 -> 1.1.1 | `23ed37e5` | PASS |
| M10 | Peewee 3.11.2 -> 3.14.10 | `eca7dc02` | PASS |

- Permanent tests:
  `utils/test-server-dependencies-m01.py` through
  `utils/test-server-dependencies-m10.py`.
- M08: LDAP DN parsing, mock bind and user/computer searches PASS.
- M09: compiled C extension, HTML escaping and Jinja2 integration PASS.
- M10: SQLite transactions, rollback, conflict handling, Huey SQLite
  execution and real `waptserver.model` import PASS.
- Real Active Directory, production PostgreSQL integration and full
  deployed-server behavior require separate validation.
- The general non-CVE Python 2 server dependency modernization pass
  is complete at runtime level.
- Preserve sensitive compatibility/CVE backports. Consider future
  upgrades individually only where concrete benefit justifies the risk.
- Future maintenance: consolidate M01–M10 calls into one test runner;
  this is a separate refactoring task, not a build blocker.

## 5. PADIT project roadmap — confirmed 2026-10-09

### Phase 1 — Finish Debian 12 server

- Debian 12 minimal server and autonomous packaging.
- Backup/Restore and historical migration compatibility.
- Server rebranding PADIT.
- Server CVE remediation.
- Python 2.7-compatible dependency modernization: M01–M10 validated.
- Complete remaining Bookworm package/install/upgrade/functional tests.
- Validate PostgreSQL 15, server services, HTTPS, console/agent access,
  repository publication and migration on the new package/runtime.
- Validate Backup/Restore interoperability on Bookworm.
- Perform the real Wake-on-LAN operational pilot.
- Review `certifi` versus WAPT-specific certificate/trust semantics.
- Do not replay frozen Debian 10 DR or previous Debian 11/12 milestones
  without evidence of a regression.

### Phase 2 — Modernize Windows and Linux clients/agents

- PADIT rebranding of console, installers, agent and related components.
- Remediate Windows-agent and Unix-agent CVEs separately.
- Upgrade compatible dependencies and preserve WAPT 1.8.2 migration.
- Modernize build tools and reproducible compilation infrastructure.
- Retain previously proven autonomous Windows Community build pipeline.
- Compile the Linux agent for the first time in this project.
- Validate binaries, services, package formats and signing/trust paths.

### Phase 3 — Product-wide acceptance tests

- Clean installation and upgrade from authentic historical deployments.
- Server / console / Windows agent / Linux agent interoperability.
- Package installation, upgrade, inventory and realtime communication.
- Backup/Restore, disaster recovery and migration continuity.
- Authenticode, WAPT package signatures, HTTPS and certificate trust.
- Validate autonomous/offline-capable distribution paths.

### Phase 4 — PADIT release

- Prepare and validate the consolidated autonomous PADIT release.
- Planned milestone: **1.8.3.1**; preserve earlier historical 1.8.3
  milestones and natural Git commit-count versioning.
- Publish reproducible binaries/packages, checksums and documentation.
- Do not claim a release before full validation.

### Phase 5 — Python 3 feasibility study

- **Only after the PADIT release.**
- Evaluate server and agent migration separately.
- Python 2.7 is intentionally retained for the current release.
- Python 3 is a longer-term project, not the next operational milestone.

## 5A. Debian 12 installed-server validation — 2026-10-09

### Packaging and upgrade

- Bookworm server and Windows-setup Debian packages built from
  `5d1a7250`, version `1.8.3.7587`.
- In-place server upgrade to 7587 completed on Waptworm.
- PostgreSQL 15, nginx, waptserver and wapttasks operational.
- Six sensitive configuration, CA and TLS files preserved (SHA256).
- DR backup tool v1.1 supports Debian 10/11/12; Bookworm backup
  creation validated. Bookworm restore remains untested.

### Homepage performance regression and correction

- Symptom on server 7587: homepage `/` HTTP 200 in 13.5116 s;
  `/lang/en`, `/login` and `/api/v1/hosts` responded in milliseconds.
- Root cause: pefile 2019.4.18 performs a full-file byte-frequency
  count via `collections.Counter(bytearray(self.__data__))` when
  `fast_load=False`. Windows executables are approximately 27 MB.
- Fix in `waptserver/utils.py`: `pefile.PE(exe, fast_load=True)`
  followed by targeted parsing of
  `IMAGE_DIRECTORY_ENTRY_RESOURCE`.
- Permanent M06 regression test updated: historical and nested
  `FileInfo`, ProductVersion fallback, fast-load requirement and
  resource-directory-only parsing.
- Source correction commit: `953660ab`.
- Python 2 syntax validation and M01-M10 suite: 10/10 PASS.
- Server package rebuilt and installed on Waptworm:
  `tis-waptserver-1.8.3.7589-953660ab-debian-12-amd64.deb`.
- Package SHA256:
  `918462de71ac20b7c7896c5889bba8427be2312af3c37dde2d4a2b359e002207`.
- Installed server homepage: HTTP 200 in 0.170041 s, approximately
  79 times faster than 7587 (98.7% reduction).
- `/lang/en`: HTTP 302, `/login` and `/api/v1/hosts`: HTTP 401
  without credentials, all responding in approximately 2 ms.
- PostgreSQL, nginx, waptserver and wapttasks active.
- Six configuration/identity files still match original SHA256.
- User confirmed markedly improved browser responsiveness.
- Initial connection refusal immediately following dpkg installation
  was a transient service startup window, not a persistent failure.

### Additional application acceptance — 2026-10-09

- Flask-Babel M04: French/English translations and language switching
  confirmed working in the installed server web interface.
- VM107 console successfully generated an agent installer using
  PADIT server 1.8.3.7589.
- VM104 Windows agent installed, registered and reported reachable.
- VM104 update detection triggered successfully from the console.
- PostgreSQL recorded both VM104 and VM107 with reachable=OK and
  listening_protocol=websockets.
- Socket.IO: VM107 initially presented an expired token after server
  upgrades/restarts; its recorded SID subsequently changed and
  connectivity recovered. No Flask-SocketIO regression demonstrated.
- Token expiry/reconnection behavior remains a separate regression
  scenario to validate; no authentication weakening applied.
- Wake-on-LAN M03: real UDP emission validated from console VM107
  through PADIT 7589 on Waptworm using tcpdump.
- Two 102-byte packets containing VM104's MAC were observed:
  destinations 255.255.255.255:9 and 192.168.223.255:9.
- VM104 did not wake because it is a stopped Proxmox VM; normal
  virtual networking does not establish physical Wake-on-LAN support.
  Physical-machine wake-up remains untested.

### Outstanding Debian 12 acceptance

- Complete authenticated console and application workflow tests.
- Validate agent communication and investigate Socket.IO warnings,
  including an expired-token warning.
- Complete restore testing in an isolated Debian 12 environment.
- Preserve separation between server validation and later Windows/
  Linux agent modernization.

## 6. Remaining server boundaries

1. New Bookworm Debian server/setup packages and real deployed validation
   remain separate from the successful runtime rebuild.
2. Backup/Restore V1.0 is historically validated on Debian 10; validate
   its behavior on the intended Bookworm target.
3. Historical Windows build/installation evidence is preserved.
4. Windows and Unix agent CVE work remains independent.
5. Authenticode trust, WAPT package-signing trust and HTTPS/client CA
   must remain explicitly separated.
6. Internal signing is transitional; SignPath Foundation remains a
   future public Authenticode signing option to investigate.
7. Keep historical database identity, package-signing continuity and
   legacy upgrade paths intact.

## 7. Working-tree safety and exact next action

Known untracked Waptworm artifacts to preserve:

    waptsetup/deb/Thouet-Software-Signing-Root-CA.cer
    waptsetup/deb/builddir/
    waptsetup/deb/waptsetup-tis.exe

- Never use `git add .` or indiscriminate cleanup.
- VM106 Windows work resumed and was validated on 2026-10-13; synchronize branches without overwriting untracked Waptworm artifacts.
- Preserve `WAPT_HISTORY.md` unchanged as historical evidence.
- The former checkpoint-only action has been completed.
- Next: fast-forward Waptworm to the published Windows security commits,
  then document current Windows work as in section 9.
- Resume client-agent CVE review separately from remaining Debian 12
  installed-server acceptance tests.

## 8. Resume protocol

Gipity: treat **this file** as the **current** PADIT project state and `WAPT_HISTORY.md` as historical evidence only. Speak French; address user as Max; keep answers concise and proceed in validated steps. Do not replay closed Buster DR, Bullseye, previous Bookworm installation or historical author-rewrite investigations without contradictory evidence. Preserve security-scope separation (server vs agents).

**SSH safety:** never paste `set -e` or `exit` into an interactive Bash shell; prefer separate scripts/subshells. Python 2 snippets should declare UTF-8 (or remain ASCII). Long builds use detached execution with persistent log and exit code. Do not claim build success without an actual zero return code and terminal PASS markers.

---

## 9. Windows agent security and modernization — 2026-10-13

### 9.1 Windows source and validation milestone

- Working host VM106: `C:\git\waptdev`, branch `release/1.8.3`.
- Latest published Windows commit: `fc83e60a5`,
  `Backport pywin32 CVE-2021-32559 into Windows runtime`.
- The preceding Windows security commit is `d0052413c`,
  `Integrate patched pyasn1 Windows wheel and upgrade ldap3 to 2.9.1`.
- Waptworm was observed at `b403275d` before a successful fetch;
  `origin/release/1.8.3` was at `fc83e60a`, two commits ahead.
  Perform a fast-forward-only merge before editing and committing this
  checkpoint in the Waptworm repository.
- Existing untracked `waptsetup/deb/` artifacts listed in section 7
  must remain untouched.
- The previous Windows dependency modernization commits from October 12–13
  are already in branch history; do not replay them solely to update records.

### 9.2 W05-A — pyasn1 Windows security: completed

- Windows `pyasn1 0.5.1` uses Python-2.7-compatible security backports,
  pinned SHA256 validation and a controlled wheel build in
  `tools/02-build-windows-runtime.ps1`.
- Python 2.7 native-runtime checks and security regressions passed.
- Commit `d0052413c` was pushed to `release/1.8.3`.
- Dependabot alerts #176, #177, #178 and #179 were dismissed with
  backport justification. Real AD/Kerberos integration remains a
  separate operational test; do not overstate its coverage.

### 9.3 W05-B — pywin32 CVE-2021-32559: completed

- Retain `pywin32==228` for Windows Python 2.7 x86 compatibility.
- Two upstream security patches and a distinct targeted-build patch are
  tracked under `utils/patch-pywin32-228/`.
- Official unmodified source archive at
  `C:\padit-build-kit\python\sources\pywin32-b228-source.zip`:
  SHA256 `792247C46F0F51D8EBF37374493FB285E9F2BBD4C5044855BA0379491725C1A0`.
- Verified patches apply cleanly to upstream b228, commit `40a8f25a`.
- Native target build compiles `pywintypes27.dll` and `win32security.pyd`
  with VC9 x86, `--skip-verstamp`, and no auxiliary `axdebug` build.
- All construction logic remains in **`tools/02-build-windows-runtime.ps1`**;
  do not create a separately numbered tool merely for this fix.
- The corrected `pywintypes27.dll` is installed both in the runtime root
  and `Lib/site-packages/pywin32_system32`; `win32security.pyd` is replaced.
- Complete autonomous Windows runtime build on VM106: PASS, exit code 0;
  runtime `C:\padit-runtime-w05b6-validation-3`.
- All seven ACL overflow regression cases PASS; native DLL loaded from the
  expected runtime, and both installed DLL copies have identical SHA256.
- Runtime acceptance test: `PADIT 1.8.3` autonomous runtime PASS
  (terminal messages were subsequently rebranded from WAPT to PADIT).
- Commit `fc83e60a5` published; GitHub Dependabot alert #174
  `CVE-2021-32559` dismissed with reason `fix_started` and explanatory
  backport comment. This is *not* an upstream version upgrade.
- Native build process repeatability is established by a clean-source
  build and functional tests; bit-for-bit binary reproducibility is not
  established.

### 9.4 W05-C — dnspython CVE-2023-29483: explicitly deferred

- Dependabot #175 remains **OPEN**, severity medium, declared in
  `requirements-agent-windows.txt`, `dnspython==1.16.0`.
- Dependabot fixed version: `2.6.1`; not directly usable on Python 2.7.
- `eventlet==0.33.3` declares `dnspython>=1.15.0`.
- PADIT server uses Eventlet; `waptservice` uses the distinct
  `socketIO-client-2` library. `setuphelpers_unix.py` imports
  `dns.resolver`. An absence of direct Windows imports does not prove
  that removal is safe.
- **Decision:** do not delete or change either dependency, do not dismiss
  #175, and do not backport the fix yet. Revisit after broader CVE work,
  with Windows **and Unix** agent/runtime compatibility tests and
  security assessment of Eventlet/DNS interaction.

### 9.5 Live security inventory and next work

- Last observed OPEN Dependabot findings by manifest:
  `requirements-agent.txt`: 53;
  `requirements-agent-unix.txt`: 9;
  `requirements-agent-windows.txt`: 1 (deferred #175).
- Counts are a time-limited snapshot; refresh with live GitHub API.
- Windows security backports do not automatically remediate Unix agent
  findings, even where both manifests install related packages.
- Continue common-agent CVE triage and independent Unix-agent validation;
  do not reopen closed server M01–M10 modernization or Windows W05-A/B
  without new regression evidence.
- Remaining Debian 12 installed-server acceptance, isolated Bookworm
  restore, and physical Wake-on-LAN remain separately tracked in §5A.

---

## Appendix A — Server dependency modernization M01–M10

### Purpose and execution order

M01–M10 are historical modernization batches, **not ten build stages**.
They were developed incrementally to preserve Python 2.7 compatibility,
isolate regressions and validate changes before consolidated rebuilds.

The operational sequence is:

1. Build the Python 2.7 server runtime and install pinned requirements.
2. Apply the existing security backports and run their regression tests.
3. Run the PADIT server functional/cryptographic tests.
4. Remove the temporary WAPT server test configuration.
5. Execute `tools/test-server-dependencies.sh` (M01 through M10).
6. Generate the runtime inventory and complete builder checks.
7. Separately build Debian packages and validate the installed server.

**M01–M10 are regression tests, not separate dependency installations.**
The pinned versions remain in `requirements-server.txt`.

### Modernization batches and rationale

| Lot | Dependencies / selected versions | Reason and compatibility notes |
|---|---|---|
| M01 | six 1.17.0; pyparsing 2.4.7; iniparse 0.5 | Update general Python utilities without breaking Python 2.7 imports. |
| M02 | passlib 1.7.4; netifaces 0.11.0; Flask-Login 0.5.0 | Authentication and network utility compatibility. |
| M03 | pytz 2026.5; future 1.0.0; wakeonlan 1.1.6 | Refresh timezone/compatibility libraries; adapt WOL API to `send_magic_packet`. Real UDP emission validated on Bookworm (2026-10-09): console VM107 -> PADIT server -> two 102-byte magic packets for VM104 (Proxmox), captured with tcpdump on port 9. Physical-device wake-up remains untested. |
| M04 | Flask-Babel 1.0.0 | Resolve `ImmutableDict` incompatibility with Werkzeug 1.0.1; verify French translations and locale selection. |
| M05 | click 7.1.2; WTForms 2.3.3 | Preserve Flask CLI and form validation behavior. |
| M06 | pefile 2019.4.18 | Preserve legacy/nested `FileInfo` and optimize version extraction using fast load plus targeted PE resource parsing. |
| M07 | huey 1.10.5 | Preserve legacy task names, SQLite execution and persisted tasks. Huey 1.11.0 was deferred due to task identifier/decorator changes. |
| M08 | ldap3 2.9.1 | Preserve DN parsing, escaped characters and simulated LDAP bind/search behavior. |
| M09 | MarkupSafe 1.1.1 | Validate compiled C extension, escaping and patched Jinja2 2.11.3 integration. |
| M10 | Peewee 3.14.10 | Validate transactions, rollback, `ON CONFLICT IGNORE`, Huey SQLite and real PADIT model import. |

### Regression-test implementation

- The builder calls `tools/test-server-dependencies.sh` exactly once.
- The runner executes `utils/test-server-dependencies-m01.py` through
  `utils/test-server-dependencies-m10.py` in ascending order.
- Each test runs as a separate Python 2.7 process.
- `PYTHONPATH` includes the PADIT repository root for `waptutils`,
  `waptcrypto` and `waptserver` imports.
- The runner stops immediately upon the first failure.
- An all-PASS result does not replace PostgreSQL, Active Directory,
  network, Debian package, installation or historical migration tests.

Manual execution on Waptworm:

    cd /git/paditdev
    ./tools/test-server-dependencies.sh

The builder supplies its own Python runtime explicitly:

    "${REPO_ROOT}/tools/test-server-dependencies.sh" "${PYTHON}"

### Compatibility and security decisions

- Preserve existing server CVE backports and their dedicated tests.
- `pyOpenSSL==19.0.0` retains the CVE-2026-27448 backport.
- `cryptography==3.3.2` retains the validated WAPT/OpenSSL compatibility.
- `certifi==2021.10.8` is intentionally retained following the
  trust-path audit. Requests uses its CA bundle by default; WAPT's
  certificate and CRL verification can receive an explicit `SSLCABundle`.
- Keep the legacy Flask/Socket.IO/Engine.IO compatibility stack until
  separate integration testing justifies a change.
- `itsdangerous==1.1.0` preserves `TimedJSONWebSignatureSerializer`.
- `psycopg2==2.8.6` remains the Python-2-compatible PostgreSQL driver.
- Do not confuse runtime modernization PASS with Debian installed-server
  or client/agent security validation.

### Validated milestone

M01–M07: consolidated rebuild and permanent tests PASS.

M08–M10: isolated functional tests and consolidated Bookworm runtime
validation PASS on 2026-10-09.

Full final verification: **10/10 tests PASS**, `pip check` PASS.

Source milestone: `eca7dc02` (M10); roadmap checkpoint: `32b7dc2b`.

## 10. Agent Unix Debian 12 — U01–U88 (2026-10-14)

### Objectif et isolation

- Branche : `release/1.8.3`, hote de travail : `waptworm`.
- Runtime pilote : `build/python2-runtime-agent-unix-bookworm/`.
- Python 2.7.18, OpenSSL 3.0.22, pip 20.3.4.
- Runtime serveur `build/python2-runtime-server-bookworm/` preserve.
- Windows W07 conserve son jalon de validation independant.
- Le constructeur Unix complet n'a PAS encore ete execute de zero.

### Constructeurs Unix crees

Constructeur principal :
`tools/build-python2-runtime-agent-unix-bookworm.sh`

Sous-constructeurs :
- `tools/build-agent-unix-crypto-bookworm.sh`
- `tools/build-agent-unix-ujson-bookworm.sh`
- `tools/build-agent-unix-urllib3-bookworm.sh`
- `tools/build-agent-unix-requests-bookworm.sh`
- `tools/build-agent-unix-werkzeug-bookworm.sh`
- `tools/build-agent-unix-eventlet-bookworm.sh`
- `tools/build-agent-unix-socketio-bookworm.sh`
- `tools/build-agent-unix-pyopenssl-bookworm.sh`
- `tools/build-agent-unix-jinja2-bookworm.sh`
- `tools/build-agent-unix-flask-bookworm.sh`

Tous les scripts passent `bash -n` (U88).
Les dix sous-constructeurs sont raccordes au constructeur principal.

### Validations du runtime pilote

- CPython 2.7.18 compile a partir des sources officielles avec SHA256 verifie.
- `cryptography==3.3.2`, `cffi==1.15.1` : correctifs et tests pilotes PASS.
- `ujson==2.0.3` : cinq correctifs et regressions pilotes PASS.
- `urllib3==1.26.20` : cinq correctifs, regressions et
  tests HTTPS proxy/TLS pilotes PASS.
- Requests : quatre correctifs et regressions pilotes PASS.
- Werkzeug : quatre correctifs et regressions pilotes PASS.
- Eventlet et dnspython : correctifs et regressions pilotes PASS.
- python-socketio CVE-2026-48804 : PASS (U77).
- pyOpenSSL CVE-2026-27448 : PASS (U77).
  Le traceback ValueError dans le test SNI est intentionnel.
- Jinja2 2.11.3 : CVE-2024-22195, CVE-2024-34064,
  CVE-2024-56326, CVE-2025-27516 : PASS (U82).
- Flask 1.1.4 : CVE-2023-30861, CVE-2026-27205,
  tests de compatibilite session : PASS (U87).
- `pip check` : aucune dependance cassee a l'issue de U87.
- `requirements-agent.txt` : ipaddress 1.0.22 -> 1.0.23,
  a reverifier dans la reconstruction et sur Windows.

### Limites non validees

- Reconstruction autonome complete depuis un repertoire vierge.
- Ordre d'installation, dependances natives APT et reproductibilite
  sur Bookworm vierge.
- Audit exhaustif des dependances et CVE propres a l'agent Unix.
- Integration des modules de compatibilite PADIT cryptography/x509.
- Tests de regression HTTPS proxy conserves actuellement sous `/tmp` :
  les rendre permanents dans Git sans embarquer de cles privees.
- Verification finale de l'application des correctifs sur l'ensemble
  du runtime reconstruit.
- Tests fonctionnels de l'agent Unix reel et integration produit.
- Aucun avis Dependabot Unix ne doit etre ferme sur la seule base
  de cette validation pilote.

### Reprise exacte

1. Auditer constructeur principal et sous-constructeurs :
   chemins, ordre, versions, empreintes, isolation et pre-requis.
2. Integrer les modules PADIT cryptography/x509 manquants.
3. Perenniser les tests HTTPS proxy/TLS.
4. Reconstruire le runtime agent Unix depuis zero et lancer
   regressions, `pip check` et tests fonctionnels.
5. Reprendre l'inventaire de securite Unix avant toute cloture d'alerte.

### Securite du depot

- Conserver les trois artefacts Debian non suivis :
  `waptsetup/deb/Thouet-Software-Signing-Root-CA.cer`,
  `waptsetup/deb/builddir/`,
  `waptsetup/deb/waptsetup-tis.exe`.
- Ne pas modifier le runtime serveur ni invalider le jalon Windows W07.
- Ne pas considerer les validations pilotes comme une release Unix.


### 10.1 Agent Unix — reconstruction autonome R5 validee
Date : 2026-10-15. Etapes U89-U101.

**Jalon Git valide :**
- Branche : `release/1.8.3`.
- Commit : `7b652210` — `Validate autonomous Bookworm Unix agent runtime and security regressions`.
- Construction R5 terminee sans reprise manuelle :
  `/tmp/padit-agent-unix-validation-runtime-r5`.
- Journal : `/tmp/padit-agent-unix-validation-r5.log`.
- Les onze sous-constructeurs de securite ont ete executes.
- Verification LDAP finale : PASS.
- Pilote historique conserve ; runtime serveur et Windows W07 non modifies.

**Dependances et securite :**
- Python 2.7.18, OpenSSL 3.0.22, cryptography 3.3.2.
- python-ldap 3.3.1 avec trois retroportages :
  CVE-2021-46823/ReDoS, CVE-2025-61911, CVE-2025-61912.
- Extension LDAP native et regressions de securite : PASS.
- Compatibilite cryptographique PADIT et suite X.509 : PASS.
- ujson 2.0.3 avec cinq correctifs et regressions : PASS.
- urllib3 1.26.20 avec cinq correctifs et regressions : PASS.
- CVE-2026-97687 : quatre regressions TLS proxy simulees PASS.
  Validation TLS reelle et couverture exhaustive encore a qualifier.
- `pip check` : aucune dependance cassee.

**Correction du blocage OrderedDict :**
- Cause demontree par `bash -x` et `PYTHONVERBOSE=1`.
- Le constructeur restait dans `src/urllib3` apres application des patchs.
- Son `_collections.py` masquait l'extension native Python `_collections.so`.
- Correction : retour a `${REPO_ROOT}` avant les commandes Python.
- Sous-constructeur urllib3 valide integralement dans R4 apres correction.
- Reconstruction autonome R5 : PASS.

**Decision d'architecture :**
- Maximum trois scripts publics pour reconstruire l'agent Unix,
  sur le modele des trois scripts Windows 01/02/03.
- Les onze sous-constructeurs restent provisoirement internes.
- Simplification a traiter separement, sans invalider le jalon R5.
- Le runtime agent Unix est construit, mais le produit Unix installable
  n'est pas encore assemble ni valide.

**Travail restant :**
1. Organiser la chaine Unix en trois points d'entree maximum.
2. Concevoir et valider l'assemblage du produit agent Unix.
3. Effectuer les tests fonctionnels de l'agent installe.
4. Qualifier separement Windows W07 et les alertes Dependabot encore ouvertes.
5. Ne pas assimiler les regressions simulees a une validation TLS reelle.

**Protection des artefacts :**
Ne pas ajouter, modifier ou supprimer les fichiers historiques non suivis
sous `waptsetup/deb/`, notamment les executables et certificats.


### 10.2 Agent Unix — preparation produit U102

- `01-prepare-unix-build-environment.sh` : pre-requis Bookworm
  controles, execution PASS.
- `02-build-unix-runtime.sh` : interface du constructeur R5 ;
  syntaxe et cinq protections de chemins testees PASS.
- Runtime R5 conserve sans reconstruction.
- Packaging historique `waptservice/deb/createdeb.py` audite :
  dependances Python systeme et scripts Debian historiques
  incompatibles avec les exigences PADIT modernes.
- Decision : paquet agent Debian autonome, Python 2.7 embarque,
  aucun Python systeme ou pip necessaire sur la cible.
- `setuphelpers_linux.py` : inventaire Debian remplace par
  `dpkg-query`, sans python-apt.
- Test fonctionnel Python R5 PASS : 566 paquets, filtres,
  version dpkg, structure des resultats.
- Prochain objectif : `03-build-unix-product.sh`, assemblage
  du runtime R5 et des composants applicatifs dans un vrai .deb.
- Reste a valider : relocabilite du runtime, dependances natives,
  cycle installation/mise a niveau/desinstallation et service.

### 10.3 Agent Unix — premier paquet Debian pilote

- Constructeur : `tools/03-build-unix-product.sh`.
- Produit : `tis-waptagent_1.8.3.7494+unixpilot1_amd64.deb`.
- Sortie : `/tmp/padit-agent-unix-products/`.
- Runtime Python 2.7 autonome R5 embarque sans reconstruction.
- Archive Debian construite et inspectee : PASS.
- Taille : environ 37 Mio.
- Extraction isolee et relocalisation Python : PASS.
- Imports applicatifs PADIT : PASS.
- python-apt absent et non requis pour les tests effectues.
- Scripts de maintenance `/bin/sh` : syntaxe PASS.
- Service systemd present, activation automatique desactivee.
- Conflit historique avec `tis-waptserver` conserve.
- Paquet non installe et non valide en production.
- Restent a qualifier : dependances ELF, configurations persistantes,
  installation, upgrade, desinstallation et service reel sur VM dediee.


### W09 - Common agent CVE remediation

- W08 Windows: Eventlet 0.33.3 and dnspython 1.16.0,
  CVE-2023-29483 backports validated on Python 2.7 x86.
  Commit `4bb0b8993`; autonomous W08 build PASS;
  DNS standalone, Eventlet post-fix and direct UDP tests 3/3 PASS.
  Dependabot Windows #175 and common Eventlet #43 dismissed.
- W09 urllib3: common alerts #59, #60, #61 and #105 dismissed.
  Existing urllib3 1.26.20 backports and Windows/Unix regression
  evidence reviewed. Remaining urllib3 alerts require separate treatment.
- W09 pyasn1: five CVE patches plus Python 2.7 compatibility
  applied to pyasn1 0.5.1. Unix test suite: 1174 tests,
  3 skipped, no failures. Patched wheel built, contents compared,
  isolated installation and constructor-block integration PASS.
  Source tarball vendored with SHA256 verification.
  Commit `61c8593e`.
  Dependabot common alerts #180, #181, #182 and #183 dismissed.
- Unix R5 reference runtime preserved. pyasn1 remediation validated
  in an isolated copy; complete Unix product runtime not rebuilt.
- Current focus: remaining common-agent Dependabot alerts.
- Follow-up: clean up the overcrowded tools/ directory in a
  dedicated refactoring commit after security remediation.


### W10 - requests common-agent CVE remediation

- Retained requests==2.27.1 for Python 2.7 compatibility.
- Reused four server backports:
  CVE-2023-32681, CVE-2024-35195,
  CVE-2024-47081, CVE-2026-25645.
- Unix R5: all four patches confirmed present by reverse
  dry-run checks. No rebuild of the validated R5 runtime.
- Windows VM106: all four patches applied and functional
  regression tests passed on isolated Python 2.7 x86 sources.
- Windows autonomous runtime build PASS:
  C:\padit-runtime-1.8.3-W10-requests
- Windows builder now validates patch SHA256, applies all
  four backports and executes four automated regression tests.
- Commit 0fc9e382c published on release/1.8.3.
- Dependabot common alerts #28, #46, #54, #67 dismissed.
- Next: remaining common-agent dependency CVEs.


### W11 - certifi CA bundle remediation

- Retained certifi==2021.10.8 for Python 2.7 compatibility.
- Replaced its CA data with the controlled Mozilla certifi
  2026.7.22 cacert.pem bundle.
- Bundle SHA256:
  9cc2a774b5198dcff14d9be1e66091f538975d867ce029a96bce15a55dfd730f
- X.509 fingerprint checks confirm the removal of five roots:
  TrustCor RootCert CA-1, RootCert CA-2, ECA-1,
  E-Tugra Certification Authority and GLOBALTRUST 2020.
- Common Python 2.7 regression suite PASS: SHA256,
  five removed roots and OpenSSL CA bundle loading.
- Unix Bookworm: controlled bundle integrated into constructor;
  isolated runtime validation PASS. Historical R5 preserved.
  Full Unix constructor rebuild remains to be validated.
- Windows VM106: autonomous W11 runtime build PASS.
  Controlled bundle installed and security tests PASS.
- Unix commit: 90a81bd0.
- Windows commit: 2e8671bdc.
- Dependabot common certifi alerts #20, #32, #52 dismissed.
- Next: remaining common-agent CVE remediation.


### W12 - Werkzeug common-agent CVE remediation (2026-10-16)

- Scope: Werkzeug==1.0.1 in requirements-agent.txt.
- Seven Dependabot alerts dismissed:
  - #25 CVE-2023-25577
  - #26 CVE-2023-23934
  - #45 CVE-2024-34069
  - #49 CVE-2024-49766
  - #58 CVE-2025-66221
  - #62 CVE-2026-21860
  - #64 CVE-2026-27199
- Existing security patches reused from the validated Debian server/Unix work:
  - CVE-2023-23934.patch
  - CVE-2023-25577.patch
  - CVE-2024-34069.patch
  - safe-join-security-backports.patch
- Unix agent R5:
  - All four patch groups confirmed already applied by reverse dry-run.
  - Existing Unix regression suites retained.
  - No modification of the validated R5 runtime.
- Windows agent VM106:
  - Four patch groups applied successfully to isolated sources.
  - Four historical regression suites PASS.
  - Additional Windows safe_join tests: 15 unsafe paths rejected;
    3 normal paths accepted.
  - Five regression suites committed under
    utils/patch-werkzeug-1.0.1/tests/.
  - Patches and tests integrated into tools/02-build-windows-runtime.ps1.
  - Autonomous Python 2.7.18 Windows x86 runtime build SUCCESS.
  - Runtime: C:\padit-runtime-1.8.3-W12-werkzeug
  - Five regression suites PASS on the autonomous runtime.
  - Werkzeug 1.0.1 module provenance verified inside W12.
- Implementation commit: 3c46f49a.
- GitHub alerts dismissed after Unix/Windows verification.
- Final open common-agent Dependabot inventory: 34 alerts.
- Next: W13 - select the next common-agent dependency CVE family.
- Preserve all previously validated Windows runtimes and Unix R5.

### W13 - Flask common-agent CVE remediation (2026-10-16)

- Scope: Flask==1.1.4 in requirements-agent.txt.
- Dependabot alerts dismissed:
  - #27 CVE-2023-30861
  - #65 CVE-2026-27205
- Existing server security backport reused:
  utils/patch-flask-1.1.4/CVE-2023-30861-CVE-2026-27205.patch
- Unix agent R5: security patch presence verified by reverse dry-run
  using a temporary src/flask source layout. Runtime unchanged.
- Windows VM106:
  - Security patch applied to isolated Flask 1.1.4 sources.
  - Four functional regression checks PASS.
  - Windows runtime builder integration completed.
  - Security patch SHA256 checked during construction.
  - Autonomous Python 2.7.18 x86 build SUCCESS.
  - Runtime: C:\padit-runtime-1.8.3-W13-flask
  - Four functional regression checks PASS on W13.
  - Flask package and all four patched modules provenance verified.
- Implementation commit: d9530910d.
- GitHub alert closure verified for #27 and #65.
- Next: verify remaining Dependabot inventory, then select W14.
- Preserve Windows W08-W13 runtimes and Unix R5.

### W14 - Jinja2 common-agent CVE remediation (2026-10-16)

- Scope: Jinja2==2.11.3 in requirements-agent.txt.
- Dependabot alerts dismissed:
  - #38 CVE-2024-22195
  - #44 CVE-2024-34064
  - #51 CVE-2024-56326
  - #53 CVE-2025-27516
- Existing server security backports reused:
  - CVE-2024-22195-CVE-2024-34064.patch
  - CVE-2024-56326-CVE-2025-27516.patch
- Unix agent R5:
  - Both security patch groups confirmed present by reverse dry-run.
  - Existing validated runtime preserved.
- Windows VM106:
  - Both patch groups applied successfully to isolated Jinja2 sources.
  - Four CVE regression tests PASS.
  - Jinja2 attr compatibility test PASS.
  - Patches and regression tests integrated into Windows runtime builder.
  - Patch SHA256 verification included.
  - Autonomous Python 2.7.18 x86 runtime build SUCCESS.
  - Runtime: C:\padit-runtime-1.8.3-W14-jinja2
  - pip check: no broken requirements.
  - Regression tests PASS on autonomous runtime.
  - Jinja2, filters and sandbox module provenance verified.
- Implementation commit: 9fe4b1e8e.
- GitHub alert closure verified for all four alerts.
- Next: verify remaining Dependabot inventory and select W15.
- Preserve Windows W08-W14 runtimes and Unix R5.

### W15 - idna 2.10 common-agent security remediation (2026-10-21)

- Scope: CVE-2024-3651 and CVE-2026-45409, idna 2.10,
  Python 2.7-compatible Unix and Windows agents.
- Controlled upstream archive:
  `utils/sources/idna-2.10.tar.gz`.
  SHA256: `b307872f855b18632ce0c21c5e45be78c0ea7ae4c15c828c20788b26921eb3f6`.
- Security patch:
  `utils/patch-idna-2.10/CVE-2024-3651-CVE-2026-45409.patch`.
  SHA256: `01fcc4ac316420e773b3e64b71fc80773101b659dea1e8324992b839425ced88`.
- Patched modules: `idna/core.py` and `idna/codec.py`.
- Five versioned regression suites: baseline, security,
  incremental codec, boundaries, Unicode codec.

**Unix Debian 12 — PASS**
- Autonomous W15 runtime:
  `/git/paditdev/build/python2-runtime-agent-unix-W15`.
- Builder completed with exit code 0.
- Patched module provenance and SHA256: PASS.
- Five regression suites: 5/5 PASS.
- `pip check`: PASS.
- Previous Unix R5 runtime preserved.

**Windows x86/VC9 — idna PASS**
- Functional runtime:
  `C:\padit-runtime-1.8.3-W15-idna-retry`.
- Python 2.7.18, 32-bit: PASS.
- Patched sources match the Unix W15 reference after CRLF/LF normalization.
- Five regression suites: 5/5 PASS.
- `pip check`: PASS.
- Autonomous functional acceptance: PASS (three exit codes 0).
- Historical W14 runtime preserved.
- Qualification caveat: the Windows constructor was interrupted;
  a complete uninterrupted build was not demonstrated.
  The recovered runtime passed the subsequent functional checks.

**Git milestones**
- `93ad2c26`: Unix idna integration.
- `3f8dbcbb`: Unix archive verification hardening.
- `dcb62ba3`: Windows idna integration.
- Branch: `release/1.8.3`.

**Security tracking**
- Dependabot #42 and #74: remediation validated in both agent runtimes.
- Dependabot #42 (CVE-2024-3651) and #74 (CVE-2026-45409):
  dismissed with reason `fix_started`, 2026-10-21.
- Detailed remediation evidence retained in this section.
- `requirements-agent.txt` now pins `idna==2.10` without Python 3
  markers: commit `93ed38fa`.
- Original `idna==3.2` marker was inherited from historical WAPT
  commit `8a091e5b`; Python 3 porting remains a separate future project.
- Dismissal covers PADIT-controlled patched runtimes only.
  Unpatched upstream idna 2.10 remains vulnerable.
- GitHub reported 28 vulnerabilities before dismissal of these alerts.
- No additional runtime rebuild required for the completed idna
  regression checks; preserve the Windows build qualification caveat.

**Next**
- Review Dependabot alerts #42 and #74.
- Record the remediation evidence and decide dismissal state.
- Continue the remaining agent dependency CVE inventory.

### W16 - soupsieve 1.9.6 common-agent security remediation (2026-10-21)

- Scope: CVE-2026-49476, CVE-2026-49477,
  CVE-2026-85999 and CVE-2026-86000.
- Preserve soupsieve 1.9.6 and BeautifulSoup4 4.9.3
  for Python 2.7 compatibility.
- Controlled upstream archive:
  `utils/sources/soupsieve-1.9.6.tar.gz`.
  SHA256: `7985bacc98c34923a439967c1a602dc4f1e15f923b6fcf02344184f86cc7efaa`.
- Security patch:
  `utils/patch-soupsieve-1.9.6/CVE-2026-49476-49477-85999-86000.patch`.
  SHA256: `dade2c1f8539b7316c2436e9c1c0a9b803055a08cbbd538a8fb84262a88ac201`.
- Permanent security regression tests:
  `utils/patch-soupsieve-1.9.6/test_security.py`.
  SHA256: `b144b07f1b449dd60517917354e3b9387ada9a576dac4352c5fcc98746af8907`.
- Patched parser SHA256:
  `9fc72fb3b683704ae27404d66639b7a6960d0dcb27c268fd2fa1202ebabb06dc`.

**Historical compatibility — PASS**
- Official soupsieve 1.9.6 test suite:
  306 passed, 51 skipped, 5 deprecation warnings.
- Same results with the patched sources.
- Six targeted security regressions: 6/6 PASS.
- Historical tests were executed in isolated test environments.

**Unix Debian 12 — PASS**
- Builder: `tools/build-python2-runtime-agent-unix-bookworm.sh`.
- Autonomous W16 runtime:
  `/git/paditdev/build/python2-runtime-agent-unix-W16`.
- Complete autonomous runtime build: PASS.
- Python 2.7.18 compatibility retained.
- Corrected soupsieve 1.9.6 installed.
- Installed parser SHA256: PASS.
- Six security regressions executed by the builder: 6/6 PASS.
- Final python-ldap 3.3.1 security checks: PASS.
- Previous Unix W15 runtime preserved.

**Windows x86/VC9 — PASS (2026-11-02)**
- Builder: `tools/02-build-windows-runtime.ps1`.
- Runtime: `C:\padit-runtime-1.8.3-W16-soupsieve-retry`.
- Complete autonomous runtime construction: PASS (`SUCCESS`).
- Python 2.7.18 x86: PASS.
- soupsieve 1.9.6 and BeautifulSoup 4.9.3: PASS.
- Git for Windows patch application: PASS.
- Installed parser SHA256 after CRLF/LF normalization: PASS.
- Six security regression logs: 6/6 PASS.
- Final `pip check`: PASS.
- PADIT autonomous runtime acceptance: PASS.
- Historical Windows W15 runtime preserved.
- First W16 build attempt interrupted by PowerShell 5.1
  stderr redirection; direct retry completed successfully.
- Windows integration commits: `e6cd45fd`, `dde55f7a`.

**Security tracking — PENDING**
- Dependabot alerts #79, #80, #101 and #102.
- Do not dismiss alerts before validating Windows.
- Upstream soupsieve 1.9.6 without PADIT backports
  remains vulnerable.
- No Python 3 migration in W16.

**Next**
- Review and version the Unix W16 implementation.
- Integrate and validate the Windows x86/VC9 runtime.
- Update the checkpoint and Dependabot evidence.

### W17 - certifi emSign root CA security remediation (2026-11-02)

**Status: PASS - Unix Bookworm and Windows x86/VC9**

- Dependabot #185: GHSA-6q48-6c7w-9gw2, critical.
- Keep certifi 2021.10.8 for Python 2.7 compatibility.
- Controlled Mozilla CA bundle: 2026.10.19, 120 certificates.
- SHA256: 50f79f98dac192b20dbf73f35c56f0b0c557ab267ff5199d1117cc1180b70785.
- Removed emSign ECC Root CA - G3; three other emSign roots retained.
- Exactly one certificate removed compared with 2026.7.22; none added.
- Controlled bundle installed into both certifi and pip/_vendor/certifi.
- Unix W17 runtime: build/python2-runtime-agent-unix-W17.
- Unix security regressions, both bundle SHA256 checks, imports and pip check: PASS.
- Windows W17 runtime: C:\padit-runtime-1.8.3-W17-certifi.
- Windows autonomous runtime acceptance: PASS.
- Windows certifi and pip-vendored bundle SHA256: 2/2 PASS.
- Implementation commit: 65cc83f8.
- Dependabot #185 dismissed with reason fix_started.
- Dismissal applies only to PADIT-controlled corrected runtimes.
- W15/W16 historical runtimes preserved.

**Next:** Review Dependabot #187 (dnspython) and #186 (pylint).

### W18 - dnspython CVE-2026-114605 (2026-11-02)

**Status: PASS - Unix Bookworm and Windows x86/VC9**

- Dependabot #187: HIGH, CVE-2026-114605.
- Keep dnspython 1.16.0 for Python 2.7 compatibility.
- Backport: limit DNS compression pointer traversal to 16 hops.
- Preserve existing CVE-2023-29483 TuDoor backport.
- Patch SHA256: 3fd7d9501cc7874943b98e1877e7713f898073e79b818329bb6cd984afc0d559.
- Regression SHA256: 6135449c996f6c858d544cc4a9a563b66febd0ebbf0afb8ba49798d1b0987f6f.
- Unix runtime: build/python2-runtime-agent-unix-W18.
- Windows runtime: C:\padit-runtime-1.8.3-W18-dnspython.
- Unix and Windows: 16 pointers accepted, 17 rejected - PASS.
- Unix pip check: PASS.
- Windows autonomous runtime acceptance: PASS.
- Implementation commit: fe3a594c.
- Dependabot #187 dismissed, reason fix_started.
- Dismissal covers only PADIT-controlled patched runtimes.
- Historical W17 runtimes preserved.

**Next:** Investigate Dependabot #186, pylint CVE-2026-114608.

### W19 - pylint CVE-2026-114608 (2026-11-02)

**Status: PASS - Unix Bookworm and Windows x86/VC9**

- Dependabot #186: MEDIUM, CVE-2026-114608.
- Vulnerable dependency: pylint 1.7.4 (Python 2.7).
- Upstream fixed version requires Python 3.
- No functional imports of pylint or astroid in PADIT sources.
- No production dependency requires pylint.
- Only pylint requires astroid.
- Removed pylint==1.7.4 and astroid==1.5.3 from requirements-agent.txt.
- No vulnerability backport required.
- Implementation commit: b3099c8a.
- Unix runtime: build/python2-runtime-agent-unix-W19.
- Unix autonomous build and security regressions: PASS.
- Unix: pylint absent, astroid absent, imports and pip check: PASS.
- Windows runtime: C:\padit-runtime-1.8.3-W19.
- Windows autonomous runtime construction: SUCCESS.
- Windows: pylint absent, astroid absent, imports and pip check: PASS.
- Dependabot #186 dismissed, reason fix_started.
- Existing historical runtimes preserved.
- Three protected Debian artifacts untouched.
- Python 2.7.18 retained; no Python 3 migration.

**Next:** Inventory remaining open Dependabot alerts and prioritize
the next compatible security remediation.


## W20 - waitress 1.4.4 / validation finale

Statut : PASS - Windows x86/VC9 et Unix Debian 12 Bookworm.

- CVE-2022-24761 : retroportage du correctif HTTP.
- CVE-2024-49769 : retroportage du correctif de gestion des sockets.
- Version : waitress 1.4.4 (Python 2.7).
- Patch : utils/patch-waitress-1.4.4/CVE-2022-24761-CVE-2024-49769.patch
- Patch SHA256 : 7c4144fd7a6506499aa42ec177080e28f6bf24198678545e92858543cf50731b
- Tests : utils/patch-waitress-1.4.4/test_security.py
- Tests SHA256 : 6d637d365173c9ec9e7444715501f00561e9ff8ff47c95c1725e8c05dae05ba0
- Tests de securite : 34/34 PASS sur Windows et Unix.
- Tests historiques waitress adaptes : 354 PASS, 9 SKIPPED.
- Windows : C:\padit-runtime-1.8.3-W20-clean ; construction autonome PASS.
- Unix : build/python2-runtime-agent-unix-W20 ; construction et pip check PASS.
- Cinq modules verifies par SHA256 ; normalisation CRLF/LF sur Windows.
- Runtimes W19 conserves.
- Artefacts Debian proteges conserves.
- Integration : commits 5dbe16cc et 8859562c.
- Dependabot : alertes #19 et #50 dismissed (fix_started), validations W20 conservees.
- Chantier suivant : W21, nouvelles alertes pyasn1.

## W21 - pyasn1 0.5.1 / four CVE security backports (2026-11-03)

**Status: PASS - source reconstruction, Unix Bookworm and Windows x86 validation.**

- Package: pyasn1==0.5.1, retained for Python 2.7 compatibility.
- Dependabot #188: CVE-2026-119194, schemaless tag hash collisions.
- Dependabot #189: CVE-2026-119195, OCTET STRING / ANY assembly.
- Dependabot #190: CVE-2026-119197, REAL binary mantissa decoding.
- Dependabot #191: CVE-2026-119196, BIT STRING fragment assembly.
- Four separate security patches in utils/patch-pyasn1-0.5.1/.
- Historical patches preserved; 10 common patches for Unix, 11 for Windows.
- PADIT-windows-mkstemp.patch normalized to LF without logical changes.
- SHA256SUMS: 11/11 PASS.
- Reproducible decoder SHA256 (LF):
  b0e5f66ac55eecc3cdc0d2f767ca61f3fa041d140aaebdfe15cff3ffa598bb89.
- Unix Bookworm Python 2.7.18: 1174 tests, 3 skipped, 0 failures.
- Windows VM106 Python 2.7.18 x86: 1174 tests, 3 skipped, 0 failures.
- Windows Git core.autocrlf=true: CRLF decoder verified identical after LF normalization.
- Windows patched wheel: pyasn1-0.5.1-py2.py3-none-any.whl.
- Wheel SHA256:
  ac6b461fb8eec8fdd31d127c7d656fbff1d5ff4aa4b48e1d017e1b74ccad9709.
- Offline wheel installation in isolated VM106 directory: PASS.
- Installed package imports and four security-fix signatures: 6/6 PASS.
- Implementation commit: 3a9c2e881e62857c53c1b676e69cfda660b23a66.
- Commit pushed to origin/release/1.8.3; VM106 synchronized.
- Dependabot alerts #188, #189, #190, #191:
  dismissed with reason fix_started and validation evidence.
- Full PADIT runtime rebuild remains pending; isolated wheel validation is complete.
- Historical W07/W19/W20 runtimes preserved.
- Three protected Debian artifacts untouched.

**Next**
- Inventory remaining open Dependabot alerts.
- Continue compatible Python 2.7 security remediations.
- Validate integration in full autonomous Windows and Unix runtimes separately.

## W22 - RPyC 4.1.5 / CVE-2024-27758 (2026-11-03)

**Status: PASS - Unix Bookworm and Windows x86 autonomous runtimes.**

- Dependabot #41: HIGH, CVE-2024-27758.
- Package: rpyc==4.1.5, retained for Python 2.7 compatibility.
- Upstream reference: bba1d3562e6f9f1256ec64048cc23001c0bb7516.
- Backport: reject netref __array__ pickling when allow_pickle=False.
- Patch: utils/patch-rpyc-4.1.5/CVE-2024-27758.patch.
- Patch SHA256:
  be30ddfb1c633f4a54a4f6da575d01ac43452c94f769c6adc894cf99d1433be9.
- Test: utils/patch-rpyc-4.1.5/test_security.py.
- Test SHA256:
  bdb5c9efa2319594839c3a3b6b9250590afae152e59b578805b873a04e910f09.
- Corrected netref.py SHA256 (LF):
  92b477b86552e05875a133b8cfad9a0069d69776009b39504c1a960f950b3321.
- Original W20 Unix netref.py SHA256:
  d828fa1e6f7bc091b26545c4295bb6123ee720adc2be6ddf468f6a7a553d7d86.
- Unix runtime: build/python2-runtime-agent-unix-W22.
- Unix autonomous construction: PASS; pip check: PASS.
- Windows runtime: C:\padit-runtime-1.8.3-W22-rpyc-ter.
- Windows autonomous construction: SUCCESS; pip check: PASS.
- Windows source SHA256 checked after CRLF/LF normalization.
- Unix and Windows: security regression 2/2 PASS.
- Denied configuration: no remote request or deserialization.
- Allowed configuration: historical behavior preserved.
- Implementation commits: 626326bb, c3b2bd83, 8e15f5e3.
- Dependabot #41 dismissed, reason fix_started.
- Dismissal applies to PADIT-controlled corrected runtimes.
- Historical runtimes preserved.
- Three protected Debian artifacts untouched.
- PyScripter console integration not functionally retested.

**Next**
- Inventory remaining open Dependabot alerts.
- Prioritize Python 2.7-compatible security remediations.
- Preserve existing validated Unix and Windows runtimes.

## W23 - python-socketio 4.4.0 / CVE-2026-48804 (2026-11-03)

**Status: PASS - Unix Bookworm and Windows x86.**

- Dependabot #78: HIGH, CVE-2026-48804.
- Package: python-socketio==4.4.0, Python 2.7 compatible.
- Reused validated Bookworm server backport U77.
- Original patch commit: 38e4ffc8.
- Windows integration commit: 5ce7c0eb.
- Patch: utils/patch-python-socketio-4.4.0/CVE-2026-48804.patch.
- Patch SHA256:
  5bc5f0ce38f7d748415a2264fb869d0a6b36325bf7b765673fa65160130983d7.
- Regression test:
  utils/patch-python-socketio-4.4.0/test_security.py.
- Test SHA256:
  217a9285b370d91f8808f61337a968df9589921ae2aad2bc08a6a9f266f09919.
- Security: unauthenticated binary packet rejected.
- Security: incomplete binary packet cleared on disconnect.
- Unix Bookworm W22 runtime: regression 2/2 PASS.
- Windows x86 W23 runtime: regression 2/2 PASS.
- Windows runtime:
  C:\padit-runtime-1.8.3-W23-socketio.
- Windows autonomous build: SUCCESS, exit code 0.
- Unix and Windows: pip check PASS.
- Windows PowerShell syntax: 0 parse errors.
- Dependabot #78 dismissed, reason fix_started.
- Dismissal applies to PADIT-controlled patched runtimes.
- Historical validated runtimes preserved.
- Three protected Debian artifacts preserved.
- Full Windows product/installer integration remains deferred.

**Next**
- Continue inventory of remaining Dependabot alerts.
- Reuse validated Bookworm server fixes for Unix and Windows agents.
- Preserve previously validated runtimes and security tests.

## W24 - Engine.IO 3.11.2 / CVE-2026-48809 and CVE-2026-48802 (2026-11-03)

**Status: PASS - deployment-specific non-applicability verified.**

- Dependabot #76: HIGH, CVE-2026-48809.
- Dependabot #77: HIGH, CVE-2026-48802.
- Package: python-engineio==3.11.2, retained for Python 2.7.
- No existing PADIT server backport identified for these CVEs.
- Audited historical Engine.IO server and socket implementations.
- Runtime used for verification:
  build/python2-runtime-agent-unix-W22.
- Dynamic test: engineio.Server() selected async_mode=eventlet.
- PADIT server uses Flask-SocketIO and Eventlet.
- CVE-2026-48809 affects ASGI polling and aiohttp WebSocket paths.
- Those asynchronous drivers are not used by the validated PADIT deployment.
- CVE-2026-48802 describes excessive heartbeat task/thread creation.
- Historical Engine.IO 3.11.2 uses client PING/server PONG.
- Socket.receive() updates last_ping and sends PONG without launching a task.
- Dynamic source inspection: PASS.
- Dependabot #76 dismissed with reason not_used.
- Dependabot #77 dismissed with reason not_used.
- No patch applied; no runtime reconstruction necessary.
- Scope: verified PADIT Eventlet deployment and historical heartbeat behavior.
- Not a claim that all Engine.IO configurations are unaffected.
- Reassess if the async driver, Engine.IO version or deployment changes.

**Next**
- Continue remaining Dependabot security inventory.
- Reuse previously validated Bookworm server fixes when applicable.
- Preserve Unix/Windows validated runtimes and protected artifacts.

## W25 - urllib3 1.26.20 / CVE-2025-50181 and CVE-2026-44431 (2026-11-03)

**Status: PASS - Unix Bookworm and Windows x86/VC9 autonomous runtimes.**

- Dependabot #55: CVE-2025-50181.
- Dependabot #73: CVE-2026-44431.
- Package: urllib3==1.26.20, retained for Python 2.7 compatibility.
- Seven urllib3 security patches integrated into both agent builders.
- Five previously validated urllib3 patches preserved.
- CVE-2025-50181: PoolManager constructor retry configuration respected.
- CVE-2026-44431: sensitive headers stripped on cross-origin redirects
  through the low-level connection pool.
- No mutable shared connection-pool state introduced.
- Custom Retry.remove_headers_on_redirect policy respected.

**Security artifacts**

- utils/patch-urllib3-1.26.20/CVE-2025-50181.patch
  SHA256: 61b801a0221bbf0df4a3212b73089d44b95615c4844a79dda58d08fa8bb85fdd
- utils/patch-urllib3-1.26.20/CVE-2026-44431.patch
  SHA256: d633c43dfb96063b2c7be9e996e531813c5db40084cfdec3f836f2840692944e
- utils/patch-urllib3-1.26.20/tests/test_CVE-2025-50181.py
  SHA256: 6517dc15ce5f4ebec72888b2e6ef7ea2e3d76682d5c904b2b541ef7d349d8f7e
- utils/patch-urllib3-1.26.20/tests/test_CVE-2026-44431.py
  SHA256: d5e72443b5191b98172d496f2f8d56d67437a41a521657711227f4cad53c3b39

**Unix Bookworm validation**

- Runtime: build/python2-runtime-agent-unix-W25.
- Autonomous construction: PASS.
- CVE-2025-50181 regression: 5/5 PASS.
- CVE-2026-44431 regression: 4/4 PASS.
- pip check: PASS.
- urllib3 1.26.20 confirmed.
- Historical Unix W22 runtime preserved.

**Windows x86/VC9 validation**

- Runtime: C:\padit-runtime-1.8.3-W25-urllib3.
- Python executable: Scripts\python.exe.
- Python 2.7.18, MSC v.1500, 32-bit: confirmed.
- Autonomous runtime construction: SUCCESS, exit code 0.
- CVE-2025-50181 regression: 5/5 PASS.
- CVE-2026-44431 regression: 4/4 PASS.
- pip check: PASS.
- urllib3 1.26.20 confirmed.
- PowerShell builder syntax: PASS.
- Historical Windows runtimes preserved.

**GitHub / Dependabot**

- Implementation commit: 059f0103.
- Branch: release/1.8.3.
- Commit pushed to github.com/maxcarpone/PADIT.
- Dependabot #55: dismissed, reason fix_started.
- Dependabot #73: dismissed, reason fix_started.
- Both dismissal states independently verified via GitHub API.
- Remaining open Dependabot alerts: 14.
- Inventory: 11 cryptography, 1 pyOpenSSL,
  1 python-socketio and 1 eventlet.
- Three protected Debian artifacts untouched.
- Full Windows product/installer integration remains deferred.

**Next**

- Resume remaining Dependabot security inventory.
- Prioritize eventlet #56, python-socketio #57,
  pyOpenSSL #66 and cryptography alerts.
- Reuse validated Bookworm server security backports.
- Preserve all previously validated runtimes.

## W26 - Eventlet 0.33.3 / CVE-2025-58068 (2026-11-03)

**Status: PASS - Unix Bookworm and Windows x86/VC9.**

- Dependabot #56: CVE-2025-58068, HTTP request smuggling.
- Package: eventlet==0.33.3, retained for Python 2.7.
- Reused existing validated Bookworm server security backport.
- Patch: utils/patch-eventlet-0.33.3/CVE-2025-58068.patch.
- Patch SHA256:
  897e91e4e5c77fe8205408e4daca9c9fc12da7540f34f2c19f92875343ea151d.
- Security fix: discard all HTTP chunked request trailers.
- Existing CVE-2023-29483 TuDoor backport preserved.

**Regression test**

- File: utils/patch-eventlet-0.33.3/test_CVE-2025-58068.py.
- SHA256:
  d3d48cffcdeb41a01af2b15822e6ddf5ef82ca17eb91173de671d6557a1ec38f.
- HTTP trailers discarded: PASS.
- Following HTTP request preserved: PASS.

**Unix Bookworm**

- Runtime: build/python2-runtime-agent-unix-W25.
- Existing Unix Eventlet builder already applies this backport.
- Regression: 2/2 PASS.
- pip check: PASS.
- No Unix runtime reconstruction required.

**Windows x86/VC9**

- Runtime: C:\padit-runtime-1.8.3-W26-eventlet.
- Python: 2.7.18, MSC v.1500, 32-bit.
- Eventlet: 0.33.3.
- Autonomous construction: SUCCESS.
- Regression: 2/2 PASS.
- pip check: PASS.
- Patch and regression test SHA256 verified.
- PowerShell syntax validation: PASS.
- Historical Windows runtimes preserved.

**GitHub / Dependabot**

- Windows implementation commit: 5fba724d.
- Branch: release/1.8.3.
- Dependabot #56 dismissed, reason fix_started.
- Dismissal independently verified via GitHub API.
- Remaining open Dependabot alerts: 13.
- Inventory: 11 cryptography, 1 pyOpenSSL,
  1 python-socketio.
- Three protected Debian artifacts preserved.
- Full Windows installer/product build remains deferred.

**Next**

- W27: investigate python-socketio #57 / CVE-2025-61765.
- Reuse validated Bookworm server fixes where applicable.
- Then investigate pyOpenSSL #66 and cryptography alerts.
- Preserve previously validated Unix and Windows runtimes.

## W27 - python-socketio 4.4.0 / CVE-2025-61765 (2026-11-03)

**Status: PASS - deployment-specific non-applicability verified.**

- Dependabot #57: CVE-2025-61765, pickle deserialization RCE.
- Package: python-socketio==4.4.0, retained for Python 2.7.
- Vulnerability affects inter-server message queue managers
  that deserialize messages using pickle.loads().
- Exploitation requires prior access to the inter-server queue.
- Audited PADIT application sources and Socket.IO configuration.
- No RedisManager, KombuManager or KafkaManager usage identified.
- No message_queue or client_manager configuration identified.
- PADIT production initialization:
  waptserver/server_socketio.py.
- Flask-SocketIO initialized without an inter-server queue.
- Dynamic verification using Unix Bookworm W25 runtime:
  manager = socketio.base_manager.BaseManager.
- Dynamic verification:
  async_mode = eventlet.
- Local BaseManager selected: PASS.
- No inter-server message queue configured: PASS.
- Existing W23 CVE-2026-48804 security backport preserved.
- Dependabot #57 dismissed, reason not_used.
- Dismissal verified through GitHub API.
- No new patch or runtime reconstruction required.
- Scope: current validated PADIT configuration only.
- Vulnerable pickle handling remains in optional queue managers.
- Reassess if Redis, Kombu, Kafka or other inter-server
  messaging is introduced, or if deployment topology changes.
- Three protected Debian artifacts preserved.
- Remaining open Dependabot alerts: 12.
- Inventory: 11 cryptography, 1 pyOpenSSL.

**Next**

- W28: investigate pyOpenSSL #66 / CVE-2026-27448.
- Then review remaining cryptography alerts.
- Reuse validated Bookworm server security backports.
- Preserve existing Unix and Windows runtimes.

## W28 - pyOpenSSL 19.0.0 / CVE-2026-27448 (2026-11-03)

**Status: PASS - Unix Bookworm and Windows x86/VC9 validated.**

### Security remediation

- Dependabot #66 / CVE-2026-27448.
- Vulnerability: an unhandled exception in the TLS SNI callback could allow a TLS connection to be accepted.
- Existing Bookworm backport reused unchanged:
  `utils/patch-pyopenssl-19.0.0/CVE-2026-27448.patch`.
- Patch SHA256:
  `30aa14431d2f886ab8a4caf421c8e4811938fd7b1c32d98ec5e9ffcccad171d0`.
- Regression test:
  `utils/patch-pyopenssl-19.0.0/test-CVE-2026-27448.py`.
- Test SHA256:
  `d5fe1693f07184deb77bb451f6bf721f1e29d89bcfcefb80176667cbec5c85c0`.

### Windows validation

- VM106 / Python 2.7.18 / Windows x86 / MSC v.1500 (VC9).
- W26 vulnerable baseline: normal SNI handshake accepted; handshake also accepted when the SNI callback raised an exception.
- Windows builder integration commit: `6875d54f`.
- Build-order fix commit: `ed8e35a6`.
- Final autonomous runtime:
  `C:\padit-runtime-1.8.3-W28-pyopenssl-v2`.
- W28-v2 build: SUCCESS.
- Normal SNI callback: TLS handshake accepted, PASS.
- Exception in SNI callback: TLS handshake rejected on client and server, PASS.
- CVE-2026-27448 TLS regression: PASS.
- pyOpenSSL 19.0.0 / Python 2.7.18 x86/VC9: PASS.
- OpenSSL executable: 1.0.2u.
- `pip check`: PASS (no broken requirements).
- Historical W26 and incomplete first W28 runtimes preserved.

### Dependabot

- Alert #66 dismissed with reason `fix_started`.
- Direct alert state: `dismissed`.
- Fresh open-alert inventory: 11, all for `cryptography`.
- Previous GitHub listing lag resolved on fresh query.

### Next

- W29: inventory and classify the 11 remaining cryptography alerts.
- Compare with existing Bookworm security backports.
- Preserve validated server and Windows runtimes.
- Do not rebuild unnecessarily or modify protected Debian artifacts.

## W29 - OpenSSL 3.5.9 Unix agent runtime (2026-11-04)

**Status: PASS - complete Unix agent runtime build validated.**

### Validated construction

- Branch: `release/1.8.3`.
- Python 2.7.18 / isolated OpenSSL 3.5.9.
- Python OpenSSL 3 version detection patch:
  commit `984fa58b`.
- OpenSSL and Unix agent builder integration:
  commit `393bd748`.
- OpenSSL 3.5.9 compiled from verified upstream sources.
- Reproducible OpenSSL builder:
  `tools/build-openssl-bookworm.sh`.
- Existing Unix agent main builder updated:
  `tools/build-python2-runtime-agent-unix-bookworm.sh`.
- Existing crypto sub-builder updated:
  `tools/build-agent-unix-crypto-bookworm.sh`.
- Temporary build modes: `system` and `isolated`.
- Python 2 bootstrap uses local verified wheels in isolated mode.
- Modernized dependencies: wheel 0.37.1,
  pycparser 2.21, enum34 1.1.10.
- CFFI 1.15.1 and cryptography 3.3.2 rebuilt with
  PADIT compatibility and security patches.
- Cryptography native module and PADIT X.509 source
  integrity verified before and after other installations.
- OpenSSL 3.5.9 runtime linkage verified without
  `LD_LIBRARY_PATH`.
- All loaded libssl/libcrypto libraries originate from
  the isolated OpenSSL prefix.
- Existing Unix agent security backports retained.
- Waitress W20 and RPyC W22 regressions: PASS.
- Final `pip check`: PASS.
- Full automated build W29-O74: PASS.
- Final consolidation W29-O75: PASS.

### Reproducibility references

- Runtime:
  `/opt/padit-lab/runtime-agent-unix-openssl35-W29`.
- Runtime size: approximately 226 MiB as reported by `du -sh`.
- OpenSSL prefix:
  `/opt/padit-lab/openssl-3.5.9-builder`.
- Build workspace:
  `/opt/padit-lab/work/agent-unix-openssl35-W29`.
- Build log:
  `/opt/padit-lab/logs/W29-O74-agent-unix-openssl35.log`.
- Build log SHA256:
  `79e2909499d4e64a5244f2325455b9503ea986eeb62492bc0c5d7d546f9d670c`.
- System OpenSSL 3.0.22 preserved.
- Previously validated server, Unix and Windows runtimes preserved.
- Three protected Debian packaging artifacts preserved.

### Remaining limitations

- Build validated; autonomous Debian package not yet validated.
- Runtime still depends on laboratory OpenSSL absolute paths.
- Relocatable OpenSSL packaging and `$ORIGIN` linkage remain.
- Some dependencies still require network access during builds.
- Windows x86/VC9 compatibility with OpenSSL 3.5.9
  has not been established.
- Eleven Dependabot cryptography alerts remain to investigate.
- No Python 3 migration in this milestone.

### Builder rationalization decision

- Long-term goal: one public build entry point per product:
  Unix agent, Windows agent, Bookworm server.
- Each product follows three stages:
  Environment / Runtime / Build.
- Retain automated security regressions, source checksums,
  binary provenance checks and final PASS/FAIL validations.
- Consolidate specialized dependency sub-builders where useful.
- Avoid a new monolithic constructor or unnecessary new scripts.
- Remove transitional `system` / `isolated` complexity only
  after the autonomous standard build is validated.
- Do not refactor validated builders while establishing
  the next functional baseline.

### Next

1. Preserve W29 validated runtime and builder commits.
2. Establish portable isolated OpenSSL linkage and packaging.
3. Validate autonomous Unix agent Debian installation.
4. Consolidate build orchestration with Environment / Runtime / Build.
5. Reuse the validated crypto architecture for Bookworm server.
6. Investigate remaining cryptography alerts and Windows compatibility.

## W30 - Autonomous Unix agent build and packaging (2026-11-04)

**Status: PASS - build and extracted package validation.**

- Branch: `release/1.8.3`.
- Environment/Runtime commit: `f9d3c4f1`.
- Portable packaging commit: `42b3bdc5`.
- Debian 12 Bookworm amd64.
- Python 2.7.18 / isolated OpenSSL 3.5.9.
- Full fresh runtime reconstruction: PASS.
- Runtime: `/tmp/padit-w30-fresh-build/runtime` (225 MiB).
- OpenSSL: `/tmp/padit-w30-fresh-build/openssl`.
- Runtime build log SHA256:
  `18cf37621aa7e1337d14cad9d77de5b5ba769c2c03e1bf58daffaed4dd579faf`.
- Environment / Runtime / Build architecture retained.
- Sources and bootstrap wheels acquired with pinned SHA256.
- OpenSSL 3.5.9 bundled in the Debian package.
- ELF RUNPATH relocated using patchelf during staging.
- Extracted package loads only bundled OpenSSL: PASS.
- Native Debian dependencies calculated by dpkg-shlibdeps.
- No system libssl3 dependency or package self-dependency.
- Bundled certifi CA bundle loads successfully.
- Systemd service includes SSL_CERT_FILE and REQUESTS_CA_BUNDLE.
- Pilot package: `tis-waptagent_1.8.3.7494+unixpilot1_amd64.deb`.
- Package location:
  `/tmp/padit-w30-autonomous-products-r2/`.
- Package SHA256:
  `346f853d47d3cbe02c023a05a88b9ea32364750bbb8e0e99840b64305c7059d7`.
- Three protected Debian artifacts preserved.

**Not yet validated**

- Installation on a separate clean Debian 12 machine.
- Agent startup, registration, service operation and real TLS.
- Compatibility with internal CA and administrator CA overrides.
- Complete functional runtime dependency coverage.

**Next**

1. Test installation on clean Debian 12.
2. Verify agent commands, service and TLS trust.
3. Consolidate Unix build orchestration and documentation.
4. Apply the same architecture review to Debian server and Windows agent.

## W31 - Clean Debian 12 Unix agent reproduction (2026-11-04)

**Status: PASS - full Git-to-Debian-package reconstruction.**

Build host: `padit`, independent Debian 12 amd64 VM.

- Git source: `release/1.8.3`, commit `ef79946a`.
- Source retrieved from GitHub without using local waptworm files.
- Initial recursive clone exposed inaccessible legacy Enterprise submodule.
- Community build does not require Enterprise submodules.
- Environment: PASS.
- Clean-build gap: missing libpq-dev / pg_config.
- Environment fix committed: `ef79946a`.
- Runtime R2: PASS.
- Python 2.7.18, OpenSSL 3.5.9, cryptography 3.3.2.
- Runtime size: 225 MiB.
- Runtime log SHA256:
  `3efcb113b4919a3c1905991e9129d13fce3fc72bf7b050461fc9ab9a7b65d0c5`.
- Build: PASS.
- Native Debian dependencies automatically calculated.
- Package size: approximately 39 MiB.
- Package SHA256:
  `82c4ceccd5aac6990e2ed22dc903e75ca6817c6126c5d2b2d7c5d603df9cb096`.
- Package build log SHA256:
  `07c7ddb41254529cf060db71d52077602a7d5a2906a231565eae90e29627badc`.
- Output: `/tmp/padit-w31-products/tis-waptagent_1.8.3.7494+unixpilot1_amd64.deb`.

**Follow-up**

- Exclude relocatable python.o from dpkg-shlibdeps ELF inventory.
- Validate package installation on a clean Debian 12 test VM.
- Validate agent CLI, systemd service, TLS trust and registration.
- Maintain Environment / Runtime / Build orchestration.

---

## W32-H56 — Reprise ALPN OpenSSL 3.5.9

Date : 2026-11-06
Machine de compilation : VM106
Machine de test : VM107
Branche : feature/w32-openssl-3.5.9
Commit de base : 9e7b57879794377957f8ff36f0faab3e837d51d2
Version produit : 1.8.3.7687

### Acquis W32

- OpenSSL 3.5.9 Windows x86 construit et validé : 4283 tests PASS.
- CPython 2.7.18 : extensions _ssl.pyd et _hashlib.pyd reconstruites.
- Runtime cryptography 3.3.2 adapté à OpenSSL 3.5.9.
- Installateur Windows reconstruit avec les 9 artefacts Lazarus signés.
- Signature Authenticode Thouet Software Code Signing validée.
- Installation et démarrage de la console sur VM107 : PASS.
- Création du certificat personnel depuis la console : PASS.
- Console fonctionnelle : PASS.
- VM104 avec ancien agent : Reachable, confirme le fonctionnement du serveur Bookworm.

### Problèmes identifiés sur VM107

- WAPTService sous NSSM : processus waptpython.exe instable.
- Plantages natifs répétés : exception 0xC0000005.
- SQLite : OperationalError database is locked dans les journaux.
- HTTPS requests 2.27.1 / urllib3 1.26.20 : échec lors de load_default_certs().
- Erreur SSL : unknown error (_ssl.c:2938).
- HTTPS natif Python 2.7 / OpenSSL 3.5.9 avec SNI : PASS.
- HTTPS natif complet vers waptworm : HTTP 200, exit code 0.
- urllib3 avec contexte SSL explicite : HTTP 200, puis crash 0xC0000005.

### Diagnostic ALPN — H51 à H54

Reproducer minimal sur VM107 :

    import ssl
    context = ssl.SSLContext(ssl.PROTOCOL_TLSv1_2)
    context.verify_mode = ssl.CERT_NONE
    context.set_alpn_protocols(['http/1.1'])
    del context

Résultat avant correction : crash 0xC0000005.

Cause identifiée dans CPython 2.7.18 Modules/_ssl.c,
fonction _set_alpn_protocols() :

- Ligne 2495 : PyBuffer_Release(&protos)
- Ligne 2501 : second PyBuffer_Release(&protos)
- Double libération du même Py_buffer.
- La suppression du second appel reste à valider par recompilation.

### Correctif H55-F — PASS

Fichier Git modifié :

    tools/02-build-windows-runtime.ps1

- Correctif intégré après vérification SHA256 des sources originales.
- Suppression du second PyBuffer_Release() dans _set_alpn_protocols().
- Motif regex corrigé pour accepter la ligne vide entre les instructions.
- Correctif également appliqué aux sources de travail déjà extraites.
- git diff --check : PASS.
- Un seul fichier suivi modifié, NON COMMITÉ.

Source de travail corrigée :

    C:\padit-build-kit\runtime\openssl\work\W32-1911a18b74c44fd1910dcb6a9b566cd7\python-source\Python-2.7.18\Modules\_ssl.c

### Reprise obligatoire — W32-H57

Objectif immédiat :

1. Recompiler uniquement _ssl.c et rééditer les liens de _ssl.pyd.
2. Utiliser MSVC 2022 x86 et les bibliothèques OpenSSL 3.5.9 déjà construites.
3. Tester le nouveau module dans un environnement isolé sur VM106.
4. Rejouer le reproducer ALPN H51 : code retour 0 attendu.
5. Rejouer HTTPS urllib3 et vérifier l'absence de crash natif.
6. Investiguer séparément load_default_certs() et le magasin Windows.
7. Après validation, intégrer le correctif au runtime, reconstruire le setup et retester VM107.

Contraintes :

- NE PAS reconstruire OpenSSL 3.5.9 ni relancer ses 4283 tests.
- NE PAS reconstruire cryptography ou le produit complet à ce stade.
- NE PAS modifier le runtime W32 gelé avant validation du module.
- NE PAS perdre la modification Git non commitée du constructeur 02.
- Préserver les artefacts signés et les résultats déjà validés.
- Pas de nettoyage automatique des répertoires de VM106.

État final : W32 GUI PASS ; W32 SERVICE FAIL ; ALPN PATCH APPLIQUÉ MAIS NON ENCORE COMPILÉ.

## W32-H57-AO - Cloture SSL / TLS Windows

Date : 2026-11-06
Branche : feature/w32-openssl-3.5.9
Commit de base : 9e7b57879

### 1. Contexte

- Python 2.7.18 x86 conserve son runtime VC9 / MSVCR90.
- OpenSSL 3.5.9 x86 : build MSVC 2022 deja valide.
- cryptography 3.3.2 : build existant preserve.
- Extension _ssl.pyd : compilation MSVC 2022 x86.
- Aucun rebuild complet OpenSSL/cryptography pendant H57.

### 2. Defauts corriges

H55-F :
- Suppression d'un PyBuffer_Release redondant dans
  _set_alpn_protocols().

H57-AD2 :
- Correction de trois appels PyMem_FREE en PyMem_Free.
- Un appel dans le destructeur NPN.
- Un appel dans le destructeur ALPN.
- Un appel dans le remplacement des protocoles ALPN.
- Objectif : eviter la liberation d'allocations Python
  par le CRT MSVC 2022.

### 3. Diagnostic natif

- Crash initial : 0xC0000005.
- WinDbg CDB x86 : HEAP_CORRUPTION.
- Pile : _ssl.pyd -> ucrtbase!free -> ntdll!RtlFreeHeap.
- Cause identifiee : incompatibilite des allocateurs
  pour les buffers NPN/ALPN.
- Dump de diagnostic conserve dans H57/crash-dumps.

### 4. Validations

- H57-AD3 : correctifs source PASS.
- H57-AE : compilation _ssl.pyd PASS.
- H57-AF : 10/10 tests HTTPS PASS, exit code 0.
- H57-AH : integration constructeur PASS.
- H57-AI : validation statique constructeur PASS.
- H57-AK : certificat serveur inspecte.
- H57-AL : certificat PEM de test exporte.
- H57-AM4 : HTTPS CERT_REQUIRED, HTTP 200, PASS.
- H57-AN : mauvais nom DNS correctement rejete, PASS.

SHA256 source _ssl.c corrige :
934F53355AAF582C3A5E6C8FB2D46A7997D1CED60A1BB2C18655A249C92063F0

### 5. TLS laboratoire

Serveur : waptworm
Identite TLS : waptdev.genevoix-signoret-vinci.fr.lan
Certificat autosigne, explicitement approuve pour le test.
Verification du nom effectuee avec assert_hostname.
Aucune modification des magasins de certificats Windows.
Ne pas generaliser cette configuration au produit.

### 6. Etat et reprise

- Correctifs integres dans tools/02-build-windows-runtime.ps1.
- WAPT_CHECKPOINT.md conserve comme reference.
- Deux fichiers Git modifies, aucun commit demande.
- Anciens binaires et artefacts conserves.
- Validation globale du runtime encore a effectuer.
- Python 2.7 / VC9 reste une dependance technique.
- Prochaine action : reprendre la feuille de route W32
  sans reconstruire OpenSSL ni cryptography.

Statut : W32-H57-AN PASS / H57 cloture sur perimetre teste.
## W32-H60 — Clôture OpenSSL 3.5.9 Windows x86 / VM107 (2026-11-06)

Statut : PASS — validation fonctionnelle sur VM107.

### Correctifs intégrés

- H55-F : suppression du double PyBuffer_Release dans CPython _ssl.c.
- H57-AD2 : remplacement des libérations PyMem_FREE incorrectes par PyMem_Free, pour la compatibilité VC9 / UCRT.
- H60 : PADIT-COMPAT-PY27-OPENSSL35-003, conversion DER vers PEM pour le chargement des certificats Windows dans Lib/ssl.py.
- Les correctifs sont intégrés dans tools/02-build-windows-runtime.ps1.
- Contrôle Authenticode des exécutables Lazarus intégré dans tools/03-build-windows-product.ps1.

### Livrable Windows

- Version : 1.8.3.7687.
- Runtime : C:\padit-runtime-1.8.3-W32-H60
- Produit : C:\padit-product-1.8.3-W32-H60
- Installateur : waptsetup\waptsetup.exe
- Signature Authenticode : Valid.
- SHA256 : EDAEC40AA0FB900DE2B7495567697DB7281DF9C69102B414E2F03E1BFEF5CCAC

### Validation VM107

- Installation par-dessus la version précédente : PASS.
- Chargement des certificats Windows CA/ROOT : PASS.
- urllib3 et requests avec le correctif DER vers PEM : HTTP 200.
- Console PADIT : PASS.
- Edition des profils VM104 et VM107 : PASS.
- Reachable VM107 : PASS.
- WAPTService sous NSSM : Running.
- Processus waptpython.exe : présent.
- W32-H60-L : aucun crash natif récent détecté ; aucune erreur SSL détectée dans les dernières lignes du journal.

### Dette de compatibilité

Les adaptations Python 2.7 / OpenSSL 3.5.9 doivent rester identifiables et réévaluables lors d'une migration Python 3 / modernisation de la chaîne Windows.

Ne pas supprimer ces correctifs sans tests de régression sur la nouvelle chaîne.

### Reprise

- Reprendre l'inventaire et la remédiation des CVE restantes.
- Ne pas recommencer les validations H55-H60 acquises.
- Aucun commit créé à cette étape.

## W32-H66-Y — OpenSSL 3.5.9 / cryptography 3.3.2

Date : 2026-11-09

### Debian Bookworm — Serveur

- OpenSSL 3.5.9 LTS construit et valide, installation isolee.
- Prefixe : /tmp/padit-h65-openssl-3.5.9
- Runtime : /tmp/padit-h65-server-runtime
- Python 2.7.18 et cryptography 3.3.2 lies a OpenSSL 3.5.9.
- Verification native : _ssl.so, _hashlib.so, _openssl.so PASS.
- Build serveur : code retour 0, tests constructeur PASS.
- CVE-2023-23931 : PASS.
- CVE-2026-26007 : garde SECT et ECDH PASS.
- Runtime historique et OpenSSL systeme Debian preserves.

### Windows x86 — VM106

- MSVC 2022 x86, Python 2.7.18, OpenSSL 3.5.9.
- Build wheel cryptography 3.3.2 : PASS.
- Wheel : C:\\padit-h66-cryptography-wheel\\dist\\cryptography-3.3.2-cp27-cp27m-win32.whl
- SHA256 : 8E07C0D74EDC7A7A8D84BA01E8B92419B93D22DA1ACB1A32AC3EA6D389E7B8CB
- Installation isolee et extension native : PASS.
- CVE-2023-23931 : PASS.
- CVE-2026-26007 : garde SECT et ECDH PASS.
- ECDH P-256 : PASS.
- Runtime H60 original et executables signes preserves.

### Git

- Branche : release/1.8.3
- Commit 509442da : integration des backports cryptography.
- Commit 295f9545 : constructeur serveur OpenSSL 3.5.9 isole.
- Les deux commits sont publies sur GitHub.

### Securite — Travaux restants

- 11 alertes Dependabot cryptography encore ouvertes.
- #23 et #63 : correctifs valides sur Bookworm serveur et Windows x86.
- #173 : backport existant, validation serveur acquise.
- #39 et #68 : justification technique a finaliser.
- #24, #29, #30, #34, #40, #75 : qualification OpenSSL a documenter.
- Les alertes concernent requirements-agent.txt.
- Agent Unix et deploiement Windows complet non valides avec ce nouveau lot.
- Ne pas fermer les alertes sans preuves adaptees a leurs cibles.
- Aucun rebuild supplementaire du serveur prevu pour ces deux correctifs.


## W32-H68-E — Qualification cryptography / OpenSSL

Date : 2026-11-09
Branche : release/1.8.3
Commit de reference : 50047dcc

### W32-H67 — Alertes cryptography

- #23 / CVE-2023-23931 : correctif update_into valide sur
  Bookworm serveur et Windows x86.
- #39 / CVE-2023-50782 : implicit rejection RSA PKCS#1 v1.5
  valide fonctionnellement sur Bookworm H67-D et Windows H67-E,
  avec OpenSSL 3.5.9. Aucun audit temporel exhaustif.
- #63 / CVE-2026-26007 : protection SECT/ECDH validee
  sur Bookworm serveur et Windows x86.
- #68 / CVE-2026-34073 : verification DNS moderne absente.
  Le module cryptography.x509.verification est une implementation
  PADIT sans PolicyBuilder ni ServerVerifier.
  waptcrypto.py utilise egalement pyOpenSSL X509StoreContext.
  Non-applicabilite probable aux chemins examines ;
  audit global des validations TLS non effectue.
- #173 / CVE-2023-49083 : backport existant ;
  preuves de validation a consolider.

### W32-H68 — Alertes OpenSSL embarque

Alertes : #24, #29, #30, #34, #40, #75.

- Les avis concernent OpenSSL embarque dans les wheels
  cryptography officielles.
- PADIT utilise des builds cryptography specifiques,
  lies a OpenSSL 3.5.9.
- H68-B : liaisons natives Bookworm verifiees.
- H68-C : executable et bibliotheques OpenSSL 3.5.9 PASS.
- Prefixe : /tmp/padit-h65-openssl-3.5.9
- Bibliotheques : lib64/libssl.so.3 et lib64/libcrypto.so.3.
- Liaisons Python : _ssl.so, _hashlib.so et _openssl.so PASS.
- Windows H66 : wheel x86 construite et validee avec
  OpenSSL 3.5.9 ; SHA256 documente dans H66-Y.

### Limites et decisions

- Les 11 alertes Dependabot restent ouvertes.
- Elles concernent requirements-agent.txt.
- Les preuves H65/H66 ne prouvent pas le deploiement
  de ces versions dans tous les agents distribues.
- Agent Unix : validation du nouveau runtime non effectuee.
- Windows : integration de la wheel H66 au produit non validee.
- Ne pas cloturer les alertes sans couverture suffisante.
- Aucun rebuild OpenSSL ou cryptography requis pour
  les controles H67/H68 deja valides.

## W32-H70-R — Integration Windows cryptography H66

Date : 2026-11-09
Reference Git : release/1.8.3 / d920e58b

### H69 — Audit constructeur Windows

- tools/02-build-windows-runtime.ps1 inspecte sur VM106.
- Les quatre patchs cryptography 3.3.2 sont appliques.
- La wheel x86 reconstruite est installee avec --force-reinstall.
- Les controles natifs et OpenSSL 3.5.9 sont integres.
- Aucun changement du constructeur necessaire pour cette integration.
- Aucun rebuild OpenSSL realise pendant H69/H70.

### H70 — Validation runtime Windows

- Source : C:\padit-runtime-1.8.3-W32-H60
- Copie isolee : C:\padit-runtime-1.8.3-W32-H70
- Wheel H66 installee dans H70 avec verification SHA256.
- SHA256 : 8E07C0D74EDC7A7A8D84BA01E8B92419B93D22DA1ACB1A32AC3EA6D389E7B8CB
- H70-M : Python 2.7 / OpenSSL 3.5.9 PASS.
- H70-N : installation wheel H66 PASS.
- H70-O : extension native et X509 PADIT PASS.
- H70-P : SECT, ECDH P-256, update_into et RSA PASS.
- H70-Q : imports cryptography, X509, waptcrypto, common PASS.
- Runtime H60 original preserve.
- Produit complet et installateur signe non revalides avec H70.

### Nettoyage VM106

- 39 anciens environnements de validation/jalons supprimes
  apres controles et confirmation utilisateur.
- Espace libre : 8.03 Go au debut, 14.22 Go apres nettoyage.
- Worktrees Git, sources, constructeurs et references recentes preserves.

### Suite

- Integrer le runtime corrige dans un nouveau build produit Windows.
- Valider les executables et signatures Authenticode.
- Maintenir les 11 alertes Dependabot ouvertes jusqu'a
  justification suffisante pour les agents distribues.
- Agent Unix : chantier de validation toujours gele.

## W32-H71-V — Validation produit Windows 1.8.3.7694

Date : 2026-11-09
Reference Git initiale : release/1.8.3 / 45d6f0c5

### Construction VM106

- Runtime H70 avec wheel cryptography H66 corrigee.
- Constructeur : tools/03-build-windows-product.ps1.
- Build produit signe : PASS.
- Version : 1.8.3.7694.
- Installateur : C:\padit-product-1.8.3-W32-H71\waptsetup\waptsetup.exe
- SHA256 installateur :
  B924F4048CF0E3981A2CCEC70D7846E0CD2EB70B9B5ED8030D2A5C9E31DFFD8C
- Signature Authenticode installateur : Valid.
- Signature Authenticode waptconsole.exe : Valid.
- SHA256 waptconsole.exe :
  31BCBB55361F11722AFC03D4A50EC7481F97A0C193D8570743D3020E6E3A31FB
- Garde-fou Authenticode H58-Q confirme dans le constructeur.

### Installation VM107

- Mise a niveau 1.8.3.7687 vers 1.8.3.7694 : PASS.
- SHA256 de l'installateur transfere : PASS.
- Authenticode sur VM107 : Valid.
- WAPTService : Running / Automatic.
- wapt-get.exe : 1.8.3.7694.

### Validation cryptographique VM107

- Python 2.7.18 x86 : PASS.
- OpenSSL 3.5.9 SSL et backend : PASS.
- cryptography 3.3.2 et extension native : PASS.
- Compatibilite X509 PADIT : PASS.
- CVE-2026-26007 SECT public key / ECDH : PASS.
- ECDH P-256 : PASS.
- CVE-2023-23931 buffer immutable / writable : PASS.
- CVE-2023-50782 RSA implicit rejection : PASS.
- Code retour des tests : 0.

### Limites

- Tests fonctionnels metier complets non effectues.
- Agent Unix toujours gele.
- 11 alertes Dependabot toujours ouvertes :
  qualification finale selon couverture effective des cibles.
- H60, H66 et H70 preserves.

## W32-H73 — Agent Unix Bookworm OpenSSL 3.5.9

Date : 2026-11-09
Base Git : release/1.8.3 / cef21e39

### Runtime H73

- Runtime : /tmp/padit-h73-agent-runtime
- Build : /tmp/padit-h73-agent-build
- OpenSSL reutilise : /tmp/padit-h65-openssl-3.5.9
- Python 2.7.18 : PASS
- OpenSSL 3.5.9 exclusif : PASS
- cryptography 3.3.2 corrigee : PASS
- Integrite modules natifs : PASS
- RPyC security : 2/2 PASS
- Cohérence pip : PASS
- Build H73-F : exit 0

### Tests cryptographiques H73-G

- CVE-2026-26007 SECT public key / ECDH : PASS
- ECDH P-256 : PASS
- CVE-2023-23931 update_into : PASS
- CVE-2023-50782 RSA implicit rejection : PASS
- Code retour : 0

### Packaging Debian

- Constructeur : tools/03-build-unix-product.sh
- Correction : RPATH portable de bin/python2.7
- Paquet : tis-waptagent_1.8.3.7494+unixpilot1_amd64.deb
- Repertoire : /tmp/padit-h73-agent-products-r
- SHA256 :
  d87c463e84ca6bb27a58892335162c641945e9ea189ce7ef400ab795ddeb7b3f
- OpenSSL 3.5.9 prive embarque : PASS
- Relocalisation de quatre ELF : PASS
- Audit H73-T : exit 0
- Aucun paquet installe sur le serveur.

### Decision

- Construction et packaging Unix : VALIDES.
- Installation et tests fonctionnels : NON EFFECTUES.
- Agent Unix de nouveau GELE.
- Conserver les preuves H73 pour la qualification Dependabot.

## W32-H74 — Cloture Dependabot cryptography

Date : 2026-11-09
Branche : release/1.8.3
Base : 337863c6

### Resultat GitHub

- 11 alertes cryptography traitees.
- 0 alerte Dependabot ouverte apres verification via gh api.
- Dismissed / fix_started :
  #23, #24, #29, #30, #34, #39, #40, #63, #75, #173.
- Dismissed / not_used :
  #68 (CVE-2026-34073).

### Justifications techniques

- OpenSSL 3.5.9 utilise dans les constructions PADIT.
- Windows VM107 : agent 1.8.3.7694 installe et teste.
- Unix Bookworm H73 : runtime et paquet Debian valides.
- CVE-2023-23931 : regression update_into PASS.
- CVE-2023-50782 : comportement RSA PASS.
- CVE-2026-26007 : SECT guards PASS.
- CVE-2023-49083 : PKCS7 DER/PEM PASS Windows et Unix.
- CVE-2026-34073 : API modernes de verification absentes
  des runtimes Windows et Unix ; audit sources PASS.

### Reserves

- La cloture Dependabot est administrative et documentee.
- cryptography==3.3.2 demeure dans les manifests.
- Les correctifs internes ne sont pas reconnus
  automatiquement par l'analyse de versions Dependabot.
- Agent Unix : pas de validation fonctionnelle apres installation.
- Audit general des chemins de verification TLS non effectue.
- Agent Unix H73 gele apres validation du packaging.

### Suite PADIT

- Reprendre la modernisation FPC/Lazarus avant release 1.8.3.
- Conserver OpenSSL 3.5.9 comme reference.
- Migration Windows x64 et Python 3 ulterieures.

## W33 — Modernisation Lazarus / FPC — Validation de compilation

Date : 2026-11-10
Branche : feature/w33-lazarus-modernization
Commit PADIT : 4dc0207dd

### Objectif

Valider PADIT Community avec Lazarus 4.8 / FPC 3.2.2,
en conservant Lazarus 1.8.2 / FPC 3.0.4 comme référence historique.

### Corrections

- Compatibilité Lazarus des sous-modules Community.
- BGRacontrols : remplacement de CompareMethods, commit 5eacc700.
- WaptSelf : remplacement de GetDefaultLang par GetWaptSelfLanguage.
- Commit PADIT : 4dc0207dd.
- Compilation WaptSelf avec les deux chaînes : PASS.

### Build A — Historique

- Version : 1.8.3.7701.
- Lazarus 1.8.2 / FPC 3.0.4.
- Installateur signé : PASS.
- Taille : 27094944 octets.
- SHA256 : BBC99DFF39D53CBF681474CE4A676850395CDE840F420EBE27F4061B1792410C.

### Build B — Actualisé

- Version : 1.8.3.7703.
- Lazarus 4.8 / FPC 3.2.2.
- Installateur signé : PASS.
- Authenticode : PASS.
- Taille : 28036544 octets.
- SHA256 : ABA61C8289B2D8CDC67B2CD5E8755153D32B5E89234F058CD1A03C4415FC8B31.
- Écart A/B : +941600 octets (+3,48 %).
- Comparaison indicative : révisions Git différentes.

### Ressources WaptSelf

- 14 PNG présents : PASS.
- 14 références LPI : PASS.
- 14 ressources RCDATA embarquées : PASS.
- Compilation forcée N223 : PASS, 0 message PNG.
- Origine exacte des messages initiaux non définitivement établie.

### Décision

- Compilation Lazarus 4.8 / FPC 3.2.2 : VALIDÉE.
- Build B 7703 : référence technique conservée.
- Tests fonctionnels B 7703 sur VM107/VM104 : NON EFFECTUÉS.
- Release 1.8.3 : NON ENCORE VALIDÉE.
- OpenSSL 3.5.9 : référence cryptographique.
- Migration Windows x64 et Python 3 : ultérieure.
- Modifications Git préexistantes à préserver :
  submodules/pltis_lazarus-exception-logger et packagefiles.xml.

## W33-N263/N264 - SOGrid Lazarus 4.8

Date : 2026-11-12
Branche : feature/w33-lazarus-modernization
HEAD PADIT : c28936d44
Commit SOGrid : 64cb5e3
Version validee : 1.8.3.7705

### Contexte

- Windows x86.
- Lazarus 4.8 / FPC 3.2.2.
- VM106 : construction.
- VM107 : tests Windows 11.
- Build B 1.8.3.7703 : compilation et installation PASS.
- Build B : validation fonctionnelle console FAIL.
- Popup "Division by zero" lors des premieres interactions.

### Investigations W33-N263

- GDB configure sur VM107 avec symboles externes.
- SIGFPE observes dans laztracer.pas:58.
- Message : Invisible menu item:  (-).
- Pile : TSOGrid.FillMenu -> TMenuItem.Handle ->
  TWin32WSMenuItem.AttachMenu.
- Breakpoint FPC_HANDLEERROR non atteint lors de la popup.
- GridHostsChange atteint apres validation de la popup.
- Analyse statique SOGrid / VirtualTreeView effectuee.
- ChangeDelay=50 : notification OnChange differee.
- Reproductions : premier clic host, premier retour Inventory,
  premiers clics droits sur plusieurs grilles.
- Les erreurs ne se reproduisaient pas lors des interactions
  suivantes.

### Cause probable

- TSOGrid.DoEnter appelle FillMenu.
- FillMenu construit les menus lors du premier focus.
- AddItem accedait a AMI.Handle immediatement.
- FMenuFilled est positionne a True dans finally.
- Ce mecanisme correspond aux exceptions et au comportement
  non repetitif observes.
- Causalite fortement soutenue par comparaison Build B/C.

### Correctif W33-N264

Sous-module : submodules/pltis_sogrid
Commit : 64cb5e3

- Remplacement des champs HMENU par TMenuItem.
- AddItem retourne TMenuItem au lieu de HMENU.
- Suppression de l'acces anticipe AMI.Handle.
- Comparaisons HMUndo/HMRevert adaptees a nil.
- 12 lignes modifiees.
- Correctif publie sur le fork pltis_sogrid.
- Gitlink PADIT actualise : c28936d44.

### Build C

- Version : PADIT Community 1.8.3.7705.
- Lazarus 4.8 / FPC 3.2.2 x86.
- Compilation complete : PASS.
- Signature Authenticode : PASS.
- Installateur valide : PASS.
- Taille : 28036408 octets.
- SHA256 :
  29FF98BE4DE665CEA55FBC02BB335A85DE84453B02577839ADD2E57DE3C21546.

### Validation VM107

- Installation et lancement : PASS.
- Premier clic host : PASS.
- Premier clic droit Inventory : PASS.
- Premier clic droit Depot prive : PASS.
- Premier clic droit troisieme onglet : PASS.
- Retour sur Inventory : PASS.
- Deuxieme utilisation menus : PASS.
- Total : 6/6 PASS.

### Verification GDB Build C

- Executable 1.8.3.7705 et symboles correspondants valides.
- SHA256 executable :
  4177BD4E303CB6752E14B888C4EBDE8602A4DECC03D0012D4EB377AA218ABFF5.
- SHA256 symboles :
  6B73CB938415654B246C16C1C6FAD0448A69A37D7BA81C0C0BF685318393BD1F.
- Exception Invisible menu item non observee dans le
  scenario teste.
- Aucun SIGFPE menu observe pendant ce controle.
- Avertissement Windows nlansp_c.dll distinct.

### Decision

- Correctif SOGrid : VALIDE fonctionnellement sur VM107.
- Build C 7705 : nouvelle reference Windows x86 Lazarus 4.8.
- Validation generale du produit : encore necessaire.
- Release 1.8.3 : NON ENCORE VALIDEE.
- OpenSSL 3.5.9 : conserver.
- Ne pas reconstruire OpenSSL/cryptography.
- Preserver les modifications preexistantes :
  pltis_lazarus-exception-logger et packagefiles.xml.
- Windows x64 et Python 3 : chantiers ulterieurs.


## W33-N275 - Cloture RC2 - 2026-11-13

### ETAT GENERAL
- Projet : PADIT Community 1.8.3
- Branche : release/1.8.3
- Release HEAD : d58cb63f2360727257e1d99d8d17d75c3c82b2bd
- SOGrid : e65c40fef4b78a43722c2b3daf40501021a7b58c
- Build Windows RC2 : 1.8.3.7717
- Validation VM107 : 3/3 PASS
- Prochaine reprise : lundi 2026-11-16

### WINDOWS RC2 - BUILD ET SIGNATURE
- Constructeur : tools/03-build-windows-product.ps1
- Source : C:\git\padit-release-183
- Runtime : C:\padit-runtime-1.8.3
- Python build : C:\padit-build-python2\Scripts\python.exe
- Lazarus : C:\lazarus-4.8
- FPC : 3.2.2 x86
- Worktree : C:\padit-build-worktree-rc2
- PCP : C:\padit-build-lazarus-pcp-rc2
- Produit : C:\padit-product-rc2
- Setup : C:\padit-product-rc2\waptsetup\waptsetup.exe
- Version : 1.8.3.7717
- Taille : 28037752 octets
- SHA256 : 380E3BDE8210555D9665C915CE31D3CB1A155A2F066E4F38DE42DB311D1ED85C
- Compilation Inno Setup : PASS
- Signature Authenticode : PASS
- Validation finale du constructeur : PASS
- RC1 1.8.3.7716 conservee.

### CORRECTION SOGRID - PASS
- Regression observee depuis WAPT 1.8.2.7402.
- WAPT officiel 1.8.2.7393 affichait les colonnes en francais.
- Cause probable confirmee par la correction fonctionnelle :
  propriete Text heritee en String au lieu de TCaption.
- Restauration de Text: TCaption et des accesseurs GetTitle/SetTitle.
- SOGrid compile sous Lazarus 4.8 / FPC 3.2.2 : PASS.
- Commit SOGrid : e65c40f
- Branche distante : feature/padit-translatable-captions
- Depot : https://github.com/maxcarpone/pltis_sogrid
- Commit d'integration Release : d58cb63f
- Validation visuelle VM107 : PASS.
- En-tetes francais : Joignable, Machine, Systeme d'exploitation, etc.

### CORRECTION WINDOWS 11 - PASS
- Correctif keyfinder.py integre par le constructeur.
- Validation VM107 : Windows 11 Pro 25H2 (26200.9974).
- La console n'affiche plus Windows 10 Pro pour VM107.
- Resultat : PASS.

### ACTIONS DISTANTES - PASS
- Cause initiale des actions grisees : certificat personnel de la console.
- Certificat restaure, sans modification des controles de securite.
- Actions distantes reactives : PASS.
- Compilation d'agent depuis la console : PASS.
- Validation sur RC2 : PASS.

### ETAT GIT A PRESERVER
- Release HEAD : d58cb63f.
- SOGrid e65c40f : commite et publie.
- tools/03-build-windows-product.ps1 :
  modification locale de 36 lignes liee a keyfinder.py,
  encore NON COMMITEE.
- Ne pas perdre cette modification.
- Verifier et commiter proprement apres validation.
- Ne pas supprimer les environnements RC1/RC2 sans decision explicite.
- Ne pas reconstruire Python/OpenSSL inutilement.

### ESPACE DISQUE VM106
- Cinq anciens worktrees W33 A/B/C supprimes proprement avec Git.
- Sauvegardes des differences : C:\padit-w33-worktrees-backup
- Espace disponible apres nettoyage : 7,96 Go,
  mesure AVANT la nouvelle compilation RC2.
- Rationalisation future des builds :
  Environment / Runtime / Build.
- Eviter la proliferation des copies de worktrees et produits.

### REPRISE LUNDI 2026-11-16 - PRIORITE INNO SETUP
- Moderniser Inno Setup vers 7.1.1 x64.
- Installateur deja telecharge par l'utilisateur.
- Identifier sa localisation exacte sur VM106.
- Installer/tester de maniere isolee, conserver l'ancienne version.
- Verifier compatibilite des fichiers wapt.iss,
  common.iss et services.iss.
- Verifier les changements de comportement Inno Setup 7.
- Preserver les controles des signatures Authenticode.
- Construire un nouvel installateur de test dans un
  emplacement controle, sans ecraser RC2.
- Valider signature, installation, desinstallation et
  fonctions Community.
- Traiter ulterieurement les avertissements de traduction
  allemande et les variables Inno Setup inutilisees.

### POINTS DE VIGILANCE
- Ne pas modifier les runtimes Python/OpenSSL valides.
- Ne pas perdre les modifications locales des worktrees actifs.
- Les anciennes erreurs TLS Socket.IO et de confiance des depots
  ne sont pas declarees definitivement resolues.
- Ne pas confondre certificat personnel de console,
  certificat TLS serveur et certificats de signature des paquets.
- Poursuivre les validations PASS/FAIL, une etape a la fois.

### PHRASE DE REPRISE
Reprise PADIT W33-N275, lundi 16 novembre 2026.
RC2 1.8.3.7717 validee sur VM107 : 3/3 PASS.
Reprendre le chantier Inno Setup 7.1.1 x64 depuis ce checkpoint.

---

## W109-83 — CLOTURE CVE SOUP SIEVE / DNSPYTHON (2026-11-19)

### CONTEXTE
- PADIT Community 1.8.3, branche release/1.8.3.
- VM109 Windows x86, compte Maintenance.
- Debian Bookworm : waptworm, /git/paditdev.
- Architecture Windows : C:\padit-01-kit, C:\padit-02-tools,
  C:\padit-03-runtime, C:\padit-04-product.
- Les acquis BuildKit v1.0.0 restent valides : ne pas refaire
  les telechargements et controles SHA256 deja realises.

### GIT
- 1655673f : Backport dnspython CVE-2026-128089 for Python 2.7.
- 66541274 : Backport Soup Sieve 1.9.6 CVE-2026-126190 through 126193.
- Sept commits locaux publies sur origin/release/1.8.3.
- HEAD publie : 66541274.
- Synchronisation Debian Bookworm : fast-forward effectue.
- VM109 : tools/02-build-windows-runtime.ps1 conserve des
  modifications locales non commitees de Codex. A PRESERVER.
- waptworm : avertissement d'acces au sous-module
  submodules/pltis_sogrid (d58cb63f) pendant le pull.
  Le fast-forward du depot principal a reussi.

### SOUP SIEVE 1.9.6
- Quatre nouveaux correctifs : CVE-2026-126190 a 126193.
- Patch et tests integres aux constructeurs Windows et Unix.
- Modules corriges : css_parser.py et css_match.py.
- Windows x86 : 7/7 nouveaux tests PASS.
- Windows x86 : 6/6 tests historiques W16 PASS.
- Debian Bookworm Python 2.7, copie isolee W25 :
  7/7 nouveaux tests PASS et 6/6 historiques PASS.
- Runtime Windows existant : deux modules corriges installes,
  13/13 tests PASS directement sur le runtime.
- Sauvegardes des modules Windows originaux conservees.
- Reproductibilite complete des constructeurs non encore validee.

### DNSPYTHON 1.16.0
- CVE-2026-128089, module dns/rdtypes/IN/WKS.py.
- Patch applique et teste sur une copie isolee Windows.
- 6/6 tests PASS sur copie isolee.
- Module WKS.py corrige installe dans le runtime Windows x86.
- 6/6 tests PASS directement sur le runtime autonome.
- Sauvegarde du WKS.py original conservee.
- Reproductibilite du constructeur non encore validee.

### DEPENDABOT
- Soup Sieve : alertes #192, #193, #194, #195 dismissed.
- dnspython : alerte #196 dismissed.
- Justification : fix_started, retroportages documentes.
- Reponses API GitHub confirmees le 2026-11-19.
- Aucun controle redondant necessaire.

### ETAT ET REPRISE
- W109-83X : PASS, cloture des cinq alertes.
- Total : 26 tests Soup Sieve PASS (Windows + Unix),
  plus 6 tests dnspython PASS sur runtime Windows.
- Conserver les travaux W33/VM106 et leurs checkpoints.
- Ne pas reconstruire Python/OpenSSL inutilement.
- Ne pas supprimer les copies de test et sauvegardes
  sans decision explicite.
- Reprise suivante : poursuivre la validation de la chaine
  de construction PADIT, puis les priorites RC1 restantes.

---

## W109-85 - VALIDATION CHAINE WINDOWS COMPLETE
Date : 2026-11-19
Projet : PADIT Community 1.8.3 Windows x86
Machine : VM109 / compte Maintenance

### ARCHITECTURE VALIDEE
- C:\padit-01-kit : BuildKit v1.0.0 valide.
- C:\padit-02-tools : outils installes.
- C:\padit-03-runtime : runtime initial conserve.
- C:\padit-03-runtime-validation : nouveau runtime valide.
- C:\padit-04-product : livrables Product.
- Constructeur 01 : PASS + idempotence PASS.
- Constructeur 02 : construction complete PASS.
- Constructeur 03 : premier assemblage Product PASS.
- Aucun besoin de reconstruire Python/OpenSSL.

### CONSTRUCTEUR 02
- Commit f66ebecf publie sur release/1.8.3.
- Modernisation par Codex integree.
- Espace temporaire isole via RuntimeWork.
- Construction Windows x86 avec OpenSSL 3.5.9.
- Python 2.7.18 / cryptography 3.3.2.
- Tests autonomes RSA, X509 et TLS 1.2 PASS.
- Chargement des DLL OpenSSL depuis le runtime PASS.
- Runtime de validation conserve.
- Validation fonctionnelle complete du constructeur : PASS.

### CONSTRUCTEUR 03
- Worktree experimental :
  C:\Users\Maintenance\PADIT\Worktree-Product-W109
- Detached HEAD : f66ebecf.
- Sous-modules Community initialises.
- 16/16 gitlinks verifies : PASS.
- Suppressions indexees restaurees dans les sous-modules
  concernes sans nettoyage general.
- Sous-module Enterprise exclu.
- Runtime utilise : C:\padit-03-runtime-validation.
- Assemblage Product termine : PASS.
- Compilation Inno Setup reussie.
- Build number : 7735.
- Installateur :
  C:\padit-04-product\waptsetup\waptsetup.exe
- FileVersion / ProductVersion : 1.8.3.7735.
- ProductName : PADITSetup.
- Taille : 38428010 octets.
- SHA256 :
  AC3B1DDB9863B92610BC9897564E3C25DE0C83F7D8DDB340FC7351EDD37309CD
- Validation finale du fichier : PASS.
- Installateur NON SIGNE : build de validation uniquement.
- Pas de validation installation/desinstallation encore realisee.

### SECURITE
- Soup Sieve : 26/26 tests Windows + Unix PASS.
- dnspython : 6/6 tests Windows PASS.
- Alertes Dependabot #192 a #196 dismissed.
- Commits de securite publies.
- Voir section W109-83 pour les details.

### ETAT GIT
- Branche principale : release/1.8.3.
- Dernier commit publie : f66ebecf.
- Ne pas pousser sans accord explicite.
- Worktree Product experimental a conserver.
- Ne pas modifier ni nettoyer les worktrees W33 sur VM106.

### REPRISE DEMAIN - W109-86
Priorite : validation fonctionnelle du produit 1.8.3.7735.

1. Preparer un environnement Windows de test isole.
2. Preserver les installations et validations RC1/RC2.
3. Examiner la politique de signature pour le build de test.
4. Tester installation et desinstallation.
5. Tester le demarrage des composants Community.
6. Tester la console, les interactions avec les hotes
   et les fonctions essentielles.
7. Documenter les resultats PASS/FAIL.
8. Corriger uniquement les blocages constates.

### CONTRAINTES
- Aucun rebuild inutile des constructeurs 01 et 02.
- Aucun nouveau controle du BuildKit archive.
- Aucun nettoyage non autorise.
- Ne pas confondre build non signe et release signee.
- Ne pas declarer RC1 validee avant tests fonctionnels.
- Preserver les travaux Lazarus W33/VM106.
- Preserver les anciens produits RC1/RC2.
- Une etape utile a la fois.

### PHRASE DE REPRISE
Reprise PADIT W109-86.
Chaine Windows x86 01/02/03 validee sur VM109.
Build Community 1.8.3.7735 non signe disponible.
Preparer les tests d'installation sans ecraser RC1/RC2.

## W109-88B14 — SOGrid / Editeur de groupes — CLOTURE PASS (2026-11-20)

### Correctifs
- SOGrid : restauration de Coller / Ctrl+V pour les grilles avec OnBeforePaste.
- Editeur de groupes : Ctrl+Suppr associe aux actions existantes de retrait des dependances et conflits.
- Suppression generique Delete selected rows volontairement non restauree.
- Correctif W33 des menus Win32 preserve.

### Commits publies
- PADIT release/1.8.3 : 2eb476de
- SOGrid feature/padit-sogrid-paste : 2ac5f19
- Gitlink SOGrid : e65c40fe -> 2ac5f19

### Validations
- Lazarus 4.8 / FPC 3.2.2 Windows x86 : PASS.
- Authenticode Thouet Software Code Signing : PASS.
- VM107 : affichage Coller / Ctrl+V : PASS.
- VM107 : copier/coller entre groupes de paquets : PASS.
- VM107 : menu contextuel sans exception W33 : PASS.
- VM107 : affichage Enlever / Ctrl+Suppr : PASS.

### Incident de compilation resolu
- Le profil Lazarus partage reference initialement SOGrid dans Worktree-Product-W109.
- Lien SOGrid repointe vers le depot Maintenance.
- Paquet SOGrid recompile, puis console reconstruite et signee.
- Aucun nouveau worktree necessaire.

### Suite
- Reprendre les autres points ouverts de l'audit W109-88.
- Ne pas refaire les validations acquises.
- Conserver les branches SOGrid existantes en attendant une revue Git dediee.

## W109-88C — Correction export CSV SOGrid (2026-11-20)

### Correctif
- Restauration du guillemetage des champs et en-tetes CSV.
- Doublement des guillemets internes.
- Gestion des valeurs absentes, null et vides.
- Conservation du separateur tabulation et de l'encodage UTF-8.
- Aucun changement des menus ou du copier/coller W109-88B14.

### Commits publies
- SOGrid feature/padit-sogrid-paste : aa58bda
- PADIT release/1.8.3 : 018ac74b
- Gitlink SOGrid : 2ac5f19 -> aa58bda

### Validations
- Compilation SOGrid Lazarus 4.8 / FPC 3.2.2 : PASS.
- Compilation waptconsole.exe Windows x86 : PASS.
- Signature Authenticode : PASS.
- VM107 : export standard dans ONLYOFFICE : PASS.
- VM107 : en-tetes et valeurs guillemetes : PASS.
- VM107 : champs vides et accents UTF-8 : PASS.
- Guillemets internes, tabulations et retours a la ligne : validation statique uniquement.

### Points differes
- Compatibilite du format .csv avec separateur tabulation.
- Aucun changement du presse-papiers ou des autres commandes SOGrid.

### Suite
- Reprendre les autres points ouverts de W109-88.
- Ne pas refaire les validations acquises.

## W109-88D - Correction SOGrid DoNewText (2026-11-20)

### Correctif
- Trois substitutions dans TSOGrid.DoNewText.
- Remplacement de SO(...) par TSuperObject.Create(UTF8Decode(AText)).
- Conservation des guillemets, antislashs et textes Unicode.
- Correctifs precedents CSV, collage et W33 preserves.

### Commits publies
- SOGrid feature/padit-sogrid-paste : c65abdf
- PADIT release/1.8.3 : 83b29296
- Gitlink SOGrid : aa58bda -> c65abdf

### Validations
- SuperObject 9220760 : constructeur chaine compatible.
- Compilation SOGrid et console Windows x86 : PASS.
- Signature Authenticode : PASS.
- VM107 : saisie de Test "Nord" : PASS.
- VM107 : chemins C:\logs\test.exe et C:\temp\test "QA" : PASS.
- VM107 : persistance apres enregistrement et reouverture : PASS.
- Entree de test supprimee apres validation.

### Point historique distinct
- Edition des cellules Outils externes parfois lente a reagir.
- Comportement egalement constate sous WAPT 1.8.2.
- Aucune correction ergonomique dans ce chantier.

### Suite
- Poursuivre les points ouverts de W109-88.
- Ne pas refaire les validations acquises.

## W109-90 — Consolidation Git des sous-modules et du BuildKit
Date : 2026-11-23
Statut : audits et organisation Git valides ; synchronisation des VMs a effectuer.

### Organisation des depots
- PADIT : release/1.8.3.
- PADIT-BuildKit : branche principale renommee release/1.8.3.
- BuildKit v1.0.0 : archive et SHA256 deja valides et publies ; aucune reconstruction necessaire.
- 16 sous-modules Community : branch-1.8.3 reste la reference active.
- Les gitlinks PADIT restent epingles ; aucune mise a jour globale des sous-modules.
- Suppression des anciennes branches master devenues redondantes, apres preservation des historiques divergents.
- Suppression des anciennes branches de compatibilite devenues inutiles.
- Trois branches redondantes supplementaires supprimees dans SuperObject et Utils.
- Sept anciens tags WAPT supprimes (SuperObject 3, Python4Delphi 2, Utils 2), apres verification des commits accessibles et de l'absence de GitHub Releases.

### Convention historique
- branch-1.8.3 : version active PADIT.
- branch-1.8.2 : ancienne reference conservee sur les depots ou ce nom a ete accepte.
- legacy-branch-1.8.2 : ancien etat WAPT/PADIT 1.8.2 pour LuiPack et SOGrid.
- legacy-branch-1.5.1 : lignée independante Python4Delphi.
- upstream-historical-2015 : archive historique SuperObject.
- upstream-historical-2022 : archives divergentes LuiPack, SOGrid et VirtualTrees.
- upstream-wapt-2.x : archive des evolutions amont plus recentes, sans presumer une compatibilite avec WAPT 2.x.
- Aucun tag nouveau cree pour remplacer les branches historiques.

### Audits techniques W109-89H1 a W109-89H14
- Lazarus Exception Logger : cinq commits audites. Garde WidgetSet=nil retenue pour correctif isole apres RC1 ; modifications d'optimisation et de symboles reportees.
- LuiPack : huit commits exclusifs audites. Currency, UniqueInstance et adaptations Lazarus examines ; aucune integration immediate. Trois branches historiques justifiees.
- Python4Delphi : 29 commits audites. Migration amont Python 3 incompatible avec la chaine Python 2.7 actuelle. Gestion de SystemExit et liberation des references Python retenues pour etude apres RC1.
- VirtualTrees : 30 commits audites. Migration du composant et changements d'interfaces reportes ; aucun bloqueur RC1 demontre.
- VirtualTreesExtra : cinq commits audites. Corrections DPI de l'inspecteur JSON reportees sauf defaut bloquant reproductible ; validations SOGrid deja acquises conservees.
- SuperObject : 16 commits amont audites. Gardes nil des operations de tri candidates apres RC1. Collage Unicode/CSV a evaluer separement pour proteger les cellules litterales.
- Utils : 101 commits amont audites. Corrections ciblees candidates apres RC1 : compteur CompareVersion, verification des echecs wget, dimensionnement du tampon GetUserNameW. RunTask, parsing des guillemets et migration ZIP reportes.
- Pour tous ces audits : aucun bloqueur RC1 demontre, aucune integration globale et aucun test fonctionnel nouveau revendique.

### Regles de reprise
- Ne pas fusionner systematiquement les historiques amont.
- Valider chaque correctif retenu avec des tests fonctionnels adaptes avant integration.
- Ne pas rouvrir les tests SOGrid, DPI ou OpenSSL deja valides sans nouvel element.
- Conserver les SHA des gitlinks PADIT.
- Synchroniser les references Git des VMs par fetch sans reset, pull automatique ni modification des branches de travail.
- L'etat local de chaque VM reste a verifier avant toute integration.

## W109-97 — Windows x86 RC1
Date : 2026-11-23
Statut : candidat Windows x86 compile, signe et valide fonctionnellement.

### Construction
- Source PADIT : release/1.8.3, commit f7c2e592.
- Version produit : 1.8.3.7749.
- Cible : Windows x86.
- Compilateur : Lazarus 4.8 / FPC 3.2.2.
- Runtime Windows et BuildKit existants reutilises.
- Constructeur : tools/03-build-windows-product.ps1.
- Signature : Thouet-Software Code Signing.
- Compilation signee : PASS.
- Validation finale de l'installateur : PASS.

### Artefact signe
- Original : C:\padit-04-product\waptsetup\waptsetup.exe
- Archive : C:\Users\Maintenance\PADIT\Release-assets\PADIT-Community-1.8.3.7749-RC1-win32.exe
- Taille : 38450600 octets.
- SHA256 : 9347C7E474B2ACE25E0D83895817B97CC0C3254EA97AC089FD84E00592D5569F
- Artefact conserve comme candidat RC1 ; publication non encore effectuee.

### Validation fonctionnelle VM107
- Installation Windows : PASS.
- Enregistrement dans Programmes et fonctionnalites / Applications installees : PASS.
- Demarrage et utilisation de la console : PASS.
- Selection et affichage des postes : PASS.
- Ancienne erreur SOGrid : non reproduite.
- Generation d'un agent Windows : PASS.
- Deploiement de paquets sur les postes : PASS.

### Gel Windows
- Ne pas reconstruire le runtime ni relancer les validations acquises.
- Conserver les gitlinks et les versions de dependances valides.
- Aucun correctif amont supplementaire avant RC1 sans defaut bloquant demontre.
- Backlog cosmetique : icone PADIT pour l'entree de desinstallation Windows.
- Les corrections candidates issues des audits W109-89 restent reportees.

### Prochaine phase : Debian 12 Bookworm
- Construire les paquets serveur PADIT Community 1.8.3.
- Cible RC1 : Debian 12 uniquement pour le serveur.
- Agent Unix exclu du perimetre RC1.
- Migration prise en charge : Debian 10 vers Debian 12 uniquement.
- Reutiliser les validations runtime Bookworm deja acquises.
- Reprendre depuis le checkpoint et les scripts Debian existants.
- Ne pas reprendre les validations Windows acquises.

---

## W109-117 — Transition des agents WAPT / PADIT
**Date :** 2026-11-24
**État :** SPÉCIFICATION FONCTIONNELLE GELÉE — implémentation différée

### Objectif
Permettre la migration progressive des agents vers un nouveau serveur
PADIT, sans obligation de réattribuer l'adresse IP de l'ancien serveur.

Cas de production initial :
- Serveur source : SCRAB, WAPT 1.8.2, IP 172.20.127.81.
- Serveur cible : PADIT Community 1.8.3.xxxx, Debian 12.
- FQDN cible : padit.genevoix-signoret-vinci.fr.lan.

### Scénarios pris en charge
1. WAPT 1.8.2 vers PADIT 1.8.3.xxxx.
2. PADIT 1.8.3.xxxx vers PADIT 1.8.3.xxxx.

La transition désigne un changement de serveur de gestion,
pas nécessairement un changement de version de l'agent.

### Console PADIT
Décisions validées :
- Menu Outils : « Générer un paquet de transition… »
- Colonne dans la grille des machines : « Transition »
- Filtre : « Migrés »
- Le statut Transition est indépendant du statut Connectés.
- Pas d'historique complexe des transitions successives.

États fonctionnels :
- À migrer : poste historique sans confirmation sur la cible.
- En cours : transition engagée, confirmation incomplète.
- Migré : prise en charge par la cible effectivement confirmée.
- Natif : nouveau poste installé directement sur PADIT.
- À vérifier : échec ou incohérence nécessitant une intervention.

La déconnexion d'un poste ne lui fait pas perdre son état Migré.

### Génération et distribution du paquet
WAPT 1.8.2 vers PADIT :
- Génération depuis la nouvelle console PADIT.
- Format classique .wapt compatible avec les anciens agents.
- Importation manuelle dans la console WAPT historique.
- Signature ou re-signature avec une clé approuvée par les
  agents sources, puis publication sur le serveur source.
- Déploiement progressif, en commençant par un poste pilote.

PADIT vers PADIT :
- Génération, signature et publication prévues depuis
  la console PADIT du serveur source.

Le paquet configure les URL du serveur cible et du dépôt,
préserve les autres dépôts et prépare les nouvelles
relations de confiance si nécessaire.

### Certificats de signature des paquets
Six cas fonctionnels identifiés :

Sans restauration :
1. WAPT XYZ -> PADIT XYZ
2. WAPT XYZ -> PADIT ABC
3. PADIT ABC -> PADIT DCE

Avec restauration :
1. WAPT XYZ -> PADIT XYZ
2. WAPT XYZ -> PADIT XYZ + ABC
3. PADIT ABC -> PADIT ABC + DCE

Règle fondamentale :
- Le paquet de transition doit être accepté par l'agent source.
- Si la clé de signature change, ajouter d'abord la confiance
  envers le nouveau certificat public.
- Ne pas supprimer automatiquement les anciens certificats.
- Ne jamais transférer de clé privée de signature aux agents.
- Distinguer signature des paquets et confiance HTTPS.
- La restauration ne prouve pas à elle seule la confiance
  effective de tous les agents envers un nouveau certificat.

### Validation de la migration
- Une fiche importée par restauration n'est pas une preuve.
- Une installation réussie du paquet n'est pas une preuve suffisante.
- Confirmation nécessaire par une nouvelle communication
  effective de l'agent avec le serveur PADIT cible.
- Une vérification complémentaire doit confirmer que l'agent
  utilise durablement la configuration du nouveau serveur.
- Identification des postes historiques à partir d'un
  inventaire initial figé.
- Aucun accès permanent à l'ancien serveur n'est requis
  pour afficher le suivi de transition.
- Les nouveaux postes sont classés « Natif ».
- Une nouvelle transition peut réinitialiser le suivi courant.

### Points techniques restant à étudier
- Génération du .wapt et compatibilité Python 2.7 / WAPT 1.8.2.
- Importation et re-signature dans l'ancienne console.
- Installation des nouveaux certificats publics approuvés.
- Validation HTTPS du nouveau FQDN.
- Rechargement fiable de la configuration de l'agent.
- Confirmation côté serveur après restauration de la base.
- Stockage minimal et persistant des états de transition.
- Intégration dans la grille Lazarus et ses filtres.
- Gestion des erreurs, répétitions et retours arrière.

### Périmètre et priorité
- Aucune modification immédiate de la RC1 Windows validée.
- Aucune modification immédiate du schéma PostgreSQL.
- Aucune intervention sur les agents de production SCRAB.
- Étude technique Codex en lecture seule avant développement.
- Priorité actuelle : qualification des paquets Debian 12 RC1.
- Le chantier W109-115 --fetch reste indépendant.

### W109-116 — Outils DR PADIT Debian 12 (2026-11-24)

- `tools/waptserver-restore.sh` : ajout de `--fetch` SSH/SCP avec validation SHA256, permissions privées et nettoyage des transferts incomplets.
- `--check` et `--restore` : ajout de `--work-dir /chemin`, avant ou après l'archive, avec choix interactif, contrôles des permissions et de l'espace disponible.
- Sous-répertoire temporaire privé `0700` et nettoyage limité à ce répertoire.
- Sauvegardes locales et sauvegardes de sécurité : `/var/www/padit-backups`.
- Récupérations SSH/SCP : `/var/www/padit-transfer`.
- Chemins historiques WAPT conservés, sans déplacement des anciennes archives.
- Test Debian 12 : refus sécurisé de `/var/www` appartenant à `www-data` — PASS.
- Test `--check --work-dir /var/tmp` sur sauvegarde DR réelle de waptworm — PASS (SHA256, manifeste, dépôt, dump PostgreSQL).
- Nettoyage du répertoire temporaire après `--check` — PASS.
- Transfert SCP depuis SCRAB, archive factice de 10 Ko et SHA256 — PASS.
- Test `--fetch` vers `/var/www/padit-transfer` — PASS, fichiers `0600`.
- `waptserver-backup.sh precheck` sur Debian 12 — PASS.
- `bash -n` et `git diff --check` — PASS.
- À valider ultérieurement : création effective d'une nouvelle archive dans `/var/www/padit-backups` et restauration sur une cible dédiée.
- Ne pas ajouter les fichiers non suivis présents dans `waptsetup/deb/`.

### W109-122 — Migration SCRAB vers PADIT RC1 (2026-11-25)

#### Références
- Branche : release/1.8.3
- HEAD publié : 96f590ed
- Serveur cible : padit.genevoix-signoret-vinci.fr.lan
- Serveur source : scrab.genevoix-signoret-vinci.fr.lan
- Migration : Debian 10 / WAPT 1.8.2.7393 vers Debian 12 / PADIT 1.8.3.7753.
- PostgreSQL : 9.6 vers 15.
- Moteur DR : v1.1.0 (format archive DR v1 inchangé).

#### Sauvegarde SCRAB
- Archive : wapt-dr-scrab-20261125-084802.tar
- Taille : 15 786 147 840 octets.
- SHA256 : 0e9fe79d1c589322efa64325dc4041b198405891913c96a2c19f6495e1731725
- Transfert SSH/SCP vers PADIT : PASS.
- --check complet : PASS, 871 fichiers valides.
- Dump PostgreSQL reconnu par pg_restore : PASS.
- Durée du contrôle : 11 min 16 s.
- Aucun nouveau contrôle intégral nécessaire sur cette archive validée.

#### Moteur DR v1.1.0
- Préservation du certificat HTTPS, de la clé TLS et du nginx de PADIT.
- Restauration sélective de l'identité WAPT historique.
- Préservation des exécutables Setup/Deploy et de la racine de signature PADIT.
- Préparation et validation SHA256 du dépôt avant remplacement de PostgreSQL.
- Suppression de la copie intermédiaire complète du dépôt.
- Bascule atomique renameat2(RENAME_EXCHANGE) sur ext4 : PASS réel.
- Ancien dépôt conservé pour récupération.
- Calcul d'espace et reprises sur interruption : tests simulés PASS.
- Reprise après coupure brutale : non validée en conditions réelles.
- Commit moteur DR : fd8362e4.
- Commit version v1.1.0 : 060f360d.

#### Restauration réelle sur PADIT
- Restauration SCRAB : PASS.
- Durée : 7 min 49,584 s.
- Code retour : 3, attendu (barrière de bascule préproduction).
- PostgreSQL restauré et validé.
- Hôtes : 676.
- Packages en base : 1082.
- Logiciels inventoriés : 104982.
- Dépôt restauré : environ 15 Go, 872 fichiers avant correction agent.
- Ancien dépôt conservé sous /var/www/.wapt-dr-repository/.
- PostgreSQL, nginx, waptserver et wapttasks : actifs.
- HTTPS local : HTTP 200.
- Certificat HTTPS et FQDN PADIT : préservés.
- Espace disponible après restauration : environ 45 Go sur /var/www.
- Connexions TCP établies observées : SSH uniquement.
- Aucune bascule DNS de SCRAB ni reconnexion générale des clients.
- L'absence absolue d'interférence réseau n'est pas démontrée
  par ce seul contrôle ponctuel.

#### W109-121R — Défaut agent généré
- Défaut découvert : la restauration réintroduisait le
  waptagent.exe historique 1.8.2.7393 de SCRAB.
- Correction : exclure waptagent.exe du dépôt final restauré,
  tout en vérifiant son empreinte SHA256 historique.
- Préserver les trois artefacts PADIT protégés.
- Commit : 96f590ed, publié sur release/1.8.3.
- Correction applicable aux futures restaurations.
- Ne pas relancer la restauration actuelle uniquement pour ce correctif.
- Nouvel agent PADIT 1.8.3.7749 généré depuis la console et publié : PASS.

#### W109-121S — Validation Windows VM101
- Windows 11 Professionnel x64.
- Mise à niveau depuis WAPT 1.8.2.7393.
- PADIT Setup et agent Windows x86 1.8.3.7749 : PASS.
- WAPTService actif, démarrage automatique.
- Dépôt et serveur configurés sur le FQDN PADIT : PASS.
- Console PADIT 1.8.3.7749 : opérationnelle.
- Accès au dépôt et au serveur : PASS.
- 676 machines historiques visibles en console.
- VM101 affichée OK et joignable.
- Certificat historique de signature des paquets 0790007d réutilisé.
- Confiance TLS HTTPS autosignée non finalisée pour production.
- Commande wapt-get register non nécessaire pour le test retenu.
- Aucun déploiement général sur les machines SCRAB.

#### Benchmark compression
- zstd -1, un thread, sur SCRAB : PASS.
- Taille TAR : 15 786 147 840 octets.
- Taille TAR.zst : 15 765 506 189 octets.
- Gain : 20 641 651 octets, environ 0,13 %.
- Durée : 200,819 s.
- Conclusion : conserver TAR non compressé ; aucun intérêt
  à rendre zstd obligatoire dans le moteur DR RC1.

#### Chantier ultérieur — Robustesse serveur
Priorité : bloquant RC1 si les défauts sont toujours présents.
- Examiner et corriger la libération des connexions dans WaptDB.__exit__().
- Fiabiliser la journalisation des exceptions Unicode.
- Traiter les caractères NUL dans les données d'inventaire.
- Ajouter des tests de non-régression reproduisant l'incident
  réel observé en production.
- Ne pas confondre ces défauts avec la validation DR déjà acquise.

#### Travaux restants
- Qualifier la robustesse PostgreSQL / Unicode.
- Finaliser la politique de confiance HTTPS avant production.
- Développer et tester la transition contrôlée des agents SCRAB.
- Vérifier les reprises DR après interruptions réelles.
- Ne pas supprimer les sauvegardes, snapshots ou dépôts retenus.
- Ne pas intervenir globalement sur les clients SCRAB sans
  décision explicite de bascule.

## W109-123 — Robustesse serveur PostgreSQL et inventaires

Date : 2026-11-25.
Branche : release/1.8.3.
Base de travail : f76f912d.
Statut : développements et qualification technique PASS.

### Incident réel observé sur SCRAB

- Serveur Debian 10 / WAPT Community 1.8.2.7393.
- Présence d'un caractère NUL dans un inventaire wapt_status.
- Rejet du JSONB par PostgreSQL.
- Exception PostgreSQL francophone contenant des caractères accentués.
- UnicodeDecodeError secondaire dans WaptDB.__exit__().
- Interruption du nettoyage des connexions PostgreSQL.
- Accumulation des connexions jusqu'à saturation du pool : 90/90.
- Redémarrage de waptserver : retour à environ 45 connexions.
- Origine exacte du caractère NUL côté agent non identifiée.

### G1 — Libération des connexions PostgreSQL

- Nettoyage des connexions prioritaire sur la journalisation.
- Préservation de l'exception originale.
- Protection contre les erreurs secondaires de journalisation.
- Éviction des connexions défectueuses.
- Rollback et éviction des transactions abandonnées.
- Réinitialisation de l'état local Peewee.
- Préservation des connexions appartenant aux autres threads.
- Isolation des connexions sous Eventlet : PASS.
- 100 erreurs JSONB PostgreSQL francophones successives :
  aucune fuite du pool dans le scénario testé.
- Rétablissement des opérations SQL après erreur : PASS.

### G2 — Traitement des caractères NUL

- Normalisation récursive des structures Python avant stockage.
- Remplacement des véritables NUL par des espaces dans les
  données descriptives autorisées.
- Conservation des séquences littérales antislash-u0000.
- Conservation des types str/unicode et des caractères accentués.
- Rejet des clés JSON contenant des NUL.
- Mode strict pour les données fonctionnelles et cryptographiques.
- Protection des principaux identifiants matériels WMI/DMI.
- Validation des UUID et status_hashes avant transaction SQL.
- Journalisation du nombre de NUL corrigés, du champ et de l'UUID.
- Conservation des empreintes originales calculées par les agents.
- Normalisation effectuée après vérification des signatures.
- Harmonisation des traitements HostPackagesStatus et HostSoftwares.
- Préservation des données originales dans les scénarios testés.
- Conservation des inventaires précédents après rejet transactionnel.
- Compatibilité avec les anciens agents recherchée côté serveur.
- Aucune modification du code agent.

### G3 — Acquittement transactionnel des inventaires

- Isolation des empreintes de chaque transaction annexe.
- Fusion des empreintes uniquement après réussite du bloc atomic().
- Rollback automatique par le context manager Peewee.
- Test réel d'erreur SQL après affectation d'une empreinte : PASS.
- Conservation de l'ancienne empreinte après rollback : PASS.
- Non-acquittement de l'inventaire rejeté : PASS.

### Qualification technique

Environnement :
- Debian 12 Bookworm, waptworm.
- Python 2.7.18.
- PostgreSQL 15.20.
- Peewee 3.14.10.
- psycopg2 2.8.6.
- Eventlet 0.33.3.
- Instance PostgreSQL temporaire isolée, socket Unix, port 55432.

Tests pérennes :
- tests/test_waptserver_db_cleanup.py : 9/9 PASS.
- tests/test_waptserver_db_integration.py : 4/4 PASS.
- Même suite sous Eventlet : 4/4 PASS.
- tests/test_waptserver_inventory_nuls.py : 37/37 PASS.
- tests/test_waptserver_inventory_integration.py : 6/6 PASS.

Total : 60/60 PASS.
Qualification consolidée G3a : 59/59 PASS.
Qualification finale G3e après correction transactionnelle : 6/6 PASS.
git diff --check : PASS.
Instance PostgreSQL temporaire arrêtée : PASS.
Répertoire temporaire conservé : /tmp/padit-pgtest.szqI6F1M.

### Limites et travaux restant avant RC1

- Qualification du serveur complet avec de véritables agents.
- Vérification de la compatibilité des inventaires historiques :
  le mode strict peut rejeter certaines données autrefois acceptées.
- Liste des identifiants matériels protégés non exhaustive.
- Origine exacte du NUL de l'incident initial toujours inconnue.
- Traitements internes WUA/Enterprise hors périmètre.
- Encadrement transactionnel commun WUA modifié mais non qualifié
  fonctionnellement en Enterprise.
- Dépendance aux attributs internes de Peewee 3.14.10 :
  requalification obligatoire lors d'une montée de version.
- Robustesse non démontrée pour toutes les erreurs PostgreSQL possibles.

### Périmètre et sécurité opérationnelle

- Correctif serveur uniquement.
- Aucun changement des services SCRAB ou PADIT installés.
- Aucun déploiement sur les agents.
- Aucune modification de la migration DR précédemment validée.
- Trois artefacts non suivis préexistants dans waptsetup/deb/
  conservés et exclus du commit.
- Validation technique du correctif : PASS.
- Qualification opérationnelle avant RC1 : PENDING.

## W109-124 — Reconstruction et qualification serveur 1.8.3.7759

Date : 2026-11-25.
Branche : release/1.8.3.
Commit source : 7538c6a9.
Statut : PASS en préproduction.

### Construction serveur

- Debian 12 Bookworm amd64.
- Runtime serveur existant réutilisé.
- Constructeur : waptserver/deb/createdeb.py.
- Version : 1.8.3.7759-7538c6a9-debian-12-amd64.
- Paquet interne : tis-waptserver.
- Artefact :
  padit-waptserver-1.8.3.7759-7538c6a9-debian-12-amd64.deb
- Taille : 42 Mio.
- SHA256 :
  f64b6de0eea473908c96719b0671e08bfdb38cbb2062e3b80fd818a29ba475ce
- Construction, transfert et integrite SHA256 : PASS.
- Correctifs W109-123 embarques.

### Mise a niveau PADIT

- Serveur : padit.genevoix-signoret-vinci.fr.lan.
- Mise a niveau 1.8.3.7753 vers 1.8.3.7759 : PASS.
- Configuration waptserver.ini preservee a l'identique.
- PostgreSQL, nginx, waptserver et wapttasks actifs.
- HTTPS : HTTP 200.
- Aucune execution de postconf.sh.
- Aucune nouvelle restauration DR.
- 676 machines presentes.
- 104982 logiciels inventories.
- 23044 lignes hostpackagesstatus.
- 192 fichiers .wapt dans le depot principal.
- Les 1082 packages du checkpoint precedent correspondent
  a une metrique restant a distinguer de hostpackagesstatus.
- Executables Agent, Setup et Deploy preserves.

### Qualification reelle VM101

- Agent Windows x86 1.8.3.7749.
- WAPTService actif.
- update-status execute en administrateur : PASS.
- Code retour : 0.
- Reponse serveur : success True.
- Temps de traitement serveur : environ 162 ms.
- 11 empreintes retournees et retrouvees en base : PASS.
- Connexions PostgreSQL avant et apres inventaire : 1 idle.
- Aucune augmentation observee du nombre de connexions.
- Console, depot, inventaires materiel et logiciel : PASS.
- Deploiement du paquet waptupgrade : PASS selon test operateur.
- Fermeture et reouverture de la console : PASS.
- Erreur SQLite initiale expliquee par un PowerShell non eleve.
- Aucune modification des permissions Windows necessaire.

### Limites

- Qualification operationnelle acquise avec VM101.
- Stabilite sous charge d'un parc complet non demontree.
- Journalisation applicative sur fichier non qualifiee.
- Confiance HTTPS definitive restant a finaliser.
- Aucune intervention sur SCRAB.
- Aucun deploiement general sur les clients historiques.

### Suite

- Finaliser la politique de confiance HTTPS.
- Developper la transition controlee SCRAB vers PADIT.
- Generateur de paquet de transition dans la console.
- Colonne Transition et filtre Migres.
- Qualification progressive avant publication RC1.

## W109-125 — Lot 1 — Générateur de paquet de transition PADIT

Date : 2026-11-25.
Branche : release/1.8.3.
Revue indépendante de W109-125-lot1-rev2.diff : PASS. Lot 1 accepté.

### Fonctionnalités livrées

- Génération locale d'un paquet WAPT Windows signé, nommé selon le préfixe de la console. La version reprend la version PE 1.8.3 de l'installateur et incrémente la révision du paquet à partir du dépôt.
- Inclusion de waptagent.exe, de patchs/waptdeploy.exe, des certificats publics de confiance HTTPS et WAPT, et du manifeste transition.json. Le SHA-256 est calculé sur la copie embarquée de l'installateur.
- Signature WAPT avec le certificat personnel autorisé pour la signature de code. Le paquet généré ne contient ni identifiants ni clé privée.

### Corrections après revue

- Ajout de l'URL source obligatoire (HTTP ou HTTPS). Le serveur et le dépôt cibles exigent HTTPS. Validation des hôtes, dont IPv6, et des ports. Refus des identifiants intégrés, des requêtes et des fragments.
- Ajout de waptagent.sha256 et des métadonnées de compatibilité (WAPT 1.8.2 minimum et processus waptconsole,waptself).
- Génération initiale sans fichiers de projet PyScripter ou VS Code. Leur création reste prise en charge par le flux habituel d'édition.
- Publication interdite à ce stade. Toute demande de publication est rejetée avant construction ou accès au dépôt.

### Validation

- 7/7 tests PASS sous Python 2.7.18 x86, hors ligne. Couverture : structure, empreinte et signature WAPT, absence de secrets, édition et reconstruction, préfixe et révision, paramètres et URL, refus de publication, nettoyage après échec de signature et non-régression de waptupgrade.
- Lecture de version PE simulée pendant les tests.

### Limites et suite

- **Paquet de transition NON DÉPLOYABLE** (deployable=false). Le point d'entrée d'installation refuse l'exécution.
- Qualification Authenticode, essais avec un installateur réel et qualification sur un agent historique encore à réaliser.
- Aucun déploiement ni changement sur SCRAB.
- Prochain chantier : moteur de transition sécurisé.

## W109-126 — Lot 2A — Exécutable natif de transition PADIT

Revue indépendante de W109-126-lot2a-rev2.diff : PASS. Lot 2A accepté.

### Fonctionnalités et validation

- Création de wapttransition.exe, application console native Windows x86 avec manifeste requireAdministrator.
- Compilation validée avec Lazarus 4.8 et FPC 3.2.2. Version de test 1.8.3.7761.
- Autonomie de cette version minimale vérifiée hors du répertoire PADIT, sans dépendance à Python, OpenSSL ou PowerShell.
- Commandes --help et --version validées avec un code de retour 0. Les arguments invalides renvoient 2. Aucune opération de migration dans ce lot.
- Intégration au constructeur Windows validée après correction des listes : 10 projets, 10 artefacts et 8 EXE dans le circuit de signature et de vérification Authenticode.
- Inclusion limitée à l'installateur Community contenant la console, vérifiée au prétraitement Inno Setup.
- Exécutable sans compression UPX.

### Limites et suite

- Signature Authenticode réelle de wapttransition.exe encore à effectuer.
- Constructeur Windows complet et installateur final encore à qualifier.
- Test non intrusif prévu sous Windows Server 2012 R2.
- Compatibilité Windows 7 SP1 non qualifiée et non bloquante pour ce lot.
- Stratégie retenue pour la migration : sauvegarde locale complète et non compressée de l'installation historique, avec retour arrière à partir de cette sauvegarde.
- Prochain lot 2B : précontrôles et état persistant.

## W109-126 — Lot 2B.1 — État persistant du moteur natif de transition

Revue indépendante de W109-126-lot2b1-rev2.diff : PASS. Lot 2B.1 accepté.

### Fonctionnalités livrées

- Machine à états native avec transitions autorisées explicites. INSTALLING est accessible uniquement depuis BACKUP_VERIFIED. Les états terminaux ne relancent pas la migration.
- État terminal ABORTED accessible depuis PREPARED, BACKUP_IN_PROGRESS et BACKUP_VERIFIED. Le futur orchestrateur devra, si nécessaire, rétablir le fonctionnement normal de l'agent historique avant de l'enregistrer.
- Persistance avec validation stricte de state.json. Écriture dans un fichier temporaire du même répertoire, synchronisation via FlushFileBuffers et remplacement atomique du fichier d'état.
- Journal texte horodaté en UTC. Verrouillage exclusif par fichier, automatiquement libéré par Windows à la fin du processus, y compris après un arrêt brutal.
- Contrat de Initialize() et Advance() : une exception signale un échec de l'opération sur l'état. Au retour normal, l'état est enregistré et state.json fait foi. True indique que le journal a également été écrit. False signale uniquement l'échec de cette journalisation.

### Validation et limites

- Compilation Windows x86 validée avec Lazarus 4.8 et FPC 3.2.2. Version de test : 1.8.3.7762.
- Tests initiaux PASS en répertoires temporaires : persistance, transitions autorisées et interdites, rejet du JSON corrompu ou de schéma inconnu, conservation de l'état après échec du remplacement, exclusion concurrente et reprise après arrêt forcé, chemins Unicode, non-régression de --help et --version.
- Tests complémentaires PASS : trois chemins vers ABORTED, caractère terminal et relecture de cet état, échec de journalisation signalé séparément après la persistance par Initialize() et Advance().
- Permissions NTFS du répertoire ProgramData et protection contre les points de réanalyse à implémenter au lot 2B.2 avant toute utilisation en production.
- Résistance aux coupures électriques restant à qualifier.
- Aucune migration ni publication réelle.

## W109-126 — Lot 2B.2 — Précontrôles locaux Windows

Revue indépendante de W109-126-lot2b2-rev2.diff : PASS. Lot 2B.2 accepté.

### Fonctionnalités et validation

- Précontrôles de l'installation Windows historique : version de l'agent, absence de serveur WAPT local, correspondance du serveur source, présence des fichiers requis et état de WAPTService.
- Stockage de transition sous ProgramData sur un volume NTFS local, avec propriétaire et permissions contrôlés. ACL limitées à SYSTEM et aux administrateurs pour le stockage. Vérification des droits sensibles sur les ancêtres de production, poignées conservées sans partage de suppression et rejet des points de réanalyse. Une sauvegarde préexistante est préservée.
- Suppression de winsqlite3.dll et de immutable=1. Le collecteur Python 2.7 utilise la bibliothèque SQLite déjà chargée, ouvre la base en lecture seule et conserve le verrouillage normal. Les bases en mode WAL sont refusées.
- Préservation de l'identité historique. Priorité à l'UUID configuré, puis au FQDN, puis à l'UUID matériel, avec repli sur l'identité enregistrée selon les conditions WAPT. Les divergences sont refusées. Le contrôle Community croise les métadonnées PE et l'inscription de désinstallation.
- Prise en compte des chemins personnalisés et Unicode pour la configuration, SQLite et les fichiers d'identité. Calcul de l'espace à partir des tailles observées, avec une marge minimale provisoire de 1 Gio.
- Contrôle des opérations SQLite, des processus et de la file locale WAPT. La dérogation est limitée à la tâche de préparation identifiée.
- Les résultats locaux sont enregistrés dans state.json en restant dans PRECHECK. PREPARED est réservé à la réussite des contrôles locaux, cryptographiques et réseau.
- Tests Python 2.7 x86 : 13/13 PASS. Compilation native Windows x86 avec Lazarus 4.8 et FPC 3.2.2 : PASS, version de test 1.8.3.7763.
- Paquet toujours NON DÉPLOYABLE. Le hook refuse l'installation et la publication reste interdite.

### Qualifications restantes et suite

- Qualifier les précontrôles sur un agent WAPT Community historique réel, notamment le contrôle d'édition.
- Qualifier le runtime SQLite historique et l'exécution sous Windows Server 2012 R2.
- Qualifier les ACL du répertoire ProgramData et de ses ancêtres en production.
- Vérifier l'inclusion effective de templates/padit_transition_setup.py dans le produit Windows.
- Raccorder le collecteur Python à StageHistoricalSnapshot() dans le futur orchestrateur.
- Refaire un contrôle d'inactivité sans dérogation avant toute sauvegarde et toute bascule.
- Prochain lot 2B.3 : précontrôles cryptographiques et réseau.

## W109-126 — Lot 2B.3 — Précontrôles cryptographiques et HTTPS natifs

Revue indépendante de W109-126-lot2b3-rev2.diff : PASS. Lot 2B.3 accepté.

### Fonctionnalités et validation

- CryptoAPI vérifie le SHA-256 de l'installateur et sa concordance avec le manifeste et le fichier d'empreinte. Le moteur contrôle également la version PE et la cohérence des métadonnées.
- CryptoAPI valide l'identité RSA historique : correspondance entre le certificat et la clé privée, opération RSA de contrôle et concordance du CN avec l'UUID enregistré.
- WinVerifyTrust vérifie l'Authenticode de l'installateur et du moteur. Les empreintes SHA-256 des certificats signataires doivent correspondre à la politique autorisée.
- Schannel utilise des magasins de confiance isolés en mémoire. Les CA privées et les certificats serveurs autosignés explicitement approuvés sont pris en charge. La chaîne, le nom DNS, les dates et l'usage serveur sont vérifiés avant tout envoi HTTP.
- TLS 1.2 et sondes HEAD sur /ping et sur l'index Packages du dépôt cible. Délais de connexion et de lecture bornés, taille des en-têtes bornée et redirections refusées. WinHTTP reste utilisé pour la consultation des tâches WAPT locales.
- Le passage à PREPARED est réservé à la réussite de tous les précontrôles locaux, cryptographiques et réseau. Un échec de contrôle conserve un diagnostic dans state.json.
- Tests TLS réels sur serveurs locaux isolés : 8/8 PASS. Tests cryptographiques, Authenticode sur binaire Microsoft signé et non-régression du magasin, du verrou et des commandes publiques : PASS.
- Compilation Windows x86 avec Lazarus 4.8 et FPC 3.2.2 : PASS, version de test 1.8.3.7764.
- Aucune bibliothèque tierce supplémentaire dans le moteur. Aucun changement des magasins de certificats Windows ni des paramètres TLS globaux.

### Qualifications et travaux restants

- Qualifier Windows 7 SP1 et Windows Server 2012 R2.
- Qualifier Authenticode avec les binaires PADIT signés en session Maintenance.
- Alimenter la politique des signataires depuis une source de confiance indépendante du paquet. Prévoir un chevauchement N/N-1 par rôle pendant le renouvellement.
- Définir et qualifier la politique de révocation des certificats TLS.
- Qualifier le parcours nominal complet sur PADIT jusqu'à PREPARED.
- Répéter les contrôles d'intégrité et d'Authenticode sur le fichier protégé et verrouillé immédiatement avant la future installation.
- Qualifier les formats de clés historiques autres que le PEM RSA traditionnel.
- Paquet toujours NON DÉPLOYABLE. Publication interdite.

### Agent historique de référence sur VM109

- Un agent WAPT Community 1.8.2.7393 est déjà installé sur VM109 dans C:\Program Files (x86)\wapt. Il constitue une référence réelle pour les qualifications restantes des prochains lots, en complément des fixtures. Sa disponibilité ne vaut pas qualification.
- Les vérifications non destructives en lecture seule sont autorisées sur les binaires et leurs métadonnées PE, le runtime Python et SQLite, la configuration, l'inscription dans le registre et les services.
- Toute modification de la configuration ou de la base SQLite, régénération de l'identité, opération d'arrêt ou de redémarrage des services, exécution d'une tâche WAPT, installation de PADIT par-dessus l'agent ou intervention sur le serveur de rattachement exige une autorisation explicite.
- Aucune donnée confidentielle ne doit être exportée ni journalisée.

## W109-126 — F8/F9 — Qualification de l'agent WAPT historique

Revue indépendante de W109-126-f9.diff : PASS. F8/F9 accepté.

### Qualification initiale F8 sur VM109

- Référence réelle : WAPT Community 1.8.2.7393 dans C:\Program Files (x86)\wapt.
- Sept contrôles initialement PASS : découverte par le registre et le gestionnaire de services, compatibilité du collecteur avec Python 2.7.18 x86 et SQLite 3.28.0 historiques, lecture SQLite non destructive, découverte des chemins, correspondance RSA et concordance CN/UUID, consultation locale des tâches WAPT, estimation du volume hors cache.
- La lecture SQLite a laissé inchangés les octets de la base, sa date de modification et la présence des fichiers auxiliaires. Volume indicatif à sauvegarder hors cache : 154 Mio.
- Deux incompatibilités initiales : rejet du libellé de désinstallation WAPTAgent Community et rejet de l'identité, dont l'UUID était stocké comme chaîne JSON avec ptype=json.
- Le suffixe du nom historique enregistré correspond au suffixe DHCP d'une interface. Le nom Windows lu hors réseau est sans suffixe. En l'absence de domaine principal dans le registre, WAPT utilisait socket.getfqdn(). Cette résolution DNS historique n'a pas été rejouée.

### Corrections et requalification F9

- Reconnaissance du libellé historique WAPTAgent Community suivi de la version, sous réserve de concordance avec les métadonnées PE et la version de l'agent.
- Décodage des paramètres SQLite d'identité selon ptype. Respect de la priorité WAPT : UUID forcé, FQDN, puis UUID matériel. Le repli sur l'identité enregistrée exige un hostname identique. En mode matériel, l'UUID décodé doit correspondre à l'UUID WMI, même si les suffixes de hostname diffèrent.
- Les deux contrôles requalifiés sur VM109 sont PASS. Un instantané valide a été produit en mémoire avec le runtime historique, le nom Windows lu hors réseau et l'UUID WMI local. Les tests de non-régression ciblés sont PASS.
- Aucune modification de l'agent historique, aucune migration ni communication avec SCRAB. Paquet toujours NON DÉPLOYABLE.
- Prochain chantier : lot 2C, sauvegarde et restauration.

## W109-126 — Lot 2C.1 — Conditions d'inactivité

- Le service historique et les tâches WAPT doivent rester inactifs du début de la sauvegarde jusqu'à l'installation. Le futur orchestrateur devra revérifier l'inactivité et l'intégrité immédiatement avant la bascule.
- Les contrôles de la file locale, du gestionnaire de services et des tâches reconnues, ainsi que les poignées de copie, ne bloquent pas un redémarrage manuel, une tâche indirecte, un outil externe ni une modification de fichier après sa copie. Le verrou du moteur couvre uniquement ses propres instances. L'exploitation devra empêcher ces opérations concurrentes.
- L'état initial du service est enregistré avant sa mise à l'arrêt. Après un échec, le moteur tente de rétablir cet état et vérifie le résultat. Après interruption brutale, l'état persistant et les fichiers partiels servent au diagnostic.
- Paquet toujours NON DÉPLOYABLE.


### Sauvegarde et vérification

- Revue indépendante du diff W109-126-lot2c1-rev2.diff PASS pour intégration des sources.
- Sauvegarde locale native complète sans compression. Les chemins personnalisés sont pris en compte. Le cache voisin de l'INI actif est exclu conformément au comportement historique de WAPT.
- Les métadonnées conservent les ACL d'origine, les attributs et les horodatages. Les ACL du stockage sécurisé protègent les copies. La collecte Windows cible les éléments WAPT nécessaires dans le registre, les services, les tâches planifiées et les raccourcis.
- La copie de SQLite exige une poignée qui interdit les écritures concurrentes. Le moteur refuse la copie si cette protection est indisponible ou si un journal annexe est présent.
- Le manifeste JSON contient les tailles et les SHA256 calculés via CryptoAPI. Le moteur vérifie intégralement la sauvegarde avant BACKUP_VERIFIED et vérifie de nouveau le manifeste et les fichiers avant INSTALLING.
- L'état initial du service est persisté avant l'arrêt. Après une erreur, le moteur conserve les fichiers partiels et le diagnostic. Il enregistre ABORTED après rétablissement vérifié du service dans son état initial ou RECOVERY_REQUIRED si le rétablissement est impossible ou incertain.
- Le contrôle d'espace distingue les volumes de sauvegarde et d'installation et applique une marge provisoire de 1 Gio.
- Tests initiaux et complémentaires PASS sur des données et services isolés. Compilation Windows x86 validée avec la version de test 1.8.3.7766. Sorties de --help et --version validées. Agent historique de VM109 préservé.

### Qualifications restantes

- Fidélité de la restauration au lot 2C.2, notamment pour les comptes personnalisés des services et tâches, les ACL d'audit et les profils utilisateur.
- Exhaustivité du périmètre de sauvegarde par rapport aux modifications de l'installateur et maîtrise des opérations concurrentes jusqu'à l'installation.
- Récupération après interruption brutale et résistance aux coupures électriques.
- Compatibilité Windows 7 SP1 et Windows Server 2012 R2.
- Paquet toujours **NON DÉPLOYABLE**.


## W109-126 — Lot 2C.2 — Restauration de l'agent historique

- Revue indépendante du diff W109-126-lot2c2-rev2.diff PASS pour intégration des sources.
- Restauration native des fichiers, raccourcis sauvegardés, ACL, attributs et horodatages. Les fichiers READONLY sont pris en charge lors de la copie et de la reprise. Une poignée exclusive protège chaque fichier pendant la restauration et la vérification.
- Le moteur vérifie l'identifiant de transition, le manifeste, son empreinte persistante et l'intégrité de la sauvegarde avant toute modification. La sauvegarde originale est préservée.
- Suppression limitée aux ajouts identifiés dans l'inventaire fourni par l'orchestrateur. Le cache et les éléments étrangers à WAPT sont préservés.
- Restauration de la configuration des services via SCM, des clés WAPT ciblées et des métadonnées de désinstallation. Fusion des entrées WAPT dans PATH en conservant les entrées étrangères. Restauration des tâches planifiées et vérification de leurs permissions.
- Le moteur persiste ROLLING_BACK avant les modifications et permet la reprise à partir de cet état. ROLLED_BACK exige la vérification des fichiers et métadonnées, de la configuration, de l'identité historique, des composants Windows et de l'état initial du service. Un échec ou une incertitude conduit à RECOVERY_REQUIRED avec diagnostic.
- Refus préalable des configurations de service ou de tâche qui nécessitent des identifiants indisponibles.
- Tests isolés PASS sur fichiers, service, tâche et clé de registre fictifs. Compilation ciblée Windows x86 validée.

### Qualifications et travaux restants

- Paramètres avancés des services Windows et suppression des composants Windows ajoutés exclusivement par PADIT.
- Inventaire exact des modifications de l'installateur et maîtrise des relances concurrentes.
- Relecture de l'UUID SQLite avec le runtime historique restauré et vérification logique de SQLite.
- Retour arrière complet sur une VM dédiée, confirmation fonctionnelle avec le serveur source et résistance aux interruptions réelles.
- Paquet toujours **NON DÉPLOYABLE**.
- Prochain lot 2D — installation et bascule.


## W109-126 — Lot 2D — Installation et bascule

- Revue indépendante du diff W109-126-lot2d-rev3.diff PASS pour intégration des sources.
- L'orchestration native réutilise la machine à états, la sauvegarde vérifiée et le retour arrière du lot 2C. Elle protège l'image de l'installateur par une poignée qui interdit sa modification et sa suppression pendant la vérification et le lancement. Le Job Object suit les processus de l'installateur.
- Le marqueur persistant installer.pending protège les issues incertaines. Les codes de retour Inno Setup sont traités explicitement, notamment les demandes de redémarrage et les codes inconnus. Une issue incertaine bloque toute relance et tout retour arrière automatique.
- L'installateur Inno unique accepte /TRANSITION=1 et conserve le comportement classique sans ce paramètre. En transition, il écarte les arrêts forcés, la purge, l'ajout de racine dans le magasin Windows, la modification de la stratégie d'arrêt, l'enregistrement, la mise à jour et l'installation de paquets initiaux. Le redistribuable VC++ est un prérequis si la recette le nécessite.
- Le service SCM historique est conservé à l'arrêt si son application et son point d'entrée correspondent au runtime livré. Le nettoyage ciblé remplace le runtime Python et retire les anciens modules et bytecodes prévus par la recette. Les chevauchements avec l'INI, SQLite, l'identité, les certificats et le cache sont refusés.
- La confiance HTTPS et les certificats de paquets sont séparés. Le chemin de l'INI historique est conservé et le mode transition exige une CA HTTPS explicite.
- Tests ciblés Inno et natifs PASS. Orchestration et retour arrière fictifs PASS. Le parcours nominal s'arrête à VERIFYING. COMPLETED exige la confirmation auprès du serveur cible.

### Qualifications restantes

- Installation classique réelle et installation en mode transition sur VM dédiée.
- Inventaire exact des fichiers et composants Windows ajoutés, absence de modules Python historiques résiduels et protection contre les points de réanalyse dans les arbres nettoyés.
- Maîtrise des relances externes et SCM, résolution des exécutions incertaines et retour arrière réel.
- Vérification logique de SQLite et relecture de l'UUID, puis confirmation auprès du serveur cible.
- Paquet toujours **NON DÉPLOYABLE** et hook réel désactivé.
- Prochain lot 2E — confirmation de la migration.

## W109-126 — Lot 2E — Inscription et confirmation de la migration

- Revue indépendante du diff W109-126-lot2e-rev4.diff PASS pour intégration des sources.
- Le collecteur vérifie logiquement SQLite en lecture seule, relit l'UUID enregistré et vérifie sa concordance avec l'UUID et le mode d'identification historiques.
- L'inscription de transition exige une preuve cryptographique de possession de la clé. Les écritures de certificat passent par un verrou transactionnel PostgreSQL commun par UUID. La migration de schéma 1.8.3.1 ajoute le champ JSONB nullable Hosts.padit_transition, réservé aux écritures serveur.
- La confirmation associe l'inventaire signé et son nonce à l'identité et à l'identifiant de transition. Le serveur relit en base les sections concernées avant de valider l'accusé. Une confirmation répétée après perte de réponse conserve la date initiale.
- La protection cryptographique renforcée reste limitée à la transition provisoire. La confirmation la lève. Une tentative abandonnée expire après 24 heures, sans prolongation automatique ni suppression de fiche. La dernière trace confirmée est conservée.
- Après migration, la réinscription classique avec le même UUID reste autorisée, y compris après changement de clé. La politique RC1 allow_unauthenticated_registration = True est conservée.
- Tests ciblés PASS sur données et composants isolés, avec vérification du format de signature RSA sur une clé jetable. La qualification PostgreSQL et le parcours opérationnel réel restent à réaliser.

### Qualifications impératives restantes

- Migration réelle du schéma PostgreSQL, verrous transactionnels et inscriptions concurrentes réelles.
- Conservation des groupes et des affectations individuelles de paquets après réinscription.
- Parcours HTTPS signé de bout en bout et réimagerie réelle avec FOG.
- Respect du délai de protection par le futur orchestrateur, démarrage opérationnel et confirmation réelle.
- Paquet toujours **NON DÉPLOYABLE**.
- Prochain chantier 2F — intégration et qualification complète.

## W109-126 — Lot 2F.1 — Qualification PostgreSQL

Qualification intégrale réalisée par Max et ChatGPT sur waptworm, Debian 12 et PostgreSQL 15 réel. Résultats acquis sans correction du code.

- PASS pour l'initialisation native du schéma historique 1.8.3.0 depuis 060b757a, la migration native vers 1.8.3.1, le champ padit_transition JSONB nullable et l'idempotence de la migration.
- PASS pour la conservation du poste, de sa description et de son groupe pendant la migration du schéma.
- Banc test_waptserver_inventory_integration.py, 8/8 PASS en 3,121 secondes. Inscriptions concurrentes et protection de l'identité, confirmation répétée, réinscription classique avec remplacement de la clé et conservation de la fiche, du groupe et de la trace.
- Expiration provisoire simulée sur PostgreSQL réel, 1/1 PASS en 0,978 seconde. Renouvellement et confirmation refusés après expiration. Nouvelle transition après expiration validée.
- Arrêt propre de l'instance PostgreSQL isolée PASS.
- La revue statique est favorable pour la conservation physique du paquet machine. Sa récupération et son utilisation après une réimagerie réelle avec FOG restent à qualifier au lot 2F.4.
- Prochain chantier 2F.2, raccordement du moteur. Paquet toujours **NON DÉPLOYABLE**.

### W109-126-K6 — Relais historique amélioré

- Décision RC1 validée. Conserver le nom padit-transition et l'ordonnancement historique des paquets. Préparer et sceller les composants dans le stockage NTFS protégé, puis prévoir un relais ponctuel indépendant sous SYSTEM. En présence de waptexit.exe, le relais est prévu au prochain démarrage. Sinon, le relais se lance en différé immédiatement.
- La fermeture atomique de l'admission des tâches n'est plus bloquante pour RC1. La fenêtre de concurrence résiduelle doit être qualifiée. Un délai dépassé, une API locale injoignable ou un résultat ambigu interdisent la poursuite. Vérifier la fin du traitement, les tâches et processus WAPT, l'arrêt effectif du service et l'absence d'écritures SQLite avant sauvegarde. Différer ou abandonner en préservant le fonctionnement historique avant bascule.
- L'empreinte persistée du manifeste et la politique indépendante des signataires autorisés doivent servir de référence aux usages critiques. Les doubles lancements, les préparations incomplètes et les interruptions doivent laisser des diagnostics et permettre une reprise contrôlée du relais.
- La qualification sous SYSTEM et avec WAPT Community historique reste à faire sur une VM dédiée. Paquet toujours NON DÉPLOYABLE, publication interdite.

### W109-126-K6C — Politique de confiance du relais

- La solution initiale prévoyait que la Maintenance provisionne signer-policy.json directement dans le stockage NTFS protégé ProgramData\PADIT\Transition, hors staging et hors paquet. Les valeurs engine_sha256 et installer_sha256 identifient les certificats Authenticode autorisés par rôle. Leur remplacement relève du même canal indépendant. Une politique manquante ou invalide interdit le relais.
- K6D doit revoir la limite PT30M de la tâche planifiée avant toute bascule réelle. Cette limite ne doit pas interrompre le moteur pendant une phase critique.
- Paquet toujours NON DÉPLOYABLE, publication interdite.

### W109-126-K6C.2D et K6C.3 — Qualification NTFS et confiance WAPT

- Max a qualifié la fixture NTFS dans la session Maintenance élevée sur VM109. SHA256 du binaire PASS, privilèges administrateur PASS, code retour 0. Le manifeste v2 sans empreinte, les modifications du manifeste et des composants et le retour à v1 sont refusés. L'erreur 1307 provenait de l'absence d'élévation UAC.
- Politique désormais transportée dans le paquet signé par WAPT, intégrée aux composants du manifeste v2 et vérifiée depuis le stockage protégé. Un nouveau paquet signé porte les nouvelles empreintes lors du renouvellement.
- Paquet toujours NON DÉPLOYABLE, publication interdite.

### W109-126-K6D — Cycle de vie et reprise du relais

- Le délai du Planificateur Windows est fixé à PT0S. Les délais propres aux phases restent applicables.
- Le moteur vérifie l'identifiant et le contenu approuvé sous le verrou de transition puis inscrit atomiquement la consommation du relais. Il désactive la tâche jusqu'à la fin de la transition. Une relance vérifie l'état sans prendre à nouveau le contrôle.
- Une programmation absente peut être reprise. Une tâche de démarrage déjà armée est conservée. Une demande immédiate dont l'issue est incertaine est conservée pour examen sans relance automatique.
- Une interruption en phase critique conduit à RECOVERY_REQUIRED. Le nettoyage supprime uniquement la tâche vérifiée après un état terminal cohérent. Les données de récupération restent en place.
- Banc simulé PASS. La qualification du Planificateur et d'un redémarrage sous SYSTEM sur une VM dédiée reste à faire. Paquet toujours NON DÉPLOYABLE, publication interdite.

### W109-126-K6E — Bilan du lot 2F.2A

- Contrat de paquet signé, contrôle de confiance avant premier lancement, persistance NTFS, adaptateur du Planificateur, attente de la file WAPT et garde de reprise disponibles. K6E corrige le libellé NT AUTHORITY\SYSTEM utilisé pour reconnaître une tâche appartenant à la transition.
- Une invocation explicite de --historical-relay avec le GUID, depuis l'image du stockage protégé, peut vérifier une transition déjà réclamée même si sa tâche est désactivée. Elle ne reprend pas l'orchestration métier. Un installateur à l'issue incertaine bloque la suppression terminale de la tâche et impose de préserver les données.
- Le prochain raccordement doit relier le hook authentifié à la préparation et à la copie protégée complètes, à la collecte SQLite, à la persistance puis à ProgramHistoricalRelay. L'entrée du relais doit ensuite transmettre la main à l'orchestrateur 2F.2B avec ses vérifications de reprise, de sauvegarde et de bascule. Le hook et la publication restent bloqués. Paquet NON DÉPLOYABLE.
- Restent à qualifier sur VM dédiée le parcours WAPT Community 1.8.2.7393 avec binaires PADIT réellement signés, le premier lancement et la persistance de bout en bout, le Planificateur sous SYSTEM en modes immédiat et démarrage, l'interruption et le nettoyage réels, la libération de la file, des processus et de SQLite, ainsi que Windows 7 SP1. Les PASS sur fixtures et la qualification NTFS Maintenance sont acquis.

### W109-126-L1 — Parcours préparatoire 2F.2B sur fixtures

- Entrée Python réservée aux fixtures. Collecte réelle de l'identité SQLite en lecture seule, authentification WAPT, staging par adaptateur, contrôle Authenticode et verrouillage avant remise au moteur, persistance de l'empreinte puis programmation. Le hook de production refuse toujours l'installation.
- Le pilote natif x86 utilise le stockage, le manifeste et l'état existants avec un ordonnanceur simulé. L'entrée --historical-relay revérifie et réclame la transition. Le pilote rend la main au point PRECHECK, avant sauvegarde ou action sur l'agent.
- Banc Python PASS avec signataires, ordonnanceur et stockage natif simulés. Deux modes, échecs de préparation, confiance et programmation, interruption et disparition des sources. Compilation du pilote natif PASS. L'essai natif s'est arrêté sur erreur Windows 1307 à la création du stockage protégé dans la session Codex. La qualification intégrée est à poursuivre avec un jeton administrateur élevé en VM dédiée, sans tâche Windows réelle pour ce pilote.
- Le point de remise est prêt pour le futur orchestrateur local. Le moteur ne déclenche aucune sauvegarde dans ce lot. Paquet toujours NON DÉPLOYABLE, publication interdite.

### W109-126 — Qualifications L1 et raccordement local L2

- Max a qualifié test_fixture_hook_to_native_relay en session Maintenance élevée sur VM109. 1/1 PASS en 5,872 secondes. Stockage NTFS et pilote natif réels. Authentification WAPT avec certificat de fixture, ordonnanceur et signataires Authenticode simulés. L'élévation UAC a résolu l'erreur 1307. La normalisation des chemins a été corrigée uniquement dans le banc. Les protections de production sont préservées.
- L2 raccorde les précontrôles, la prise de contrôle, la sauvegarde vérifiée et l'installation locale jusqu'à VERIFYING. Le contenu et la sauvegarde sont revérifiés, et le marqueur installer.pending et le Job Object encadrent le lancement. Aucun parcours ne valide COMPLETED. Le point d'entrée de production reste fermé.
- Banc L2 x86 compilé. Les huit scénarios avec service et installateur fictifs restent à exécuter en Maintenance élevée. La restauration intégrée et la reprise après interruption relèvent de L3. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-L2B — Qualification locale et restauration NTFS

- Maintenance a qualifié sept scénarios L2 sur huit. PASS pour l2-precheck, l2-control, l2-save, l2-ok, l2-backup, l2-tamper et l2-timeout.
- L2A a corrigé la création du dossier vide du Planificateur dédié à la fixture. l2-launch atteint désormais le retour arrière après l'échec de CreateProcessW.
- Sur la fixture en échec, agent\private\machine.crt a perdu l'indicateur AI de la DACL alors que les ACE héritées restent présentes. Le manifeste de cet essai est inaccessible au jeton Codex. Le moteur préserve désormais un SDDL déjà exactement identique au manifeste et conserve la vérification stricte après toute réapplication nécessaire.
- Le nouveau test l2-launch compare le SDDL hérité avant sauvegarde, dans le manifeste et après restauration. Qualification élevée encore attendue. Ce changement concerne la restauration NTFS du lot 2C.2 et les retours arrière après échec d'installation du lot 2D. L3 n'a pas commencé. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126 — Clôture L2 et reprise locale L3

- Maintenance élevée sur VM109 : PASS inherited machine.crt SDDL preserved exactly, PASS l2-launch, PASS L2B (1 scenario). Bilan L2 définitif 8/8 PASS. La comparaison exacte des descripteurs et la correction ApplyMetadata sont conservées.
- L3 reprend les phases stables. Une sauvegarde partielle est conservée et abandonnée après vérification du service historique. Une installation à l'issue incertaine bloque toute relance et tout retour arrière. Une restauration interrompue sans installateur incertain réutilise le moteur de restauration après vérification intégrale de la sauvegarde.
- Le refus de COMPLETED sans confirmation serveur est conservé. La confirmation appartient à 2F.2C. Le chemin réel reste désactivé jusqu'à qualification de l'inventaire des ajouts, du retour arrière et de la reprise sur VM dédiée.
- Routage L3 x86 PASS. Banc Maintenance compilé pour l'abandon d'une sauvegarde interrompue, l'installateur incertain, la reprise de restauration avec DACL réellement modifiée et l'échec de restauration. Exécution élevée encore attendue. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-L3A — Isolation du banc de sauvegarde interrompue

- Maintenance élevée sur VM109 : PASS l3-pending, PASS l3-rollback, PASS l3-restore-fail. La DACL protégée réellement modifiée de machine.crt a retrouvé exactement son SDDL d'origine. Bilan L3 : 3/4 PASS.
- Le seul échec provient du balayage global des processus historiques appelé dans une fixture alors que le véritable service WAPT fonctionne. La fixture vérifie désormais la fin de son propre processus SCM, identifié par PID, date de création et image, ainsi que la quiescence SQLite. Le contrôle de production reste inchangé.
- Pilote x86 compilé. Seul l3-backup-interrupted reste à rejouer en Maintenance. 2F.2C n'a pas commencé. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-L4 — Clôture du lot 2F.2B

- Maintenance élevée sur VM109 : Fixture SCM PID 7376, Fixture process exit confirmed 0 ms after SCM stop, PASS l3-backup-interrupted, PASS L3A (1 scenario).
- Bilan cumulé sur fixtures : L1 1/1 PASS, L2 8/8 PASS, L3 4/4 PASS. Conservation exacte du SDDL hérité et restauration exacte du SDDL protégé modifié : PASS.
- Revue L4 : une demande de restauration est refusée avant toute installation. Le banc vérifie son périmètre avant la sauvegarde. La racine d'une fixture ne peut recouvrir le stockage de production. Le contrôle x86 ciblé des nouveaux refus passe. Les essais acquis n'ont pas été relancés.
- Restent à qualifier sur VM dédiée le paquet avec signatures PADIT réelles et WAPT historique, les deux modes du Planificateur sous SYSTEM, l'arrêt et la reprise du service historique, l'inventaire exact des ajouts de l'installateur, la conservation de l'identité et de SQLite après installation, ainsi que les interruptions et retours arrière réels. Windows 7 SP1 et Server 2012 R2 restent à qualifier. La confirmation serveur relève du prochain lot 2F.2C.
- Le hook de production demeure verrouillé. Les entrées natives publiques ne déclenchent pas la sauvegarde ni l'installation. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-M1 — Enregistrement provisoire du serveur cible

- Acquis conservés sans nouvelle exécution : L1 1/1, L2 8/8, L3 4/4 et qualification PostgreSQL réelle du lot 2F.1.
- Depuis VERIFYING, l'orchestrateur verrouille et revérifie le contenu approuvé. Il compare la clé et le certificat installés à la sauvegarde historique vérifiée. Le collecteur signé est inclus dans le contenu préparé et contrôle SQLite en lecture seule, l'UUID et le mode historique d'identification avant le POST signé vers /transition/enroll sur HTTPS authentifié.
- Le serveur retourne l'état et expires_at du même enregistrement protégé, y compris lors d'un rejeu. L'état local persiste pending avant l'appel puis provisional et l'échéance du serveur après validation du reçu. Une réponse incertaine garde pending sans rejeu ni restauration automatiques. Une échéance expirée est refusée. Aucun passage à COMPLETED.
- Test de fixture Python M1 PASS et compilation Windows x86 PASS. Restent à qualifier le lancement du runtime PADIT installé, la persistance NTFS intégrée et les échanges avec un serveur de qualification. Le nonce et l'inventaire signé existants restent réservés à la confirmation définitive. La reprise complète appartient aux prochains sous-lots.
- Hook de production toujours verrouillé. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-M2 — Confirmation par inventaire signé

- Depuis VERIFYING et après reçu provisoire, le runtime installé vérifie à nouveau l'identité en lecture seule et collecte host_info et la version PE pour wapt_status. Les deux sections portent le même nonce. Le POST signé passe par le canal HTTPS authentifié existant vers /update_host.
- Le serveur refuse un identifiant de transition sans nonce. La confirmation transactionnelle existante relit les sections enregistrées pour produire les empreintes. Le client exige le nonce, les empreintes, l'UUID, l'identifiant de transition et l'horodatage. Le reçu validé est persisté séparément de l'enregistrement provisoire.
- Une demande sans reçu exploitable laisse remote_confirmation à pending et bloque rejeu et restauration automatiques. Le marqueur et les données de récupération sont conservés. La réconciliation après interruption et la gestion globale de l'expiration relèvent de M3.
- Banc M2 PASS avec signature cryptographique sur clé de fixture et transport simulé. Compilation Windows x86 PASS. VERIFYING est conservé après le reçu distant. Le démarrage opérationnel et la vérification finale du service doivent être raccordés et qualifiés avant COMPLETED. Le parcours intégré avec runtime installé, NTFS et serveur de qualification reste à tester.
- Hook toujours verrouillé. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-M3 — Réconciliation et finalisation locale

- Nouveau contrat POST /transition/status en lecture seule. Corps signé avec UUID, identifiant de transition et challenge, transport HTTPS avec CA approuvée. Le serveur exige la preuve de possession de la clé déjà enregistrée sur une fiche unique, sous le verrou transactionnel UUID. Il retourne le challenge, l'heure serveur et l'état unknown, provisional, expired ou confirmed. Après confirmation, il restitue la preuve immuable enregistrée dans la même transaction que la confirmation. Aucune prolongation de la protection ni modification du parcours FOG.
- Une demande pending récupère un reçu local valide ou consulte le serveur. La confirmation récupérée doit correspondre au nonce et aux deux empreintes enregistrés avant l'envoi. L'absence de fiche authentifiable, une demande inconnue, une preuve absente ou l'indisponibilité du serveur laissent l'issue incertaine. Aucun rejeu ni restauration automatique. Un provisoire expiré est signalé à partir de l'heure serveur. Le POST d'inscription conserve sa fenêtre de fraîcheur et peut être refusé si l'horloge du poste en sort.
- L'inventaire normal du runtime PADIT remplace les deux sections minimales pour éviter de perdre des informations existantes. La preuve transactionnelle reste centrée sur host_info et wapt_status. Aucune réinscription classique ni modification des affectations n'est déclenchée par la consultation.
- Après preuve distante persistée, le service peut être démarré. COMPLETED exige un service fonctionnel, une réponse de la file locale, la configuration et la version cibles, et la concordance de l'identité avec la sauvegarde. Un échec local conserve VERIFYING et la preuve distante. Nettoyage de la tâche après COMPLETED, sauvegardes et journaux conservés.
- Fixture ciblée de réconciliation PASS et compilation x86 PASS. Restent à qualifier sur VM et serveur PostgreSQL/HTTPS dédiés : endpoint signé réel, scénario de redémarrage et reçu NTFS, inventaire complet et conservation des affectations, démarrage et non-démarrage du service PADIT, passage à COMPLETED et nettoyage. Aucun banc élevé intégré n'a été exécuté.
- Hook de production verrouillé. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-M3A — Garde de retour arrière et qualification locale

- Le retour arrière ordinaire est interdit si la confirmation distante est pending ou verified. En cas d'échec du démarrage après confirmation, VERIFYING et la preuve distante sont préservés.
- La disponibilité du nouvel agent exige un service SCM en cours d'exécution et un document valide renvoyé par la file locale. Les tâches actives et en attente sont acceptées pour ce contrôle. Les contrôles d'inactivité avant opérations destructives restent inchangés.
- Pilote Windows x86 compilé. Banc autonome Maintenance prêt, avec stockage NTFS, service SCM fictif et HTTP de boucle locale réels. Le reçu distant et le nettoyage de tâche sont simulés. Les deux scénarios restent à exécuter. Ils couvrent l'intention durable, la reprise des reçus, les gardes de retour arrière et le succès ou l'échec de l'activation.
- Hook de production verrouillé. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-M3A.1 — Contrat UTC du reçu distant

- Maintenance M3A : 0/2. Le moteur exigeait les millisecondes pour confirmed_at alors que le serveur émet un UTC à la seconde. Le reçu distant et sa relecture acceptent désormais les secondes ou trois millisecondes, en UTC canonique. Les dates impossibles et les décalages horaires sont refusés. Les horodatages internes conservent leur format strict avec millisecondes.
- Contrôles ciblés Python et Pascal PASS, compilation x86 PASS. Le banc Maintenance rejoue exclusivement m3a-ok et m3a-start-fail avec calendrier invalide, formats valides et réouverture du stockage après persistance. Résultat NTFS/SCM encore attendu. Hook verrouillé. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-M3B — Qualification du serveur cible

- Maintenance élevée : PASS m3a-ok, PASS m3a-start-fail, PASS M3A1 (2 scenarios). Qualification NTFS et SCM acquise sur service fictif, sans reprise de ces tests.
- Banc distinct pour les routes réelles sur HTTPS de boucle locale et PostgreSQL 15 isolé. Vérification du socket Unix, du port 55432, du répertoire de données et de l'absence d'écoute TCP avant toute création de base. Base éphémère dédiée et certificat de fixture. Qualification serveur encore à exécuter sur waptworm.
- La première preuve transactionnelle reste conservée pour la réconciliation. Une confirmation signée répétée avec un nouveau nonce conserve le comportement historique du lot 2F.1 et ne remplace pas cette première preuve. Une trace ancienne sans preuve répond confirmed sans fournir de preuve récupérable.
- Hook de production verrouillé. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-M4 — Clôture du lot 2F.2C

- Bilan acquis sans relance : M1, M2 et M3 PASS sur fixtures. M3A 2/2 PASS en session Maintenance élevée, via le banc M3A1 avec NTFS et service SCM fictif.
- M3B.9 sur waptworm : Ran 3 tests in 1.913s, OK, PASS M3B (3 scenarios), code retour 0. PostgreSQL 15 réel, HTTPS authentifié avec certificat de fixture et routes PADIT réelles. Le rejet volontaire SSLVerifyException est attendu.
- Le banc Werkzeug borne la lecture WSGI au Content-Length avant de transmettre le corps à l'application. La correction de délimitation et le diagnostic du transport sont propres au banc. Aucun changement de production pour ce diagnostic.
- M3B-S : instance PostgreSQL isolée arrêtée proprement. Instance principale 5432 online, PID 695934 inchangé. Répertoires et journaux de qualification conservés.
- Revue M4 : la réservation vide d'un reçu ou de son intention peut survivre à une interruption avant la persistance de l'état pending. La reprise ne réutilise que des fichiers vides du stockage protégé et refuse toute empreinte ou preuve inattendue. Correction revue statiquement, à qualifier sur Windows.
- 2F.3 : qualifier les binaires Windows x86 signés et le paquet signé par la chaîne historique WAPT, puis le parcours complet sur VM dédiée avec agent réel, relais SYSTEM, modes bandeau et extinction, arrêt et reprise du service, sauvegarde, installation, confirmation HTTPS, activation, nettoyage et retour arrière. Couvrir les interruptions aux frontières critiques, les réservations vides, les réponses perdues ou expirées, et la compatibilité des Windows ciblés.
- 2F.4 : réimager avec FOG un poste migré sur le banc dédié. Vérifier la réinscription avec le même UUID et une nouvelle clé, la conservation de la fiche, de la description, des groupes et de la trace, ainsi que la récupération et l'application du paquet machine et des affectations individuelles.
- Hook de production verrouillé. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-M4A — Qualification ciblée des réservations NTFS

- Banc Windows x86 compilé avec FPC 3.2.2 : PASS. Le banc appelle le même mécanisme de réservation et de choix de commande que le moteur, dans un stockage NTFS isolé. Le point d'entrée du banc est limité à sa compilation dédiée.
- Cas couverts : fichier absent, reprise avec réservations vides, refus du reçu ou de l'intention non vide avec conservation exacte du contenu, puis choix de la seule commande de réconciliation après réouverture avec état pending. Aucun appel réseau n'est effectué par le banc.
- Exécution NTFS par Max en Maintenance élevée : PASS, code retour 0. Archive W109-126-M4A-qualification.zip, SHA256 b0787c1800c31807d8c70c6344d9b43e6401e57ed82ffb128e17199b7b4ac565. Les qualifications M1 à M3B restent acquises.

  ```text
  PASS nonempty receipt refused and preserved
  PASS missing reservation created; nonempty intent refused and preserved
  PASS empty reservations reused after reopening
  PASS pending selects read-only reconciliation and preserves existing content
  PASS m4a
  PASS M4A (exit 0)
  ```

- Lot 2F.2C clos. Le lot 2F.3 reste à engager. Hook de production verrouillé. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-N1 — Constat sur les templates de transition

- Les deux templates de transition sont présents dans les sources. Le constructeur copie l'arbre templates et Inno Setup le prend en charge par joker avec skipifsourcedoesntexist. Le constructeur n'exigeait pas individuellement les deux fichiers, ce qui permettait d'omettre un template sans erreur explicite.

### W109-126-N2 — Fiabilisation du constructeur Windows

- Référence VM109 sur release/1.8.3, HEAD c45e607c14fb1901844015dfbedf219cfd006c2c. SOGrid local à e65c40fe, gitlink c65abdfa inchangé.
- Une liste commune rend obligatoires templates/padit_transition_setup.py et templates/padit_transition_confirmation.py. Assert-File vérifie les sources puis l'arbre produit assemblé avant la compilation Inno Setup et signale le chemin exact de tout fichier manquant.
- Syntaxe PowerShell et git diff --check PASS. Contrôles isolés PASS pour les deux fichiers présents et pour l'absence de chacun dans les sources et dans l'arbre assemblé. Aucun lancement de la construction produit, aucune reconstruction du runtime et aucune requalification du BuildKit.
- Le hook demeure verrouillé et son raccordement à l'orchestrateur reste en attente. Paquet NON DÉPLOYABLE. Publication interdite.

### W109-127 — Clôture de l'extension disque VM109

- Disque virtuel agrandi de 80 à 100 Gio. Partition C: de 98,90 Gio avec 28,16 Gio disponibles. WinRE réactivé sur la partition 4.
- Kit-staging, BuildKit et runtimes préservés. Aucun nettoyage supplémentaire requis.

### W109-126-N5C4 — Validation Authenticode isolée de l'installateur

- Nouveau vérificateur Pascal Win32 pour un certificat autosigné explicitement approuvé. SHA256 du fichier entier, signature CMS et condensat Authenticode PE SHA256 vérifiés séparément. Le certificat signataire vérifié doit correspondre exactement au DER approuvé et à son empreinte. Contrôles d'autosignature, de validité courante, d'EKU Code Signing et de Key Usage digitalSignature si présent.
- Uniquement une entrée de certificat PE, un signataire et un certificat CMS embarqué. Les signatures imbriquées sont refusées. Les attributs d'horodatage reconnus ne prolongent pas la validité du certificat et ne servent pas de preuve de confiance. La confiance du certificat autosigné repose sur l'approbation explicite du DER. Les CA et autorités d'horodatage privées restent hors périmètre. Le retrait du certificat approuvé devra être défini lors du raccordement.
- Compilation du seul pilote Windows x86 avec le FPC 3.2.2 de Lazarus 4.8 : PASS. Essais avec certificats synthétiques et véritables signatures PE : 11/11 PASS. Le certificat positif est absent des magasins Root et TrustedPeople du compte et de la machine. Cas négatifs : mauvais certificat, mauvais pin, mauvais SHA256 fichier, PE altéré, CMS altéré, EKU incorrect, Key Usage incorrect, expiration, fichier non signé et signature imbriquée.
- Pilote de qualification en lecture seule W109-126-N5C4-verifier.exe dans PADIT-transfer. Restent à qualifier l'agent réel 1.8.3.7774 avec le certificat public du parc obtenu indépendamment, SYSTEM, Windows 7 SP1 et Server 2008 R2 SP1. Confiance Windows et WinVerifyTrust inchangés pour les parcours existants. Aucun raccordement au générateur, au template historique ou à l'orchestrateur.
- Hook verrouillé. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-N5C5 / N5C6 — Qualification Maintenance et générateur

- N5C5 Maintenance : PASS Verifier SHA256, PASS isolated Authenticode, PASS N5C5 (exit 0). Agent 1.8.3.7774 SHA256 9B8C06C208E2DFB01B8C939AD3535EDACFC46A37B6B6C897372485B856880C1A. Certificat public issu du répertoire SSL historique WAPT et approuvé indépendamment de l'EXE, SHA256 DER 1FD856F87E68B468839639287AA08E4413869C81D78E069CD6B1917CDD456734.
- Décisions RC1 : aucune expiration propre au paquet. Le certificat doit rester valide à l'instant du contrôle isolé, sans prolongation par horodatage. La protection provisoire serveur reste limitée à 24 heures et distincte de la validité du paquet. Le comportement historique de réinscription FOG est préservé.
- Le générateur utilise par défaut la confiance Windows et conserve sa politique historique. Le mode isolé exige un DER public approuvé fourni par l'appelant, authentifie le moteur sous Windows et maintient les trois fichiers verrouillés pendant l'appel natif. La politique version 2 du mode isolé contient les empreintes par rôle. Le DER et la politique sont liés au manifeste du paquet signé. Aucun repli de politique.
- Nouvelle entrée native --verify-isolated-installer, sans effet sur le magasin Windows, l'installation ou l'état de transition. Le pilote utilise la même fonction de lecture et de validation. Aucun raccordement au template de préparation historique ni au relais. Le template historique refuse la nouvelle forme de politique.
- Six tests ciblés de génération Python 2.7 PASS. Les verrous sont réels et les réponses du processus sont simulées dans les tests Python. Pilote Win32 sur signatures synthétiques 11/11 PASS. Compilation du seul projet wapttransition Win32 PASS avec Lazarus 4.8 / FPC 3.2.2.
- L'appel de bout en bout avec le moteur compilé et signé reste à qualifier en Maintenance élevée. Le lancement du moteur en session Codex a retourné l'erreur UAC 740, conformément au manifeste requireAdministrator conservé. Sous Python 2.7, le générateur refuse les chemins non représentables sans perte dans la page de codes Windows.
- Hook verrouillé. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-N5C7 — Politique Authenticode isolée de la préparation à la reprise

- Qualification N5C6A réelle en Maintenance élevée : PASS real Windows Authenticode and engine fingerprint ; PASS real generator -> isolated native verifier -> verified WAPT package ; PASS policy v2, role fingerprints and approved DER bound to the signed manifest ; PASS NON DEPLOYABLE, no publication ; PASS N5C6A (exit 0).
- Le template Python 2.7 authentifie d'abord le paquet WAPT. Le manifeste authentifie ensuite la politique et, en v2 isolée, le DER d'installateur. Il vérifie le SHA256 des images et, avant tout lancement du moteur, la confiance Windows et l'empreinte par rôle du moteur. Il utilise ensuite --verify-isolated-installer ou le contrôle Windows historique selon la politique. Les fichiers et les répertoires concernés restent verrouillés pendant la validation et la remise au moteur.
- Le stockage protégé vérifie le DER et les autres composants contre le manifeste approuvé. Relais et reprise rechargent la politique authentifiée et revérifient les signatures. Les précontrôles et la vérification immédiatement avant installation appliquent le même mode. Le moteur reste sous WinVerifyTrust. Les incohérences de politique et le repli vers Windows avec un DER v2 sont refusés.
- Aucune expiration propre au paquet. Validité courante du certificat obligatoire en mode isolé, sans prolongation par horodatage. Protection provisoire de 24 heures inchangée. Retirer un certificat de la configuration ou refabriquer un paquet ne révoque pas une politique déjà signée et préparée. Ce lot n'introduit ni distribution d'une révocation ni expiration.
- Tests ciblés Python 2.7 : 3/3 PASS. Les signatures de ces tests sont simulées et les verrous sont réels. Analyse Pascal de la politique v2 : PASS. Compilation Win32 du seul moteur et du banc : PASS. L'archive W109-126-N5C7-qualification.zip prépare les essais réels en Maintenance, avec DER du parc, moteur signé, NTFS protégé et relecture depuis un second processus. Exécution sous SYSTEM et parcours réel encore à qualifier.
- Hook verrouillé. Relais non raccordé à RunLocalOrchestrator. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-N5C7A — Qualification Authenticode réelle en Maintenance élevée

- Max a qualifié le générateur réel, le template historique et le vérificateur natif avec le moteur signé, le DER du parc et le stockage NTFS protégé. Le manifeste persisté et ses composants ont été revérifiés après réouverture.

  ```text
  PASS real Windows Authenticode and engine fingerprint
  PASS real generator -> isolated native verifier -> verified WAPT package
  PASS policy v2, role fingerprints and approved DER bound to the signed manifest
  PASS NON DEPLOYABLE, no publication
  PASS reopened protected payload and verified persisted manifest, DER and PE signatures
  PASS historical template with actual Authenticode, protected NTFS and native verifier
  PASS N5C7 (exit 0)
  PASS N5C7A (exit 0)
  ```

- N5C7B : contrôle sous SYSTEM encore à exécuter, en lecture seule avec le contenu protégé et l'empreinte approuvée du banc N5C7A. Hook verrouillé. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-N5C7B / N5C8 — Qualification SYSTEM et revue finale

- Qualification réelle N5C7B par Max en Maintenance :

  ```text
  Effective identity: AUTORITE NT\Système [S-1-5-18]
  Bench exit: 0; scheduler result: 0
  PASS reopened protected payload and verified persisted manifest, DER and PE signatures
  PASS N5C7B (SYSTEM, bench exit 0)
  ```

- Revue cumulative : la signature WAPT authentifie le manifeste, la politique et le DER. Les parcours protégés lient la reprise à l'empreinte approuvée. Le moteur est vérifié par Windows et par son empreinte de rôle après génération. Les modes historique et isolé sont distincts, sans repli automatique.
- Point bloquant de revue avant intégration : en mode isolé, le générateur accepte comme vérificateur un moteur dont la signature Windows est valide, puis inscrit l'empreinte constatée dans la politique. Aucun pin PADIT d'origine indépendante n'est comparé avant l'invocation. Le PASS avec le signataire Thouet Software ne couvre pas le refus d'un autre éditeur approuvé par Windows. Correction du code soumise à validation.
- Point de cohérence : la version PE est lue avant le verrou utilisé pour le SHA256 et la signature de l'installateur. Cette lecture doit porter sur la même image verrouillée. Le précontrôle natif refuserait ensuite une version incohérente.
- Décisions confirmées : aucune expiration propre au paquet, validité courante obligatoire du certificat en mode isolé, aucun prolongement par horodatage, protection provisoire serveur de 24 heures inchangée et comportement historique FOG préservé. Restent à qualifier Windows 7 SP1 et Windows Server 2008 R2 SP1.
- Hook verrouillé. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-N5C8A — Autorisation du moteur et cohérence de l'installateur

- Le mode isolé exige le SHA256 DER du signataire moteur dans la configuration de confiance de la console, option transition_engine_signer_sha256 de la section [global]. L'administrateur de la distribution renseigne cette valeur depuis le certificat public de signature approuvé de la release ou les métadonnées authentifiées remises par le constructeur signé, avant de lancer le générateur. L'empreinte ne provient pas de l'EXE à vérifier. Aucun pin figé dans PADIT et aucun provisionnement automatique ajouté par ce lot.
- Le générateur verrouille le moteur, exige Windows Authenticode valide et compare le signataire observé à la référence avant toute invocation. Une valeur absente, invalide ou divergente bloque la génération. Le mode Windows historique, sans invocation du moteur par le générateur, conserve son contrat.
- Le verrou de lecture de l'installateur couvre la version PE, le SHA256, la signature et la création du paquet signé. Le générateur recontrôle le SHA256 des octets effectivement incorporés avant remise du paquet.
- Tests Python 2.7 ciblés : 4/4 PASS. Signataire attendu et autre signataire Windows approuvé simulés, absence et valeur incorrecte refusées, verrous NTFS réels pendant la lecture PE et l'archivage. Le nouveau contrôle du pin reste à exercer avec la configuration approuvée en Maintenance si qualification réelle requise. Aucune relance des qualifications acquises sans rapport avec ces corrections.
- Validité du paquet et protection provisoire serveur inchangées. Hook verrouillé. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-N5C9 — Clôture du chantier Authenticode isolé

- Qualification réelle N5C8B par Max en session Maintenance élevée :

  ```text
  PASS real Windows Authenticode and engine fingerprint
  PASS absent approved engine pin refused before native invocation
  PASS wrong approved engine pin refused after real Authenticode and before native invocation
  PASS correct independently approved engine pin accepted with real native invocation
  PASS real generator -> isolated native verifier -> verified WAPT package
  PASS policy v2, role fingerprints and approved DER bound to the signed manifest
  PASS NON DEPLOYABLE, no publication
  PASS N5C8B (3 scenarios, exit 0)
  ```

- Chantier N5C clos. Restent au suivi la qualification Windows 7 SP1 et Server 2008 R2 SP1, l'intégration ergonomique des références de confiance dans la future interface de transition de la console sans imposer l'édition manuelle de l'INI, et le raccordement opérationnel du hook et du relais à l'orchestrateur.
- Hook verrouillé. Paquet NON DÉPLOYABLE, publication interdite. N5D non commencé.

### W109-126 — Checkpoint de fin de journée du 30/11/2026

- N5C10 : intégration GitHub PASS. Commit officiel ebb8edb64d7010df874acdbe2d911d3d8cffb19a.
- N5D1/N5D2 : worktree Product aligné. SOGrid c65abdfa, compteur Git 7775.
- N5D3 : construction Windows x86 signée PASS. Version 1.8.3.7775. Installateur : C:\padit-04-product-7775\waptsetup\waptsetup.exe. Taille : 39581528 octets. SHA256 : 6D5801ADC990E113FAA4FF11922D6760973A86641077FF89E01A4C7BB66E150B.
- N5D4 : moteur signé et templates PASS. SHA256 moteur : 298D64DFA1210123EABD7905127DD047F695A73F6E819441F02D9A92F939A477. SHA256 DER du signataire moteur approuvé : 6AC1CC6A5A51BF2778089FF29D5DF35786192C87E9DC610FF196C1FDC54647A8.
- N5D5 : installation sur VM de qualification PASS. Moteur conforme, service Running.
- N5D6 : Max confirme la génération de l'agent 7775. Son empreinte SHA256 et sa version PE restent à relever lors de la reprise.
- Reprise : N5D7, qualification de la génération du véritable paquet de transition avec la politique de confiance isolée. N5D7 non commencé.
- Hook verrouillé. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-N5D7A / N5D7B — Artefacts du produit signé 7775

- N5D7A PASS. Agent réel : C:\Users\Public\Documents\PADIT-transfer\waptagent-7775.exe, 38537672 octets. FileVersion et ProductVersion : 1.8.3.7775. SHA256 : C87D6734623D0DA538CDC72E3CB652444D36481B13166B6842D6EB3A5175D5AA.
- Authenticode Windows de l'agent : UnknownError, racine non approuvée, attendu pour le certificat du parc. Certificat CN=0790007d, thumbprint 5E7D6D9A69B720F496AE994A48BD4335A857BE4B, valide du 17/12/2018 au 14/12/2028. DER approuvé indépendamment : W109-126-N5C5-approved.der dans PADIT-transfer, SHA256 1FD856F87E68B468839639287AA08E4413869C81D78E069CD6B1917CDD456734.
- N5D7B PASS. Moteur définitif signé : C:\padit-04-product-7775\wapttransition.exe. SHA256 : 298D64DFA1210123EABD7905127DD047F695A73F6E819441F02D9A92F939A477. Référence approuvée SHA256 DER du signataire : 6AC1CC6A5A51BF2778089FF29D5DF35786192C87E9DC610FF196C1FDC54647A8.
- N5D7C : procédure de génération locale avec le produit 7775 et la politique isolée v2. Les URL, certificats publics de confiance et paramètres de signature WAPT sont fournis en Maintenance. Qualification réelle de la génération en attente.
- Hook verrouillé. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-N5D7C.7 — Préparation de la qualification sur VM107

- Paramètres confirmés par Max : source https://172.20.127.81, cible https://waptworm.genevoix-signoret-vinci.fr.lan, dépôt https://waptworm.genevoix-signoret-vinci.fr.lan/wapt, préfixe 0790007d. Même certificat de signature WAPT sur SCRAB et waptworm. La clé présumée reste sur son partage et sa correspondance doit être contrôlée par le banc.
- Rotation HTTPS de waptworm confirmée : autosigné RSA 3072 / SHA256, CN et SAN waptworm.genevoix-signoret-vinci.fr.lan. Validation stricte 0 (ok), Nginx actif, clé mode 600. Sauvegarde : /opt/wapt/waptserver/ssl/.tls-backup-20261201-094923. SHA256 DER public : C134809707C34CBC9FBDD56F9F7038C9C413EDDCAFB1036122BEEB5750AA6EAE.
- Banc autonome public pour VM107. Signature WAPT en session Maintenance normale via UNC. UAC uniquement pour le contrôle natif local, avec moteur 7775 installé, Authenticode et pin indépendant. Validation HTTPS stricte depuis VM107 et génération locale encore à exécuter. Aucune connexion à SCRAB dans le banc.
- Suivi restauration serveur : lors d'un changement de FQDN, vérifier le CN et le SAN du certificat HTTPS, la chaîne approuvée et la validation stricte depuis un client avant reprise.
- Hook verrouillé. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-N5D8 — Clôture N5D7 et préparation du raccordement

- N5D7C.7 PASS sur VM107 en Maintenance non élevée, avec élévation du seul contrôle natif.
  - PASS strict HTTPS from VM107 using the approved certificate
  - PASS elevated installed verifier with independent signer pin
  - PASS N5D7C.7, WAPT signature and isolated policy v2, NON DEPLOYABLE
- Paquet réel généré localement : C:\Users\Maintenance\AppData\Local\Temp\W109-126-N5D7C7-100f1c58607d49a28173d0a8b08b9b2f\qualification\output\0790007d-padit-transition_1.8.3.7775-1.wapt.
- N5D7 clos. Prochaine étape : raccorder le hook et le relais à l'orchestrateur uniquement pour un pilote sur VM dédiée après qualification de la préparation, de l'inactivité, du périmètre de restauration et des reprises. Prévoir un instantané VM indépendant de la sauvegarde native.
- Hook verrouillé, relais non raccordé à RunLocalOrchestrator. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-N6A.1 — Préparation authentifiée seule

- Découpage validé : N6A préparation réelle, N6B relais SYSTEM et inactivité, N6C orchestrateur et qualification du rollback, N6D migration pilote réelle. Seul N6A.1 est engagé.
- Le point d'entrée interne du template authentifie d'abord le paquet WAPT et la politique moteur/installateur. Il réutilise les verrous et les modes Authenticode acquis, puis collecte l'identité et la configuration en lecture seule. La commande native --prepare-authenticated-payload reçoit l'instantané par entrée standard, prépare et revérifie le contenu sous NTFS protégé.
- L'identifiant PRECHECK est persisté avant la copie. Le digest d'approbation est persisté après la validation du contenu et la synchronisation de l'instantané. Un PRECHECK sans digest est une préparation incomplète, conservée pour diagnostic et bloquant une nouvelle tentative. Toute préparation existante est refusée sans écrasement. Remédiation d'une préparation partielle à qualifier avant raccordement du relais.
- Tests ciblés sur fixtures : 2/2 PASS sous Python 2.7. Signature WAPT, refus de modification, verrous et collecte SQLite réels dans ce banc, verdicts Authenticode simulés. Compilation Win32 du moteur et du pilote : PASS. Le cycle NTFS isolé reste à exécuter en Maintenance élevée : erreur de propriétaire 1307 en session Codex, protections inchangées. Archive W109-126-N6A1-qualification.zip, SHA256 7454b03b12dcb40d0febeed59c6ca3afd6699a870dc7d3f522a580413d7cade6.
- Arrêt après préparation. Hook install() verrouillé. Aucun raccordement de l'orchestrateur, aucun arrêt du service ni programmation du relais. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-N6A.2 / N6A.3 — Qualification NTFS et interruptions

- N6A.2 PASS sur VM109 en Maintenance élevée : Ran 1 test in 2.878s, OK, PASS N6A.1 NTFS (exit 0).
- Revue N6A.3 : avant PRECHECK, un fichier temporaire d'état peut subsister après un arrêt brutal sans devenir un état actif. Après PRECHECK et avant le digest, la préparation est incomplète, y compris si le contenu et l'instantané semblent complets. Après le digest, le contenu préparé reste disponible sans le répertoire d'origine et la programmation reste à effectuer.
- Le code actuel préserve les données partielles et libère les verrous à la sortie. Il ne propose pas de remédiation de préparation incomplète. L'abandon de sauvegarde et le rollback interviennent dans d'autres phases.
- Proposition soumise à validation : identifier explicitement une préparation complète et revérifiée. Pour une préparation incomplète, permettre un abandon explicite sous verrou, avec archivage NTFS protégé sans écrasement et opération reprenable après interruption. Refuser toute action en présence d'un relais actif ou incertain, d'une sauvegarde ou d'une installation engagée. Vérifier aussi la présence et l'intégrité de l'instantané avant toute future programmation.
- Aucun changement de code pendant la revue. N6B non commencé. Hook verrouillé. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-N6A.4 — Réouverture et abandon contrôlé

- En fin de préparation, payload_sha256 et historical_sha256 sont persistés ensemble. --verify-preparation revalide l'identifiant PRECHECK, l'instantané, le manifeste et les composants sous verrou. Les anciens états sans les deux preuves sont refusés.
- --abandon-preparation autorise un abandon explicite au seul identifiant PRECHECK incomplet. Toute tâche de relais présente ou non vérifiable, revendication de relais, sauvegarde engagée, installation incertaine ou phase incompatible bloque l'opération. Le Planificateur est consulté en lecture seule.
- L'intention est persistée dans l'état actif avant tout déplacement de données. Staging et diagnostics sont déplacés dans archive/{transition_id} sur NTFS, sans remplacement. Les deux arbres sont vérifiés avant le déplacement final de state.json. La reprise reconnaît les éléments déjà déplacés, refuse les conflits et retrouve une archive terminée si la réponse a été perdue. Les archives restent conservées.
- Compilation Win32 du moteur et du pilote : PASS. Nouveau banc Python 2.7 et ZIP vérifiés. Essai Codex bloqué à la création du stockage protégé par Windows 1307. Qualification NTFS ciblée encore à exécuter en Maintenance élevée. Archive W109-126-N6A4-qualification.zip, SHA256 ebfa3d8b4bef4a09bbf8e2c3ca3b00dc0f82bf67797d1117224bc8ffd1dcac27. Les qualifications acquises n'ont pas été relancées.
- Aucun relais programmé, aucun raccordement de l'orchestrateur. Hook verrouillé. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-N6A.5 / N6B.1 — Clôture N6A et programmation du relais SYSTEM

- N6A.5 PASS sur VM109 en Maintenance élevée : Ran 1 test in 3.601s, OK, PASS N6A.4 NTFS (exit 0). N6A clos.
- --program-historical-relay exige l'identifiant exact et la réouverture vérifiée du PRECHECK existant, manifeste, composants et historical.json inclus. Le Planificateur utilise le même identifiant, la même image protégée et le SID SYSTEM. Le choix reste déclenchement au prochain démarrage naturel si waptexit est actif, demande immédiate dans les autres cas.
- Le relais seul tolère jusqu'à 30 secondes de contention du verrou. L'expiration renvoie le code 4, conserve la tâche et l'état, et ne déclenche aucune relance automatique. Une tâche au démarrage retrouve sa programmation existante. Une demande immédiate d'issue incertaine bloque une deuxième demande. La reconnaissance de SYSTEM accepte le SID et les noms résolus vers ce SID.
- Compilation Win32 du moteur et du pilote : PASS. Le banc simulé a rencontré Windows 1307 avant d'atteindre les scénarios, lors de la création du stockage protégé sans élévation. Banc Maintenance prêt : fixtures de programmation et d'attente, tâches réelles isolées, prise de relais sous S-1-5-18, configuration du déclenchement au démarrage sans redémarrer, et refus puis autorisation de l'abandon selon la présence d'une tâche réelle. Archive W109-126-N6B1-qualification.zip, SHA256 04a4cd75486d1c768ce967de216ad1e5275031f22c347594defe902671a8ba36.
- La fin réelle du traitement WAPT et l'inactivité de l'agent restent à qualifier avant le raccordement opérationnel. Aucun arrêt de service, installateur, redémarrage ou lancement de RunLocalOrchestrator. Hook public verrouillé. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-N6B.2A — Lecture XML du Planificateur dans le banc

- Maintenance VM109 : Ran 2 tests in 12.825s, .E. Scénario simulé PASS. La prise de relais effective sous SYSTEM a passé les assertions du scénario réel. Échec du banc lors de l'analyse XML renvoyée par schtasks, avec déclaration d'encodage incohérente avec les octets reçus.
- Le banc lit désormais le XML Unicode fourni par COM, sans deviner une page de codes console. Il retire le préambule de sérialisation et passe un flux UTF-8 cohérent à ElementTree. Contrôles locaux Python 2.7 PASS avec déclarations UTF-16, UTF-8, Windows-1252, BOM et texte accentué. Aucun changement de production.
- Chaque tâche de fixture dispose d'un nettoyage en finally, incluant la levée d'une exception XML. Le banc corrigé vérifie aussi via COM la disparition de son identifiant exact. Le nettoyage de l'exécution précédente a bien été appelé d'après le chemin de code et le traceback, sans inspection du Planificateur depuis Codex.
- Pilote Win32 réutilisé octet pour octet. Archive W109-126-N6B2A-qualification.zip, SHA256 4c89cd63c5132749a7f897b631c1579668a15aeca0c95602293163ebd7f7e8cc. Seul test_prepared_relay_real_scheduler est à rejouer en Maintenance élevée. Aucun redémarrage. Hook verrouillé, orchestrateur hors parcours. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-N6B.3 — Reprise du relais et inactivité historique

- N6B.2A PASS sur VM109 en Maintenance élevée : Ran 1 test in 10.471s, OK, PASS N6B.2A (real scheduler only, exit 0).
- Code 4 : le processus relayeur a expiré sur le verrou avant la prise de contrôle. Proposition à valider : reprise explicite au même identifiant avec PRECHECK non revendiqué, digests revérifiés et la tâche exacte, sans instance active ni en attente. Lier le code retour à la dernière tentative définitivement terminée. Réutiliser la tâche immédiate seulement si la contention est prouvée. Le déclencheur au démarrage reste prévu pour le prochain démarrage naturel. Issue indéterminée : conserver et diagnostiquer, sans relance ni duplication.
- Raccordements à qualifier : preuve de fin du traitement exact du paquet, transmission de son identité historique et contrôles sans dérogation avant l'arrêt SCM et la sauvegarde. Réutiliser la file locale, les délais bornés, les contrôles de processus, de tâches planifiées et de SQLite déjà disponibles. Une API indisponible avec service actif ne prouve pas l'inactivité. Fenêtre résiduelle historique de concurrence inchangée.
- Analyse seule. Aucun raccordement de l'orchestrateur. Hook verrouillé. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126-N6B.4 — Reprise explicite après contention

- Tentative persistée avant programmation ou lancement. La reprise conserve l'identifiant, la tâche et le contenu approuvé. Elle exige PRECHECK sans revendication, archivage, sauvegarde ou installation, puis revalide le manifeste, les composants et historical.json.
- Le code 4 doit être définitif, postérieur au résultat de référence et accompagné des marqueurs de démarrage et de contention de la tentative. Un résultat ancien ou incertain et une instance active ou en attente bloquent la reprise.
- Le premier déclenchement naturel reste armé. Le relais désactive le déclencheur de démarrage avant d'attendre le verrou. Seule une reprise explicite et corrélée peut le réarmer.
- Compilation Win32 et test natif d'attribution PASS. Banc NTFS bloqué en session Codex par l'erreur 1307. Qualification NTFS et Planificateur réel sous SYSTEM à exécuter en Maintenance élevée. Déclenchement au démarrage prévu dans le banc simulé.
- Hook verrouillé, paquet NON DÉPLOYABLE et publication interdite.

- N6B.4A PASS sur VM109 en Maintenance élevée : Ran 2 tests in 40.324s, OK, PASS N6B.4 (exit 0). N6B.4 clôturé.

### W109-126-N6B.5 — Inactivité après prise de relais

- Instantané protégé : PID, heure de création Win32 et chemin du producteur. Le producteur ponctuel doit se terminer dans le délai. Pour le processus SCM permanent, une tâche de préparation liée est exigée et la file entière doit se vider sans dérogation.
- Le relais vérifie waptexit avant et après l'attente. Il refuse une API indisponible ou invalide avec un service actif. Si le service est déjà arrêté, il vérifie les processus résiduels et les écritures SQLite. PRECHECK est conservé. Compilation Win32 et fixtures ciblées PASS.

### W109-126-N6B.6 — Revue cumulative N6A/N6B

- Intégration en attente : après revendication, une erreur ou une interruption au contrôle d'inactivité laisse PRECHECK revendiqué et la tâche désactivée. Les commandes actuelles ne permettent ni reprise explicite ni abandon archivé. Une interruption entre la persistance d'une tentative et la création de sa tâche laisse aussi une préparation complète sans procédure de résolution. Corrections soumises à validation.
- Suivi pilote : déclenchement au prochain démarrage naturel, échec exceptionnel de désactivation de la tâche, qualification intégrée avec le service historique réel, nouveau contrôle d'inactivité au moment de la prise de contrôle. La fenêtre résiduelle de concurrence historique reste acceptée pour RC1.
- VM107, 01/12/2026 : redémarrage demandé par Windows Update, waptexit observé, service WAPT démarré automatiquement après délai, moteur 1.8.3.7775 et signature Authenticode conformes. Observation du démarrage naturel uniquement. La qualification complète de waptupgrade et du relais reste à faire.
- Hook verrouillé, RunLocalOrchestrator() hors du parcours, paquet NON DÉPLOYABLE et publication interdite.

### W109-126-N6B.6A — Résolution explicite des deux blocages

- En PRECHECK revendiqué, la reprise explicite depuis le moteur protégé exige une tâche identifiée, désactivée et sans instance active ou en attente. Elle revalide le contenu et rejoue uniquement l'inactivité. La revendication et les preuves sont conservées.
- L'abandon archivé d'un PRECHECK revendiqué exige les mêmes garanties concernant la tâche et l'absence de sauvegarde, d'installation ou d'opération distante. L'intention d'archivage précède le retrait de la tâche.
- En l'absence de la tâche, la reprise explicite conserve le même identifiant et la même tentative uniquement si le marqueur de préprogrammation est présent et qu'aucune demande d'enregistrement n'a été engagée. L'intention persistée avant l'appel au Planificateur bloque les cas incertains.
- Compilation Win32 du moteur et du banc PASS. Essai local du banc arrêté à la création du stockage protégé par l'erreur NTFS 1307 en session Codex. Qualification ciblée avec Planificateur et inactivité simulés en Maintenance élevée encore attendue avant intégration.
- Hook verrouillé, RunLocalOrchestrator() hors du parcours, paquet NON DÉPLOYABLE et publication interdite.

### W109-126-N6B.7 — Clôture N6A et N6B

- N6B.6B validé sur VM109 en Maintenance élevée : Ran 1 test in 4.437s, OK, PASS N6B.6A (exit 0). Le banc utilise le stockage NTFS réel, avec Planificateur et contrôle d'inactivité simulés.
- N6A et N6B clôturés. Suspension de l'intégration Git levée.
- Restent à qualifier : déclenchement réel au prochain démarrage naturel, échec exceptionnel de désactivation de la tâche, parcours intégré avec le service historique réel, recontrôle d'inactivité lors de la prise de contrôle et résolution des états bloquants avec Planificateur et contrôle d'inactivité réels. La fenêtre résiduelle de concurrence historique reste acceptée pour RC1.
- Hook verrouillé, RunLocalOrchestrator() hors du parcours, paquet NON DÉPLOYABLE et publication interdite.

### W109-126-N6B.8 — Intégration N6A/N6B

- Intégration GitHub PASS, confirmée par Max. Référence officielle release/1.8.3 : d228c883fede47901667f733477789b2394ab0a4.
- N6C.1 : analyse des interfaces du relais vers l'orchestrateur, du périmètre de restauration et des points de reprise. Hook verrouillé, RunLocalOrchestrator() hors du parcours, paquet NON DÉPLOYABLE et publication interdite.

### W109-126-N6C.2A — Inventaire statique de la restauration

- Agent 1.8.3.7775 : SHA256 C87D6734623D0DA538CDC72E3CB652444D36481B13166B6842D6EB3A5175D5AA confirmé. Revue de waptagent.iss, common.iss, wapt.iss et services.iss dans le produit 7775, et comparaison avec le périmètre 2D.
- Points bloquants avant bascule : wapt.iss contient des actions Run ACL et installation/suppression du service sans garde ClassicInstall(), une icône de démarrage conditionnée par tâche mais sans cette garde, et une copie de cache\icons\unknown.png. Les effets effectifs des actions sans garde et de la désinstallation Inno restent à mesurer. Aucun lancement de l'agent 7775.
- Proposition : exporter pendant la génération de l'agent les destinations de la recette effective, les suppressions, les répertoires et les opérations Windows déclarées. Associer l'inventaire au SHA256 de l'EXE final signé puis l'inclure et le lier dans le paquet WAPT authentifié. Construire le plan local sous verrou avec les chemins résolus, le relevé avant bascule et la sauvegarde vérifiée. Le valider avant INSTALLING et le réutiliser à la reprise.
- Restent à qualifier sur VM dédiée : chemins personnalisés, ajouts et substitutions, ACL et suppressions de runtime, métadonnées de désinstallation, effets SCM/PATH/registre/tâches/raccourcis, fichiers verrouillés et effets différés, restauration complète avec préservation du cache et des fichiers étrangers. Hook verrouillé, paquet NON DÉPLOYABLE et publication interdite.

### W109-126-N6C.2B — Gardes Inno Setup du mode transition

- Sept entrées réservées au mode classique par ClassicInstall() : trois commandes ACL, installation et suppression de WAPTService, création du raccourci de démarrage tray et copie de cache\icons\unknown.png. Critères de version Windows, de tâche et de copie conservés.
- Validation statique Python 2.7 : 2/2 PASS. Compilation ISCC ciblée de la recette agent corrigée contre les fichiers produit 7775, dans un dossier temporaire : PASS. Qualification d'installation classique et de transition sur VM dédiée encore attendue.
- Le lancement tray conserve skipifsilent et le mode transition impose le silence. La notification ChangesEnvironment, la création de répertoires et les métadonnées de désinstallation Inno restent à inventorier ou qualifier. Les actions de désinstallation relèvent du désinstalleur.
- Suite : N6C.2C inventaire lié à l'agent signé, puis N6C.2D construction, persistance et validation du plan local. Hook verrouillé, RunLocalOrchestrator() hors du parcours, paquet NON DÉPLOYABLE et publication interdite.

### W109-126-N6C.2C — Inventaire lié à l'agent signé

- Production dans le parcours Windows de génération de l'agent Community, par prétraitement ISPP de la recette personnalisée et compilation de la recette développée. L'inventaire versionné contient les destinations, règles de copie, nettoyage, conditions et effets dynamiques relus. Un effet ou code nouveau non couvert disqualifie l'inventaire. La génération classique reste possible.
- Le SHA256 du contenu de l'inventaire est inclus avant compilation dans la ressource PE OriginalFilename, au format PI1 avec les 256 bits en base64url. Le SHA256 de l'EXE entier et sa version sont ajoutés après la signature finale. La paire est conservée automatiquement dans LOCALAPPDATA\PADIT\agent-inventories par SHA256. La récupération locale utilise cette empreinte si le fichier adjacent manque.
- Le générateur WAPT exige l'inventaire, contrôle le PE Authenticode sous verrou et vérifie l'empreinte et la version de l'EXE ainsi que la référence PE de l'inventaire. Le manifeste authentifié lie l'inventaire. Le template et le staging natif vérifient son SHA256 lorsqu'il est présent. La lecture des anciens paquets reste compatible ; les nouvelles générations de transition exigent l'inventaire.
- Fixtures Python 2.7 : 3/3 PASS, avec signature WAPT réelle et Authenticode simulé. ISCC 7.1.1 ciblé PASS avec produit 7775, export de 124 entrées et 4 875 destinations de copie, relecture du marqueur PE et récupération par SHA256 PASS sur PE non signé de qualification. Compilation Win32 du moteur PASS.
- Restent à qualifier : compilation de la console et génération/signature réelles en Maintenance, validation Authenticode de bout en bout avec le nouveau PE, mesure des effets de l'installateur sur VM dédiée et plan local N6C.2D. La rétention est locale à la console de génération. Hook verrouillé, paquet NON DÉPLOYABLE et publication interdite.

### W109-126-N6C.2C.1 — Revue de l'inventaire avant plan local

- Compatibilité de lecture volontaire pour fixtures et préparations anciennes. Le générateur exige l'inventaire des nouveaux paquets, mais le staging et Advance(tsInstalling) ne le rendent pas obligatoire. Bloquant avant raccordement : valider inventaire et plan au point natif commun avant INSTALLING, sous les verrous, avec manifeste approuvé, schéma complet, référence PE, version et empreinte de l'installateur, et sauvegarde vérifiée.
- Bloquants de couverture : la recherche par préfixe ClassicInstall() and ne garantit pas la garde de toute l'expression si une alternative est ajoutée ; les substitutions de _inventory_code_digest ne se limitent pas aux fonctions classiques ; les jokers sont relus par ISCC après l'énumération, ce qui peut ajouter des destinations absentes de l'inventaire. Restreindre les conditions et les normalisations à une liste relue ; compiler et inventorier les mêmes entrées figées, ou rapprocher un inventaire produit par le compilateur.
- Revue de l'empreinte Inno : produire la sortie ISPP avec recettes et variantes supportées, comparer le code effectif et normalisé à la référence, revoir chaque changement et les effets avant/après installation, actualiser la déclaration des effets et les tests, puis seulement approuver la nouvelle empreinte. Qualifier exclusions, noms courts, répertoires, alias, sources absentes, actions et sorties dynamiques.
- La copie complète de l'EXE dans le cache d'inventaires n'est pas utilisée pour la recherche ni nécessaire à la confiance. Conserver le seul inventaire par SHA256. Sur une autre console le cache ne suit pas l'EXE ; transférer la paire avec un sidecar adjacent, ou la transporter ensemble par le flux d'export approuvé. Sans inventaire, maintenir le refus. Aucune purge automatique.
- Analyse seule et corrections à valider avant N6C.2D. Hook verrouillé, RunLocalOrchestrator() hors parcours, paquet NON DÉPLOYABLE et publication interdite.

### W109-126-N6C.2C.2 — Consolidation de la production et de la confiance

- Inventaire de couverture v2 et compilation issus des mêmes entrées ISPP explicites. Les entrées conservent leurs conditions, renommages et options d'installation ; les répertoires issus de la récursion sont déclarés. La réapparition d'une source optionnelle ou l'ajout d'un fichier après expansion ne l'ajoute pas à la compilation. Sources obligatoires manquantes, alias ambigus et conflits refusés. Génération classique possible sans inventaire approuvé.
- Conditions classiques définies par expressions complètes. Normalisation limitée aux littéraux des routines classiques nommées ; PrepareToInstall couvert intégralement. Après modification Inno, produire la sortie ISPP de chaque variante prise en charge, comparer code brut et normalisé à la référence approuvée, examiner les effets, actualiser la déclaration et les tests, puis valider manuellement l'empreinte. Une empreinte nouvelle n'est jamais approuvée par le générateur.
- Le stockage local conserve seulement le JSON par SHA256. Le transport existant waptupgrade conserve la paire adjacente dans l'archive WAPT signée et permet sa récupération sur une autre console. L'URL historique livrant l'EXE seul conserve son contrat. Aucune purge des anciennes copies.
- RequireApprovedAgentInventory contrôle le manifeste sous verrou, Authenticode, l'empreinte et la version de l'installateur, la référence PE et le schéma de couverture. Les anciens formats restent lisibles. Raccordement obligatoire avant INSTALLING avec plan local et sauvegarde vérifiée réservé à N6C.2D.
- Fixtures Python 2.7 ciblées PASS (expansion et conditions, normalisation, stockage et transfert waptupgrade signé simulé côté transport). Compilation ISCC de la recette figée et relecture de sa référence sur PE non signé PASS. Compilation Win32 du moteur et du banc PASS. Restent à qualifier : banc natif positif et négatif sur contenu protégé avec Authenticode réel, console signée, équivalence des effets à l'installation sur VM dédiée.
- Hook verrouillé, RunLocalOrchestrator() hors du parcours, paquet NON DÉPLOYABLE et publication interdite.

### W109-126-N6C.2D — Plan local de restauration et verrou d'installation

- Plan versionné construit depuis l'inventaire authentifié v3, les destinations constatées et la sauvegarde vérifiée. L'inventaire v3 ajoute l'empreinte attendue de chaque fichier source figé. Le plan décrit le périmètre historique, les fichiers et répertoires prospectifs, les empreintes des fichiers candidats et les sorties Inno de désinstallation observées. Refus des chevauchements avec cache, stockage, base SQLite ou identité et des collisions de CA ; toutes les cibles historiques du nettoyage doivent figurer dans la sauvegarde.
- restore-plan.json est publié atomiquement puis son empreinte est enregistrée dans state.json. Liens vers identifiant, manifeste, inventaire, installateur et sauvegarde. Une interruption entre publication et liaison ne permet de rattacher le plan que si les octets correspondent exactement à un plan recalculé sur les données vérifiées. Le rollback de production relit le même plan ; inventaire et plan sont exigés avant installer.pending et par le point commun INSTALLING. Les anciennes préparations restent consultables.
- Attribution positive encore bloquante. Pour autoriser une suppression, il faut une preuve protégée de création par cette exécution authentifiée, liée au digest du plan, et une vérification sous handle de l'identité NTFS et du SHA256 du fichier avant suppression. Pour un répertoire, exiger son identité NTFS attestée et le vide au moment de la suppression. Les sorties dynamiques Inno et l'absence initiale d'une clé de désinstallation restent à qualifier. Les candidats ne deviennent jamais une liste de suppression par leur seule absence initiale. En l'absence de preuve de création qualifiée, la bascule est refusée avant le marqueur si le plan contient des ajouts prospectifs, y compris les deux CA.
- Banc Win32 n6c2d-plan PASS sur fichiers fictifs. Fixtures Python 2.7 affectées par le schéma v3 : 3/3 PASS. Compilation Win32 ciblée PASS. Reste à qualifier le parcours protégé avec installateur signé, les preuves positives d'attribution et le retour arrière complet ; N6C.2D reste ouvert.
- N6C.3 hors périmètre. Hook verrouillé, RunLocalOrchestrator() hors du relais, paquet NON DÉPLOYABLE et publication interdite.

### W109-126-N6C.2D.1 — Attribution des sorties de l'installateur

- Analyse uniquement. BeforeInstall situe l'observation préalable et AfterInstall situe le traitement d'une entrée, mais ils ne fournissent pas un handle de création ni une preuve durable que cet objet a été nouvellement créé. Le journal /LOG et la fin du Job Object restent des diagnostics et des barrières de reprise. Le journal de désinstallation peut reprendre l'historique de versions précédentes.
- Proposition à valider : limiter la publication contrôlée aux ajouts. Préparer le fichier ou le répertoire vide dans un emplacement privé sur le volume cible, relever sous handle l'identité NTFS et le SHA256 pour les fichiers, puis persister la preuve liée à l'identifiant de transition, au plan, à la tentative, à l'EXE authentifié et à la destination. Publier par renommage sans remplacement, sans copie entre volumes. En reprise, vérifier la correspondance de l'objet sous handle. Pour enlever un répertoire, exiger en outre qu'il soit toujours vide. Le moteur peut prendre en charge les deux CA puisque leurs sources authentifiées sont déjà disponibles.
- Pour les fichiers copiés par Inno, qualifier un parcours de transition qui prépare les nouvelles sorties avant publication ; les écritures ordinaires sur objets historiques couverts restent sauvegardées. Avant installation, créer seulement les répertoires prospectifs sous le même contrat ; la recette doit refuser toute création implicite hors plan. Les callbacks et les journaux seuls ne remplacent pas ce contrat.
- Option de réduction des effets à valider : Uninstallable=ClassicInstall() et garde de la clé de désinstallation en mode transition. Une simple garde de la clé ne supprime pas les fichiers Inno. Avant de retenir l'option, qualifier le devenir de l'ancien désinstalleur et la désinstallation PADIT après migration. Si les sorties Inno sont conservées, une nouvelle clé ou un nouveau fichier de désinstallation sans preuve reste hors suppression automatique.
- RECOVERY_REQUIRED si exécution incertaine, preuve absente ou incohérente pour une sortie présente, collision ou substitution empêchant le rétablissement, répertoire non vide non résolu ou trace de désinstallation hors contrat. Vérifier Windows 7 SP1 x86 et Server 2008 R2 SP1 avec handles Win32 et identité NTFS historique. Le comportement après coupure réelle reste à qualifier.
- N6C.2D reste ouvert. Hook verrouillé, RunLocalOrchestrator() hors du relais, paquet NON DÉPLOYABLE et publication interdite.

### W109-126-N6C.2D.2 — Arbitrage de la publication et de la désinstallation

- Sur la recette figée de qualification issue des fichiers produit 7775 : 4 875 occurrences de copie, 4 872 destinations fichiers uniques tous modes et 4 871 en transition, hors sorties dynamiques. 472 sous-répertoires cibles, parents implicites inclus. 3 846 fichiers (79 %) relèvent de lib\site-packages, arbre recréé par le nettoyage. Ce sont des cibles historiques possibles, pas un décompte de nouveautés. F8/F9 documentent 161 280 831 octets hors cache, sans inventaire historique de chemins conservé permettant l'intersection. Nombre de fichiers historiques, ajouts réels et nouveaux répertoires indéterminé sur les données disponibles.
- Recommandation RC1 : conserver Inno pour la recette, l'extraction, les remplacements couverts et la désinstallation. Appliquer la publication avec preuve préalable aux ajouts. Privilégier la préparation puis publication en bloc de lib\site-packages lorsqu'il est prouvé isolé et intégralement couvert ; hors de cet arbre, limiter la publication contrôlée aux ajouts et parents prévus. Ne pas utiliser des fichiers d'attente qu'Inno pourrait remplacer et dont l'identité NTFS serait perdue.
- CA : publication native sans remplacement avec preuve liée au plan ; la recette de transition vérifie les deux fichiers finaux, leur SHA256, le service arrêté et l'INI historique avant sa mise à jour. Supprimer la seconde copie et adapter le contrôle d'existence à la preuve ; comportements classiques maintenus.
- Désinstallation : privilégier le même AppId WAPT et le même emplacement/vue du registre avec journal Inno existant réutilisé et sauvegardé. Refuser en RC1 un nouveau slot ou une nouvelle clé sans preuve positive. Qualifier avant confirmation serveur le retrait des ajouts publiés par le moteur, dont les CA dans les chemins personnalisés. Une finalisation différée après confirmation ne doit jamais provoquer de rollback automatique ; elle maintient VERIFYING tant que le service et la désinstallation ne sont pas prêts.
- Analyse seule. N6C.2D reste ouvert et le verrou avant installer.pending reste en place. Hook verrouillé, RunLocalOrchestrator() hors du relais, paquet NON DÉPLOYABLE et publication interdite.

### W109-126-N6C.2D.3 — Publication native et preuve durable

- API native pour préparer, publier et réconcilier un fichier individuel. Copie privée sur le volume NTFS cible, vérification SHA256, preuve atomique et synchronisée avant publication. Liaison au plan, à la transition, à l'installateur, à la tentative, à la destination et à l'identité NTFS avec date de création. Publication par renommage sous handle sans remplacement. Un objet privé sans preuve reste privé et est conservé.
- Reprise et rollback ouvrent exclusivement le fichier et revérifient identité, SHA256 et flux NTFS avant toute suppression. Une collision, substitution ou modification laisse l'objet et les preuves intacts. Le chemin de publication ne marque aucun état de transition terminal.
- Le point d'intégration des deux CA emploie les sources du contenu protégé authentifié. En mode transition, Inno vérifie les deux destinations et leurs SHA256 avant installation puis avant mise à jour de l'INI, sans recopier les CA. Effets inventoriés et empreinte de revue Inno mis à jour pour ce changement. AppId=WAPT et désinstallation conservés.
- Compilation Win32 du moteur et du banc, compilation ciblée ISCC de la recette agent : PASS. Banc NTFS local bloqué en session Codex par l'erreur UAC 1307 à la création du répertoire protégé. Banc autonome N6C2D3 prêt pour Maintenance élevée, avec seconde racine NTFS optionnelle. Le banc simule les interruptions par réentrée et utilise les vraies primitives NTFS sur des fichiers fictifs. Publication des véritables CA sous SYSTEM, ACL finales, coupure réelle et Windows anciens restent à qualifier.
- Publication d'arbre, intégration des nouveaux contenus Inno et désinstallation finale hors périmètre. Verrou avant installer.pending conservé, hook verrouillé, RunLocalOrchestrator() hors du relais, paquet NON DÉPLOYABLE et publication interdite.

### W109-126-N6C.2D.3A — Heure de création lors du renommage NTFS

- Ancien banc en Maintenance élevée : vérification archive et élévation PASS, scénario publication FAIL (exit 1). Le message agrégeait identité et contenu ; la ligne exacte de l'ancien essai n'a pas été relevée. Le répertoire d'origine est préservé.
- Défaut moteur reproduit sur fichiers temporaires NTFS : après suppression de la collision, le renommage sous handle reprend le FILETIME de création du nom récemment libéré (tunneling). L'index NTFS est stable ; le contenu et l'index sont conservés. Dans l'ancien banc, ce décalage explique le refus attendu au premier rollback nominal de la CA paquets après cette publication. Les refus négatifs étaient interceptés localement.
- Après le renommage et seulement sur le handle exclusif qui vient de publier, le moteur rétablit si nécessaire le FILETIME préalablement vérifié, synchronise et revérifie le fichier. Une reprise avec FILETIME divergent continue de refuser l'objet. Diagnostics séparés pour volume, index, FILETIME, SHA256 et flux NTFS ; banc avec jalons, substitution de mêmes octets, modification en place et flux supplémentaire.
- Primitives Win32 sur NTFS réel temporaire : tunneling reproduit et correction PASS après réouverture, avec le même index et le même SHA256. Compilation Win32 moteur et banc PASS. Banc complet corrigé en Maintenance élevée encore attendu. Archive W109-126-N6C2D3A-qualification.zip SHA256 5B7FB3223860776CBE5C440F09B3F44C30A7B145C9B5880243ABF4F79F59DB9B.
- Verrou avant installer.pending et hook fermés. Paquet NON DÉPLOYABLE, publication interdite.

### W109-126 - N6C.2D.3C et N6C.2D.4

- N6C.2D.3C, Maintenance VM109 élevée, n6c2d3-publication et N6C.2D.3A PASS (code 0). Preuve avant publication, rejouabilité, collision avec contenu identique, tunneling NTFS, modification de contenu, flux alternatif et rollback des deux objets intacts qualifiés.
- Suivi 2D.3 : publication des CA réelles sous SYSTEM, ACL finales, configurations multivolumes, coupures réelles et interruption entre renommage et rétablissement du FILETIME.
- 2D.4 : la recette compilée enregistre les routes de contenu et permet de rediriger l'extraction. Le plan natif conserve l'ancien arbre site-packages, vérifie le contenu et l'identité de chaque objet et conserve le nouvel arbre en quarantaine au rollback. L'extraction individuelle peut être scellée sans copie supplémentaire.
- Banc Win32 compilé, qualification NTFS en attente. Production du routage local et traitement des parents manquants à terminer avant le raccordement. Hook et verrou avant installer.pending fermés. Paquet NON DÉPLOYABLE, publication interdite.

- N6C.2D.4A, 01/12/2026, Maintenance élevée VM109 : PASS n6c2d4-tree et PASS N6C.2D.4 (exit 0). Journal : C:\Users\MAINTE~1\AppData\Local\Temp\W109-126-N6C2D4-eab644ace1be4c95b27d92ea1f03155c\qualification.log.
- N6C.2D.4B, 02/12/2026 : routage natif UTF-16 dans le stockage protégé, lié au plan et à la tentative, ouvert avec refus de modification et substitution. Extraction individuelle vers l'emplacement privé ou dans l'arbre préparé, remplacements historiques couverts dans leur destination. Preuves NTFS des répertoires hors arbre persistées avant renommage, reprise avec la même preuve, retrait par handle uniquement lorsque le répertoire attribué est vide. En cas d'interruption avant preuve, le répertoire privé orphelin est conservé.
- Qualification 4B : compilation du banc Win32 et de la recette Inno figée PASS, contrôle statique ciblé PASS. Le banc simule l'extraction et reste à exécuter sur NTFS en Maintenance élevée. Le handle du routage doit rester ouvert pendant Inno. Publier les parents avant les fichiers, puis inverser cet ordre au retour arrière. Les ACL finales, les CA sous SYSTEM, les volumes distincts et les interruptions réelles restent au suivi. Le hook et le verrou avant installer.pending restent fermés.

- N6C.2D.4C : FAIL Maintenance élevée, code retour 1, avec Cannot inspect restoration path. La fixture transformait une exception inattendue dans un scénario de refus en Exception générique. Le journal d'origine ne permet pas de retrouver la destination ni le code Win32. Le dossier Maintenance est conservé.
- N6C.2D.4D : inspection des ancêtres du haut vers le bas avant le descendant. Seuls Win32 2 et 3 représentent une absence. Diagnostics avec chemin, API et code d'erreur, traces d'étape et préservation de l'exception par la fixture. Compilation Win32 et scénario local de résolution du chemin personnalisé et des parents absents PASS, refus Win32 123 PASS. Qualification NTFS complète du nouveau banc en attente.

- N6C.2D.4E : FAIL Maintenance après les six premières étapes, lors du refus du parent étranger. GetFileAttributesW a reçu custom-? et retourné Win32 123. Les dossiers d'essai sont conservés.
- N6C.2D.4F : le tri des répertoires passait des chaînes UTF-8 fpjson par une TStringList en AnsiString. Ce passage pouvait substituer U+6F22 par U+003F avant la conversion Unicode et l'appel Win32. Le tri d'une copie du tableau JSON conserve l'encodage, publie les parents avant les enfants et inverse cet ordre au retour arrière. Compilation Win32 et aller-retour JSON avec U+6F22 PASS en Codex. L'INI UTF-16 et le refus Win32 123 restent inchangés. Banc Maintenance corrigé à exécuter.

- N6C.2D.4G, 02/12/2026, Maintenance VM109 élevée : PASS U+6F22 dans le JSON persistant et la lecture INI Windows, ACP/FPC 1252. PASS n6c2d4b-routes et PASS N6C.2D.4F (exit 0). Journal : C:\Users\MAINTE~1\AppData\Local\Temp\W109-126-N6C2D4F-7242b314136343d589de058d7dc07d1d\qualification.log. N6C.2D.4 clos pour ce périmètre.
- N6C.2D.5 : contrôle préalable de l'unique slot Inno historique dans le chemin résolu, journal .dat et exécutable obligatoires, .msg facultatif. Vérification en lecture seule de WAPT_is1 HKLM vue 32 bits contre la ruche sauvegardée, avec refus d'une vue 64 bits concurrente. La recette conserve AppId=WAPT. La correspondance du journal au produit et sa réutilisation effective par Inno restent à qualifier sur VM dédiée.
- Désinstallation des publications natives : prévoir un nettoyage ciblé par le moteur signé depuis le désinstalleur, sur inventaire final persistant et preuves d'identité. Les chemins privés inscrits dans le journal Inno ne prouvent pas la couverture des chemins finaux. Qualifier les deux CA, les chemins personnalisés et l'arbre site-packages, fichier par fichier, sans suppression récursive aveugle ni utilisation de la purge historique pour assurer la couverture. Aucun changement de format du journal Inno.
- Verrou INSTALLING : restent à qualifier la correspondance des fichiers vivants au moment du lancement, la réutilisation effective du slot et de la vue, le retrait des publications finales, la reprise et le rollback avec l'installateur réel. Faire échouer une bascule qui crée un nouveau slot ou une nouvelle clé. Le verrou avant installer.pending et le hook restent fermés. Paquet NON DÉPLOYABLE.
- Qualification N6C.2D.5 : compilation Win32 et fixture n6c2d5-uninstall PASS, avec chemin Unicode, slot unique, refus des fichiers manquants ou altérés et des slots concurrents, et refus de l’absence de ruche. Lecture comparée d’une ruche et désinstallation effective à qualifier sur VM dédiée.
- Revue cumulative suivante : audit des conversions UTF8String, AnsiString et UnicodeString des chemins Windows, notamment TStringList et les fonctions de chemin RTL.

### W109-126-N6C.2D.5A - Inventaire durable de desinstallation

- Decision a valider avant implementation : wapttransition.exe est distribue dans waptsetup Community, mais pas dans la recette waptagent. Reutiliser une copie du moteur signe dans un stockage produit protege sous ProgramData, distinct du staging et de la sauvegarde, ou etendre la distribution du moteur a l'agent et a ses mises a jour. La premiere option permet de reprendre le nettoyage meme si Inno a deja retire une partie de l'installation. Aucune nouvelle famille de binaires necessaire.
- Inventaire versionne par installation canonique : chemins exacts, categorie, volume et identite NTFS et SHA256 pour les fichiers. Inclure les deux CA, les nouvelles destinations et les entrees site-packages individuellement. Produire cet inventaire a partir des publications verifiees, avant de considerer l'installation complete. Stockage dynamique ProgramData, ACL SYSTEM/Administrateurs, validation des ancetres, refus des points de reanalyse, ecriture atomique. Borner les chemins a l'installation et aux chemins personnalises exacts approuves. Aucun joker ni suppression recursive.
- Politique minimale proposee pour les mises a jour : garder l'inventaire des objets dont la publication native est prouvee. Les fichiers installes ou remplaces par une mise a jour classique relevent du journal Inno. Une absence est compatible avec une reprise ; une identite ou un contenu divergent laisse l'objet en place et produit un diagnostic. Aucun remplacement silencieux d'une preuve a partir du disque. Supprimer les repertoires attribues et vides apres leurs enfants. Le rollback de transition conserve son contrat et ses preuves propres.
- Inno reste le desinstalleur. Etudier une entree UninstallRun dediee, apres arret des composants et avant suppression des executables, ou un evenement Inno permettant de signaler proprement un nettoyage incomplet. Sans marqueur de migration, conserver le parcours classique. Tester sur VM dediee la relecture du journal apres mise a jour classique, l'ordre reel, la remontee du resultat, le comportement de la purge historique et la reprise apres disparition du runtime. Ne pas modifier le journal binaire.
- Qualifications a produire apres arbitrage : fixture nominale et sans sauvegarde, inventaire absent ou altere, profils ACL et reparse, chemins personnalises et Unicode, fichier et repertoire etrangers, mise a jour classique et interruption. Qualification Inno reelle sur VM dediee. 5A reste ouvert ; revue statique seule pour cet arbitrage. Hook et verrou avant installer.pending fermes, paquet NON DEPLOYABLE.

### W109-126-N6C.2D.5B - Stockage produit et nettoyage natif

- Primitives ProgramData/PADIT/Uninstall séparées du stockage de transition, avec ACL et ancêtres vérifiés. Copie atomique de l'exécutable approuvé, SHA256 et Authenticode avec empreinte du signataire. Aucun nouveau type de binaire.
- Inventaire versionné et atomique par chemin d'installation. Collecte fondée sur les preuves NTFS existantes des fichiers et CA, des répertoires et de l'arbre site-packages objet par objet. Le nettoyage lit uniquement le stockage produit, accepte les objets absents, vérifie les objets existants sous handle et préserve les divergences et répertoires non vides. Aucun renouvellement de preuve à partir du disque.
- Raccordements restant ouverts : consommation par Inno après arrêt, traitement du code retour et de la purge historique, conservation du point d'appel après mise à jour, puis suppression du moteur et de l'inventaire seulement après la réussite de la désinstallation. Tant que ce contrat est incomplet, conserver le stockage et les preuves. Les anciens journaux Inno restent inchangés.
- Compilation du banc Win32 uniquement. Fixture produit indépendante des preuves de transition à exécuter en Maintenance élevée. Essais Inno, mises à jour classiques et finalisation du stockage à qualifier sur VM dédiée. Hook et verrou avant installer.pending fermés ; paquet NON DÉPLOYABLE.

### W109-126-N6C.2D.5D - Raccordement du desinstalleur et finalisation produit

- Qualification acquise N6C.2D.5C du 02/12/2026, Maintenance VM109 elevee : PASS n6c2d5b-inventory et PASS N6C.2D.5B (exit 0). Journal : C:\Users\MAINTE~1\AppData\Local\Temp\W109-126-N6C2D5B-7c716fb33f2744d9ab0d08b248531f1e\qualification.log. Banc acquis non rejoue.
- L'enregistrement natif publie dans HKLM 32 bits le chemin canonique et le SHA256 du moteur Authenticode approuve. Inno verifie ce pin sous verrou avant Exec synchrone. Sans marqueur, le chemin classique subsiste. Avec marqueur, le moteur arrete WAPTService proprement, confirme son arret et refuse les processus residuels avant nettoyage. En cas d'echec, l'evenement usUninstall interrompt Inno, conserve le moteur, l'inventaire et les diagnostics, et exclut la purge historique pour le produit migre.
- usDone demande une finalisation, avec nouveau controle d'absence ou d'attribution puis recu HKLM avant retrait de l'inventaire. Inno attend la fin du moteur avant de retirer son image et tente uniquement de retirer le repertoire produit devenu vide. Le recu couvre le cas inventaire deja retire ou moteur deja retire ; les journaux encore presents sont conserves. AppId=WAPT. Stockage Transition hors perimetre.
- Compilation moteur Win32 et recette Inno figee PASS, nouveau controle statique PASS. Les essais reels de desinstallation n'ont pas ete executes.
- A qualifier avec le vrai desinstalleur sur VM dediee : choix du script lors d'une mise a jour classique, ordre et sortie sur echec, service et processus, absence de purge dangereuse y compris pour les destinations du journal Inno, interruption aux frontieres du recu et du retrait, reprise si le desinstalleur lui-meme a disparu. Le raccordement de la creation du marqueur a l'installation effective reste hors parcours. Hook et verrou avant installer.pending fermes ; paquet NON DEPLOYABLE.

### W109-126-N6C.2D.5E - Consolidation du contrat produit

- Point N6C.3 : en VERIFYING, après issue certaine d'Inno, disparition d'installer.pending, vérification locale, réutilisation du slot historique et vérification des publications finales, avant enregistrement serveur ou activation. Sous le verrou de phase, collecter les preuves existantes, appeler PersistUninstallInventory puis RegisterProductUninstall. Ce dernier relit et valide l'inventaire protégé, authentifie l'image produit et publie le marqueur en dernier. Une reprise avant le marqueur utilise les mêmes preuves, le même inventaire trié et le même moteur. Un contenu divergent ou un ancien reçu bloque l'inscription. L'orchestrateur futur doit aussi traiter le retrait d'un marqueur attribué si un rollback devient nécessaire avant confirmation.
- HKLM vue 32 bits, SOFTWARE/PADIT.ProductUninstall : création avec DACL protégée SYSTEM/Administrateurs, contrôle du propriétaire et de la DACL en natif. Engine et Retired lient le SHA256 de l'image au chemin canonique exact. Le lancement Inno vérifie le pin dans HKLM et tient le handle de l'image. Le moteur vérifie aussi la DACL et la liaison avant tout arrêt du service. Qualification de l'ACL sous SYSTEM et en Maintenance requise.
- Si Inno a disparu, reprise explicite en Maintenance uniquement. Sans Retired valide, une absence du désinstalleur ou un code zéro de --clean-product-uninstall ne prouve pas l'achèvement Inno. Vérifier la fin d'Inno via son journal et ses effets attendus (slot et clé WAPT, runtime et composants gérés). Si l'issue reste incertaine, conserver l'ensemble et traiter l'incident. Avec une preuve de fin Inno ou un reçu valide, vérifier le marqueur, le SHA256 et l'identité de l'image sous verrou. Réutiliser --finish-product-uninstall avec le chemin du marqueur. Si le reçu existe mais l'inventaire reste, la commande le revérifie avant retrait. Une fois l'inventaire retiré, le reçu permet de rejouer la commande. Après sortie confirmée, retirer uniquement l'image approuvée, puis les valeurs Engine et Retired et, si vide, la clé et le répertoire produit. Si l'image est déjà absente, finir les métadonnées seulement avec reçu correspondant et inventaire absent. En cas de désaccord, aucune purge ; conserver les diagnostics et le stockage Transition.
- Qualification 5E : compilation Win32 du banc et compilation de la recette agent figée PASS. Aucun test acquis rejoué. Les ACL HKLM et la reprise avec le vrai désinstalleur restent à qualifier.
- Clôture du périmètre sources N6C.2D : revue du cumul requise avant intégration. N6C.3 doit raccorder les preuves, le plan, la table et la phase VERIFYING, et conserver les refus d'installation ou de rollback sur issue incertaine. N6C.4 doit qualifier Inno en vrai, le slot et la vue, une mise à jour classique, l'ACL, les interruptions et le devenir des objets inscrits au journal Inno. Hook et verrou avant installer.pending fermés ; paquet NON DÉPLOYABLE.

### W109-126-N6C.2D.6 - Revue cumulative avant integration

- Base officielle d228c883fede47901667f733477789b2394ab0a4, release/1.8.3. W109-126-N6C2D5E.diff, 18 fichiers, application inverse et git diff --check PASS sur les sources revues avant cette note. SOGrid e65c40fe, exclu. Aucun test ou build rejoue. Revue statique : integration a suspendre jusqu'aux corrections A ci-dessous.
- A1 Unicode : BuildLocalRestorePlan (Existing, Candidates, Directories), CheckRestorePaths (Destinations), InnoContentRoutes (NewFiles) et les listes SnapshotSiteTree / SealSitePackagesTree (Observed, Identities, OldCoverage, NewCoverage) reintroduisent des conteneurs AnsiString autour de chemins UTF-8 ou de leurs cles. StringArray et le hachage du texte des listes exposent conversions ou collisions sous ACP 1252. Retenir des cles et tris ordinalement definis sans transcodage ANSI, verifier les chemins distincts non representables en 1252 et le digest d'arbre. Le tri d'une copie du tableau JSON en 4F, l'INI UTF-16 et les API W sont les modeles a conserver. DiagnosticPath et listes de diagnostics uniquement ne participent pas aux decisions. Verifier les surcharges RTL au cas par cas.
- A2 Provenance : la recette fige l'expansion des noms mais les fichiers sources restent vivants entre SHA256 dans _describe_agent_recipe et lecture par ISCC. Le PE signe lie la declaration, pas les octets reels de chaque source au moment de la compilation. Figer les octets de compilation ou tenir des verrous de lecture appropries jusqu'a la fin d'ISCC. Les controles de publication ne couvrent pas les remplacements directs effectues par Inno.
- A3 Finalisation : le raccourci ProductCleanupRetired accepte un recu et une image introuvable sans preuve d'absence de l'inventaire ; FileExists n'etablit pas une absence certaine. Les retours de suppression de Retired et de la cle vide sont ignores. Une cle vide apres interruption redevient un marqueur invalide. Rendre explicites les valeurs et etats admissibles, controler les resultats et conserver un diagnostic ou un recu recuperable. Distinguer stockage residuel volontaire (diagnostics/fichiers etrangers) et retrait non termine. Ne jamais traiter comme valide un recu discordant ou un inventaire encore present si l'image a disparu.
- B N6C.3 : raccordement sous verrou au plan et a la sauvegarde, routage tenu pendant Inno, verifications sous handle et preuves avant publication, reutilisation du meme plan et des preuves au rollback ; verification du slot apres Inno. En VERIFYING avant inscription/activation, persister l'inventaire puis enregistrer le marqueur ; prevoir compensation du marqueur attribue. Installer.pending incertain bloque reprise et rollback. Conserver les protections distantes et les verrous actuels.
- C N6C.4/N6D : vrai installateur/desinstalleur et slot WAPT, ruche et ACL HKLM/NTFS, SYSTEM, volumes distincts et chemins Unicode, conservation du point d'appel apres mise a jour, purge et destinations etrangeres, reprise a chaque frontiere y compris Inno disparu, ancien Windows, puis pilote reel sur VM dediee. Sans recu valide ni preuve independante de fin Inno, garder les preuves. Une absence du desinstalleur n'est pas une preuve de succes.
- Candidats au commit : WAPT_CHECKPOINT.md ; templates/padit_transition_setup.py ; tests/test_transition_backup.lpr, test_transition_inno.py, test_transition_package.py, test_transition_trust.lpr ; wapt-get/waptcommonwin.inc ; waptdevutils.py ; waptsetup/common.iss, wapt.iss ; wapttransition/transitionbackupwindows.pas, transitionhandoff.pas, transitionprecheck.pas, transitionrestore.pas, transitionsecurity.pas, transitionstate.pas, transitionstorage.pas, wapttransition.lpr. Message propose apres corrections : Bind PADIT installer inventory to transition restore and uninstall plans.
- Point de reprise : soumettre A1-A3 a validation avant toute modification fonctionnelle. Hook verrouille, installer.pending garde, RunLocalOrchestrator hors du relais. Paquet NON DEPLOYABLE ; publication interdite.

### W109-126-N6C.2D.6A - Corrections A1, A2 et A3

- A1 : les listes decisionnelles conservent des cles ASCII reversibles d'unites UTF-16, avec tri sans locale. Les plans reconvertissent les chemins directement en Unicode/UTF-8 ; le digest de l'arbre emploie la meme representation et des sauts de ligne LF explicites. Compilation Win32 et fixture locale n6c2d6a-plan PASS pour U+6F22 et U+5B57 distincts. Arbre NTFS n6c2d6a-unicode a qualifier en Maintenance elevee ; le banc verifie les deux contenus et la relecture du digest apres renommage.
- A2 : le processus Python conserve des verrous Windows sur les sources, leurs ancetres et la recette explicite pendant le hachage et ISCC. Repli classique sans inventaire si approbation impossible. Le provisoire n'est publie qu'apres succes d'ISCC. Fixture Windows PASS : ecriture, renommage du fichier et de son parent refuses, repli classique si source deja ouverte en ecriture. Compilation ISCC de la recette agent figee sous verrous PASS ; aucun installateur agent execute.
- A3 : Retired contient le marqueur complet et le nom de l'inventaire. La reprise sans moteur exige son absence certaine et celle de l'inventaire, uniquement Win32 2/3 ; un nom invalide ou un autre echec bloque. Retrait non recursif de la cle 32 bits par une seule operation Win32 verifiee apres controle des noms de valeurs. Les dossiers contenant des diagnostics ou des objets etrangers subsistent. Controle statique et mini-banc Inno sans installation PASS : deux chemins absents, Engine deja retire, marqueur discordant, inventaire present, image presente et Win32 123. Retrait HKLM en reel et cycle Inno complet restent a qualifier sur VM dediee.
- Integration Git suspendue jusqu'au PASS du banc restant. Candidats inchanges (18), SOGrid e65c40fe exclu. Message retenu : Bind PADIT installer inventory to transition restore and uninstall plans. Hook et verrou avant installer.pending fermes, RunLocalOrchestrator hors du relais. Paquet NON DEPLOYABLE ; publication interdite.

### W109-126-N6C.2D.7 - Cloture N6C.2 et reprise N6C.3

- N6C.2D.6B, 02/12/2026, Maintenance VM109 elevee : PASS U+6F22 and U+5B57 remained distinct; tree SHA256 verified after rename. PASS n6c2d6a-unicode. PASS N6C.2D.6A (exit 0). Journal : C:\Users\MAINTE~1\AppData\Local\Temp\W109-126-N6C2D6A-d0fc150791e94b788b4c19e863b5e5df\qualification.log.
- N6C.2 clos pour le perimetre actuel. Suspension d'integration levee. Base officielle d228c883fede47901667f733477789b2394ab0a4, branche release/1.8.3, 18 fichiers autorises, SOGrid e65c40fe exclu. Commit : Bind PADIT installer inventory to transition restore and uninstall plans. Bundle W109-126-N6C2D7.bundle. Les PASS concernent les fixtures, la compilation et les primitives qualifiees ; aucune migration reelle.
- Reprise N6C.3 : lire ce fichier et la section 2D.6. Raccorder le relais revendique aux controles d'inactivite puis a RunLocalOrchestrator sous verrou, avec nouveau controle d'inactivite a la prise de controle SCM. Avant INSTALLING, verifier inventaire, sauvegarde et plan lies, produire et verrouiller la table Inno et conserver les preuves par tentative. Verifier les publications, le slot Inno et les composants locaux. Rejouer le meme plan et les memes preuves en reprise et rollback. Un installer.pending incertain bloque relance et rollback.
- En VERIFYING, apres issue certaine et verification locale, persister l'inventaire durable puis RegisterProductUninstall avant inscription ou activation. Prevoir la compensation du marqueur attribue si rollback avant confirmation. Reconciliation distante incertaine en lecture seule. COMPLETED exige confirmation serveur et verification operationnelle locale.
- N6C.4 : qualifier sur VM dediee le vrai installateur/desinstalleur et la reutilisation du slot WAPT, les ACL HKLM/NTFS sous SYSTEM, CA reelles, chemins Unicode et volumes distincts, mises a jour classiques, effets de purge, interruptions et reprise y compris Inno disparu. Qualifier les Windows cibles et le declenchement au prochain demarrage naturel. N6D : migration pilote avec possibilite de retour arriere ; aucune intervention sur l'agent historique VM109. Maintenir hook et verrou avant installer.pending fermes, RunLocalOrchestrator hors du relais et paquet NON DEPLOYABLE, publication interdite, tant que les etapes requises restent ouvertes.

### W109-126-N6C.3B - Avancement partiel du contrat de routage

- Base ab110b39b63c88cb4aedcf4361f469b5de04b167, release/1.8.3. N6C.3A valide comme analyse. N6C.3B reste ouvert.
- inventory_sha256 continue de lier le fichier enveloppe au manifeste signe. inventory_body_sha256 lie le corps JSON exact retourne apres verification de sa reference PE. EnsureLocalRestorePlan persiste les deux valeurs et ReadLocalRestorePlan les verifie. InnoContentRoutes consomme le corps et son empreinte. Les anciens formats de plan restent lisibles par leur validateur historique, sans autoriser leur passage dans le parcours protege qui exige les deux liaisons.
- InstallApprovedPayload prepare et verrouille la table apres le verrou existant RequireInstallableRestorePlan, transmet TRANSITION_CONTENT_MAP et TRANSITION_CONTENT_SHA256, puis conserve le handle jusqu'au retour du lancement supervise. Le banc Win32 n6c3b-route-contract passe : liaisons distinctes, permutations et valeur manquante refusees, chemin de table cite, digest transmis et digest invalide refuse.
- Restent ouverts : appel sous le store unique depuis le relais, entree explicite avancee, issue Inno durable, publication et reconciliation NTFS, verification post-Inno du slot, barriere locale avant tout appel distant, inventaire produit et compensation HKLM en rollback. Aucun parcours reel declenche, aucune qualification N6C.2 rejouee. Hook verrouille, garde avant installer.pending fermee, RunLocalOrchestrator hors du relais, paquet NON DEPLOYABLE et publication interdite.

### W109-126-N6C.3B - Raccordement sources et qualification restante

- Le premier relais revendique execute RunLocalOrchestrator sur le meme TTransitionStore, avec verrou unique jusqu'au retour. Un declencheur deja revendique ne relance pas le parcours. --resume-local-transition et --rollback-local-transition exigent ID, image et contenu approuves et tache desactivee/inactive. Aucune reprogrammation depuis ces entrees.
- L'enveloppe inventaire reste liee au manifeste ; le corps JSON exact, authentifie par reference PE, a sa propre liaison dans le plan. La table Inno est liee a la tentative (ID unique de transition) et son handle est conserve pendant le lancement. Le verrou RequireInstallableRestorePlan avant installer.pending reste ferme.
- Le retour Inno certain et reussi est persiste en lien avec le plan avant retrait d'installer.pending. Sans preuve, ni la disparition du marqueur ni une nouvelle demande n'autorisent relance ou rollback. Les preuves existantes de publication traitent les CA, l'arbre, les dossiers et les fichiers. VERIFYING est rejouable : publications et remplacements verifies, slot historique et vue 32 bits verifies, inventaire durable puis marqueur HKLM en dernier. Les appels reseau et l'activation exigent l'attestation durable locale.
- Une confirmation incertaine consulte le statut en lecture seule meme si l'intention locale est incompl?te. Une expiration authentifiee par reconciliation est distincte d'un resultat indetermine et ne permet aucun rejeu. Apres confirmation acquise, un echec d'activation reste en VERIFYING. Le rollback reconcilie les preuves d'origine, refuse les residus, compense uniquement le marqueur appartenant a la transition et au plan/inventaire, verifie l'image produit et refuse un recu Retired. Le stockage de preuves est conserve.
- PASS locaux : moteur Win32, banc Win32, recette ISCC figee sous verrous, n6c3b-route-contract, nouveau controle statique des frontieres, test Python 2.7 de reconciliation sans intention. L'execution locale du nouveau banc durable s'arrete sur Win32 1307 en session Codex non elevee ; aucune assertion NTFS n'a ete atteinte. Banc N6C3B autonome pour Maintenance elevee : n6c3b-durable (verrou, resultat persiste et reprises avec ou sans marqueur) et n6c3b-publications (fichiers attribues et refus de remplacement divergent). Aucun banc N6C.2 rejoue.
- N6C.3B sources raccordees ; qualification integree NTFS elevee ouverte. Essais reels Inno, SCM historique, marqueur HKLM et confirmation integree restent sur VM dediee au titre de N6C.4/N6D. Aucun parcours reel declenche, hook verrouille, garde avant installer.pending fermee, paquet NON DEPLOYABLE, publication interdite, SOGrid e65c40fe. Aucun commit, bundle ni push.

### W109-126-N6C.3C - Revue cumulative

- N6C.3B Maintenance elevee, 02/12/2026 : PASS n6c3b-durable ; PASS n6c3b-publications ; PASS N6C.3B NTFS (2 scenarios, exit 0). Journaux : C:\Users\MAINTE~1\AppData\Local\Temp\W109-126-N6C3B-962a5b7d475a473ba89d0a2598fcd482. Aucun banc acquis rejoue.
- Revue du raccordement depuis ab110b39 : meme verrou du relais au moteur, reprise explicite sans reprogrammation, plan/table/preuves reapprouves, VERIFYING commun avant reseau, statut distant consulte en lecture seule et confirmation persistante avant activation. La finalisation locale peut reprendre sans nouvelle soumission ; rollback interdit apres confirmation. Le chemin Inno classique sans marqueur continue d'utiliser son comportement historique.
- Corrections : une issue Inno certaine en echec est maintenant liee au plan et persistee avant suppression du marqueur, comme le succes. Une reprise avec preuve d'echec rejoint ROLLING_BACK avec ou sans marqueur ; une issue indeterminee ne permet toujours ni relance ni rollback. Une reinscription locale du marqueur HKLM concordant retente RegFlushKey avant attestation.
- Compilation du moteur Win32 et banc cible PASS. Controle statique des frontieres PASS. La nouvelle fixture NTFS n6c3c-failed-outcome reste a executer en Maintenance elevee ; ancienne qualification N6C.3B conservee. Ne pas lever les protections. Les essais Inno/SCM/relais SYSTEM/registre et serveur reels restent en N6C.4, puis pilote N6D. Pas de commit, bundle ou push.

### W109-126-N6C.3D - Cloture du raccordement

- Maintenance elevee VM109 le 02/12/2026 : PASS n6c3c-failed-outcome et PASS N6C.3C (exit 0). Journal : C:\Users\MAINTE~1\AppData\Local\Temp\W109-126-N6C3C-2d05a9f284fc4e94853be0a555b1fef1\qualification.log.
- N6C.3B et N6C.3C clos sur leurs qualifications ciblees. Base ab110b39b63c88cb4aedcf4361f469b5de04b167, branche release/1.8.3. Commit Connect authenticated transition relay to local orchestration and recovery, bundle incremental W109-126-N6C3D.bundle. SOGrid e65c40fe exclu.
- Prochaine etape N6C.4 : qualification Windows reelle sur VM dediee, notamment relais SYSTEM et demarrage naturel, SCM et inactivite, Inno et slot historique, preuves et ACL NTFS/HKLM, reprise apres interruption, confirmation et rollback. N6D : migration pilote avec possibilite de retour arriere, apres validation N6C.4. Les PASS deja acquis portent sur les qualifications ciblees, sans migration reelle.
- Hook verrouille, garde avant installer.pending fermee, paquet NON DEPLOYABLE et publication interdite. Aucun agent historique concerne par cette integration.

### W109-126-N6C.4B — Acquis du 02/12/2026 et autorisation limitée à arbitrer

- Base officielle release/1.8.3 à e3086f648408b1f7e68a98a96d1ce5b478545ba8. N6C.3 intégré et qualifications acquises.
- Construction Windows x86 signée PADIT 1.8.3.7778 PASS. SHA256 de waptsetup.exe : 2C7B3EA593A7A8BF0A120FF63AF88FF3616E91C79DE32A00E31A9B2CC7EA06BE.
- Construction Debian serveur et setup 7778 PASS avec réutilisation de /tmp/padit-rc1-server-runtime.
- Sauvegarde DR complète v1.1 PASS. Archive /var/www/padit-backups/wapt-dr-waptworm-20261202-132019.tar, SHA256 0cd204fd03653b12a3d248fbba35ab36fbc799dca69efbc3075d4f7f2fbf4131.
- Mise à niveau de waptworm vers 7778 PASS. Python 2.7.18, OpenSSL 3.5.9 et cryptography 3.3.2 installés. Configuration serveur et cardinalités des six tables PostgreSQL conservées.
- Console cible 7778 installée sur VM107. Génération réelle de l’agent PASS. Transport de la paire EXE/inventaire par waptupgrade et correspondance des deux SHA256 au manifeste PASS. La console génère les livrables et le serveur les héberge. Contrat historique de l’EXE seul conservé.
- Agent /var/www/wapt/waptagent.exe, SHA256 0d41067a1b29826da75e0d572540c5fd59e54953903844e16e999b9301c52db6.
- Paire dans /var/www/wapt/0790007d-waptupgrade_1.8.3.7778-9_all_1f3984ab4d77c85e606e7b62ba0544ed.wapt. SHA256 de l’enveloppe JSON : a1487acfb4c115849db8b84349fa6fc57d46ad10fc2e2a731fb4a8b5566e9ca5.
- VM103 dédiée : Windows 10 Professionnel 22H2 x64, WAPT Community 1.8.2.7393, WAPTService Running / Automatic, serveur historique https://172.20.127.81, slot Inno unins000. Connectivité console historique et snapshot Proxmox PASS. Cible prévue : waptworm PADIT 7778, console cible VM107.
- Proposition à arbitrer : autorisation détachée signée après préparation, liée à l’identité de VM103, à l’identifiant de transition, au contenu authentifié et à la cible attendue. Le moteur commun RC1 vérifie et consomme l’autorisation sous le verrou existant. Le garde d’attribution actuel reste une condition d’entrée : aucune autorisation ne tient lieu de preuve de restauration.
- Hook verrouillé, verrou avant installer.pending fermé, paquet NON DÉPLOYABLE, publication interdite. Essai réel à autoriser séparément.


### W109-126-N6C.4B — Mise en œuvre en cours

- Vérification native CMS détachée ajoutée : signataire unique, digest SHA256, pin DER explicite et distinct du rôle Authenticode, validité et usages Code Signing. Compilation ciblée Win32 : PASS. Fixture CMS Win32 PASS avec certificat jetable : signature detachee, document modifie, empreintes incorrecte ou absente et CMS tronque.
- Autorisation VM103 non opérationnelle. Le moteur reconstruit le document à partir du contexte authentifié, exige un pin indépendant protégé, revalide le document avant programmation et revendication, puis persiste la consommation avec la revendication. La reprise exige cette consommation. Le précontrôle accepte le manifeste v2. Le raccordement reste à qualifier en intégration.
- Le garde des nouvelles destinations reste en place. La couverture doit être vérifiée pour tous les ajouts. La comparaison de site-packages avec la sauvegarde et le scellement de ses preuves restent dans la phase de publication après Inno. Il faut vérifier le périmètre historique avant lancement et exercer la restauration lorsque Inno échoue avant le scellement. Aucune signature, génération ou exécution opérationnelle autorisée à ce stade.


### W109-126-N6C.4B — Recentrage fonctionnel

- CMS suspendu. Recommandation à valider : essai local ponctuel sur VM103 depuis le paquet WAPT signé, sans publication, limité par la remise locale du paquet et le contrôle réseau des accès aux serveurs. Maintenir Authenticode, manifeste, contrôle de l’identité, relais SYSTEM, verrou et états. Conserver les protections actuelles jusqu’à décision explicite.
- Garde de restauration : contrôle avant Inno de l’arbre historique contre la sauvegarde, des routes authentifiées des nouveaux fichiers, des destinations CA et de leurs condensats, et des répertoires sur NTFS. Le scellement après Inno réutilise la même comparaison de l’arbre historique.
- En cas d’échec avant scellement, vérifier que l’arbre historique est encore couvert et que les noms réservés aux renommages sont libres. Préserver l’extraction privée, les preuves et les objets non attribués. Signaler toute divergence par le chemin de récupération existant.
- Compilation ciblée moteur et banc Win32 PASS. Banc n6c4b-unsealed bloqué avant assertions en session Codex non élevée (Win32 1307). Exécuter uniquement ce scénario en Maintenance élevée. Qualification réelle VM103, signature et publication non réalisées.


### W109-126-N6C.4B — Finalisation simplifiée

- Maintenance élevée, 02/12/2026 : PASS n6c4b-unsealed, code 0. Garde de restauration avant Inno et contrôle du rollback avant scellement qualifiés. Aucun essai acquis rejoué.
- Abandon validé de la couche CMS détachée. Le moteur commun réutilise la préparation authentifiée locale, le relais SYSTEM et la reprise existants. Authenticode et vérifications des composants conservés. Le précontrôle reste compatible avec le manifeste v2.
- Qualification VM103 : remise directe du paquet WAPT signé, snapshot Proxmox et accès réseau limité à la VM dédiée. Réutiliser sans modification la paire agent 7778/inventaire de waptworm. Hook public verrouillé, deployable=false, publication interdite.
- Compilation ciblée Win32, contrôle statique du retrait CMS et des protections publiques PASS. Le lancement CLI sous Codex non élevé ne donne pas de résultat exploitable. Moteur non signé prêt pour Maintenance : W109-126-N6C4B-wapttransition-unsigned.exe, SHA256 4601D4FC916488C6ABBFCBBC1BDDA01E7273BB0EC27DC11EB649DDC2E5649083. Signature et essai réel à effectuer par Maintenance.


- Préparation manuelle : persistance du PID, de la date de création et de l’image du producteur Python ponctuel, sans identifiant de tâche WAPT. L’inventaire signé est verrouillé dès son authentification. Test Python 2.7 ciblé PASS (1 scénario). Le pilote Maintenance de transfert a passé le contrôle syntaxique Python 2.7. Il génère localement ou prépare sur VM103 et ne programme aucun relais.


### W109-129 — Confiance Authenticode isolée du moteur de transition

- Acquis Maintenance sur le candidat précédent : signature du moteur PASS (SHA256 E71A567CFBDFC469AF45AA4944733F8993F9DC8952C1BA87DE112BD91D78E3F0), génération locale du paquet signé PASS, transfert VM103 PASS. Préparation VM103 FAIL dans _windows_authenticode_signer pour patchs/wapttransition.exe. Aucune racine Thouet Software dans LocalMachine\Root ou CurrentUser\Root sur cette VM. Le code WinTrust exact du premier essai VM103 reste inconnu.
- Politique signée engine_trust=wapt-pinned-signer pour la génération en mode isolé. Le générateur garde WinTrust et le pin Authenticode indépendant avant signature WAPT. Le premier lancement se fonde sur le SHA256 du fichier sous verrou et le manifeste WAPT authentifié. En natif, mutualisation SIP/CMS avec le vérificateur de l’agent et contrôle du certificat moteur exact par pin signé, validité et usages. Les contrôles natifs de staging, de reprise, du moteur courant et de la copie produit sont couverts. Les anciennes politiques sans déclaration de mode continuent à utiliser WinTrust sur le poste.
- Compilation Win32 PASS. Trois tests Python ciblés PASS. Fixture PE Win32 signée par une feuille issue d’une CA absente des magasins : diagnostic WinTrust 0x800B010A avec nom de fichier, acceptation du pin exact, refus du mauvais pin, du PE modifié et du PE sans signature, tous PASS. Ce statut est celui de la fixture, pas celui de VM103.
- Fichiers dans PADIT-transfer\W109-129 : moteur Win32 non signé, waptdevutils.py et template. Réutiliser le pilote et le flux W109-128D avec cette copie isolée actualisée. Signature Maintenance et nouvelle génération locale requises. Réutiliser l’agent 7778 signé et son inventaire. Aucune VM modifiée, aucun magasin modifié, aucune publication. Hook public verrouillé, deployable=false.


### W109-130D — ACL standard des ancêtres de ProgramData

- VM103 : Authenticode franchi. Le contrôle NTFS refuse l’ACE Users Write (CI, applicable à ProgramData, explicite) via FILE_WRITE_ATTRIBUTES. ACL racine relevée : TrustedInstaller propriétaire, AppendData pour Authenticated Users, FullControl pour SYSTEM et Administrateurs, ReadAndExecute/Synchronize pour Users. ProgramData appartient à SYSTEM.
- Les droits Write standard sont admissibles sur un ancêtre non vide. Refus conservé pour suppression, suppression d’enfants, changement de propriétaire ou de DACL et accès complet par un SID non privilégié. Pour un ancêtre vide, conserver le refus des écritures d’attributs. Les handles sont conservés sans partage de suppression et les points de réanalyse vérifiés avant et après préparation du chemin. Les DACL protégées PADIT restent strictes. Le diagnostic indique chemin, index ACE, SID, masque et drapeaux.
- Banc Win32 en mémoire, DACL reconstituées d’après VM103 : 7/7 PASS (racine et ProgramData admis, ancêtre vide inscriptible et droits dangereux refusés). Compilation ciblée moteur Win32 PASS. Qualification de préparation avec le nouveau moteur sur VM103 reste à effectuer.
- Moteur non signé PADIT-transfer\W109-130D-wapttransition-unsigned.exe, SHA256 967BD86DC589FEBF7584469618A873D21FEA385A78749B900ABD9C91FDC61F8A. Signer en Maintenance, puis régénérer localement via W109-129/W109-128D avec l’agent 7778 et son inventaire d’origine. Hook verrouillé, deployable=false, publication interdite. Aucune ACL existante modifiée. Générateur, template et pilote conservés.


### W109-131A/B/C/D — Préparation réelle sur VM103

- PASS communiqué par Maintenance le 03/12/2026. Préparation réelle sur VM103 : PREPARED {3DD1473B-3CFB-425B-8280-FF628FC3D7B0}.
- Conserver cette préparation. Le relais et le rollback réel restent à qualifier. Les entrées natives existantes ne permettent pas de forcer un échec Inno certain sur ce candidat : la programmation du relais lance le parcours nominal et peut atteindre la confirmation serveur.


### W109-132A — Vérification VM103 et décision de migration nominale

- PASS communiqué par Maintenance le 03/12/2026. Vérification native de la transition {3DD1473B-3CFB-425B-8280-FF628FC3D7B0} PASS. État PRECHECK et WAPTService Running. Nouveau snapshot Proxmox réalisé dans cet état.
- Décision validée : effectuer la migration nominale avant de qualifier le rollback. Réutiliser la préparation existante et programmer le relais SYSTEM avec --program-historical-relay et le même identifiant. Migration encore à exécuter sur VM103.

### W109-132B — Premier relais réel VM103

- 03/12/2026, transition {3DD1473B-3CFB-425B-8280-FF628FC3D7B0}. Préparation authentifiée, revendication du relais, contrôle d’inactivité, vérification du contenu et désactivation du déclencheur constatés. À 08:31:18.513Z, PRECHECK -> PRECHECK_FAILED (Missing transition payload file). Échec avant le démarrage de la sauvegarde et de l’installation.
- Cause établie dans les sources : InspectLocalAgent exige encore patchs\waptdeploy.exe pour estimer la taille de la charge utile. La préparation et le relais contrôlent le contenu authentifié qui contient patchs\wapttransition.exe. Le paquet omet volontairement waptdeploy.exe, comme le vérifie le test de structure.
- Correction minimale à valider : aligner le nom du moteur contrôlé par le précontrôle sur le contrat réel, en examinant les fixtures qui utilisent le format historique. Aucun changement de code ni reconstruction dans ce diagnostic. Ne pas relancer cette préparation en état PRECHECK_FAILED.


### W109-132B — Correction du contrat de précontrôle

- InspectLocalAgent utilise patchs\wapttransition.exe pour estimer la taille de la charge utile. Un fichier manquant affiche désormais son chemin complet. Revue ciblée du staging, du relais et du précontrôle : aucune autre référence à waptdeploy.exe dans le moteur natif. Le test négatif du paquet et le parcours waptupgrade historique conservent leurs références.
- Banc Win32 ciblé PASS : charge utile v2 avec le moteur actuel seul, puis refus avec chemin exact lorsque le moteur manque. Compilation moteur Win32 et git diff --check PASS. Aucun essai acquis rejoué.
- Moteur non signé PADIT-transfer\W109-132B-wapttransition-unsigned.exe, SHA256 0132C4458C5EDA046B7AA8B1B1DA4F4D3859188E0C1B87FB704B2691888EC47F. Signature Maintenance et nouvelle génération locale nécessaires avec les mêmes générateur, template, pilote, agent 7778 et inventaire. La transition en PRECHECK_FAILED conserve ses preuves. Qualification réelle avec le nouveau paquet à effectuer.


### W109-133A/B/D — Relais VM103 et code 4 avant revendication

- 03/12/2026, signature W109-133A PASS, génération W109-133B PASS, préparation réelle W109-133D PASS après restauration du snapshot initial de VM103. Transition {E6ECA2F7-45EF-4D52-A129-943A56A6420C}. Programmation PASS. Dernière ligne de préparation à 09:11:47.014Z. Tâche Ready, dernier démarrage local 10:12:12, LastTaskResult 4, aucun prochain déclenchement ni déclenchement manqué. Aucune revendication journalisée.
- Dans le moteur, le code 4 correspond à une expiration après 30 s de violations de partage sur transition.lock. Le relais valide son démarrage et écrit relay-started avant le verrou. En cas de contention expirée, il écrit relay-timeout pour le même nonce avant de retourner 4. Le code du Planificateur doit être corrélé aux marqueurs et à la tentative persistée.
- W109-132B avait obtenu le verrou et atteint le précontrôle ; le nouvel essai peut rencontrer le processus de programmation encore détenteur ou un accès concurrent au fichier de verrou. Aucun détenteur identifié par le journal. Reprise avec --resume-historical-relay et le même identifiant uniquement si la contention est attribuable et la tâche cohérente au repos. Aucune nouvelle préparation, aucune modification du moteur.


### W109-133G — Revue fonctionnelle après reprise du relais VM103

- 03/12/2026, transition {E6ECA2F7-45EF-4D52-A129-943A56A6420C}. Reprise après contention PASS : revendication 09:24:45.773Z, inactivité 09:24:45.929Z, contenu validé et tâche désactivée 09:24:45.945Z. Puis PRECHECK_FAILED à 09:24:49.507Z (Unsupported historical snapshot format), avant sauvegarde.
- Défaut avéré : collect_historical_snapshot émet 11 champs en schéma 1, dont preparation_created et preparation_image. PrepareAuthenticatedPayload contrôle le type et la version sans exiger 9 champs ; VerifyHistoricalPreparationIdle consomme les nouveaux champs ; InspectLocalAgent exige encore exactement 9 champs. Le banc natif construit manuellement les 9 anciens champs, ce qui explique son PASS. Aligner le lecteur natif et couvrir le contrat avec un instantané produit par le template avant reconstruction.
- Revue statique : manifeste v2 avec wapttransition.exe ; enveloppe inventaire v1, corps v3 et référence PE ; state.json avec digest du manifeste et du snapshot ; backup/manifest.json v1 avec identifiant et digest ; restore-plan.json v1 lié aux digests d’enveloppe, corps, installateur et sauvegarde ; table Inno et preuves liées au plan ; issue Inno durable avant suppression de installer.pending ; publication et enregistrement local avant appels serveur ; reçus et intention vérifiés avant activation. Le relais local appelle l’orchestrateur de production. Le hook public fermé et deployable=false restent compatibles avec ce parcours.
- Compatibilité restant à vérifier sur la véritable VM : formes exactes AppParameters/Application et AppPath vues par Inno, prérequis redistribuable x86 si activé, intégralité de l’arbre site-packages et slot unins000 dans la vue de registre, exécution de l’inventaire par le runtime installé, disponibilité du service après confirmation. Aucune hypothèse assimilée à un nouvel échec. Contrat de reprise connu : si la cible n’a pas reçu une première inscription et ne possède aucune fiche authentifiable, /transition/status ne peut pas produire de reçu ; résultat conservé en attente, sans rejeu automatique.
- Revue statique uniquement. Aucun code, binaire, paquet ni VM modifié. La qualification nominale au-delà du précontrôle reste ouverte.


### W109-134 — Contrat historical.json v1

- InspectLocalAgent valide le numéro de schéma, les champs consommés, leurs types et la cohérence des valeurs sans compter les propriétés. Le relais continue de vérifier les informations de producteur au moment de leur utilisation.
- Le test de contrat a révélé une conversion FPC des échappements Unicode JSON en point d’interrogation sous ACP 1252. Lecture de l’instantané historique en UTF-8 dans le précontrôle et le relais, avec restauration immédiate de la page de codes précédente. Le générateur, le template, le pilote et la paire agent 7778/inventaire sont conservés.
- PASS Win32 sur les octets du vrai template Python 2.7 produits à partir d’une base SQLite de fixture : instantané v1, chemins U+6F22, champs supplémentaires, refus du schéma et des champs invalides. Aucun autre désaccord avéré lors de la comparaison des compteurs stricts des documents nominaux. Compilation moteur Win32 et git diff --check PASS.
- VM109 est la référence PADIT vers PADIT ; VM103 reste la référence WAPT Community 1.8.2.7393 vers PADIT. Sur VM109, le contrôle SCM depuis Codex renvoie accès refusé (code 5) et les métadonnées visibles indiquent 1.8.2.7393. L’installation active PADIT n’a donc pas été identifiée dans cette session et aucune qualification ne lui est attribuée. Aucune intervention sur les agents.
- Moteur non signé PADIT-transfer\W109-134-wapttransition-unsigned.exe, SHA256 CD84CC6F774813905E3E620A617D8407C01D65371D22B1E112D99E195BA9195F. Signer en Maintenance et régénérer le paquet local avec le flux habituel.


### W109-135A — Précontrôles en lecture seule sur le véritable agent VM109

- Maintenance confirme WAPT Community 1.8.2.7393 (PE, --version, version-full). WAPTService Running, AUTO_START, LocalSystem, NSSM win64. Application waptpython.exe et AppDirectory sous C:\Program Files (x86)\wapt ; AppParameters désigne waptservice\service.py entre guillemets. La mention de VM109 comme agent PADIT dans W109-134 est rectifiée. PADIT vers PADIT et WAPT vers PADIT restent au périmètre.
- Codex, depuis le runtime historique installé : vérification de la signature du paquet WAPT transféré PASS ; collecte du véritable historical.json par le template PASS, UUID matériel cohérent avec SQLite. Le lecteur natif W109-134 accepte le document réel et les chemins INI/SQLite, puis s’arrête sur Missing machine private key. Accès au dossier private et aux métadonnées des fichiers refusé depuis Codex ; le diagnostic générique ne démontre pas une clé absente.
- Banc ponctuel PADIT-transfer\W109-135A prêt pour Maintenance : capture en lecture seule et RunLocalPrecheck dans un stockage temporaire isolé, sans relais ni orchestrateur. Le contrôle complet des préconditions locales reste à effectuer en session élevée. Aucune intervention sur le service, aucune écriture dans l’agent ni inscription serveur. Aucune reconstruction du moteur.


### W109-135B — Précontrôles réels VM109 et limite non destructive

- Maintenance administrateur PASS : signature WAPT, instantané historique réel, chemins d’identité et file WAPT. Source WAPT Community 1.8.2.7393, cible PADIT 1.8.3.7778, identification hardware. Dossier : C:\Users\MAINTE~1\AppData\Local\Temp\W109-135A-f22460a1dc8a48489080281e8de2a2bd.
- Vérification complémentaire en lecture seule : WAPT_is1 dans la vue 32 bits référence unins000.exe ; unins000.exe, unins000.dat et lib\site-packages sont présents sur VM109. Ce relevé ne valide pas leur couverture par une sauvegarde.
- Limite : RunBackup exige PREPARED et arrête le service même si le stockage est isolé ; CaptureBackup ouvre la base avec FILE_SHARE_READ et exige l’absence de fichiers SQLite annexes après mise au repos. EnsureLocalRestorePlan exige BACKUP_VERIFIED et le manifeste de sauvegarde vérifié correspondant. Une copie à chaud ne qualifie pas ce contrat. Poursuivre la sauvegarde et le plan sur VM103.
- Aucun arrêt de service, copie SQLite à chaud, lancement Inno, inscription ou reconstruction. Aucune commande Maintenance supplémentaire nécessaire sur VM109 pour ce lot.


### W109-136E — Précontrôle et sauvegarde réels VM103, diagnostic PE

- Transition {2CF77113-886D-4E61-9A7B-D7EEC289C217}, 03/12/2026. Contrôles locaux PASS 10:06:32.560Z, PREPARED 10:06:34.576Z, BACKUP_IN_PROGRESS 10:06:37.749Z, sauvegarde vérifiée PASS 10:08:37.607Z. Refus Missing installer PE inventory reference 10:08:41.548Z ; ABORTED 10:08:43.216Z avant INSTALLING et Inno.
- Banc temporaire du lecteur natif exact sur agent signé 7778 et enveloppe réelle de waptupgrade : référence présente. VerQueryValueW réussit pour OriginalFilename dans la traduction 000004B0 et renvoie 51 unités. Le marqueur PI1-FH2_DQlmCWvJcerPoGjsmfs9aSipl6p6j8We1OxKuQA occupe 47 caractères, suivis de trois espaces et du NUL. Le lecteur impose ValueSize=48 et refuse la ressource valide. Le marqueur normalisé correspond exactement au corps authentifié. SHA256 corps : 147dbf0d0966096bc971eacfa068ec99fb3d6928a997aa7a8fc59ed4ec4ab900.
- Inventaire réel : enveloppe v1 liée à l’agent et au SHA256 acquis, corps v3, 125 effets et vérification de couverture native PASS, 4 889 routes de fichiers contiguës, nombres de destinations et condensats concordants. VM109 en lecture seule : arbre lib\site-packages, slot unins000.exe/.dat présents, destinations CA finales absentes aux chemins par défaut. Plan réel encore à qualifier avec le manifeste vérifié VM103.
- Correction minimale à valider : lire la chaîne dans les bornes retournées par Win32, accepter uniquement les espaces de bourrage à droite, conserver la comparaison exacte au marqueur calculé. Conserver l’agent 7778 et son enveloppe. ABORTED à cette frontière implique que le service a été ramené à son état initial ; si le rétablissement échoue, l’état prévu est RECOVERY_REQUIRED. État VM103 non interrogé par Codex.
- Aucun changement fonctionnel, aucune reconstruction du moteur ni interaction VM103. Seul le banc de lecture temporaire a été compilé.


### W109-136E — Correction PE et qualification en place du plan réel

- Maintenance confirme WAPTService Running sur VM103 après ABORTED. Rétablissement réel du service PASS. La sauvegarde vérifiée et la transition {2CF77113-886D-4E61-9A7B-D7EEC289C217} sont conservées.
- Le lecteur PE accepte les espaces de bourrage après les 47 caractères utiles, contrôle les limites du tampon Win32 et le NUL final, et préserve la comparaison exacte avec le marqueur calculé. PASS dans le banc natif Win32 sur le véritable agent signé 7778 et le corps de son enveloppe d’inventaire d’origine. git diff --check PASS.
- Banc ponctuel W109-136E-plan-probe.exe, SHA256 B8EFB688074CA61BBF6EB761E74E41A35FCC71F36E79FE785373BA44B70DA3CF. En Maintenance élevée sur VM103, relecture en place de l’inventaire authentifié et de la sauvegarde, construction et validation du plan en mémoire, vérification du slot et de la couverture pré-Inno. La vérification du slot compare le registre vivant et les fichiers au manifeste ; la comparaison du contenu de la ruche n’est pas exercée par le banc.
- Importer uniquement le banc sur VM103 et rapporter le résultat texte. Aucun manifeste, fichier d’identité ni sauvegarde à sortir de VM103. Ne pas modifier l’état ABORTED ni le stockage. Aucun moteur à signer avant le résultat du plan.


### W109-137A — Plan réel VM103 et moteur Win32

Qualification en Maintenance administrateur sur VM103, transition {2CF77113-886D-4E61-9A7B-D7EEC289C217} :

- PASS authenticated installer PE and inventory
- PASS unchanged verified backup
- PASS built and verified restoration plan in memory
- PASS historical uninstall slot and pre-Inno publication coverage

Compilation ciblée Win32 PASS avec la correction du lecteur de référence PE. Moteur non signé PADIT-transfer\W109-137A-wapttransition-unsigned.exe, SHA256 DB6921086104445C825892A49C78D5362ABFA07E6667B6B85642F96417D98D85. Générateur, template, pilote et paire agent 7778/inventaire conservés. Après signature et régénération locale du paquet, reprendre la migration nominale sur VM103 depuis son snapshot initial.


## Backlog post-RC1

### Console Windows — Refonte de la gestion HTTPS

- Anomalies constatées sur WAPT Community 1.8.2.7393 et PADIT Community 1.8.3.7790 dans les préférences Windows. La récupération du certificat serveur échoue sans élévation et la vérification HTTPS peut échouer après récupération du certificat.
- Étudier les parcours existants et la portée de leurs données avant de retenir les chemins définitifs. Prévoir une séparation cohérente des données utilisateur et système, sans affaiblir les permissions NTFS.
- Assurer la prise en charge des certificats autosignés et la réutilisation des certificats approuvés entre les fonctionnalités de la console, notamment les préférences, les dépôts, la génération d'agent et la génération du paquet de transition.
- Chantier post-RC1. Aucun développement engagé à ce stade.

### Modernisation du service Windows et remplacement de NSSM

- Étudier le remplacement de NSSM 2.24-103 (2017) conjointement avec une migration vers Python 3, piste privilégiée, ou avec le passage de PADIT à Windows x64.
- Évaluer en priorité un service Windows natif utilisant pywin32 afin de réduire le nombre de dépendances externes. Comparer les solutions selon leur simplicité, leur maintenabilité et leur compatibilité avec le parc et les parcours d'installation, de mise à jour et de restauration.
- Chantier post-RC1. Aucun développement ni changement de dépendance pour RC1.

### Cohérence des remplacements Inno et de l'inventaire de transition

- Suivi W109-146E. Vérifier la concordance entre les règles de remplacement Inno en transition et les SHA-256 de l'inventaire. Couvrir les versions PE égales ou supérieures et les fichiers dont seule la signature diffère.

### Roadmap RC2 — Signature Authenticode individuelle de NSSM

- Conserver les exécutables NSSM win32 et win64 d'origine non signés dans le BuildKit, avec leur code source et leur version inchangés.
- Signer les copies distribuées avec l'agent lors de la construction du produit Windows.
- Générer l'inventaire SHA-256 à partir des copies après signature.
- Intégrer la vérification des deux signatures au contrôle Authenticode existant du constructeur Windows.
- Chantier RC2 distinct de l'étude de modernisation ou de remplacement de NSSM avec Python 3 ou Windows x64. Aucun changement pour RC1.

### Remplacement contrôlé du moteur pendant une récupération

Étudier après RC1 l'admission d'un moteur différent de celui qui a initié la transition, avec conservation du manifeste approuvé, de la sauvegarde, du plan et des preuves de publication. La proposition d'admission distincte de W109-139C est reportée. La qualification RC1 de la reprise explicite utilise le même moteur pendant toute la transition.

### Console Windows — Suivi dynamique des tâches

- Remontée utilisateur du 02/12/2026, WAPT Community 1.8.2.7393. Lors du déploiement d'un paquet, l'onglet Tâches suit la tâche pendant environ 10 à 15 secondes puis affiche idle alors que la tâche continue. Quitter l'onglet et y revenir rétablit le suivi.
- Objectifs : reproduire sous PADIT ; identifier la cause dans le rafraîchissement et le suivi ; assurer un suivi continu de la progression et des messages ; afficher idle uniquement lorsqu'aucune tâche n'est réellement en cours ; distinguer la perte de communication de l'absence de tâche ; préserver la réactivité de la console et limiter la charge réseau.
- Cause technique non déterminée. Chantier strictement hors périmètre RC1.

### Gestion intelligente des réinstallations et réaffectations de postes

**Priorité élevée.** Faciliter la gestion du cycle de vie des postes sans imposer leur suppression préalable dans la console.

- Conserver par défaut le comportement historique de WAPT lors d'une réimagerie. Proposer une politique facultative de validation des réinstallations par un opérateur et suspendre les déploiements automatiques pendant l'attente lorsque cette politique est activée.
- Détecter les réinstallations probables sans assimiler systématiquement un renouvellement de clé à une réimagerie.
- Permettre de conserver, de modifier ou de réinitialiser les affectations de paquets. Étudier le transfert des affectations entre postes et le changement de mode d'identification entre UUID matériel et FQDN.
- Prévoir un traitement individuel ou par sélection multiple des postes. Le changement de mode UUID matériel/FQDN depuis la console reste à étudier.
#### Conservation de la description Windows — priorité post-RC1 élevée

Les noms informatiques sont imposés par l'organisation. La Description Windows indique l'affectation fonctionnelle des postes. Les réimages simultanées via FOG effacent cette description et rendent les postes difficiles à identifier dans la console WAPT.

- Conserver durablement une description de référence côté serveur, indépendamment de l'inventaire et de la description Windows courante. Un inventaire vide ne doit pas écraser la référence.
- Permettre la restauration de la description après réimagerie, automatiquement ou sur validation de l'opérateur. Permettre la modification distante et volontaire de la description depuis la console.
- Prévoir les opérations sur un poste ou sur une sélection de postes. Gérer les descriptions indépendamment des affectations de paquets.

## W109-138E — VM103, diagnostic du 03/12/2026

Transition {2837C3FD-8350-4A52-BDC3-B39A78812F81}. Observations Maintenance (UTC) :

- 10:45:46.409, BACKUP_IN_PROGRESS → BACKUP_VERIFIED.
- 10:46:59.894, BACKUP_VERIFIED → INSTALLING.
- 10:47:45.817, Inno renvoie 5. À 10:47:45.833, le moteur journalise l'issue durable de l'installation.
- 10:47:47.239, INSTALLING → ROLLING_BACK. À 10:47:58.444, ROLLING_BACK → RECOVERY_REQUIRED sur le contrôle des processus après arrêt du service.
- WAPTService Stopped. Seul processus WAPT/PADIT détecté : C:\Program Files (x86)\wapt\wapttray.exe, PID 8200, PPID 7460. Aucun journal Inno trouvé dans ProgramData\PADIT\Transition ni dans C:\Windows\Temp pour la période. VM conservée en l'état, sans arrêt de processus ni restauration Proxmox.

### Inno

Ligne de commande reconstituée à partir de TransitionSetupArguments et RunLockedInstaller dans wapttransition/transitioninstall.pas et de l'appel local dans wapttransition/transitionstate.pas. Les chevrons représentent les valeurs propres à VM103 qui ne figurent pas dans le relevé.

```text
"<racine>\staging\payload\waptagent.exe" /TRANSITION=1 /VERYSILENT /SUPPRESSMSGBOXES /SP- /NORESTART /NOCLOSEAPPLICATIONS /RESTARTEXITCODE=3010 /DIR="C:\Program Files (x86)\wapt" /TRANSITION_INI="<INI historique>" /TRANSITION_PACKAGES_DIR="<public_certs_dir résolu>" /verify_cert="<racine>\staging\payload\certificates\https.pem" /CopyPackagesTrustedCA="<racine>\staging\payload\certificates\packages.pem" /wapt_server="<URL HTTPS cible>" /repo_url="<URL HTTPS dépôt>" /TRANSITION_CONTENT_MAP="<carte INI protégée sous staging>" /TRANSITION_CONTENT_SHA256=<SHA256 de la carte>
```

La racine est %ProgramData%\PADIT\Transition. Le répertoire de travail d'Inno est staging\payload et l'environnement est hérité du relais SYSTEM. La ligne ne contient ni /LOG ni /LOG="chemin". Les sources de la recette ne déclarent pas SetupLogging. Aucun journal Inno n'est donc attendu pour ce lancement. Si une trace existe, chercher dans le TEMP effectif du processus SYSTEM au moment de l'exécution, notamment %SystemRoot%\Temp et %SystemRoot%\SystemTemp s'il existe, ou au chemin explicite enregistré dans un événement de création du processus. Le TEMP de la session Maintenance peut être différent. Si l'audit de création de processus avec ligne de commande ou Sysmon était déjà actif, les événements Security 4688 ou Sysmon 1 peuvent aussi donner les valeurs exactes. Le journal du moteur est logs\transition.log sous la racine.

Inno documente le code 5 pour une annulation pendant l'installation ou un choix Abort dans un dialogue Abort/Retry/Ignore. En /VERYSILENT /SUPPRESSMSGBOXES, une erreur récupérable peut prendre automatiquement la branche Abort. Une erreur de remplacement d'un fichier utilisé, notamment wapttray.exe, est compatible avec les faits. Un refus d'accès ou une autre erreur d'écriture sur un fichier installé le sont également. Le code seul ne désigne ni un fichier ni l'erreur Win32 5. /NOCLOSEAPPLICATIONS désactive la fermeture automatique des applications par Inno. /NORESTART empêche le redémarrage du système et /RESTARTEXITCODE=3010 réserve un code distinct au redémarrage requis après succès.

Dans waptsetup/common.iss, les refus explicites de PrepareToInstall (service, chemins, carte, CA) relèvent des codes 7/8 documentés par Inno. ApplyTransitionConfig peut lever une exception à ssPostInstall si le service a repris, si les CA échouent à la revérification ou si l'écriture de l'INI échoue. Le relevé ne prouve pas que cette phase a été atteinte. Les appels Abort liés à l'installation de la CA Authenticode dans waptsetup/wapt.iss sont dans le parcours classique, court-circuité en mode transition. Cause exacte du 5 indéterminée.

Sources : [Codes de sortie Inno](https://jrsoftware.org/inno-setup/documentation/topic_setupexitcodes.htm), [Paramètres Inno](https://jrsoftware.org/inno-setup/documentation/topic_setupcmdline.htm), [Événements du script](https://jrsoftware.org/inno-setup/documentation/topic_scriptevents.htm).

### wapttray.exe et reprise

- Avant Inno, TakeControlOfHistoricalService vérifie l'arrêt du SCM et appelle CheckCommandLineAgent avec AfterStop=True. Le contrôle refuse waptpython.exe, waptservice.exe et waptexit.exe, ainsi que wapt-get.exe via le contrôle commun. Il laisse passer wapttray.exe.
- Dans Inno, le taskkill de ssInstall est réservé au parcours classique. L'entrée [Files] de wapttray.exe appelle BeforeInstall: killtask, mais cette fonction quitte immédiatement en TransitionMode. L'entrée [Run] porte skipifsilent et le raccourci de démarrage commun est réservé à ClassicInstall. La recette de transition silencieuse ne prévoit donc ni l'arrêt ni la relance du tray. Un processus antérieur ou relancé par un mécanisme externe reste possible. L'heure de création, la session et l'identité historique du parent 7460 permettraient de départager ces hypothèses. Le PID du parent peut avoir été réutilisé.
- En rollback, RequireRollbackProcessesIdle inclut explicitement wapttray.exe. Le premier appel suit l'arrêt du service et précède la réconciliation Inno et RestoreVerifiedFiles. Un second contrôle suit la restauration des fichiers. Le message observé peut être émis aux deux points. Avec le tray déjà présent au premier contrôle, le moteur s'arrête avant toute restauration de fichiers. Le relevé seul ne situe pas formellement l'appel en échec.
- **Reprise impossible avec le moteur actuellement installé**, même une fois le PID 8200 fermé. ClassifyLocalResume retourne lraRecovery pour RECOVERY_REQUIRED et l'orchestrateur refuse aussi bien --rollback-local-transition que --resume-local-transition. Le relais classe cet état en récupération, la table Successors ne lui donne aucun état suivant et RestoreSettledTransition n'accepte que INSTALLING, VERIFYING ou ROLLING_BACK. L'issue durable de l'installeur ne rouvre pas cet état. Il n'existe donc aucune commande Maintenance de reprise pour cette installation.

Commandes de constat facultatives, en PowerShell Maintenance élevé :

```powershell
$root = Join-Path $env:ProgramData 'PADIT\Transition'
Get-Content -LiteralPath (Join-Path $root 'state.json') -Raw |
    ConvertFrom-Json | Select-Object transition_id, state
Get-Content -LiteralPath (Join-Path $root 'logs\transition.log') -Tail 60
Test-Path -LiteralPath (Join-Path $root 'staging\installer.pending')
Get-Service -Name WAPTService
Get-CimInstance Win32_Process -Filter 'ProcessId = 8200 OR ProcessId = 7460' |
    Select-Object ProcessId, ParentProcessId, CreationDate, SessionId, ExecutablePath, CommandLine
```

Conserver cette installation partielle, l'état, la sauvegarde vérifiée et les preuves de staging pour qualifier le rollback réel sur VM103 si une voie de reprise autorisée est définie. Aucun changement de code ni aucune intervention VM réalisés pour ce diagnostic.

Maintenance indique avoir déplacé 149 anciens éléments de PADIT-transfer dans C:\Users\Maintenance\PADIT\Archives\PADIT-transfer-20261203 et conservé les 12 éléments actifs.


## W109-139C — Corrections du moteur et qualification proposée

Suite du diagnostic de la transition VM103 {2837C3FD-8350-4A52-BDC3-B39A78812F81}. Les modifications concernent uniquement le moteur.

- Inno reçoit systématiquement /LOG="<ProgramData>\PADIT\Transition\logs\inno-{GUID}.log" sur le parcours réel de transition. Le moteur réserve un nom unique dans le répertoire protégé avant de lancer Inno, puis indique le nom dans transition.log. Le fichier est conservé sur échec et permet de distinguer les tentatives. Si Inno n'a pas démarré, le fichier réservé peut être vide.
- Le moteur recherche wapttray.exe dans toutes les sessions Windows et vérifie le chemin de l'image du processus ouvert par rapport à celui de l'installation approuvée. Il termine uniquement les instances dont le chemin correspond, attend leur sortie et refait un contrôle. Un processus homonyme identifié hors de ce chemin est laissé en place. Une instance dont l'identité ne peut pas être vérifiée bloque l'opération. Le contrôle intervient juste avant Inno, avant les opérations de restauration, puis après la restauration des fichiers avant celle de la configuration. Les autres contrôles WAPT restent appliqués. La vérification locale et la soumission nominale utilisent également le contrôle du tray par chemin.
- Le moteur n'ouvre pas de processus interactif pour relancer le tray. En migration silencieuse, Inno ignore son entrée [Run] et ne crée pas le raccourci de démarrage classique. En rollback, les mécanismes de lancement historiques couverts par la sauvegarde, notamment les raccourcis communs et les tâches WAPT, sont restaurés selon le manifeste. Pour les deux parcours, le lancement lors d'une nouvelle ouverture de session dépend des mécanismes présents après l'opération. Les sessions déjà ouvertes et le prochain logon sont à observer en qualification.
- --rollback-local-transition peut reprendre RECOVERY_REQUIRED si l'état précédent est ROLLING_BACK, si installer_failure_plan correspond au plan approuvé, si installer.pending est absent et si la sauvegarde, le plan, la charge utile et le relais revendiqué satisfont leurs contrôles existants. La garde d'inscription et de confirmation serveur s'applique avant restauration. --resume-local-transition, le relais automatique et Advance ne peuvent pas ouvrir cette reprise. Le passage explicite vers ROLLING_BACK efface le champ d'erreur courant conformément au schéma et conserve l'incident dans transition.log. La restauration peut revenir à RECOVERY_REQUIRED sur un nouveau refus.

### Rejeu et qualification

La revue du code confirme le rejeu de plusieurs opérations. La réconciliation des publications reconnaît les suppressions déjà effectuées et requiert les preuves existantes pour retirer un objet encore présent. Le retour de site-packages traite les états prouvés avant, pendant et après renommage. En l'absence de scellement, il vérifie l'arbre historique contre la sauvegarde. La compensation du marqueur de désinstallation accepte une clé déjà absente. La restauration des fichiers réécrit les contenus vérifiés du manifeste et réapplique les métadonnées. Les tâches sont réenregistrées en création ou mise à jour sans déclencheur d'enregistrement. Cette revue et la compilation ne qualifient pas un rejeu complet sur NTFS, SCM, registre et planificateur réels. Une divergence ou une preuve manquante doit arrêter le rejeu.

Qualification à effectuer avant livraison d'un moteur signé :

1. Avec une transition qui approuve le moteur corrigé et réutilise l'agent 7778 signé existant, vérifier la création du journal Inno, son chemin consigné et sa conservation sur échec. Observer le tray dans au moins deux sessions ouvertes, plus un homonyme hors de l'installation. Vérifier la libération des fichiers, le maintien de l'homonyme, l'absence de lancement depuis le relais SYSTEM et le lancement éventuel au prochain logon sur les parcours nominal et rollback.
2. Sur un essai d'installation réellement partielle, obtenir un échec durable puis un rollback interrompu. Exercer la commande explicite avant restauration et après des effets déjà appliqués, notamment après réconciliation des publications puis après restauration des fichiers ou de la configuration. Vérifier ROLLED_BACK, service revenu à son état initial, version WAPT historique, base, identité, registre et tâches conformes à la sauvegarde. Contrôler les refus lorsque le marqueur d'incertitude est présent, que la sauvegarde ou les preuves divergent, que l'issue durable manque, que le relais est actif, ou qu'une confirmation serveur est en attente ou vérifiée.
3. Vérifier que le relais et la reprise générique laissent RECOVERY_REQUIRED fermé. Pour un moteur corrigé déjà admis par le manifeste de l'essai, la commande attendue en Maintenance élevée est le moteur sous staging\payload\patchs\wapttransition.exe, suivi de --rollback-local-transition et de l'identifiant exact de l'essai. Cette commande n'est pas utilisable sur VM103 avec le moteur corrigé actuel.

### Admission du moteur sur VM103

Le remplacement en place échoue au contrôle des composants. Le digest du moteur d'origine est dans components_sha256 du manifeste dont payload_sha256 constitue l'approbation persistée. L'orchestrateur exige en plus que l'image en cours soit lancée depuis le staging. La signature du remplaçant ne suffit donc pas. Le manifeste approuvé lie aussi le plan de restauration et les preuves de publication. Changer les digests ou réécrire ces preuves casserait cette chaîne.

Pour conserver l'installation partielle réelle, la voie proposée est une admission distincte et explicite du moteur de récupération, à concevoir et qualifier avant livraison. Conserver intact le staging d'origine et toutes ses vérifications. Vérifier le moteur corrigé séparément, depuis un emplacement protégé, par la politique de signature moteur déjà approuvée et une autorisation signée liant au minimum l'identifiant de transition, le digest du manifeste et du plan et le SHA-256 du moteur de récupération. Verrouiller cette image pendant l'exécution, conserver le contrôle du relais d'origine désactivé et inactif, et limiter cette admission à --rollback-local-transition. Les publications et la compensation de désinstallation doivent continuer à utiliser les empreintes des composants d'origine. Cette voie reste une proposition. La qualification de VM103 est bloquée tant qu'elle n'est pas disponible et validée. Conserver VM103 dans son état actuel avec la sauvegarde et les preuves en place.

Vérifications locales : compilation Win32 du moteur en copie temporaire et contrôle ciblé de l'argument /LOG, des classifications de reprise automatique et de l'arc d'état PASS. Aucun agent 7778 reconstruit, aucune recette Inno modifiée, aucune intervention sur VM103, aucune livraison.

## W109-140 — Livraison du moteur Win32

Les trois corrections du moteur sont acceptées. Compilation Win32 i386 PASS. Binaire vérifié PE32 et non signé (Authenticode NotSigned), 1 860 826 octets.

- Fichier livré dans C:\Users\Public\Documents\PADIT-transfer\W109-140-wapttransition-unsigned.exe.
- SHA-256 : 057032F29340C6E96FCEF94F5744A3B00CCB7415BC0F7BA01A6823FC16BE2847.
- Signer en Maintenance et régénérer le paquet avec le flux habituel. Réutiliser l'agent 7778 signé, son inventaire, le générateur, le template et le pilote existants.
- Reprendre le scénario nominal depuis le snapshot initial de VM103. En cas d'échec Inno, conserver le journal détaillé sous %ProgramData%\PADIT\Transition\logs et qualifier le rollback réel sur cette installation partielle. Pour la reprise explicite, utiliser le moteur déjà approuvé qui a initié cette même transition.
- Le scénario de rollback, y compris la reprise explicite après interruption, reste obligatoire avant RC1. L'étude du remplacement contrôlé en récupération passe au backlog post-RC1. La transition W109-138E antérieure ne fait plus partie du scénario de reprise retenu.
- Aucune modification fonctionnelle supplémentaire, aucune qualification acquise rejouée, aucune intervention sur VM103, aucun commit ni push.

## W109-141E/F/G — Premier succès Inno réel et arrêt dans VERIFYING sur VM103

Transition {707CA97D-A0AD-4125-AE56-009238EF7DED}, résultats Maintenance du 03/12/2026.

- 11:23:43.739 UTC — BACKUP_IN_PROGRESS → BACKUP_VERIFIED. Sauvegarde vérifiée.
- 11:24:33.799 UTC — chemin Inno consigné. 11:24:52.296 UTC — BACKUP_VERIFIED → INSTALLING.
- **Premier PASS Inno réel sur VM103.** logs\inno-{0BEF4A46-B767-4708-A068-6EC3F3B45C1F}.log indique succès à 12:25:36.216 locale, aucun redémarrage nécessaire à 12:25:36.279, fermeture du journal à 12:25:36.310. Journalisation explicite qualifiée.
- 11:25:36.466 UTC — issue durable consignée. 11:25:37.810 UTC — INSTALLING → VERIFYING. Aucun événement ultérieur communiqué. WAPTService Stopped, aucun processus WAPT/PADIT détecté lors du constat, relais Disabled, LastTaskResult 1. L'absence de processus après l'essai ne prouve pas qu'un tray a été arrêté activement. Vérification locale complète, confirmation serveur, activation et rollback restent à établir.

### Sortie 1 après VERIFYING

Dans wapttransition.lpr, une exception générique devient une sortie 1 et wapttransition: <message> sur stderr. Le relais planifié ne redirige pas stderr vers transition.log. Le délai d'acquisition du verrou a son propre code 4. Le code 1 du planificateur peut donc être celui du moteur après Inno, dont le succès est établi séparément.

- CompleteLocalVerification laisse remonter ses exceptions et journalise seulement son succès via TryLog. Causes possibles : relecture du payload, du plan et de la sauvegarde, contrôle du service, des processus ou des tâches, scellement et publication de site-packages, réconciliation des autres contenus Inno, contrôles version/INI/CA, slot historique de désinstallation, inventaire et enregistrement produit.
- ProcessApprovedConfirmation laisse aussi remonter ses exceptions. Examiner les contrôles du collecteur, de l'identité historique, du service, des reçus et la sortie du Python installé. Le collecteur retourne 1 sans exposer l'exception. Le parent signale alors une issue incertaine sans préciser si le serveur a reçu la requête. Le code collecteur 3 est traité comme une expiration.
- FinishConfirmedTransition est postérieure à une confirmation vérifiée. Le bloc principal consigne normalement ERROR local finalization after remote confirmation. Une garde initiale, une erreur de lecture avant ce bloc ou un échec de TryLog peuvent encore expliquer l'absence de ligne. TryLog est non bloquant. La dernière ligne disponible ne localise donc pas à elle seule la panne.

### Preuves persistantes et portée réseau

- installer_success_plan égal à restore_plan_sha256, installer.pending absent et state=VERIFYING établissent l'issue Inno settled. local_install_verified égal au digest du plan prouve le franchissement du jalon durable de vérification et d'enregistrement produit. S'il manque, relever restore-plan.json, site-packages.json, les preuves de publication sous staging, les répertoires incoming/retained/quarantine sous lib\.padit-tree-{GUID}, l'inventaire sous ProgramData\PADIT\Uninstall et la clé HKLM\SOFTWARE\PADIT.ProductUninstall en vue 32 bits. L'ordre des créations permet de situer la dernière étape atteinte, sous réserve d'attribution des artefacts.
- Sans enrollment dans l'état valide, le collecteur d'inscription de ce parcours n'a pas été lancé. Un reçu vide peut déjà exister car la réservation précède pending. enrollment=pending est persisté avant le lancement et ne prouve aucun échange. Un reçu d'inscription non vide est une preuve candidate à faire valider par le moteur. enrollment=provisional signifie que le moteur a consommé l'accusé provisional et persisté expires_at.
- remote_confirmation=pending implique un enrollment provisional. Le collecteur peut interroger POST /transition/status avant de renseigner remote_confirmation.receipt.intent et d'envoyer POST /update_host. Une intention non vide établit la préparation de la soumission, sans prouver sa réception. Un reçu non vide reste à valider. remote_confirmation=verified prouve que le moteur a accepté l'accusé et vérifié sa liaison à l'intention. Il reste alors l'activation locale.
- En cas de pending, corréler les journaux côté serveur cible sur la période UTC, l'UUID historique et l'identifiant de transition (avec et sans accolades). Consulter POST /transition/enroll, POST /transition/status, POST /update_host et l'état serveur de la transition via les accès existants. Un reçu vide et l'absence de ligne moteur n'excluent pas une requête.

### Maintenance élevée — Collecte en lecture seule

```powershell
$id = '{707CA97D-A0AD-4125-AE56-009238EF7DED}'
$root = Join-Path $env:ProgramData 'PADIT\Transition'
$stage = Join-Path $root 'staging'
$engine = Join-Path $stage 'payload\patchs\wapttransition.exe'
$taskName = 'PADIT-Transition-' + $id.Trim('{}')
$s = Get-Content -LiteralPath (Join-Path $root 'state.json') -Raw | ConvertFrom-Json
$s | Select-Object transition_id,state,previous_state,updated_at,relay_claimed,payload_sha256,
    installer_success_plan,restore_plan_sha256,local_install_verified,enrollment,remote_confirmation
$a = Get-Content -LiteralPath (Join-Path $stage 'relay-attempt.json') -Raw | ConvertFrom-Json
$a | Select-Object transition_id,nonce,at_startup
Get-Item -LiteralPath (Join-Path $stage ('relay-started-' + $a.nonce)) -ErrorAction SilentlyContinue
$t = Get-ScheduledTask -TaskPath '\' -TaskName $taskName
$t | Select-Object TaskName,State
$t.Actions | Select-Object Execute,Arguments,WorkingDirectory
Get-ScheduledTaskInfo -TaskPath '\' -TaskName $taskName | Select-Object LastRunTime,LastTaskResult
Get-Service -Name WAPTService
Get-CimInstance Win32_Process -Filter "Name LIKE 'wapt%.exe'" | Select-Object Name,ProcessId,ExecutablePath
Get-Content -LiteralPath (Join-Path $root 'logs\transition.log') -Tail 60
Get-Content -LiteralPath (Join-Path $root 'logs\inno-{0BEF4A46-B767-4708-A068-6EC3F3B45C1F}.log') -Tail 20
'installer.pending','restore-plan.json','site-packages.json','enrollment.receipt',
    'remote_confirmation.receipt','remote_confirmation.receipt.intent' | ForEach-Object {
    $file = Get-Item -LiteralPath (Join-Path $stage $_) -ErrorAction SilentlyContinue
    [pscustomobject]@{Name=$_; Present=($null -ne $file); Bytes=$file.Length; LastWriteUtc=$file.LastWriteTimeUtc}
}
Get-ChildItem -LiteralPath $stage -Filter '*.json' -File | Select-Object Name,Length,LastWriteTimeUtc
$tree = Join-Path $s.source.install_dir ('lib\.padit-tree-' + $id)
Get-ChildItem -LiteralPath $tree -Force -ErrorAction SilentlyContinue | Select-Object Name,LastWriteTimeUtc
$uninstall = Join-Path $env:ProgramData 'PADIT\Uninstall'
Get-ChildItem -LiteralPath $uninstall -Force -ErrorAction SilentlyContinue | Select-Object Name,LastWriteTimeUtc
reg.exe query 'HKLM\SOFTWARE\PADIT.ProductUninstall' /reg:32
$manifest = Join-Path $stage 'payload\transition.json'
$m = Get-Content -LiteralPath $manifest -Raw | ConvertFrom-Json
[pscustomobject]@{
    ManifestMatches = ((Get-FileHash -LiteralPath $manifest).Hash -eq $s.payload_sha256)
    EngineMatches = ((Get-FileHash -LiteralPath $engine).Hash -eq $m.components_sha256.'patchs/wapttransition.exe')
}
```

### Maintenance élevée — Reprise explicite après collecte

Le moteur W109-140 stagé accepte --resume-local-transition avec le GUID exact, l'état revendiqué et non archivé, le verrou disponible et la tâche d'origine présente, reconnue, désactivée et inactive, avec tentative et marqueur de démarrage valides. VERIFYING doit être settled et sans installer.pending. Le moteur revérifie le payload et les signatures. La commande peut contacter le serveur ou démarrer WAPTService. Elle s'exécute pour reprendre la migration, après collecte, dans la même console élevée.

```powershell
if ($s.transition_id -cne $id -or $s.state -ne 'VERIFYING' -or
    $s.relay_claimed -ne $true -or -not $s.restore_plan_sha256 -or
    $s.installer_success_plan -ne $s.restore_plan_sha256 -or
    $t.State -ne 'Disabled' -or
    (Test-Path -LiteralPath (Join-Path $stage 'installer.pending'))) {
    throw 'Constat incompatible avec une reprise VERIFYING settled'
}
$resumeLog = Join-Path $env:TEMP ('W109-141-resume-' + [guid]::NewGuid().ToString('N') + '.log')
& $engine '--resume-local-transition' $id 2>&1 | Tee-Object -FilePath $resumeLog
$rc = $LASTEXITCODE
"ExitCode=$rc Capture=$resumeLog"
Get-Content -LiteralPath (Join-Path $root 'state.json') -Raw | ConvertFrom-Json |
    Select-Object transition_id,state,local_install_verified,enrollment,remote_confirmation
Get-Content -LiteralPath (Join-Path $root 'logs\transition.log') -Tail 35
Get-Service -Name WAPTService
Get-ScheduledTask -TaskPath '\' -TaskName $taskName -ErrorAction SilentlyContinue
```

En VERIFYING settled, la reprise ne relance pas Inno. Sans jalon local, elle rejoue la vérification et les publications sous contrôle des preuves. Sans tentative distante persistée, elle peut lancer l'inscription. Avec pending et un reçu complet, elle vérifie le reçu. Avec pending sans reçu complet, elle demande le statut signé pour la même transition et ne renvoie pas la soumission d'origine. Une absence d'état serveur récupérable, une intention requise manquante, une expiration ou une preuve divergente peut bloquer le moteur actuel. Si la confirmation est déjà verified, la reprise va vers la finalisation locale. En cas de sortie 1, conserver stderr et les statuts après l'essai. Confirmer le succès par COMPLETED et WAPTService Running, avec retrait du relais attendu. Le résultat historique du planificateur correspond à l'ancien lancement.

Diagnostic établi sur le code et les observations Maintenance. Aucun accès direct à VM103, aucune exécution distante, aucune modification fonctionnelle, aucune reconstruction, aucun commit ni push. La qualification du rollback reste obligatoire avant RC1.


## W109-142A/B — Refus NTFS en reprise de VERIFYING

VM103, transition {707CA97D-A0AD-4125-AE56-009238EF7DED}. Maintenance confirme VERIFYING, sans jalon local, enrollment ni remote_confirmation, sans installer.pending ni reçu. Les valeurs null affichées par PowerShell peuvent être des propriétés absentes du JSON. Au vu de cet état, aucun collecteur d'inscription de ce parcours n'a été lancé. Le W109-140 stagé lancé en PowerShell administrateur a rendu 1 et wapttransition: Unsafe transition owner or NTFS permissions.

### Point exact d'émission et chemins concernés

Une seule émission du texte exact, dans VerifySecurity (transitionstorage.pas). Ce premier test échoue si le propriétaire est absent ou différent de S-1-5-18 (SYSTEM) et S-1-5-32-544 (Administrateurs), si la DACL est absente/NULL, si elle n'a pas exactement deux ACE, ou si SE_DACL_PROTECTED manque quand RequireProtected=True. Ensuite, type, masque 0x001F01FF et flags (fichier 0, dossier OI|CI, bit hérité ignoré) produisent un autre message, de même que les mauvais bénéficiaires. Le groupe primaire n'est pas testé ici. Un refus Win32 d'ouverture ou de lecture du descripteur, un point de réanalyse ou des liens multiples ont d'autres diagnostics. Les ancêtres de ProgramData et la clé de registre produit ont leurs propres messages.

Ordre des frontières à examiner :

1. L'entrée explicite instancie TTransitionStore avant toute action de reprise. SecureTransitionRoot valide ProgramData\PADIT et Transition avec DACL protégée. Le moteur ouvre transition.lock, valide les racines logs, backup, staging avec DACL protégée et parcourt leurs descendants. Chaque descendant doit satisfaire propriétaire et DACL à deux ACE. Le bit protégé n'est pas imposé aux descendants lors du parcours. Le nouveau fichier logs\inno-{0BEF4A46-B767-4708-A068-6EC3F3B45C1F}.log est inclus dans ce contrôle, ainsi que tout autre fichier du répertoire.
2. ResumeClaimedOrchestration charge state.json via OpenStorageFile, relit staging\relay-attempt.json et relay-started-{nonce}, puis parcourt staging\payload avant authentification. Le chemin de l'image, la signature, la tâche reconnue et les digests ont d'autres diagnostics. La reprise relit ensuite l'état, le payload et le plan protégé, dont restore-plan.json, et teste installer.pending. L'absence du marqueur exclut sa propre ACL au moment du constat.
3. CompleteLocalVerification rouvre les mêmes preuves et parcourt la sauvegarde, manifeste et objets compris. SealSitePackagesTree vérifie staging puis, tant que site-packages.json n'existe pas, tout lib\.padit-tree-{GUID}, dont incoming et ses descendants. Si la preuve existe, ce scellement est sauté et ReconcileSitePackagesTree exige une DACL protégée sur la racine privée et vérifie la preuve. Il contrôle ensuite l'identité et les digests des arbres par handle. Les ACL historiques ordinaires de site-packages, notamment retained après renommage, ne sont pas comparables à la règle stricte d'un stockage privé à ce stade.
4. ReconcileInnoDirectories valide staging et ses preuves directory-*.json. Selon la progression, il crée ou contrôle les répertoires protégés .padit-dirs-{GUID} sous l'ancêtre retenu et crée leur objet privé. ReconcileInnoFiles relit la carte inno-{GUID}.ini et les preuves, puis SealExtractedRestoreFile et la publication contrôlent les répertoires .padit-stage-{GUID} et les fichiers GUID extraits. Les remplacements historiques directement sous l'installation sont vérifiés par identité et/ou digest selon le parcours. La règle des deux ACE ne doit pas être appliquée en masse à l'arbre historique.
5. Le jalon local est écrit après SecureProductUninstallRoot, PersistUninstallInventory et RegisterProductUninstall. Ceux-ci contrôlent ProgramData\PADIT\Uninstall, sa DACL protégée, tout son contenu, l'inventaire et la copie du moteur. Les ouvertures et écritures protégées via OpenStorageFile (y compris les preuves et les fichiers temporaires d'écriture atomique) réappliquent la vérification si le nom existe déjà. L'inscription, la confirmation et la finalisation relisent ensuite les mêmes stockages et contrôlent les reçus/intention créés sous staging. L'absence du jalon local et des états distants écarte ces opérations réseau pour l'arrêt observé.

### Inno, contexte d'exécution et lien avec le premier arrêt

Les commandes cacls/icacls sur l'installation et les permissions explicites de la recette sont conditionnées par ClassicInstall. En transition, le moteur crée les répertoires d'extraction privés protégés avant Inno. Inno écrit les fichiers destinés à incoming et aux .padit-stage-* via la carte. Leur propriétaire effectif et les ACE héritées doivent respecter la règle du moteur. Un nouveau fichier ou dossier avec un propriétaire individuel ou une ACE supplémentaire constitue une incompatibilité possible, à vérifier sur l'objet réel. Le journal Inno est réservé par le moteur puis ouvert par Inno. Vérifier son descripteur final et le comparer à transition.log avant d'attribuer l'écart à la façon dont Inno l'a ouvert. La documentation Inno décrit les permissions supplémentaires de la recette, sans établir le descripteur obtenu sur VM103. [Documentation Inno, section Files](https://jrsoftware.org/inno-setup/documentation/topic_filessection.htm) · [Documentation Inno, section Dirs](https://jrsoftware.org/inno-setup/documentation/topic_dirssection.htm)

SYSTEM et Maintenance élevée comparent les mêmes SID et les mêmes descripteurs. Une différence de jeton peut changer l'accès au descripteur ou le propriétaire par défaut d'un objet créé. Un refus Win32 d'ouverture est distinct du texte observé. Réessayer sous SYSTEM ne corrige pas un descripteur déjà refusé.

Cette erreur peut expliquer le 1 du relais initial si l'objet était déjà non conforme et contrôlé après INSTALLING → VERIFYING. Le relais avait franchi ses contrôles d'entrée avant Inno. Une modification produite pendant Inno, un contrôle du stockage privé en VERIFYING ou l'ouverture du stockage de désinstallation permettent de relier les deux constats. Si l'objet n'est devenu non conforme qu'après l'arrêt initial, la reprise a rencontré une autre cause. Le texte seul et le résultat du planificateur ne permettent pas de trancher.

### Maintenance élevée — Relever l'objet, sans modifier les ACL

La fonction lit propriétaire et DACL bruts, affiche les chemins refusés et distingue le prédicat du message exact des contrôles suivants. Elle ne suit pas les points de réanalyse. Les listes correspondent aux zones contrôlées par le moteur. Exécuter d'abord sur ProgramData, puis sur les répertoires privés issus de la carte. En cas d'erreur d'accès ou d'énumération, conserver le chemin et le message.

```powershell
$id = '{707CA97D-A0AD-4125-AE56-009238EF7DED}'
$padit = Join-Path $env:ProgramData 'PADIT'
$root = Join-Path $padit 'Transition'
$stage = Join-Path $root 'staging'
$uninstall = Join-Path $padit 'Uninstall'

function Inspect-PaditAcl {
    param([string]$Path, [switch]$ProtectedRoot, [switch]$Walk, [switch]$Show)
    try {
        $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            Write-Warning "Reparse point, non suivi : $Path"
            return
        }
        $acl = Get-Acl -LiteralPath $Path -ErrorAction Stop
        $raw = [Security.AccessControl.RawSecurityDescriptor]::new($acl.GetSecurityDescriptorBinaryForm(), 0)
        $system = 'S-1-5-18'
        $admins = 'S-1-5-32-544'
        $owner = $raw.Owner.Value
        $dacl = $raw.DiscretionaryAcl
        $protected = [bool]($raw.ControlFlags -band [Security.AccessControl.ControlFlags]::DiscretionaryAclProtected)
        $present = [bool]($raw.ControlFlags -band [Security.AccessControl.ControlFlags]::DiscretionaryAclPresent)
        $firstTest = ($owner -notin @($system,$admins) -or -not $present -or
            $null -eq $dacl -or $dacl.Count -ne 2 -or ($ProtectedRoot -and -not $protected))
        $flags = if ($item.PSIsContainer) { 3 } else { 0 }
        $aceDiff = $false
        $trustees = @()
        if ($null -ne $dacl) {
            foreach ($ace in $dacl) {
                if ($ace.AceType -ne [Security.AccessControl.AceType]::AccessAllowed -or
                    ([int]$ace.AceFlags -band 0xEF) -ne $flags -or $ace.AccessMask -ne 0x001F01FF) {
                    $aceDiff = $true
                }
                $trustees += $ace.SecurityIdentifier.Value
            }
        }
        if ($firstTest -or $aceDiff -or $system -notin $trustees -or $admins -notin $trustees -or $Show) {
            [pscustomobject]@{
                Path=$Path; ExactMessagePredicate=$firstTest; AceMismatch=$aceDiff
                OwnerSid=$owner; AceCount=$dacl.Count; Protected=$protected
                Sddl=$raw.GetSddlForm([Security.AccessControl.AccessControlSections]'Owner,Access')
            }
        }
        if ($Walk -and $item.PSIsContainer) {
            Get-ChildItem -LiteralPath $Path -Force -ErrorAction Stop | ForEach-Object {
                Inspect-PaditAcl -Path $_.FullName -Walk
            }
        }
    }
    catch {
        Write-Warning "$Path : $($_.Exception.Message)"
    }
}

whoami /user
Inspect-PaditAcl $padit -ProtectedRoot -Show
Inspect-PaditAcl $root -ProtectedRoot -Show
'logs','backup','staging' | ForEach-Object {
    Inspect-PaditAcl (Join-Path $root $_) -ProtectedRoot -Walk
}
'transition.lock','state.json','logs\transition.log',
    'logs\inno-{0BEF4A46-B767-4708-A068-6EC3F3B45C1F}.log' | ForEach-Object {
    Inspect-PaditAcl (Join-Path $root $_) -Show
}
if (Test-Path -LiteralPath $uninstall) {
    Inspect-PaditAcl $uninstall -ProtectedRoot -Walk
}

$state = Get-Content -LiteralPath (Join-Path $root 'state.json') -Raw | ConvertFrom-Json
$plan = Get-Content -LiteralPath (Join-Path $stage 'restore-plan.json') -Raw | ConvertFrom-Json
$tree = Join-Path $state.source.install_dir ('lib\.padit-tree-' + $id)
$sealed = Test-Path -LiteralPath (Join-Path $stage 'site-packages.json')
if (Test-Path -LiteralPath $tree) {
    if ($sealed) { Inspect-PaditAcl $tree -ProtectedRoot -Show }
    else { Inspect-PaditAcl $tree -Walk -Show }
}
$map = Join-Path $stage ('inno-' + $id + '.ini')
$stageSuffix = '\.padit-stage-' + $id
Get-Content -LiteralPath $map | ForEach-Object {
    if ($_ -match '^[^=]+=(?<dir>[A-Za-z]:\\.+)$' -and
        $Matches.dir.EndsWith($stageSuffix, [StringComparison]::OrdinalIgnoreCase)) { $Matches.dir }
} | Sort-Object -Unique | ForEach-Object {
    if (Test-Path -LiteralPath $_) { Inspect-PaditAcl $_ -Walk -Show }
}
$plan.new_directories | ForEach-Object {
    $parent = Split-Path -LiteralPath $_
    while ($parent -and $parent -in $plan.new_directories) { $parent = Split-Path -LiteralPath $parent }
    if ($parent) { Join-Path $parent ('.padit-dirs-' + $id) }
} | Sort-Object -Unique | ForEach-Object {
    if (Test-Path -LiteralPath $_) { Inspect-PaditAcl $_ -ProtectedRoot -Show }
}
```

Pour un chemin isolé : relever Get-Acl -LiteralPath <chemin> et icacls.exe <chemin> et comparer au parent et à un objet de même type du même lot. Pour un fichier d'extraction, relever aussi le SHA-256 et la correspondance avec le routage et l'inventaire approuvés. Si un objet a pu être modifié par un tiers, rétablir son ACL ne suffit pas à rétablir sa provenance.

### Reprise avec le moteur déjà stagé

Attendre l'identification du chemin et la preuve de son attribution avant toute correction. Si le seul objet en défaut est le journal Inno, il n'entre pas dans le manifeste, le plan ou les preuves de publication. Après accord, le préserver avec son SHA-256 et son descripteur et le placer hors de l'arbre contrôlé de Transition, dans un emplacement protégé. Si le problème touche un objet de staging ou de désinstallation, établir ses empreintes, son identité et sa provenance ainsi que le descripteur attendu avant d'envisager de rétablir uniquement le descripteur de cet objet. Préserver les preuves, l'identité NTFS et les contenus. Un doute sur l'attribution ou une divergence dans les preuves bloque la reprise. Ne pas appliquer une réinitialisation récursive ni retoucher une ACL historique sur la base de cette collecte. Une fois la cause établie et la correction approuvée, réutiliser la commande de reprise avec capture de stderr de W109-141E/F/G et le même moteur stagé.

Diagnostic uniquement. Aucun objet de VM103 inspecté directement, aucune ACL modifiée, aucune reconstruction, aucun commit ni push.


## W109-143D/E — Proposition de simplification des contrôles NTFS

VM103, transition {707CA97D-A0AD-4125-AE56-009238EF7DED}. W109-143D PASS Maintenance pour le retrait de trois ACE supplémentaires GSV\TIP sur Transition, backup et backup\agent. L'ouverture depuis l'Explorateur est l'origine probable confirmée par Maintenance. Masques, héritage et SDDL antérieurs non communiqués. W109-143E FAIL en reprise de VERIFYING, sortie 1, même message Unsafe transition owner or NTFS permissions. Ce résultat ne permet pas de désigner l'objet restant à partir des informations disponibles.

### Inventaire des contrôles et proposition avant modification du code

| Périmètre | Contrôle actuel | Proposition |
|---|---|---|
| Ancêtres Windows de ProgramData | Propriétaire de confiance, DACL présente, contrôle des droits permettant de modifier/remplacer un ancêtre, avec protection des ancêtres vides contre certaines modifications d'attributs. Répertoires maintenus ouverts contre le renommage/suppression. | Conserver le contrôle de remplacement du chemin et la liste de confiance actuelle (SYSTEM, Administrateurs, TrustedInstaller). Autoriser les ACL publiques de lecture ou traversée et les droits habituels de création sur un ancêtre seulement lorsqu'ils n'ouvrent pas la substitution du chemin protégé. Produire le chemin, le SID et le droit refusé. |
| Stockages privés et zones d'extraction | Propriétaire SYSTEM/Administrateurs, deux ACE exactement, Full Control exact, flags exacts sauf bit hérité. DACL protégée à chaque appel SecureDirectory sur un répertoire, sans cette obligation pour les descendants inspectés récursivement. Les journaux sont actuellement parcourus comme les preuves. | Garder le descripteur simple à la création. À la lecture, accepter les ACE multiples ou redondantes, les masques fractionnés, les entrées de refus et l'héritage qui ne change pas la protection. Refuser les droits dangereux aux SID hors du périmètre de confiance selon le rôle de l'objet. Protéger la frontière avec les parents d'installation ou système qui ont d'autres règles. Sous une frontière déjà protégée, accepter les DACL héritées vérifiées. Séparer la vérification des journaux de diagnostic de celle des preuves et des exécutables. |
| Fichiers et répertoires historiques ou cibles publiés | La sauvegarde enregistre propriétaire, groupe et DACL. Le rollback tente de restituer le SDDL puis compare sa chaîne exacte. Les publications valident les identités NTFS et les empreintes, et certaines passent par un dossier privé. | Conserver/restaurer la politique historique, y compris propriétaires et ACL légitimes. Pour la comparaison après restauration, ignorer seulement les variations de représentation dont l'équivalence est établie, par exemple un indicateur d'auto-héritage sans changement d'ACE ni de protection. Conserver l'ordre des ACE lorsqu'il peut affecter les droits. Les fichiers cibles publiés doivent respecter la politique appropriée à l'installation et les permissions minimales d'exécution. N'appliquer les règles du stockage privé qu'aux objets effectivement privés. |
| Marqueur de désinstallation HKLM, vue 32 bits | Contrôle distinct de l'ACL du registre par comparaison binaire et propriétaire exact. Ce contrôle ne produit pas le message NTFS observé. | Hors du changement NTFS proposé. Conserver les liaisons du marqueur, du moteur et de l'inventaire. |

La frontière d'intégrité est la capacité d'un principal non autorisé à écrire/ajouter des données ou des objets, modifier les attributs ou le descripteur, changer le propriétaire, supprimer/remplacer un objet ou supprimer un enfant depuis son parent. Interpréter les masques génériques selon le type d'objet et les droits héritables selon leur portée. Une ACE inherit-only ne donne aucun droit sur l'objet courant, mais peut créer un droit sur ses descendants. Un propriétaire non approuvé est une possibilité de modification du descripteur. Un SID individuel ne doit pas être réputé de confiance parce qu'il est celui de la session élevée ou d'une ouverture de l'Explorateur. Garder le propriétaire SYSTEM ou Administrateurs pour les objets privés, sans règle spéciale par nom de compte.

Une ACE supplémentaire de lecture ou de traversée peut être inoffensive pour l'intégrité, mais la lecture des sauvegardes contenant des clés, de l'identité et des autres données privées doit rester réservée aux principals autorisés. La lecture/exécution habituelle dans Program Files ou la lecture d'un journal sans données sensibles n'a pas le même impact. L'Explorateur peut ajouter un accès explicite. L'origine observée de l'ACE ne révèle pas son masque et ne décide pas à elle seule si elle est acceptable. Refuser aussi une DACL NULL ou des ACE accordées dont les droits ne peuvent pas être évalués. Les contrôles par handle, les empreintes, l'attribution et les refus de réanalyse, liens multiples et flux hors contrat restent applicables. [Microsoft, sécurité des fichiers](https://learn.microsoft.com/en-us/windows/win32/fileio/file-security-and-access-rights) · [Microsoft, droits fichiers et répertoires](https://learn.microsoft.com/en-us/windows/win32/wmisdk/file-and-directory-access-rights-constants)

Diagnostic proposé pour tous les refus NTFS du moteur, y compris erreurs Win32 de lecture, énumération, volume, reparse, identité, liens, flux, et restitution des ACL. Rapporter le chemin Unicode complet, l'opération et la propriété qui échoue. Pour une DACL, ajouter selon le cas le SID, le rang de l'ACE, les droits ou le bit de protection concernés. Pour une erreur Win32, conserver son code. Remonter le chemin aux contrôles sur handle et aux enveloppes qui réduisent les messages, puis enregistrer le même diagnostic dans le journal du moteur lorsque celui-ci est accessible. Ne pas remplacer stderr. Aucun changement de code avant validation.

### VM103 — Isoler le refus restant avec W109-140

L'exception exacte limite le défaut aux quatre prédicats de VerifySecurity : propriétaire absent/hors SYSTEM ou Administrateurs, DACL absente/NULL, nombre d'ACE différent de deux, ou DACL non protégée sur un dossier où SecureDirectory impose ce bit. Les trois corrections déjà faites ne prouvent pas que le parcours a franchi le constructeur : celui-ci parcourt tous les descendants de logs, backup et staging dès l'ouverture. Une seconde divergence peut ensuite apparaître dans les zones privées de publication ou dans Uninstall. Ne pas relancer l'Explorateur dans les zones protégées.

Relancer la collecte PowerShell W109-142 en lecture seule après W109-143D et isoler les lignes ExactMessagePredicate=True. Vérifier les trois dossiers corrigés et les enfants, puis logs (notamment le journal Inno), staging, state.json, transition.lock et le stockage Uninstall. La même collecte prévoit les zones .padit-tree, .padit-stage et .padit-dirs. Si les répertoires .padit-stage du routage sont conformes, inclure ceux des publications de confiance natives. Ils peuvent être absents de la carte Inno. Exécuter ce complément dans la console où Inspect-PaditAcl est défini :

```powershell
$plan.candidate_sha256.PSObject.Properties.Name | ForEach-Object {
    $parent = Split-Path -LiteralPath $_
    while ($parent -and $parent -in $plan.new_directories) { $parent = Split-Path -LiteralPath $parent }
    if ($parent) { Join-Path $parent ('.padit-stage-' + $id) }
} | Sort-Object -Unique | ForEach-Object {
    if (Test-Path -LiteralPath $_) { Inspect-PaditAcl $_ -Walk -Show }
} | Where-Object ExactMessagePredicate | Format-List
```

Pour chaque résultat, conserver chemin complet, SDDL et masque des ACE, date UTC de la collecte, et, pour une preuve ou un fichier publié, liaison au plan et SHA-256 attendu. Si aucun résultat n'apparaît, vérifier les avertissements d'accès/énumération et la couverture de la collecte avant de conclure. Sans ces relevés, le contrôle restant est identifié au niveau du prédicat, mais l'objet et la branche exacte restent indéterminés.

La reprise avec le moteur stagé reste envisageable si l'objet est attribué, si son intégrité et son descripteur attendu sont établis, et si le seul défaut peut être résolu sur cet objet. Un journal de diagnostic isolé peut être conservé hors du stockage vérifié, avec sa trace. Pour un objet nécessaire au plan ou au rollback, préserver le contenu, l'identité NTFS et les preuves, puis valider toute correction ciblée à partir du descripteur attendu. En cas d'accès de modification par un principal non autorisé, vérifier la provenance et l'intégrité avant d'envisager la reprise. Ensuite seulement, relancer --resume-local-transition avec le W109-140 stagé et capturer stderr. Aucune ACL modifiée dans ce diagnostic. Aucun changement fonctionnel, remplacement de moteur, nouvelle infrastructure, reconstruction, commit ou push.


## W109-144 — Simplification des contrôles NTFS et journalisation

Implémentation de la proposition W109-143D/E dans le moteur. La piste du banc autonome sur VM103 est abandonnée.

- Un contrôle commun évalue les droits accordés par les DACL des stockages privés et des ancêtres Windows. Les ACL existantes n'ont plus à reproduire exactement deux ACE, deux masques Full Control ou des indicateurs d'héritage identiques. Les ACE redondantes, les droits fragmentés, les refus ordinaires et les entrées héritées sont acceptés si les droits accordés respectent le périmètre. La création continue d'utiliser les descripteurs privés existants.
- Pour les stockages privés, conserver les propriétaires SYSTEM/Administrateurs, rejeter une DACL absente ou NULL et refuser aux autres SID la modification, la suppression d'enfants, la lecture de contenu et l'exécution de fichiers privés. L’héritage des descendants est accepté sous la frontière privée. Les frontières directement exposées à une autre politique d’héritage restent protégées. Les ancêtres Windows gardent la liste de confiance actuelle et la protection contre la substitution du chemin. Une ACE autorisante non interprétable conduit à un refus explicite. Une ACE individuelle posée par l’Explorateur passe uniquement si ses droits restent autorisés.
- Les ACL des fichiers historiques et cibles restent distinctes de la règle appliquée aux preuves et aux zones privées. Lors du rollback, la comparaison du SDDL ignore l’indicateur DACL AI uniquement. Elle compare toujours propriétaire, groupe, protection, ACE et leur ordre. Les empreintes, contrôles d’identité NTFS, points de réanalyse, liens multiples et flux restent vérifiés. Le contrôle distinct de la clé HKLM de désinstallation reste inchangé.
- Les diagnostics des contrôles NTFS renseignent le chemin et l’opération, avec le motif, le SID et le masque d’ACE ou le code Win32 selon le cas. Les refus remontés au point d’entrée, y compris les délais de verrou, tentent systématiquement une écriture ERROR engine dans transition.log. stderr et les codes de sortie sont préservés. Si le stockage ou le fichier journal est inaccessible ou refusé, l’écriture reste impossible en sécurité et stderr porte le diagnostic. Un journal Inno historique non conforme ne bloque plus l’ouverture par un parcours global de logs. transition.log lui-même est toujours contrôlé à l’ouverture.
- Compilation Win32 i386 en copie temporaire PASS. Qualification ciblée PASS sur 12 descripteurs (variations autorisées, refus écriture/lecture/exécution, héritage dangereux, suppression enfant, changement de DACL, propriétaire, DACL absente, frontière et chemin Unicode) et trois comparaisons de SDDL (AI toléré, protection et ordre d’ACE conservés). L’essai d’écriture du journal en dossier temporaire a rencontré Win32 1307 à la création du fichier sous le propriétaire prévu, avec le jeton local non élevé. Qualification du journal en Maintenance élevée ou SYSTEM et vérification conjointe des droits hérités sur NTFS réel restent à faire. Aucune validation acquise rejouée.

Aucun changement de l’agent 7778, de son inventaire ou des composants de génération. Aucun déploiement, nouvelle infrastructure, intervention sur VM103, commit ni push. La transition en cours reste liée au W109-140 stagé et son objet NTFS fautif n’a pas été identifié par cette implémentation.


### Livraison W109-144 et exports de revue W109-145

- Moteur Win32 i386 non signé livré dans PADIT-transfer\W109-144-wapttransition-unsigned.exe. SHA-256 8B888FB94D94284DF31D92DE7523B32774E583B521858CE6AD574CF30B69573D. PE32, Authenticode NotSigned, 1 876 653 octets. L'écriture des exceptions sous SYSTEM sera qualifiée au prochain essai réel sur VM103.
- W109-145.diff compare le moteur au cliché source de compilation W109-140 antérieur au chantier NTFS. 5 fichiers, 359 lignes ajoutées et 329 supprimées.
- W109-145-cumulative.diff couvre le code et les tests depuis e3086f648408b1f7e68a98a96d1ce5b478545ba8. 16 fichiers, 908 lignes ajoutées et 400 supprimées. Les notes de suivi, artefacts compilés et changements locaux du sous-module SOGrid sont exclus. Aucun fichier source non suivi détecté.
- Les deux exports ont passé git apply --check --reverse sur l'arbre de travail. Aucun test rejoué, aucun contrôle fonctionnel ni banc ajouté, aucun moteur W109-145 livré lors de cet export, aucun commit ni push.

## W109-146E — NSSM, remplacement Inno et reprise de VERIFYING

VM103, essai réel du 03/12/2026. **PASS Inno et PASS journalisation des exceptions du moteur** : transition.log contient à 13:41:33.140 UTC ERROR engine: Installed historical replacement differs from inventory: C:\Program Files (x86)\wapt\waptservice\win32\nssm.exe. Aucun refus NTFS communiqué avant ce contrôle. La vérification locale s'est arrêtée au contrôle d'un remplacement lors de la collecte de l'inventaire de désinstallation. Ce point se situe avant le jalon durable de vérification locale et avant l'inscription serveur. Confirmer l'état persistant avant une reprise.

### Attribution et comparaison binaire

Sources lues uniquement : installation locale de référence WAPT Community 1.8.2.7393 (version-full), BuildKit C:\padit-01-kit\runtime\nssm, arbre C:\padit-04-product-7778 et inventaire dans le paquet PADIT-transfer. Le SHA-256 du waptagent.exe lu dans le paquet est 0D41067A1B29826DA75E0D572540C5FD59E54953903844E16E999B9301C52DB6, identique à la référence agent_sha256 de l'inventaire.

| NSSM | WAPT Community 1.8.2.7393 de référence | BuildKit, produit 7778 et inventaire approuvé |
|---|---|---|
| Win32 | 332 864 octets, SHA-256 881600343321B9762B86BB84BF8A6B83228A71C5143FADAC95E0079954F53E0A. Correspond exactement au SHA-256 VM103. | 325 120 octets, SHA-256 BCE355F89B95D9F7C7441563D03A6CE6CD429DB865920F66561C0D90D1E0E285. |
| Win64 | 376 384 octets, SHA-256 CA4A43E8B45897E230F5703F6245DDF0BBFAF21F8A13959F314D152B810CA091. Le SHA-256 VM103 reste à relever. | 368 640 octets, SHA-256 2900F26D2ED74F4D5DB77CBCCBD4F2185FCCE2625A1BE724120984AC2418989B. |

Les deux binaires historiques de référence portent une signature Authenticode valide Tranquil IT Systems (empreinte SHA-1 C23A306725A49848C670A3BDAEA60168135C1049), contresignée par Symantec. Dates de contresignature UTC dans le CMS : 28/09/2018 11:38:28 pour win32, 11:38:29 pour win64. Dernière écriture de cette installation locale : 28/09/2018 13:38:28 UTC pour les deux. La dernière écriture et l'horodatage de signature sont des métadonnées distinctes. Les copies BuildKit, reprises à l'identique par le produit 7778, sont individuellement non signées. Leur dernière écriture remonte au 16/05/2017.

Tous affichent 2.24-103-gdee49fc, version PE fixe 2.24.103.102. Les timestamps COFF concordent dans chaque architecture (16/05/2017 07:46:28 UTC win32 et 07:46:07 UTC win64). L'unique section exécutable .text est identique sur chaque paire : win32 130 048 octets, SHA-256 86534FC052B131F31D80AEC167710AD749125CEC8E62D9F4A0DFF2BE32B88959 ; win64 148 480 octets, SHA-256 F808F96191B39E9244D989AC26BDA562116DBDA14F329F1CE4DBAD3976F1B31C. Dans chaque paire, le SHA-256 de tout le préfixe PE est identique après mise à zéro du checksum et de l'entrée du répertoire des certificats, et exclusion de la table Authenticode terminale de 7 744 octets (offset égal à la taille du fichier non signé). La différence mesurée porte donc intégralement sur la signature et ses champs PE, sans divergence de compilation, de ressources ou de code. Aucune régression de code NSSM mise en évidence. La perte de la signature individuelle reste une différence de confiance à prendre en compte si la politique d'exécution du poste exige un éditeur signé, même si les octets livrés sont authentifiés par l'agent et son inventaire.

tools/03-build-windows-product.ps1 vérifie les deux SHA-256 du BuildKit puis copie explicitement les binaires runtime\nssm\win32 et win64 dans waptservice\win32 et win64. Le constructeur ne recompile pas NSSM. Les empreintes de ces sources sont déjà documentées dans WAPT_HISTORY.md, section 45.9. La provenance amont de l'import initial dans le BuildKit n'est pas attestée par les fichiers examinés.

### Effet Inno et solution générique

Les deux entrées [Files] waptservice\win32\* et win64\* utilisent createallsubdirs recursesubdirs, sans ignoreversion ni replacesameversion. Inno conserve par défaut la version PE égale ou supérieure. Son journal sur VM103 observe 2.24.103.102 des deux côtés et Same version. Skipping pour les deux architectures. Le moteur, lui, valide les octets complets avec le SHA-256 attendu dans replacement_sha256 du plan. Ce sont deux critères distincts. [Documentation Inno, [Files]](https://jrsoftware.org/inno-setup/documentation/topic_filessection.htm)

Comparaison statique de la référence historique locale et de l'arbre 7778 avec l'inventaire : 867 recouvrements de fichiers sans ignoreversion hors arbre site-packages privé, dont 7 avec version historique. Les deux NSSM sont les seuls écarts détectés dans ce périmètre, sur cette référence. Vérifier exhaustivement les entrées de replacement_sha256 du plan réel et tous les sauts du journal Inno sur VM103, afin de traiter ensemble tout autre écart. La référence locale ne couvre pas des fichiers plus récents ou personnalisés propres à VM103.

Pour une prochaine recette, rendre déterministes tous les remplacements privés de transition couverts par la sauvegarde et l'inventaire. Appliquer ignoreversion côté transition à cette classe d'entrées, conserver le comportement classique et régénérer l'inventaire avec la recette. Garder la vérification stricte SHA-256. replacesameversion suffirait pour les NSSM observés mais laisserait subsister les cas où le fichier historique a une version supérieure. La proposition ne demande aucune reconstruction pour traiter VM103.

### VM103 — Possibilité de reprise avec l'agent 7778 et le moteur stagé

La publication manuelle contrôlée est techniquement possible si les preuves la permettent. Ces deux NSSM sont des remplacements historiques, contrôlés à leur destination par le moteur (objet ordinaire, lien unique, pas de flux alternatif, SHA-256 approuvé). Ils ne demandent pas un reçu d'ajout ou de publication native. ReconcileInnoFiles rejoue ce contrôle à la reprise. La sauvegarde historique reste la référence du rollback.

Avant modification, en Maintenance élevée, vérifier VERIFYING settled, relay désactivé et inactif, WAPTService arrêté et absence de processus concernés, installer.pending absent et aucune inscription engagée. Vérifier le manifeste, l'agent signé et l'inventaire de cette transition, puis comparer tous les chemins du plan, en lecture seule :

```powershell
$root = Join-Path $env:ProgramData 'PADIT\Transition'
$plan = Get-Content -LiteralPath (Join-Path $root 'staging\restore-plan.json') -Raw | ConvertFrom-Json
$plan.replacement_sha256.PSObject.Properties | ForEach-Object {
    $path = $_.Name
    $expected = @($_.Value)
    $actual = if (Test-Path -LiteralPath $path -PathType Leaf -ErrorAction Stop) {
        (Get-FileHash -LiteralPath $path -Algorithm SHA256 -ErrorAction Stop).Hash
    }
    if ($actual -notin $expected) {
        [pscustomobject]@{Path=$path; Actual=$actual; Expected=$expected -join ', '}
    }
}
```

Relever pour chaque NSSM le hash source des octets cibles, le hash historique du chemin vivant et la correspondance avec son entrée vérifiée de sauvegarde. La provenance des octets peut être l'arbre de construction 7778 existant, après comparaison au SHA-256 approuvé à la destination exacte. Après décision Maintenance et contrôle d'une éventuelle restriction de signature individuelle, remplacer uniquement les fichiers attribués, depuis des temporaires vérifiés sur le volume cible en conservant la protection de chaque destination. Vérifier après remplacement les deux hashes, permissions et types d'objet attendus. Conserver la sauvegarde, le manifeste, le plan, les preuves et la configuration SCM. Reprendre par --resume-local-transition avec le GUID réel et le même moteur stagé. La reprise ne relance pas Inno. Arrêter la procédure si le scan révèle un écart supplémentaire non attribué ou si les binaires cibles ne peuvent pas être authentifiés.

Aucun fichier remplacé sur VM103. Aucune modification de code, reconstruction, nouvelle infrastructure, commit ni push. La qualification du rollback reste obligatoire avant RC1.


## W109-147C — Vérification exhaustive des remplacements sur VM103

Collecte Maintenance en lecture seule sur le plan réel : **4 579 destinations contrôlées, 4 577 conformes, deux écarts seulement**.

| Destination | SHA-256 observé | SHA-256 attendu |
|---|---|---|
| waptservice\win32\nssm.exe | 881600343321B9762B86BB84BF8A6B83228A71C5143FADAC95E0079954F53E0A | BCE355F89B95D9F7C7441563D03A6CE6CD429DB865920F66561C0D90D1E0E285 |
| waptservice\win64\nssm.exe | CA4A43E8B45897E230F5703F6245DDF0BBFAF21F8A13959F314D152B810CA091 | 2900F26D2ED74F4D5DB77CBCCBD4F2185FCCE2625A1BE724120984AC2418989B |

Le Win64 VM103 correspond désormais lui aussi au binaire historique local signé analysé dans W109-146E. Les octets cibles sont disponibles dans C:\padit-04-product-7778\waptservice\win32 et win64 sur VM109. Transfert prévu via PADIT-transfer\W109-147C-NSSM-7778 en conservant les sous-répertoires d'architecture. Avant tout remplacement, contrôler les deux sources, les deux originaux du manifeste de sauvegarde vérifié, les deux destinations, l'état VERIFYING et l'arrêt du service et du relais. Conserver plan, staging, moteur et preuves. Après remplacement et contrôle des empreintes, reprise explicite de VERIFYING avec le moteur stagé. Aucun remplacement exécuté pendant ce diagnostic. Aucune reconstruction, modification de code, qualification rejouée, commit ni push.


## W109-147D/E/F/G/H — Publication locale et inscription provisoire vérifiées, confirmation interrompue

Transition {80731F64-946C-405C-9106-C5A1D7FF4EE5}, VM103, 03/12/2026. **PASS remplacement des deux NSSM**, seuls écarts parmi 4 579 destinations. **PASS reprise avec le moteur stagé, publications et enregistrement produit** (jalon durable à 14:10:01.685 UTC). **PASS inscription provisoire** (accusé consommé à 14:10:09.607 UTC, poste visible en console). **PASS journal d'exception** à 14:10:28.797 UTC. Nginx waptworm confirme POST /transition/enroll 200 à 15:10:09 +0100, puis POST /transition/status 200 à 15:10:28 +0100. Aucun POST /update_host observé sur la période. La fiche sans inventaire est cohérente avec l'inscription provisoire. Aucun diagnostic exploitable dans waptserver ou journald. Confirmation et activation restent à qualifier.

### Lancement et portée du message

Le moteur ouvre le Python installé et vérifie clé et certificat historiques par rapport à la sauvegarde. Il réserve remote_confirmation.receipt et .receipt.intent puis persiste pending avant de lancer waptpython.exe -B -E <payload>\padit_transition_confirmation.py --confirm <state.json> <remote_confirmation.receipt> <payload> <AppDirectory NSSM ou install_dir>. Une reprise pending sans reçu complet sélectionne --recover-confirm. Le répertoire courant de l'enfant est celui de waptpython.exe, distinct du dernier argument. Le processus reçoit l'environnement de l'appelant, s'exécute sans fenêtre dans un job, avec délai de 60 s. Python ignore PYTHON* et n'écrit pas de bytecode. Le collecteur ajoute l'installation à sys.path, charge setup.py stagé, signe avec l'identité historique et utilise la CA du payload. requests utilise trust_env=False.

Transition result remains uncertain; submission will not be repeated signifie que le processus enfant est sorti avec un code non nul différent de 3. Le collecteur transforme les exceptions ordinaires en code 1 sans traceback et l'expiration attestée en 3. Le délai du job a son propre diagnostic. Le code exact de l'enfant et l'exception Python d'origine ne sont pas dans les traces fournies.

Dans --confirm, Wapt.inventory() précède le POST de statut. HTTP 200 ne garantit pas success=true. Le collecteur vérifie le corps JSON, la liaison UUID/GUID/challenge, server_now, l'état provisional et l'égalité d'expires_at avec l'état local. Puis il constate la version dans l'inventaire, sérialise, écrit et synchronise l'intention, recharge l'identité, signe et envoie /update_host. Une exception à ces étapes peut expliquer la trace. Wapt utilise normalement waptutils.jsondump, plus tolérant que json.dumps du collecteur sur certains objets Python. Une difficulté de sérialisation est une hypothèse tant qu'aucun traceback ne la confirme.

### Collecte Maintenance et isolement de l'exception

```powershell
$expectedId = '{80731F64-946C-405C-9106-C5A1D7FF4EE5}'
$root = Join-Path $env:ProgramData 'PADIT\Transition'
$stage = Join-Path $root 'staging'
$payload = Join-Path $stage 'payload'
$statePath = Join-Path $root 'state.json'
$receipt = Join-Path $stage 'remote_confirmation.receipt'
$state = Get-Content -LiteralPath $statePath -Raw -ErrorAction Stop | ConvertFrom-Json
if ($state.transition_id -cne $expectedId) { throw 'Transition inattendue' }
$state | Select-Object transition_id,state,local_install_verified,enrollment,remote_confirmation
'enrollment.receipt','remote_confirmation.receipt','remote_confirmation.receipt.intent' | ForEach-Object {
    $file = Get-Item -LiteralPath (Join-Path $stage $_) -ErrorAction SilentlyContinue
    [pscustomobject]@{Name=$_; Present=($null -ne $file); Bytes=$file.Length; LastWriteUtc=$file.LastWriteTimeUtc}
}
```

Une intention JSON complète implique que sa préparation a été atteinte, sans prouver l'envoi. Une réservation vide et des journaux de passerelle concordants bornent le défaut avant la persistance de l'intention. Comparer côté serveur l'état et expires_at associés au même UUID et GUID, sans changer l'inscription.

Si la confirmation est pending, le diagnostic suivant utilise le même collecteur en mémoire, vérifie son SHA-256 et imprime le traceback. Il autorise uniquement la requête signée de statut et interrompt le parcours au premier appel d'écriture. L'inventaire local peut ouvrir la base comme le collecteur nominal. Le bloc ne modifie ni état ni reçus et ne soumet aucun inventaire. Exécuter service arrêté, sans reprise concurrente, après la collecte précédente.

```powershell
if ($state.state -ne 'VERIFYING' -or $state.enrollment.status -ne 'provisional' -or
    $state.remote_confirmation.status -ne 'pending' -or
    (Get-Service -Name WAPTService).Status -ne 'Stopped') { throw 'État incompatible avec le diagnostic' }
$collector = Join-Path $payload 'padit_transition_confirmation.py'
$manifestPath = Join-Path $payload 'transition.json'
if ((Get-FileHash -LiteralPath $manifestPath).Hash -ne $state.payload_sha256) { throw 'Manifeste divergent' }
$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
if ((Get-FileHash -LiteralPath $collector).Hash -ne
    $manifest.components_sha256.'padit_transition_confirmation.py') { throw 'Collecteur divergent' }
$installDir = $state.source.install_dir
$runtime = Join-Path $installDir 'waptpython.exe'
$workingDir = (Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services\WAPTService\Parameters').AppDirectory
if (-not $workingDir) { $workingDir = $installDir }
$workingDir = [Environment]::ExpandEnvironmentVariables($workingDir)
$probe = @'
import imp
import sys
import traceback

collector, state, receipt, payload, working = sys.argv[1:]
module = imp.load_source('padit_confirmation_diagnostic', collector)
signed_post = module._signed_post

def status_only(target, ca, cert, key, endpoint, data, timeout):
    if endpoint != '/transition/status':
        raise RuntimeError('Diagnostic: non-status request blocked')
    response = signed_post(target, ca, cert, key, endpoint, data, timeout)
    result = response.get('result') if isinstance(response, dict) else None
    if isinstance(result, dict):
        print 'status: state=%r expires_at=%r server_now=%r' % (
            result.get('state'), result.get('expires_at'), result.get('server_now'))
    elif isinstance(response, dict):
        print 'status: success=%r error_code=%r' % (response.get('success'), response.get('error_code'))
    return response

class BeforeWrite(Exception):
    pass

def stop_before_write(path, value):
    if path != receipt + '.intent':
        raise RuntimeError('Unexpected write target')
    print 'Intent prepared; no file written and no inventory sent.'
    raise BeforeWrite()

module._signed_post = status_only
module._write_receipt = stop_before_write
try:
    module._run_local_enrollment(state, receipt, payload, working, confirm=True, durable=True)
except BeforeWrite:
    sys.exit(0)
except Exception:
    traceback.print_exc()
    sys.exit(1)
'@
Push-Location -LiteralPath $installDir
try {
    $probe | & $runtime -B -E - $collector $statePath $receipt $payload $workingDir
    "DiagnosticExitCode=$LASTEXITCODE"
}
finally { Pop-Location }
```

### Voie de reprise avec les composants existants

- Reçu complet et intention présente : --resume-local-transition avec le GUID réel peut valider le reçu et activer le service. Si le reçu manque mais que le serveur a confirmé la même intention, --recover-confirm peut le récupérer via le statut signé. La corrélation des deux empreintes et du nonce reste requise.
- Serveur encore provisional avec intention vide : la reprise native sélectionne --recover-confirm et ne soumet pas un premier inventaire. Établir la cause avec le traceback. Après résolution, si l'intention réservée est restée vide et si les journaux côté serveur établissent l'absence de premier envoi, une procédure Maintenance distincte et explicitement validée peut exécuter une seule première confirmation via le collecteur stagé authentifié et son protocole existant. Conserver pending, écrire l'intention avant le POST réel, obtenir un reçu authentifié et laisser le moteur le valider à la reprise. Cette voie opératoire n'est pas une reprise automatique du moteur. Elle reste conditionnée au résultat du diagnostic et à la preuve d'absence de premier envoi.
- Si l'intention est non vide, le statut inconnu ou l'inscription expirée, aucune soumission directe. Ne pas supprimer pending ni fabriquer d'intention ou de reçu. La durée nominale de l'inscription provisoire est 24 heures. Si une correction de sérialisation s'avère nécessaire, déterminer la procédure à partir du traceback et de la sérialisation produit. Ne pas éditer le collecteur authentifié dans le staging.

Diagnostic fondé sur les sources et les résultats fournis. Cause interne exacte non observée à ce stade. Aucune intervention sur VM103 ou waptworm, aucune reconstruction, nouvelle infrastructure, commit ni push.

## Directive fonctionnelle — Paquet historique OK, bascule au prochain redémarrage

Analyse avant modification du code. Le paquet actuel est généré avec deployable=false et son install() refuse le déploiement. La préparation Maintenance utilisée sur VM103 ne démontre ni un OK depuis l'ancienne console, ni sa transmission à l'ancien serveur. Le planificateur sait déjà lancer un relais SYSTEM au démarrage sans permettre le lancement à la demande. La programmation actuelle choisit toutefois ce mode en fonction de waptexit.exe. Sinon, le chemin initial peut démarrer le relais immédiatement. La directive demande de réutiliser le mode démarrage existant systématiquement pour un déploiement console, avec une préparation réussie comme seule portée du OK.

### Contrat cible

1. Depuis l'ancienne console, le paquet authentifie les composants, prépare et vérifie le staging et arme le relais boot existant. Il ne modifie ni l'agent ni son endpoint et n'arrête pas WAPTService. Les vérifications nécessitant un système arrêté ou un état frais, dont la sauvegarde et le contrôle de la file, sont faites au démarrage. Il ne lance pas le relais à la demande et ne demande aucun redémarrage.
2. Le hook revient normalement uniquement après vérification de la préparation et de l'armement. WAPT enregistre ensuite le résultat de la tâche et le statut du paquet. Pour WAPT Community 1.8.2.7393, le parcours Socket.IO utilise notify_server, faux par défaut si absent de l'action. Le gestionnaire tente la remontée native en fin de tâche si cette option est active, avant d'effacer la tâche active. Qualifier l'action réelle de l'ancienne console avec cette option et la persistance du statut de la version exacte du paquet dans le serveur historique. L'ancien agent continue à fonctionner jusqu'au reboot choisi par l'utilisateur, ce qui laisse les mécanismes natifs de statut fonctionner. L'état idle ne prouve pas l'acceptation distante. La réussite en conditions normales de communication est exigée, sans promettre un accusé en cas de réseau indisponible.
3. Au prochain démarrage, valider la tentative et le staging existants. Vérifier également l'OK local du paquet exact avec le mécanisme de lecture de la base historique, pour le cas où Windows aurait redémarré entre armement et finalisation WAPT. Sans préparation durable et OK local, ne pas basculer. Prévoir le traitement de l'intervalle où le SCM fait démarrer le service historique, en réutilisant l'attente bornée et les contrôles d'inactivité. Sauvegarder et vérifier l'état historique, arrêter proprement le service, exécuter Inno, puis vérifier les fichiers, la configuration, les certificats et l'identité locale. Aucun redémarrage forcé.
4. Après vérification locale, démarrer l'agent cible et utiliser la voie native WAPT pour inscrire le poste si nécessaire et envoyer un inventaire forcé avec les mécanismes existants. Ne pas présumer que le seul démarrage déclenche immédiatement une inscription réussie. Qualifier l'UUID et le certificat préservés, le délai de remontée, les autorisations déjà en place, le cas d'une fiche cible existante et le changement de serveur vis-à-vis des hashes d'inventaire mémorisés. Le chemin natif register_computer efface le paramètre UUID mis en cache et peut créer ou actualiser un certificat. Vérifier les modes UUID matériel et forcé avant de l'utiliser comme reprise native. Ne pas élargir la politique d'inscription pour faire passer l'essai.
5. Constater dans la nouvelle console le même poste, à la version PADIT attendue et avec un inventaire récent postérieur à la bascule. Ces critères utilisent les données natives. Une fiche vide, une version sans fraîcheur d'inventaire ou une ancienne fiche ne prouve pas la migration. Pour une qualification de cohorte, comparer aux postes ayant reçu le paquet côté historique. Si l'exigence désigne un champ ou badge explicite Migré dans l'interface, le parcours natif ne fournit pas nécessairement ce marquage ni un lien au GUID de transition. Décider séparément si l'identification par version cible et inventaire frais est suffisante.

### Rôle et simplification des mécanismes spécifiques

- L'inscription provisoire prouve la possession de la clé historique auprès du serveur cible et protège temporairement la fiche jusqu'à la confirmation. Elle permet aussi de réconcilier une inscription incertaine. Elle ne contribue ni à l'OK historique ni au déclenchement au reboot. La supprimer du parcours nominal si l'inscription native sous les règles existantes assure l'identité attendue, y compris face à une fiche déjà présente. Maintenir comme cas distinct les conflits UUID/certificat et les postes déjà engagés dans le parcours provisoire. Ne pas traiter une inscription provisoire existante comme une inscription native à partir de zéro.
- Le collecteur de transition force un inventaire frais, lui associe nonce et digests et vérifie un accusé lié à cette tentative. Il remplit un rôle plus strict qu'une remontée WAPT normale, mais il n'est pas nécessaire pour afficher l'inventaire et la version cible. Le remplacer, pour les nouvelles transitions, par l'envoi forcé natif et la vérification d'une remontée récente acceptée par le serveur. Le parcours simplifié renonce à la preuve spécifique par GUID et nonce. Un HTTP 200 ou un exit 0 d'une commande native n'est pas suffisant si la réponse métier est négative ou si la fiche n'est pas à jour.
- Le service doit rester arrêté pendant la sauvegarde quiescente, le remplacement et la vérification locale. L'attente à l'arrêt jusqu'à l'accusé distant appartient au contrat actuel de confirmation spécifique. Dans le parcours natif, démarrer le service après validation locale et laisser l'inscription et l'inventaire suivre. Distinguer service cible opérationnel et migration attestée dans la console. Laisser le serveur cible indisponible se traduire par un état de migration non attesté et une nouvelle tentative native ou une décision de restauration, sans recréer un protocole de confirmation.

### Restauration et qualification

Conserver la sauvegarde vérifiée et le rollback local existants. Un échec de l'installation ou de la vérification locale entraîne la restauration avant activation. Si le service cible a démarré mais reste inutilisable, permettre une restauration explicite après son arrêt, en tenant compte des effets éventuellement déjà enregistrés sur le serveur cible. Après publication distante, restaurer l'ancien agent ne supprime pas la fiche cible et ne révoque pas son inventaire. Traiter ces effets via les opérations d'administration existantes, sans suppression automatique. Le W109 actuel a des gardes distinctes pour les états pending et pour la confirmation vérifiée. Le nouveau parcours devra distinguer ses propres frontières de retour arrière et conserver le comportement des transitions déjà engagées.

Qualifier sans infrastructure nouvelle : vrai déploiement depuis la console historique avec lecture du statut paquet sur l'ancien serveur avant arrêt ; absence de bascule avant reboot ; reboot utilisateur et restauration sur échec du cutover ; envoi natif forcé, identité et inventaire frais sur PADIT ; réseau historique indisponible et réseau cible indisponible ; redémarrage pendant la finalisation WAPT et cible déjà connue avec la même identité ou en conflit. Fin d'installation OK signifie prêt à migrer au prochain démarrage. La migration effective se constate côté cible après réception de l'inventaire et mise en service.

Analyse uniquement. Aucun changement de code, de configuration ou de protocole et aucun essai exécuté. La transition en cours sur VM103 garde son moteur, ses preuves et son parcours de confirmation d'origine.


## VM103 — Cause confirmée de l'échec de confirmation d'inventaire

Transition {80731F64-946C-405C-9106-C5A1D7FF4EE5}. Diagnostic Maintenance : statut serveur provisional accepté, local_install_verified renseigné, remote_confirmation.receipt et remote_confirmation.receipt.intent à 0 octet. Traceback dans _run_local_enrollment, puis prepare_inventory et _canonical, avec TypeError: Version('10.0.19045') is not JSON serializable. DiagnosticExitCode=1. La préparation des empreintes de l'inventaire échoue avant l'écriture de l'intention et avant /update_host. Cela correspond aux traces de la tentative initiale et aux réservations vides.

Dans WAPT Community 1.8.2.7393 et PADIT 7778, update_server_status sérialise l'inventaire avec waptutils.jsondump. Ce dernier appelle json.dumps avec default_json, qui utilise as_dict, as_json ou isoformat selon le type et convertit sinon via ensure_unicode. Pour l'objet waptutils.Version, sa représentation habituelle donne la chaîne JSON "10.0.19045". Les champs host_info.windows_version et host_info.os_version sont construits avec windows_version(), qui retourne un objet Version. Le collecteur de transition applique directement json.dumps sans le callback WAPT. Le premier échec est observé lors de la canonisation utilisée pour les SHA-256 de host_info et wapt_status. La reconstruction ou l'introduction d'un second sérialiseur ne sont pas nécessaires pour résoudre l'incompatibilité de type si le collecteur est conservé.

Le moteur déjà stagé ne peut pas finaliser seul cet état avec les composants inchangés. Sans reçu complet, --resume-local-transition choisit --recover-confirm. Celui-ci demande le statut puis exige une intention JSON et une confirmation existante qui lui corresponde. Une intention vide n'autorise pas de premier envoi. Un lancement inchangé en --confirm rencontre la même exception. Un inventaire natif ordinaire ne crée ni l'intention ni le reçu liés au nonce qu'exige l'activation du moteur actuel, même s'il est visible dans PADIT.

Une finalisation ponctuelle sans reconstruire ni modifier les fichiers du payload est techniquement envisageable après arbitrage et autorisation explicite. Elle consisterait à utiliser le sérialiseur WAPT déjà installé pour normaliser l'inventaire en mémoire avant la canonisation du collecteur existant, puis à conserver son protocole d'intention durable, de soumission signée et de vérification du reçu. Le moteur stagé validerait ensuite ce reçu avec --resume-local-transition. Cette opération est une adaptation fonctionnelle ponctuelle, même sans modification des fichiers. Elle n'a pas été développée, autorisée ni exécutée. Elle exigerait de confirmer de nouveau l'état provisoire non expiré, les réservations vides, l'absence de premier envoi et l'intégrité de l'état et du payload. Ne pas effacer pending ni fabriquer de reçu.

La nouvelle directive privilégie le OK du paquet dans l'ancienne console, puis la bascule au prochain démarrage et les remontées natives côté PADIT. Le présent constat renforce l'intérêt d'arbitrer le maintien du collecteur avant de le corriger. Il ne valide pas le déploiement historique et ne change pas les conditions de la transition déjà engagée sur VM103. Aucun code, payload ou état modifié, aucune reconstruction.


## Plan à valider — Transition au redémarrage, remontées natives et visibilité Migrés

Architecture simplifiée acceptée sur le principe. Plan ci-dessous soumis à validation avant modification du code. Pour les nouveaux déploiements, un seul parcours nominal. Le statut OK côté historique signifie préparation réussie pour le prochain démarrage. Le statut Migré côté PADIT signifie réception d'un inventaire après validation locale et activation du nouvel agent.

### 1. Paquet, générateur et démarrage

- Ouvrir install() dans templates/padit_transition_setup.py uniquement pour le paquet signé admissible. Réutiliser l'authentification, les contrôles du payload, le snapshot historique et le staging protégé. Lier à la préparation l'identité exacte du paquet (au minimum nom et version, et ligne d'installation si disponible). Réutiliser le contexte de la tâche WAPT et les lectures SQLite en lecture seule. La préparation suivie aujourd'hui vérifie une ligne active. La vérification du OK final est une étape distincte à ajouter.
- Programmer systématiquement le relais boot SYSTEM existant pour ce chemin. Retourner normalement au gestionnaire WAPT seulement après vérification de l'armement. Supprimer le lancement immédiat pour le déploiement console et la dépendance à waptexit.exe pour choisir son mode. Aucun arrêt de service, changement d'endpoint ou reboot demandé par le hook.
- Au démarrage, avant de prendre le contrôle du service, vérifier la préparation persistante, le relais et le statut OK local du paquet exact. Si le reboot a interrompu le hook, si le paquet a été annulé ou si la ligne ne correspond plus, conserver l'ancien agent et la possibilité de reprendre la préparation. Traiter le démarrage transitoire du SCM avec une attente bornée et les mécanismes de file existants.
- Ajuster dans waptdevutils.py le contrat des composants et l'indicateur deployable avec validation cohérente au client. Retirer le collecteur du paquet nouveau et des listes obligatoires du constructeur. Conserver la signature du paquet, le manifeste des composants, l'inventaire SHA-256 de l'agent et son rattachement à l'installateur. Garder la publication fermée tant que le déploiement et le rollback ne sont pas qualifiés.
- L'action de déploiement depuis la console historique doit utiliser la notification native de fin de tâche (notify_server). Le relais vérifie le OK local. Aucun accusé de réception de transition n'est ajouté entre les deux serveurs. La qualification vérifie dans l'ancienne console le OK de la version exacte du paquet avant arrêt en conditions normales de communication.

### 2. Moteur Windows et agent

- Réutiliser la prise de contrôle, le verrouillage, la sauvegarde vérifiée, le plan de restauration, Inno, la journalisation, les contrôles d'inventaire et l'enregistrement de désinstallation. Conserver la vérification des remplacements et le rollback local. Le nouvel orchestrateur découple validation locale et remontée serveur, puis démarre WAPTService normalement après la validation locale.
- Conserver UUID, clé et certificat historiques, base et données locales. L'inscription native standard doit fonctionner sous la politique déjà en place, avec une fiche absente ou avec la même identité déjà connue. Le code register_computer efface le paramètre UUID mis en cache et peut actualiser le certificat. Qualifier les modes UUID matériel, configuré et mémorisé et le comportement de la CA avant de retenir cette voie. Si l'appel natif ne conserve pas ces invariants, limiter le changement à une adaptation du chemin natif de l'agent pour conserver l'identité. Un conflit de certificat relève des opérations d'administration existantes, sans élargir la politique d'inscription.
- Forcer une remontée native d'inventaire vers la cible en réutilisant le code WAPT, sans réutiliser les hashes historiques comme preuve de réception. La remontée standard forcée et l'inscription initiale ne demandent pas nécessairement les mêmes sections (DMI/WMI notamment). Qualifier la présence réelle des sections requises et réutiliser le paramétrage existant des collectes complètes. Ne pas dupliquer la collecte, la sérialisation ou la signature.
- Ajouter la seule donnée nécessaire à la distinction fonctionnelle absente d'un inventaire ordinaire : une trace de provenance minimale, par exemple un identifiant de transition dans wapt_status. La produire par l'agent à partir d'une transition validée localement et associée à la cible active. Une installation directe ne la produit pas. Le moteur peut utiliser l'état local existant comme source ou un paramètre local restaurable. Aucun échange supplémentaire. Un changement de version n'est pas une preuve de provenance, notamment pour PADIT vers PADIT à version égale. Cet ajout minimal touche l'agent et exige ultérieurement un produit/inventaire cohérent. Il ne justifie aucune reconstruction maintenant.

### 3. Serveur et console

- Réutiliser add_host et update_host ainsi que les règles natives de certificat et de signature. Promouvoir la provenance dans le champ serveur Hosts.padit_transition déjà présent uniquement après acceptation de l'inventaire natif signé et de la persistance des sections requises. Séparer le fait que la fiche est visible du fait que l'inventaire est pris en charge. La trace d'inventaire ne doit jamais pouvoir affecter directement le champ serveur, que le code exclut actuellement de l'affectation générique. Rendre la mise à jour idempotente et préserver le premier horodatage d'une migration connue. Les inventaires ultérieurs ordinaires et Connected ne doivent pas effacer ce classement. Aucun endpoint, nonce, reçu ni retour de confirmation spécifique.
- Conserver la colonne Transition et le filtre Migrés comme exigences de livraison. Les libellés sont consignés dans les décisions, mais aucun câblage de la colonne ou du filtre n'a été retrouvé dans la console source inspectée. Prévoir leur raccordement à la liste d'hôtes existante et au statut serveur, avec filtrage avant la limite des résultats. Migrés = trace de migration attestée côté serveur. Un poste natif sans trace n'est jamais inclus. Les traces confirmées historiques restent affichables sans migration de données destructive. Provisional ou inventaire absent ne permet pas de classer Migré. Ne pas déduire ce statut de la version, de la présence du paquet ou de la connexion seule.

### 4. Code supprimable et transition entre versions

- Dans le moteur nominal nouveau, supprimer les états d'inscription provisoire et de confirmation distante, les modes de réconciliation, la réservation et la lecture des reçus/intention et l'attente de l'accusé avant démarrage. Simplifier la finalisation à la validation locale et aux contrôles de service, en gardant la constatation Migré côté console après réception de l'inventaire. Retirer templates/padit_transition_confirmation.py et les références dans génération, manifeste, staging et constructeur. Supprimer les tests dédiés aux chemins retirés en conservant ceux des mécanismes réutilisés.
- Côté serveur, retirer /transition/enroll, /transition/status, la fenêtre provisoire, les branches nonce, preuve et read-back spécifiques, après inventaire et résolution des transitions actives. Conserver le champ de provenance, la lecture des traces historiques confirmées et les contrôles natifs d'identité. Revoir séparément les verrous transactionnels partagés avec les écritures natives. Conserver ceux nécessaires aux chemins qui subsistent. Ne pas maintenir deux parcours nominaux. Les essais déjà engagés comme VM103 gardent leur moteur et preuves d'origine jusqu'à décision explicite. La fermeture de leurs endpoints précède ou suit le déploiement selon leur résolution, avec une durée bornée de coexistence si nécessaire.
- Conserver la restauration automatique sur échec local et une restauration explicite après démarrage cible selon l'état effectif. Arrêter le service cible, remettre données et agent historiques et restaurer l'état initial. Si une remontée a déjà été acceptée, le rollback local ne retire pas la fiche cible. L'administration existante décide du traitement de cette trace. Ne pas déclencher un rollback destructeur sur un simple défaut transitoire de réseau.

### Validation ciblée avant livraison

Vrai déploiement depuis l'ancienne console, OK de la bonne version observable avant arrêt en conditions normales, aucune bascule avant reboot, refus au reboot après échec local du paquet, démarrage stable et inventaire natif complet après reboot, identité préservée avec cible nouvelle ou déjà connue. Tester la distinction Migré/Natif dont PADIT vers PADIT à version égale, les comportements hors réseau historique et cible, le conflit de certificat et une restauration réelle avant et après démarrage cible. Aucun protocole ni infrastructure supplémentaire. Aucun code modifié dans ce lot d'analyse.


## W109-149 — Trace du paquet de transition après bascule vers NewServ

Précision fonctionnelle : NewServ est issu d'une restauration de OldServ avec conservation des fiches clients. Le paquet est généré sur NewServ, puis importé, signé et affecté exclusivement sur OldServ. Le client prépare la transition, affiche OK côté OldServ et reste opérationnel sur ce serveur jusqu'au prochain redémarrage naturel. Après bascule et prise en charge par NewServ, la colonne Transition doit afficher la valeur Migré et le filtre Migrés doit sélectionner ces postes. La fiche préexistante sur NewServ et une version agent identique ne constituent pas une preuve de migration.

### Comportement natif du paquet après migration

- La transition préserve la base SQLite historique et son chemin, contrôlés avant la publication. Inno écrit les paramètres d'endpoint dans l'INI historique. Ses opérations de nettoyage de runtime ne suppriment pas la base et la préparation doit refuser tout recouvrement avec les données protégées. La ligne locale wapt_localstatus du paquet en section base, avec sa version et install_status=OK, reste dans la base après migration.
- L'inventaire natif installed_packages lit wapt_localstatus. La jointure avec wapt_package est une jointure gauche, qui enrichit la ligne avec les détails éventuels du dépôt. Le serveur range les données reçues dans HostPackagesStatus sans exiger une entrée catalogue ni une affectation. NewServ reçoit donc la ligne lors d'un inventaire effectivement accepté. Comme NewServ peut avoir été restauré avant l'installation du paquet, le premier inventaire natif doit inclure installed_packages et ne pas se fier aux hashes historiques.
- Sans entrée dans les dépôts actifs, le paquet reste installé et conserve son OK local. Il est absent du catalogue et n'a aucun candidat de mise à jour. C'est un paquet orphelin au sens courant. Le parcours examiné ne lui affecte pas un statut natif Orphelin ou Unavailable du seul fait de cette absence. Le serveur peut afficher ERROR, NEED-UPGRADE, NEED-DOWNGRADE ou NEED-REMOVE si le client signale effectivement ces conditions. Unavailable désigne notamment une demande que le résolveur ne peut pas satisfaire, par exemple si une affectation résiduelle demande un paquet absent.
- Le retrait des paquets devenus non pertinents vise les sections host, unit et profile. Le générateur produit un paquet de section base. Aucune désinstallation automatique ne découle donc de son absence du dépôt ou d'une absence d'affectation. Le nettoyage natif peut effacer un fichier .wapt du cache et garder la ligne SQLite. Une commande explicite de suppression ou d'oubli, ou un conflit déclaré par un paquet, reste susceptible de retirer la trace. Vérifier également l'absence de dépendance/conflict/affectation résiduelle sur NewServ après restauration de la base serveur.
- Sans candidat dans les dépôts actifs de NewServ, une mise à jour normale ne réinstalle pas ce paquet et la ligne OK ne réexécute pas son hook. Le suivi du catalogue et l'inventaire n'arment pas le relais. Une réinstallation forcée, une version ultérieure disponible dans un dépôt actif, une dépendance résiduelle ou un relais déjà armé doivent être distingués de ce comportement. Vérifier aussi que l'URL de l'ancien dépôt ne subsiste pas parmi les autres dépôts effectivement consultés.
- Il n'est pas nécessaire de conserver le paquet dans un dépôt actif de NewServ. Conserver ce paquet signé hors dépôt actif pour audit, si nécessaire, sans affectation sur NewServ. La fiche de paquet installé fournit la trace du déploiement via les mécanismes natifs. Elle ne suffit pas à elle seule au classement Migré, car elle atteste la préparation et non l'activation après reboot.

Qualification fonctionnelle : vérifier sur un poste réel la ligne de la bonne version en OK côté OldServ, la conservation de la même ligne SQLite après le reboot, sa remontée native sur la fiche restaurée NewServ avec inventaire frais et le classement Migré. Vérifier qu'un cycle standard de mise à jour, planification et nettoyage ne demande ni suppression ni installation du paquet absent. Aucun mécanisme spécifique de conservation de cette ligne n'est requis.

Analyse uniquement pour cette précision. Aucun code modifié pendant cette analyse et aucune intervention sur les VM. Les modifications W109-149 déjà entamées avant la précision sont suspendues. Le lot complet n'est pas livré ni qualifié.


## W109-149 — Implémentation de la transition au redémarrage et inventaire natif

Le paquet signé existant est exporté par le générateur pour import et affectation sur OldServ. Les préfixes ne changent pas. Le hook lie sa préparation à la ligne d'installation active, vérifie le serveur source et arme le relais boot SYSTEM existant avant de rendre la main à WAPT. Le relais n'est plus lancé à la demande dans le parcours nominal. Le SQLite historique est relu au démarrage et le moteur exige OK pour le même ID de ligne, nom et version. L'ancien agent et son endpoint sont conservés jusqu'au démarrage suivant. Aucun redémarrage forcé ni accusé de réception spécifique côté OldServ. La remontée native d'OK reste à qualifier depuis la véritable console historique avant arrêt.

Après sauvegarde, Inno et vérification locale, le moteur démarre WAPTService et enregistre l'activation locale indépendamment de la disponibilité de NewServ. L'agent réutilise la tâche WAPT native de mise à jour du statut, la collecte complète et les hashes de statut existants. Une remontée en attente est retentée via le planificateur WAPT, sans rollback automatique sur défaut réseau. L'inscription native liée à une transition conserve l'UUID et le certificat machine au lieu d'émettre un CSR ou de recalculer l'UUID. La sauvegarde et la reprise explicite du rollback local restent disponibles après activation. Une fiche NewServ éventuellement déjà mise à jour reste un effet serveur distinct du rollback local.

NewServ reçoit la provenance dans wapt_status par l'inventaire natif signé. Le serveur inscrit la trace quand les sections requises ont été acceptées et la lie à son server_uuid natif. La colonne Transition affiche Migré pour la trace confirmée de ce serveur. Le filtre Migrés est appliqué au serveur avant la limite des résultats. Les anciennes traces non rattachées à un serveur sont visibles comme Historique et ne sont pas assimilées à une migration vers NewServ. Qualifier avec des server_uuid distincts sur OldServ et NewServ. Une valeur d'agent identique ne suffit pas à classer un poste. Aucune publication du paquet dans le dépôt actif NewServ, aucun traitement spécial du paquet et aucune suppression de sa ligne SQLite.

Le générateur d'inventaire Inno fige les remplacements privés de transition avec ignoreversion, y compris les deux NSSM, et préserve le comportement de la recette classique. Vérification SHA-256 post-installation maintenue. Qualifier la recette générée et la paire installateur/inventaire correspondante avant déploiement. L'agent 7778 historique n'a pas été modifié ni reconstruit dans PADIT-transfer.

Supprimés du parcours nominal et des sources concernées : collecteur Python spécifique et sa présence dans le paquet, réservation et traitement des reçus/intention, bascule conditionnée par un accusé distant, modes de réconciliation, endpoints /transition/enroll et /transition/status, nonce et read-back dédiés, tests propres aux chemins retirés. Les règles natives, le champ serveur et les preuves locales sont conservés. Ne pas déployer le retrait des endpoints sur waptworm tant que la transition VM103 déjà engagée avec son payload d'origine n'a pas été résolue.

Vérifications locales : compilation Win32 moteur PASS ; compilation Win32 console avec dépendances en copie temporaire PASS ; syntaxe Python 2.7 PASS ; quatre tests ciblés PASS (structure/signature du paquet, export sans publication, flags Inno et contrôle SQLite exact RUNNING/OK/version). Pas de qualification opérationnelle revendiquée sur un déploiement réel. Restent notamment : OldServ OK observable avant arrêt, démarrage naturel, installation et restauration avant/après activation, conservation de l'identité sur un NewServ restauré, inventaire natif avec et sans réseau et classement Migré/Natif à version égale. Le support d'une première transition PADIT vers PADIT à version égale ne constitue pas une qualification du réenchaînement depuis un stockage de transition déjà occupé. Aucune intervention sur VM103 ou waptworm, aucun commit ni push.

## W109-149 — Prérequis d'intégration et qualification réelle

### Identité serveur après restauration

Le script tools/waptserver-restore.sh recopie server_uuid depuis le waptserver.ini du bundle, puis vérifie l'égalité des valeurs source et cible dans /opt/wapt/conf/waptserver.ini. Le script préserve l'identité HTTPS de la cible. Une restauration de OldServ vers NewServ produit donc le même UUID à l'issue de la procédure. Les valeurs actuellement en service restent à relever en Maintenance, séparément sur les deux serveurs, avant qualification. Un éventuel changement ultérieur n'est pas attesté par cette revue.

L'inventaire natif accepté lie la trace confirmée à l'UUID du serveur qui le reçoit. L'affichage « Migré » et le filtre « Migrés » utilisent ce même UUID. Si les deux serveurs partagent l'UUID, une trace confirmée et liée à cet UUID, déjà présente dans la base restaurée, peut afficher « Migré » sur NewServ avant tout contact du client avec NewServ. Une fiche copiée sans cette trace ne devient pas « Migré » par la seule égalité des UUID. Qualifier avec deux UUID distincts et une fiche de référence avant migration. Si les UUID relevés sont égaux, faire valider par Maintenance la mise en service d'une identité distincte pour NewServ et ses conséquences, notamment sur les traces déjà rattachées. Conserver l'identité machine et le certificat client. Aucun changement de configuration réalisé pendant cette revue.

### Stockage local et migrations PADIT successives

Une première transition PADIT vers PADIT à version égale peut être préparée avec un stockage disponible et deux endpoints distincts. La préparation refuse un state.json existant, un staging non vide ou une sauvegarde existante. L'archivage pris en charge vise une préparation PRECHECK abandonnée et exige notamment l'absence de sauvegarde et d'installation en attente ainsi que la vérification du relais. Cet archivage ne libère pas un stockage occupé par une transition terminée ou en récupération. En complément, le stockage produit Uninstall associe l'inventaire au répertoire d'installation. Un inventaire existant doit correspondre et le marqueur de désinstallation déjà enregistré doit appartenir à la même tentative, même si les versions ou les exécutables sont identiques.

W109-149 couvre la première migration à version égale avec un stockage disponible. Le réenchaînement après une transition terminée reste à arbitrer séparément, avec conservation des preuves et de la capacité de restauration. Garder l'état, le plan, la sauvegarde et le marqueur existants. Aucun mécanisme de succession développé.

### Plan d'intégration et de qualification

1. Préserver la transition provisoire VM103 {80731F64-946C-405C-9106-C5A1D7FF4EE5}, le moteur stagé, le payload 7778 et les endpoints actuels sur waptworm. Dernières preuves acquises : conformité des 4579 destinations après remplacement des NSSM, validation locale persistée, inscription provisoire acceptée, puis échec de sérialisation Python Version avant soumission de l'inventaire. Faire constater par Maintenance l'état courant, y compris la validité de l'inscription provisoire, et décider de la clôture selon le parcours d'origine avant de retirer les endpoints. Une reprise avec le moteur W109-149 en cours de transaction ne fait pas partie du plan.
2. Relire le diff W109-149 avec la correction de libellé et confirmer les UUID distincts. Après validation d'intégration, construire et signer les composants appariés, dont le moteur, la console et le produit Windows avec son inventaire correspondant. Préparer le serveur et la console compatibles avant le pilote. Générer sur NewServ puis importer, signer et affecter le paquet exclusivement sur OldServ.
3. Sur un poste pilote approuvé avec stockage disponible, relever UUID, certificat, fiche restaurée et état initial de la colonne. Observer le statut OK dans l'ancienne console et le maintien de l'ancien agent sur OldServ avant le redémarrage naturel. Après le démarrage, vérifier la bascule avec la nouvelle recette Inno, l'identité et les données conservées, le service PADIT actif et l'inventaire natif complet sur NewServ. Constater « Migré », le filtre « Migrés » et la remontée de la ligne du paquet installé malgré son absence du dépôt cible.
4. Qualifier les deux variantes WAPT vers PADIT et première migration PADIT vers PADIT à version égale. Vérifier le fonctionnement local pendant une indisponibilité de NewServ, puis la remontée native au rétablissement du réseau. Qualifier la restauration locale avant et après activation et le retour effectif vers OldServ. Vérifier séparément l'effet éventuel sur la fiche NewServ déjà mise à jour.

Les compilations Win32, la syntaxe Python 2.7 et les quatre tests ciblés consignés ci-dessus restent acquis, de même que les observations réelles W109-146 et W109-147. La qualification réelle porte sur le parcours modifié et ses variantes. La correction de libellé conserve le statut interne confirmed et le filtre Migrés. Aucun déploiement, aucune intervention sur VM103 ou waptworm, aucun commit ni push pendant cette revue.


## W109-149 — Arbitrages avant intégration

### UUID du serveur restauré

Conserver la restauration à l'identique pour la reprise après sinistre. En coexistence, sauvegarder la configuration de NewServ, générer un UUID avec l'interpréteur Python du serveur et l'algorithme natif (`import uuid; print(str(uuid.uuid1()))`), puis remplacer uniquement `[options] server_uuid` dans `/opt/wapt/conf/waptserver.ini` sur NewServ. Redémarrer ensuite le service WAPT serveur cible et relever les deux UUID. Cette opération est proposée pour validation Maintenance. postconf.py génère déjà cette valeur lorsqu'elle manque, mais relancer toute la postconfiguration peut modifier d'autres réglages.

Le changement conserve les fiches restaurées, les UUID et certificats machines, la CA, les URL et les affectations. Les jetons WAPT émis sous l'ancien UUID sont refusés sur NewServ. Après redémarrage, la reconnexion native doit obtenir un jeton valide et réassocier à NewServ les sessions des clients qui s'y connectent. Les actions à distance filtrées par UUID restent indisponibles pour ces fiches jusqu'à réassociation. Vérifier en pilote la reconnexion, l'inventaire et une action distante normale sans réinscription forcée ni modification des fiches SQL. Les anciennes traces confirmées liées à l'UUID précédent sortent du filtre Migrés de NewServ et restent en base. Les migrations suivantes seront liées au nouvel UUID par l'inventaire natif.

### Migrations successives, y compris à version égale

Proposition : une transition active et une seule génération de retour arrière. Conserver la sauvegarde et le rollback de la dernière transition jusqu'à une clôture locale explicite autorisée par Maintenance. Ne clore qu'une transition terminée dans un état cohérent, avec agent opérationnel, preuves vérifiées et relais inactif. Préserver un résumé de l'opération et ses journaux dans l'emplacement prévu, puis retirer l'état actif, le staging et la sauvegarde périmée de façon reprenable. Clore explicitement la possibilité de revenir à l'agent d'avant cette transition. En cas d'état intermédiaire ou RECOVERY_REQUIRED, résoudre d'abord l'incident. Dès la migration suivante, sauvegarder l'agent PADIT en place et ses données comme source du nouveau rollback. La version installée ne décide ni de la clôture ni de la propriété de la nouvelle tentative.

Le marqueur, l'inventaire et le moteur de désinstallation appartiennent au produit installé et restent utilisables après clôture. Les inclure dans la sauvegarde de la prochaine transition. Réutiliser les mécanismes de vérification et de publication du moteur pour transférer la propriété à la nouvelle tentative après validation locale, avec restauration de l'ensemble précédent si l'installation échoue ou si un rollback est demandé. L'actuel contrôle de propriété, l'inventaire indexé par répertoire d'installation et le moteur de désinstallation partagé nécessitent une adaptation ciblée de cette succession. La commande de désinstallation du produit n'est pas une procédure de clôture. Vérifier un enchaînement A vers B puis B vers C à version égale et un retour de C vers B, y compris la désinstallation de B restaurée. Un résumé local suffit pour l'historique, sans archive complète par transition ni protocole serveur.

### Diagnostic Git

Le même Git Windows détecte le répertoire principal comme arbre de travail avec core.bare=false. Dans le sandbox, les commandes qui doivent opérer sur l'arbre échouent, et le changement de répertoire Git vers SOGrid renvoie Permission denied. L'échec de diff --check persiste avec --ignore-submodules=all. Hors sandbox, la détection et le parcours fonctionnent avec le même dépôt. Utiliser git --no-optional-locks diff --check dans le contexte autorisé. Aucun changement de core.worktree, du sous-module ou de l'index requis.

Le contrôle hors sandbox soulève un point distinct sur les fins de ligne CRLF des fichiers uwaptconsole.lfm et uwaptconsole.pas. Employer l'option ponctuelle -c core.whitespace=cr-at-eol pour contrôler les véritables blancs en fin de ligne dans ces fichiers Windows, sous réserve de la convention du dépôt. Éviter une renormalisation générale. Aucun commit, push ni déploiement, et aucune modification du moteur ou de la configuration serveur dans cette revue.


## W109-149C — Procédure Maintenance et état d'intégration

### Donner un UUID distinct à NewServ après restauration

Appliquer cette procédure uniquement lorsque OldServ et NewServ doivent fonctionner en parallèle. Une restauration de reprise après sinistre conserve la configuration et l'UUID existants.

1. Relever sur chacun des deux serveurs la valeur de `server_uuid` dans la section `[options]` de `/opt/wapt/conf/waptserver.ini`. Si les UUID sont déjà distincts, conserver les valeurs en place.
2. Sur NewServ uniquement, sauvegarder `waptserver.ini` dans un emplacement protégé, en conservant ses permissions. Avec l'interpréteur Python utilisé par le serveur, exécuter `python -c 'import uuid; print(str(uuid.uuid1()))'` en substituant le chemin de cet interpréteur à `python` si nécessaire.
3. Remplacer uniquement la valeur de `server_uuid` dans `[options]` sur NewServ. Conserver le propriétaire et les permissions du fichier. Garder les certificats, clés et autres paramètres restaurés. Redémarrer le service applicatif de NewServ avec le gestionnaire de services habituel et vérifier que le serveur répond.
4. Confirmer les deux valeurs distinctes et contrôler une reconnexion native, la remontée d'inventaire et une action distante sur un poste pilote. Les anciens jetons liés à l'UUID de OldServ sont refusés sur NewServ. En cas d'échec de démarrage imputable au changement, remettre la configuration sauvegardée et redémarrer le service cible dans la fenêtre Maintenance. Reporter la qualification tant que les deux serveurs partagent l'UUID.

Le script de restauration est conservé. Cette procédure ne requiert aucun nouveau script et n'a pas été exécutée.

### Clôture et passage à la migration suivante

L'automatisation de la clôture reste à implémenter avec le transfert et la restauration des métadonnées de désinstallation. Le code actuel attend un moteur unique dans ProgramData\PADIT\Uninstall, un inventaire indexé par répertoire d'installation et un marqueur HKLM lié au plan et à la tentative. L'Inno de l'agent installé utilise directement cet ensemble. La compensation actuelle supprime uniquement un marqueur attribué à sa propre tentative. Elle n'assure pas la restauration du marqueur, de l'inventaire et du moteur d'une tentative antérieure.

L'intégration doit traiter ces opérations ensemble : sauvegarder la désinstallation de l'agent en place, rendre la publication de la nouvelle désinstallation reprenable et restaurer l'ensemble précédent lors du rollback. Le paquet pourra alors clore automatiquement un état COMPLETED, conserver ses journaux et libérer la sauvegarde, sans toucher aux états en cours ou en échec. La préparation conserve actuellement son refus d'écraser un état existant. L'enchaînement A vers B puis B vers C à version égale et le rollback C vers B restent à implémenter et à qualifier. Aucune intervention sur VM103 ou waptworm, aucun commit ni push.


## W109-149 — Fin automatique du droit au rollback après inventaire natif

Cette décision remplace la clôture manuelle envisagée dans W109-149C. Une seule sauvegarde est conservée pendant la migration. Après validation locale, service opérationnel et acceptation de l'inventaire natif sur la cible, la finalisation libère la sauvegarde et l'espace de travail temporaire. Les journaux, la trace de migration et les éléments de désinstallation du produit restent en place. La finalisation met fin au rollback vers l'ancien agent. Si la migration échoue ou reste non confirmée, les preuves actives et la sauvegarde sont conservées.

Point d'appui existant : common.py mémorise padit_migration_inventory à l'issue de update_host quand la réponse native confirme les empreintes des quatre sections envoyées pour l'identifiant courant. Sur PADIT, ce même traitement serveur enregistre la trace confirmed quand les quatre sections ont été appliquées et que le serveur a un UUID. Le seul état local COMPLETED est insuffisant pour supprimer la sauvegarde. La qualification doit établir le lien entre cette preuve d'inventaire, la cible et l'identifiant de la transition, et vérifier qu'en l'absence de confirmation ou après un redémarrage pendant la finalisation, le comportement reste déterministe. Aucun endpoint ni accusé de réception dédié à ajouter.

Conserver la provenance durable en dehors de l'état de travail : actuellement migration_id() relit state.json. La finalisation doit préserver la trace avant de libérer l'état actif et empêcher qu'un rollback démarre après l'engagement de la suppression. Le nettoyage doit pouvoir reprendre après interruption, sans réutiliser une sauvegarde entamée. Conserver les journaux existants dans leur emplacement et les éléments du produit actif sous Uninstall.

La migration suivante sauvegarde le PADIT en place, y compris les éléments nécessaires à sa désinstallation, dans l'unique sauvegarde de cette nouvelle tentative. L'inventaire, le moteur et le marqueur de désinstallation doivent être repris avec l'agent lors d'un rollback de cette tentative. Les contrôles actuels lient le marqueur au plan et à la tentative et refusent de reprendre un inventaire ou un moteur différent au même emplacement. Ce transfert est distinct du nettoyage de Transition et reste nécessaire, à version égale comprise. Aucun mécanisme d'archivage supplémentaire ni intervention individuelle.

État de cette revue : règle consignée et points d'appui identifiés. La suppression automatique et la passation de la désinstallation ne sont pas implémentées ni qualifiées. Aucune intervention sur VM103 ou waptworm.


## W109-149 — Arbitrage définitif sur la sauvegarde et la désinstallation

La sauvegarde est strictement temporaire. Une migration validée sur la cible déclenche automatiquement une clôture définitive. Dès l'engagement durable de cette clôture, le rollback doit être refusé, y compris si une interruption impose de reprendre le nettoyage. Après suppression de la sauvegarde, libérer le staging et l'état de travail. Préserver les journaux, la provenance de migration et les éléments utiles au produit installé. Une migration échouée ou sans confirmation conserve sa sauvegarde. Aucun retour historique après clôture, aucune sauvegarde imbriquée et aucun archivage de tentative. Une nouvelle transition prend comme source l'installation effective, avec sa configuration et son SQLite courants, éventuellement mis à jour par waptupgrade.

Réutiliser le flux signé update_host. Le serveur inscrit la trace confirmed quand les sections requises ont été appliquées. Le client mémorise déjà padit_migration_inventory après acceptation de leurs empreintes. La clôture doit s'appuyer sur cette preuve pour la transition locale et l'endpoint cible, après validation locale et démarrage du service. COMPLETED seul est insuffisant. Garder la provenance hors de state.json avant de libérer l'espace de travail, puisque migration_id() relit aujourd'hui ce fichier. Aucun protocole de confirmation dédié.

Le moteur fixe ProgramData\PADIT\Uninstall\wapttransition.exe et le marqueur HKLM constituent actuellement un contrat avec Inno. Engine lie l'exécutable à son SHA256 et au répertoire d'installation. Owner lie l'inventaire à l'identifiant de la tentative et au plan. La désinstallation normale utilise Engine et l'inventaire du produit sans relire le plan. Conserver le contrôle d'identité du moteur et le périmètre de l'inventaire. Réexaminer Owner comme preuve de travail pendant la transition, puis comme métadonnée du produit actif uniquement s'il reste nécessaire. La transition suivante doit pouvoir reprendre les éléments présents sans retrouver l'ancien plan, son staging ou sa sauvegarde. Tant que la nouvelle migration n'est pas clôturée, les éléments nécessaires à la désinstallation de l'agent immédiatement précédent relèvent de l'unique sauvegarde courante.

L'inventaire actuel compare l'identité NTFS et l'empreinte des fichiers avant suppression. Une mise à jour normale peut remplacer ces fichiers et rendre l'inventaire obsolète. Privilégier la désinstallation Inno pour les fichiers gérés par Inno et conserver le nettoyage protégé pour les ajouts que son journal ne couvre pas. Identifier ces ajouts dans la recette et vérifier la désinstallation après un waptupgrade réel avant de modifier la répartition des responsabilités. Les refus sur des objets non attribués restent nécessaires. Le marqueur Retired est utilisé par la finalisation de la désinstallation du produit et ne doit pas servir de reçu de clôture de migration.

Cette entrée remplace les propositions de conservation du rollback historique et d'archivage. Revue de conception uniquement, sans changement fonctionnel ni intervention sur les machines.


## W109-149F — Clôture automatique, état de l'implémentation

Le cycle de WAPTService appelle la clôture pour un état local COMPLETED validé et un padit_migration_inventory correspondant à la transition active de cet agent et à son endpoint. Le moteur de désinstallation installé est contrôlé contre son empreinte enregistrée avant lancement. Le moteur exige que WAPTService soit démarré, termine le relais attribué, puis persiste l'interdiction de rollback avant d'effacer la sauvegarde et le staging. La suppression reprend après interruption. L'état clôturé devient migration.json et sert de provenance. Les journaux restent dans logs. Socket.IO relève de la qualification réelle. Aucun changement de update_host, aucun délai de 24 heures et aucune nouvelle tâche planifiée.

L'inventaire de désinstallation spécifique est limité aux fichiers de confiance publiés hors du journal Inno. Les fichiers installés par Inno restent à sa charge. Le comportement après mise à jour normale via waptupgrade reste à vérifier sur un poste réel.

Limite restante : la clôture libère le stockage de préparation, mais elle ne rend pas encore possible le parcours complet d'une seconde migration. La vérification du plan refuse les deux destinations de confiance déjà présentes, et le moteur, l'inventaire et le marqueur de désinstallation existants restent liés à la première publication. La gestion de leur succession n'a pas été modifiée. Ne pas traiter ce diff comme une livraison finalisée du scénario PADIT vers PADIT successif.

Vérifications locales : compilation Win32 PASS après correction, syntaxe Python 2.7 PASS, deux tests ciblés PASS sur l'absence de clôture sans inventaire correspondant et sur la provenance conservée et liée à la cible. Aucun test réel de suppression sous SYSTEM, de désinstallation après waptupgrade ou de seconde migration. Aucune intervention sur VM103 ou waptworm, aucun commit, push ni déploiement.


## W109-149 — Implantation standard du moteur et fichiers persistants

Les exécutables permanents PADIT relèvent du répertoire d'installation standard, d'Inno Setup et de waptupgrade. ProgramData ne constitue pas un second répertoire d'installation. Le constructeur Windows compile et intègre déjà wapttransition.exe et contrôle son Authenticode dans le mode signé. waptsetup Community l'installait déjà pour la génération des paquets depuis la console. L'entrée Inno commune couvre maintenant aussi waptagent Community. waptupgrade réutilise cet installateur et ne nécessite aucune logique de version propre au moteur. La clôture appelle la copie installée dans le répertoire WAPT. La copie de staging reste temporaire pour le relais.

Après clôture, ProgramData contient les journaux et la provenance, ainsi que l'ancien ensemble de désinstallation qui reste encore utilisé par Inno : moteur, inventaire et marqueur PADIT.ProductUninstall. Ce moteur permanent ne sert plus à la clôture. Il reste requis par le hook de désinstallation tant qu'Inno ne gère pas les deux certificats. Les certificats actifs sont des données de confiance nécessaires, situées dans le répertoire WAPT et le répertoire de certificats de paquets déjà configuré.

Inno sait installer des fichiers externes issus du staging et prendre en charge leur désinstallation. Le générateur d'inventaire réserve actuellement le flag external au mode classique, tandis que le moteur trace et vérifie la publication native des deux certificats et refuse une collision lorsque leurs destinations existent. La suppression de la copie permanente, de l'inventaire et du marqueur doit accompagner la prise en charge par Inno, avec sauvegarde des destinations éventuellement existantes et vérification de leur contenu à l'installation et au rollback. La transition suivante doit pouvoir reprendre ces destinations depuis l'installation courante. Aucun transfert de propriété ou gestion de versions entre moteurs n'est retenu. Aucune suppression manuelle des métadonnées existantes sur un poste.

Validation locale : diff --check PASS pour les fichiers modifiés et trois tests Python 2.7 PASS (inventaire agent figé, refus de clôture sans inventaire correspondant et provenance liée à la cible). La recette agent modifiée n'a pas été reconstruite ou signée dans cette revue. Le parcours réel migration, waptupgrade et désinstallation Inno reste à qualifier. Aucun commit, push ni déploiement.


## W109-149 — Prise en charge finale des fichiers de confiance par Inno

Les deux fichiers de confiance sont installés directement par Inno depuis le payload authentifié. Les destinations et empreintes attendues restent liées au plan vérifié. Inno inscrit les destinations finales dans son journal de désinstallation et applique ignoreversion. Le plan admet les destinations déjà présentes si leurs originaux figurent dans la sauvegarde vérifiée. Le rollback restaure ces originaux par le chemin habituel. Pour une destination initialement absente, le rollback retire seulement un fichier dont l'empreinte correspond au plan et préserve tout contenu inattendu. Le contrôle final des fichiers de confiance et des remplacements Inno reste actif.

Suppression du mécanisme de désinstallation spécifique dans les sources : copie permanente ProgramData\PADIT\Uninstall, inventaire associé, marqueur PADIT.ProductUninstall et commandes natives de nettoyage. Le moteur standard reste dans le répertoire WAPT. Les migrations prises en charge par cette recette ne créent plus ces éléments et ne dépendent plus d'un marqueur de tentative antérieure. Cette suppression ne purge aucune installation déjà réalisée avec un prototype.

Reprise du 4 décembre : la compilation du banc natif échouait sur trois appels à TransitionSetupArguments auxquels manquaient le chemin du journal et les paramètres de carte Inno. Les appels et l'assertion du journal ont été alignés sur l'interface actuelle. Compilation Win32 du moteur acquise. Compilation du banc et test inno-trust-rollback PASS. Deux tests statiques ciblés PASS sur la recette et les étapes d'orchestration. Prétraitement ISCC puis validation ciblée de l'empreinte [Code] et des deux entrées du fichier figé PASS. La validation intégrale de la recette avec les fichiers d'un produit 7778 existant a rencontré un fichier source requis absent. Aucun agent n'a été reconstruit. La migration successive réelle et la désinstallation après waptupgrade restent à qualifier sur un produit apparié. Diff cumulatif W109-149-final.diff exporté dans PADIT-transfer depuis e3086f648408b1f7e68a98a96d1ce5b478545ba8, hors artefacts compilés et SOGrid. Aucun commit, push ni déploiement.


## W109-149 — Intégration locale et bundle Maintenance

Le premier fichier source introuvable lors du contrôle de la recette complète était ..\libeay32.dll vers {app}. Cette demande provenait du prétraitement d'une copie temporaire contenant les recettes seules. Sans libcrypto-3.dll et libssl-3.dll à la racine attendue par le préprocesseur, wapt.iss sélectionnait le repli OpenSSL 1.x. Le produit 7778 dispose des deux DLL OpenSSL 3. En les recopiant dans la seule arborescence temporaire du contrôle, le prétraitement a sélectionné OpenSSL 3 et la génération complète de l'inventaire a réussi avec les sources produit 7778 existantes. Une construction complète copie le runtime vers le produit avant de lancer Inno. Aucune DLL OpenSSL 1.x à réintroduire. Aucun produit reconstruit.

Intégration cumulative depuis e3086f648408b1f7e68a98a96d1ce5b478545ba8 sur release/1.8.3. Les modifications locales de SOGrid et les artefacts compilés sont exclus. Bundle incrémental W109-149-incremental.bundle destiné à Maintenance dans PADIT-transfer. Le bundle exige ce commit de base. Aucune intervention sur VM103 ou waptworm, aucun push.


## VM107 — Corrections ciblées après qualification de PADIT 1.8.3.7779

- Menu Outils : le générateur Python build_transition_package était livré sans action de console. L'entrée « Générer un paquet de transition… » est ajoutée juste sous l'action de génération de l'agent. L'action collecte les URL, l'installateur signé avec son inventaire, les deux certificats et le dossier de destination. Elle utilise la clé de signature de la console et appelle le générateur existant avec publish=False.
- Grille des machines : Transition occupe la position précédemment assignée à WUA dans la disposition par défaut. Les paramètres utilisateur restent chargés par propriété. Pour une ancienne disposition, seule Transition est replacée juste avant Machine au premier chargement, puis la disposition est sauvegardée avec un indicateur de migration. Les positions relatives des autres colonnes, leurs largeurs et leurs visibilités sont conservées. Migrés est aligné dans le bloc des filtres d'état sur sa propre ligne.
- Inno : la copie de common.iss du produit 7778 encode Avancé avec l'octet E9 de Windows-1252. En 7779 et dans la source de départ, le texte contient EF BF BD, l'encodage UTF-8 du caractère de remplacement. Les 15 messages touchés, dont les messages allemands atteints par la même conversion, ont été repris à l'identique depuis 7778 et common.iss retrouve l'encodage Windows-1252 historique.

Validation locale : compilation console Win32 PASS dans une copie temporaire. Vérifications statiques PASS sur le raccordement du menu, l'export, le positionnement et le chargement de la disposition. Prétraitement ISCC de PADITSetup et de l'agent PASS, avec 15 messages identiques à 7778 pour chaque recette. Le clic de génération et le rendu sur VM107 restent à valider avec les nouveaux binaires. Architecture du moteur inchangée. Aucun commit, push ni déploiement.


## W109-157 — Intégration locale des corrections VM107

Corrections validées pour intégration locale sur release/1.8.3 depuis 8abf7d7464ca229bdc95baa462c416fbb8062e1a. Diff W109-157.diff et bundle W109-157-incremental.bundle destinés à Maintenance dans PADIT-transfer. SOGrid et les artefacts compilés sont exclus. Les validations précédentes sont reprises sans nouvelle compilation. Aucun push ni intervention sur les VM de qualification.

Règle d'édition Inno : lire et réécrire waptsetup/common.iss en Windows-1252 explicite, sans BOM. Conserver l'encodage Windows-1252 des autres sources Inno concernées. Éviter les scripts qui lisent ces fichiers comme UTF-8 ou remplacent les caractères invalides. Lors d'une modification qui touche ces sources, préserver les octets et les textes des messages localisés hors du périmètre de la modification.


## RC1 — Proposition pour les filtres Non migrés, Migrés et Natifs

Le champ Hosts.server_uuid identifie le serveur de la session Socket.IO et peut changer à chaque reconnexion. La joignabilité, les dates de contact, l'identité machine et le certificat ne permettent pas de distinguer de façon fiable une fiche restaurée d'une installation native. created_on peut servir de contrôle de cohérence mais ne prouve pas l'appartenance au dump. L'absence de marque dans padit_transition est commune aux fiches historiques non migrées et aux agents natifs. Le filtre actuel migrated=1 et le libellé Migré disposent en revanche déjà de la preuve confirmed liée à l'UUID du serveur cible.

Proposition sans migration de schéma : dans le seul scénario de coexistence, utiliser les UUID machines du dump de restauration comme population historique de référence et marquer ces fiches dans le JSON padit_transition existant avec historical_on_server_uuid égal à l'UUID distinct de NewServ. Effectuer ce marquage lors de la mise en service de la cible, avant ses premières inscriptions normales. Sur une cible déjà en service, partir des UUID du dump effectivement utilisé et ne marquer que les fiches correspondantes. Conserver la trace existante lors de ce marquage et lors des mises à jour confirmed afin de ne pas perdre l'origine. Une reprise après sinistre à l'identique conserve les données telles quelles. Sans dump de référence ou liste d'UUID attestée, la distinction historique/natif ne peut pas être garantie par l'état courant seul.

Utiliser côté serveur une classification unique et ordonnée pour l'affichage et les filtres. Migrés si confirmed cible l'UUID actuel. Non migrés si la fiche appartient à la population historique de ce serveur sans confirmation correspondante, y compris si la transition échoue, reste en cours ou portait sur un autre serveur. Natifs pour les autres fiches dans une cible dont la population historique a été marquée. Une réinstallation qui conserve un UUID historique conserve la provenance de cet UUID. Le marquage ne dépend d'aucune donnée de connexion. Il permet de classer une migration en échec sans envoyer de statut d'échec à la cible.

La console présentera verticalement Non migrés, Migrés, Natifs et cumulera les sélections par OU avant la limite des résultats. Aucune sélection équivaut aux trois catégories. Le filtre Connectés garde sa clause et son fonctionnement actuels. Conserver la compatibilité avec migrated=1 pour les consoles existantes. Vérifier les fiches restaurées hors ligne, reconnectées, en échec et confirmées, les fiches natives et les confirmations copiées d'un autre serveur. Vérifier aussi les combinaisons de sélection, indépendamment de Connectés.

Proposition soumise à validation avant modification du serveur ou des données. Aucun changement de code pendant cette revue.


## RC1 — Classement implémenté et marquage Maintenance

La colonne et le filtre utilisent la même expression SQL. Une confirmation pour le serveur courant donne « Migré », même si la fiche est marquée historique. En l'absence de cette confirmation, le marqueur historique de ce serveur donne « Non migré ». Les autres fiches sont « Natif ». La console transmet les cases cochées séparément. Le serveur applique leur union avant la limite des résultats et conserve migrated=1 pour les consoles précédentes. Aucune case cochée affiche toutes les catégories. Connectés conserve sa condition indépendante.

La confirmation met à jour le JSON padit_transition existant en préservant la provenance. L'inventaire ordinaire ne remplace pas ce champ serveur. Une mise à jour normale via waptupgrade conserve ainsi le classement de la fiche en gardant son UUID. Le moteur, le schéma PostgreSQL, le script de restauration à l'identique et les sources Inno restent inchangés.

### Préparer NewServ après restauration avec coexistence

1. Vérifier que la restauration est complète et relever l'UUID distinct effectif de NewServ dans la section [options] de waptserver.ini. Faire le marquage dans la base restaurée de NewServ après disponibilité du champ padit_transition et avant de laisser des clients écrire sur la cible. Pour une réexécution, effectuer le marquage pendant une fenêtre Maintenance sans écritures WAPT concurrentes.
2. Constituer une seule fois la liste de référence des fiches du dump restauré. Si la cible n'a encore reçu aucune inscription, exporter les UUID de la base restaurée. Exécuter avec le compte PostgreSQL de Maintenance et les mêmes paramètres de connexion que pour la restauration. Utiliser un dossier protégé adapté à l'installation. La commande refuse d'écraser une liste déjà créée.

```sh
umask 077
(
  set -C
  psql -X -v ON_ERROR_STOP=1 -d wapt -Atc 'COPY (SELECT uuid FROM hosts ORDER BY uuid) TO STDOUT' \
    > /chemin/prive/newserv-hosts-restaures.txt
)
```

Si NewServ a déjà reçu des inscriptions, constituer la liste depuis la table hosts du dump d'origine dans une restauration isolée ou depuis un relevé attesté de ce dump. Ne pas exporter la table hosts courante dans ce cas. Réutiliser le même fichier pour tous les rejouages sur NewServ.

3. Ouvrir psql sur NewServ avec `psql -X -v ON_ERROR_STOP=1 -v target_uuid='UUID_EFFECTIF_DE_NEWSERV' -d wapt`. Remplacer le chemin de la liste dans la commande copy et exécuter le bloc suivant.

```sql
BEGIN;
CREATE TEMP TABLE historical_hosts (uuid text PRIMARY KEY) ON COMMIT DROP;
\copy historical_hosts (uuid) FROM '/chemin/prive/newserv-hosts-restaures.txt' WITH (FORMAT text)
UPDATE hosts AS h
SET padit_transition =
    CASE WHEN jsonb_typeof(h.padit_transition) = 'object'
         THEN h.padit_transition ELSE '{}'::jsonb END
    || jsonb_build_object('historical_on_server_uuid', :'target_uuid'::text)
FROM historical_hosts AS source
WHERE h.uuid = source.uuid
  AND h.padit_transition->>'historical_on_server_uuid' IS DISTINCT FROM :'target_uuid';
COMMIT;
```

La commande ne crée aucune fiche et ne touche que les UUID présents dans la liste. Une confirmation existante conserve son état, sa cible et sa date. Avec la même liste et le même UUID cible, les fiches déjà marquées ne sont plus modifiées. Consigner le nombre de fiches traitées avant de rouvrir NewServ aux clients.

Validation ciblée : compilation console Win32 PASS dans une copie temporaire. Vérification statique PASS de l'ordre vertical des cases et des paramètres transmis. Les 16 combinaisons de sélection, avec et sans Connectés, ont passé le contrôle local du SQL généré par Peewee et évalué sur un jeu de données isolé sous SQLite avec extraction JSON adaptée. La syntaxe Python 2.7 et la fusion de la provenance lors d'une confirmation sont vérifiées. La procédure de marquage n'a pas été exécutée sur PostgreSQL. Aucun commit, push ni déploiement.


## W109-157B — Intégration locale des filtres RC1

W109-157B validé pour intégration locale sur release/1.8.3 après W109-157. Diff W109-157B-cumulative.diff et bundle W109-157B-incremental.bundle cumulant W109-157 et W109-157B depuis 8abf7d7464ca229bdc95baa462c416fbb8062e1a, dans PADIT-transfer. Les modifications locales SOGrid et les artefacts compilés sont exclus. Les validations acquises sont reprises sans nouvelle exécution. Aucun push, aucune reconstruction ni intervention sur les VM de qualification.


## W109-163C — Génération de transition depuis le dépôt et ergonomie RC1

La console demande uniquement l'URL historique, la validation des URL cibles du profil courant et le dossier d'export. Elle récupère waptagent.exe et waptagent.exe.inventory.json dans le dépôt configuré. Si le serveur n'a pas encore le fichier associé, le cache local existant reste utilisable uniquement si son inventaire correspond à l'empreinte de l'agent téléchargé. La vérification Authenticode, la référence PE signée et la compatibilité de l'inventaire sont contrôlées avant génération. En l'absence de paire valide, le message invite à générer préalablement un agent PADIT. La génération normale de l'agent publie désormais, quand il existe, son inventaire associé via le même endpoint upload_waptsetup. Le générateur utilise automatiquement wapttransition.exe installé avec la console et les certificats publics configurés pour le serveur, le dépôt et les paquets. En l'absence de CA HTTPS explicite, il utilise le bundle HTTPS standard et vérifie la connexion à la cible.

La barre et le bouton Interrompre sont ceux de la fenêtre « Chargement en cours... » existante. Le message est « Génération du paquet de transition en cours... ». L'interruption est vérifiée pendant le téléchargement et aux limites des phases de préparation, compression, signature et export. Une demande pendant une phase synchrone est prise en compte à son prochain point de progression. Avant l'export, elle laisse le dossier de destination sans paquet et supprime les fichiers temporaires. La fenêtre indique le résultat ou l'erreur. Aucun nouveau composant graphique.

Les trois filtres de transition restent verticaux, à droite des autres filtres d'état. L'action Outils reprend l'icône de génération de l'agent. Le libellé français « Générer un agent PADIT », le titre de la fenêtre et la confirmation finale sont alignés dans les ressources et catalogues de la console, sans changement des noms techniques. Les traductions française, allemande et polonaise sont renseignées. Les catalogues anglais et de référence utilisent la source anglaise.

Validation ciblée : quatre tests Python 2.7 PASS hors réseau pour récupération et signature, interruption avant export, inventaire absent et inventaire incompatible. Les deux tests de message passent après renommage. Contrôle PASS des trois contextes modifiés dans les cinq catalogues et compilation Win32 de la console PASS en copie temporaire. La publication réelle du fichier associé, le clic Interrompre dans la console et la génération complète restent à qualifier sur VM107. Le moteur, le protocole de migration et les sources Inno restent inchangés. Aucun commit, push ni déploiement.


## W109-163C — Intégration locale

Corrections d'ergonomie et libellés validés pour intégration locale sur release/1.8.3. Les exports W109-163C.diff et W109-163C-incremental.bundle sont destinés à Maintenance dans PADIT-transfer et partent de d406a388d8caf47a1fd8e90267076e067e2778e2. SOGrid et les artefacts compilés sont exclus. Validations acquises reprises sans nouvelle exécution. Aucun push, aucune reconstruction ni intervention sur les VM de qualification.


## W109-169A — Pont Pascal/Python, progression et icône de transition

Le build 7782 sur VM107 échouait après le choix du dossier, sur le Bureau comme dans C:\temp. La reproduction Win32 de l'appel exact avec le runtime 7782 a situé EVariantBadVarTypeError dans la conversion des paramètres nommés de Python4Delphi. L'instrumentation temporaire a montré un type Variant invalide pour mainrepo, traité après les expressions Unicode en ligne. Le générateur Python ne démarrait pas. L'action prépare désormais ses sept arguments dans des variables Variant locales avant l'appel. Les chaînes résultent du même décodage UTF-8. Aucune modification de Python4Delphi.

L'action ouvre la fenêtre partagée avec ShowLoadWait, déjà utilisée par le callback Python pour mettre à jour la barre et lire l'état d'Interrompre. La fenêtre est refermée dans le finally. Seule l'exception Python EWaptCancelled donne le message d'interruption. Les autres erreurs gardent leur type et leur message Python, et le pont continue de journaliser le traceback. L'icône du menu reprend le disque jaune de Vérification des mises à jour et affiche deux flèches horizontales blanches opposées.

Vérifications ciblées PASS : compilation Win32 de la console, transfert des sept arguments nommés avec chemin accentué dans une sonde Win32, mise à jour de la fenêtre affichée via le callback réel, clic sur Interrompre, remontée distincte de EWaptCancelled et de ValueError avec traceback. L'icône a été inspectée visuellement et les images existantes de la liste sont conservées. La reprise réelle de la génération sur VM107 reste à qualifier. Le moteur, le protocole et le générateur Python restent inchangés. Diff W109-169A.diff exporté dans PADIT-transfer pour validation avant commit. Aucun commit, push ni déploiement.


## W109-175C — Politique HTTPS, séquence native et qualification VM109

Le profil réel VM107 utilise [global] verify_cert=0 sans section [wapt]. Le générateur utilise wget et la session WaptRemoteRepo. Il applique la même politique à l'actualisation native de l'index. Le mode 0 conserve la désactivation choisie, le mode 1 reprend CARoot() de la console, et le mode chemin utilise le certificat configuré. Le réglage temporaire du dépôt est restauré après l'opération. Le profil de l'administrateur n'est pas réécrit. La confiance HTTPS embarquée reste distincte de la politique de transport. Elle provient des autorités existantes et, en mode 0, peut inclure les certificats publics déjà présents dans ssl/server. Aucun certificat reçu d'une session non vérifiée n'est adopté comme autorité.

Les sources préparées et les contrôles d'intégrité sont conservés. Le générateur signe les sources avec Wapt.sign_package puis construit le paquet avec Wapt.build_package. Les contrôles de l'archive restent avant son export local. La branche de publication inaccessible a été supprimée. Le paramètre publish reste refusé explicitement. La fenêtre et l'interruption coopérative restent inchangées.

Qualification réelle sur VM109 avec le runtime livré 7783 et le dépôt waptworm, en lecture seule. Modes 0 et chemin explicite : téléchargement de waptagent.exe 1.8.3.7783 et de son inventaire PASS. Mode 1 : le bundle standard de VM109 ne valide pas le dépôt. Le téléchargement des deux fichiers fonctionne avec la même valeur de profil 1 lorsque le bundle natif de test est le fichier CA existant de waptworm. Un essai avec un répertoire CA temporaire a échoué dans le runtime avec IOError(2), avant vérification Authenticode. L'annulation pendant le téléchargement en mode 0 a laissé le dossier d'export vide. Les essais réels ont émis uniquement des lectures.

Qualification finale bloquée par Authenticode avant la signature du paquet : Windows sous Codex retourne UnknownError pour l'agent 7783 signé, avec chaîne terminée par une racine non approuvée. Le moteur 7783 est Valid. Les deux téléchargements de l'agent ont le même SHA256 A9031EBB85AB3C2943CB864F945C93B4038AA2034EE4665983E34BC4CD0BD179, égal à celui déclaré dans l'inventaire. Aucun export réel signé avec cet agent n'a été produit. Il faut un agent apparié dont la chaîne Authenticode est déjà approuvée dans le contexte de qualification, ou exécuter la qualification dans un contexte où cette chaîne est approuvée. Aucun accès aux clés de Maintenance, modification de permissions ni modification du magasin de certificats.

Cinq tests ciblés PASS avec fixtures, dont export signé dans les trois modes, annulation avant export, nettoyage sur erreur de signature et absence de publication. Ces résultats ne remplacent pas la qualification réelle du paquet. Aucune reconstruction, modification du moteur, de Python4Delphi ou du protocole, aucun commit, push ni déploiement.


## W109-177 - Qualification de bout en bout sous Maintenance

Le dossier PADIT-transfer/W109-177-qualification contient le lanceur Qualifier-W109-177.ps1, le script qualifier.py et les deux sources de generation locales. Le lanceur utilise C:/padit-04-product-7783 et controle le SHA256 du moteur signe d'origine. Le profil de qualification existant est lu sans modification. Maintenance renseigne l'URL exacte du serveur historique avec le parametre -SourceServerUrl et utilise son certificat et sa cle habituels. Le depot cible est utilise en lecture seule. La qualification exige le telechargement reel de l'inventaire associe, verifie la signature avec WAPT et controle le contenu avant de livrer le .wapt et W109-177-result.json dans PADIT-transfer/W109-177-export-*.

La verification du lanceur PowerShell et le chargement du script avec le runtime 7783 ont reussi. Le PASS de bout en bout reste a obtenir sous Maintenance. Les validations de vendredi ne sont pas rejouees. Les magasins, permissions, binaires installes et moyens de signature restent en place. Aucun commit, push, build produit ni deploiement.



## W109-179B - Authenticode isole dans le generateur

PASS reel sous Maintenance avec le moteur signe 7783, le veritable agent 7783 et le certificat public WAPT 0790007d-20181217-150755 : PASS isolated Authenticode, ExitCode=0. L'essai acquis n'a pas ete rejoue.

Le generateur verifie l'agent telecharge puis sa copie d'assemblage via le meme mode isole. Le certificat personnel configure doit etre present dans les certificats WAPT autorises et permettre la signature de code. Le moteur conserve son controle Authenticode Windows et son empreinte approuvee independamment, option transition_engine_signer_sha256. L'inventaire et les controles du paquet sont conserves. Le dossier PADIT-transfer/W109-177-qualification contient la correction et le lanceur reutilise le pin approuve consigne dans W109-126-N5D7B en memoire si le profil ne le contient pas.

Le moteur livre 7783 embarque requireAdministrator. L'appel natif ne fonctionne pas avec un jeton standard (erreur Windows 740 deja constatee), et le manifeste externe de console livre declare asInvoker avec uiAccess. Aucun appel a RunAs n'est ajoute. Relancer la qualification complete depuis PowerShell Maintenance administrateur. La compatibilite avec une console non elevee reste bloquee par le manifeste du moteur. Aucun changement de moteur, protocole, magasin, commit, push ni reconstruction.



## W109-181A - Premier paquet de transition reel signe

PASS sous Maintenance sur VM109. Le generateur corrige a telecharge l'agent 7783 et son inventaire reel, controle Authenticode en mode isole, signe le paquet, verifie sa signature WAPT et exporte localement 0790007d-padit-transition_1.8.3.7783-1.wapt. SHA256 : 02891D88221F5DF119B07F8958C6D37E6A7553F75CBCBF240FFC879C1CD1FCE3. Le rapport confirme verify_cert=0 et l'absence de publication automatique. Preuves dans C:/Users/Public/Documents/PADIT-transfer/W109-177-export-20261207-100659-3be07936.

Reste a qualifier l'appel du verificateur depuis la console PADIT dans ses conditions normales d'utilisation, en particulier le niveau d'elevation effectif du processus. Le PASS sous Maintenance a ete obtenu en PowerShell administrateur.

Integration locale W109-176 et W109-180 sur release/1.8.3 depuis ebedc9af1015ca998877c7809c3deab938e9ba42. Exports W109-181.diff et W109-181-incremental.bundle dans PADIT-transfer. SOGrid et les artefacts de qualification sont exclus. Les validations acquises ne sont pas rejouees.


## W109-186 - Empreinte du moteur et parite de qualification

Le controle Windows Authenticode du moteur installe fournit son SHA256 et l'empreinte SHA256 DER de son signataire. Les deux valeurs sont comparees a celles de la copie d'assemblage. L'empreinte verifiee figure dans la politique WAPT authentifiee. Le verificateur isole et le certificat WAPT autorise restent utilises aux deux etapes pour l'agent. Le parametre transition_engine_signer_sha256 a ete retire du generateur et son injection a ete retiree du lanceur W109-177 dans PADIT-transfer. Le lanceur appelle le meme point d'entree avec les URL et le depot du profil, le dossier d'export, la confiance HTTPS et les moyens de signature Maintenance. Il utilise un terminal et son callback de mot de passe, sans ouvrir la console ni modifier le profil.

Tests cibles avec Python 7784 : PASS export signe avec profil sans empreinte et verification isolee aux deux etapes, rejet d'une copie moteur differente, et refus avant appel si Authenticode rejette le moteur. Ces tests utilisent des fixtures. La generation reelle avec le lanceur corrige et depuis l'interface reste a qualifier.

Binaires 7784 livres : le manifeste externe console declare asInvoker et uiAccess=true. Le moteur embarque requireAdministrator. Le lancement direct du moteur avec les options de processus du generateur et un jeton non administrateur reproduit Windows 740 avant l'execution de la commande. Une session deja elevee permet l'appel sans elevation supplementaire. Aucun changement de moteur, protocole ou magasins, aucun commit, push ni reconstruction.


## W109-188D - Qualification reelle du paquet 7784

PASS sous Maintenance. 0790007d-padit-transition_1.8.3.7784-1.wapt a ete genere, signe, verifie et exporte. SHA256 : 37240CF069A10BA05528149B18E3DCB1B8A91BDF91BDDA887A51D8F0A9828013. Preuves dans C:/Users/Public/Documents/PADIT-transfer/W109-177-export-20261207-110645-134f9922. Qualification non rejouee. Le fichier du paquet est inaccessible en lecture sous Codex.

## W109-189 - Manifeste asInvoker et controles des privileges

Le moteur Win32 declare asInvoker. La verification Authenticode isolee, --help et --version fonctionnent sans elevation. Le point d'entree verifie le groupe Administrateurs actif dans le jeton avec CheckTokenMembership avant tout handler de transition, y compris --verify-preparation. Les refus et les erreurs des commandes en lecture seule restent sur stderr. Les exceptions des handlers privilegies continuent a alimenter transition.log.

Compilation Win32 ciblee PASS. Avec le jeton standard Codex (integrite moyenne), --help et --version PASS, verification Authenticode de l'agent reel 7783 PASS et rejet du SHA256 incorrect PASS. Les dix commandes privilegiees donnent le refus explicite et ExitCode=1, avec stockage absent avant et apres. Le paquet 7784 n'a pas ete relu pour cet essai faute d'acces sous Codex. L'acceptation d'un jeton administrateur eleve et de SYSTEM, le refus avec un jeton administrateur filtre et l'execution des appels via WAPTService et le relais restent a qualifier dans ces contextes.

Diff W109-189.diff et moteur de qualification non signe W109-189-wapttransition-unsigned.exe exportes dans PADIT-transfer. SHA256 du moteur : B07835163EE37E3073D283BE98EA2F5795C99E002A7E7043B1BD24E63BEF89FD. Aucun commit, push ni reconstruction complete.


## W109-190 - Qualification des jetons du moteur W109-189

PASS utilisateur standard acquis. PASS administrateur eleve et PASS SYSTEM (SID S-1-5-18) sous Maintenance sur VM109. Le refus avec un jeton administrateur filtre reste a qualifier sur VM107. Les appels reels via WAPTService et le relais restent a qualifier pendant la migration sur VM103.

## W109-191 - Integration locale de W109-187 et W109-189

Integration sur release/1.8.3 depuis aecbf0700df910c54c6d8a58461fcaf05b108c27. Le generateur valide le moteur installe via Authenticode Windows, derive son empreinte et conserve les controles d'integrite et la verification isolee de l'agent. Le moteur asInvoker exige un jeton privilegie uniquement pour les commandes de transition. Exports W109-191.diff et W109-191-incremental.bundle dans PADIT-transfer. SOGrid et les artefacts compiles sont exclus. Aucune validation acquise rejouee, aucun push ni reconstruction.


## W109-196 - Authenticode et chemins Unicode dans la console 7785

Le TypeError est reproduit sous Python4Delphi Win32 avec la DLL Python 2.7.18 du produit 7785. La valeur Unicode ajoutee a une copie de os.environ etait rejetee par CreateProcess avant le lancement de PowerShell. Le generateur transmet maintenant le chemin comme litteral PowerShell echappe dans -EncodedCommand UTF-16LE et n'utilise plus PADIT_TRANSITION_VERIFY_FILE ni d'environnement personnalise. Le controle Authenticode est conserve.

Essais sous la sonde Python4Delphi : PASS chemins str, unicode, accentue, avec apostrophe et espaces, avec apostrophe typographique, et rejet d'un PE signe altere. PASS generation et export signes avec un dossier Unicode et apostrophe, avec depot, agent et verifications natives simules par le test existant. La qualification de bout en bout avec le depot et la cle reelle reste a executer sous Maintenance.

Rectification : les deux popups R6034 ont ete observees sur VM109 pendant les investigations, pas sur VM107 lors de l'echec de generation. Aucune attribution a l'appel qui levait le TypeError, car celui-ci echouait avant CreateProcess. Les comparaisons locales PowerShell n'ont pas reproduit R6034. Aucun changement de PATH, repertoire courant, DLL, Windows ou redistribuable.

Diff W109-196.diff exporte dans PADIT-transfer. Aucun commit, push ni reconstruction du produit.


## W109-198F - Generation reelle dans Python4Delphi et resolution du R6034

PASS sous Maintenance sur VM109. La sonde Python4Delphi Win32 avec Python 2.7.18 du produit 7785 et le generateur corrige a telecharge l'agent 1.8.3.7785 et son inventaire depuis waptworm, execute les controles natifs, signe avec la cle WAPT reelle, verifie la signature et exporte le paquet dans un dossier Unicode. Paquet 0790007d-padit-transition_1.8.3.7785-1.wapt, SHA256 D595E491D7F430A1518179389F04F85704F8673ECABD8F0C39279A27A1C0BF1B. Rapport : WAPT verified, publication none. Preuve : C:/Users/Public/Documents/PADIT-transfer/W109-196-export-été-20261207-121112-7b423d4a/W109-177-result.json.

Le R6034 reproduit provenait de la sonde, qui chargeait deux MSVCR90.dll. La console 7785 connectee sur VM107, au meme stade apres chargement de _ssl.pyd et pythoncom27.dll, ne chargeait que WinSxS 9.00.30729.9635. Le bootstrap de qualification active explicitement le manifeste de la console avant les imports. Le controle apres imports a confirme une seule MSVCR90.dll WinSxS et la sonde a termine sans popup R6034. Ce correctif concerne uniquement la sonde, hors integration Git, sans changement du produit ni du runtime.

## W109-199 - Integration locale de la correction Authenticode

Integration sur release/1.8.3 depuis f23e824e323ab8142a91cfafa570e3919f739702. Exports W109-199.diff et W109-199-incremental.bundle dans PADIT-transfer. SOGrid, la sonde et les artefacts compiles sont exclus. Aucune validation acquise rejouee, aucun push ni reconstruction.


## W109-209 - Identification native de l'installation du paquet de transition

Le deploiement reel 7786-1 depuis WAPT Community 1.8.2.7393 sur VM103 a atteint setup.install() puis echoue avant la preparation PADIT. Le logger historique n'impose pas RUNNING avant la premiere sortie du paquet. Le template identifie maintenant exactement une ligne par package_uuid, nom, version et PID, avec INIT ou RUNNING. Le controle au redemarrage exige toujours OK sur la ligne exacte, le meme paquet et la meme version.

PASS avec les runtimes locaux 7393 et PADIT 7786 sur des bases temporaires et avec le logger natif : INIT avant sortie, RUNNING apres sortie, refus d'identite non correspondante, refus d'ambiguite, nouvelle ligne apres ERROR, et controle strict OK au demarrage. Le snapshot historique reel sur ces bases, la lecture de la configuration du serveur source et les arguments remis au moteur ont ete verifies sans lancer le moteur ni le relais. Le test existant de preparation authentifiee passe avec les deux runtimes sur un paquet de test signe. Son ancienne assertion appelant le hook hors de tout contexte WAPT a ete retiree. Aucune autre incompatibilite 7393 observee dans cette partie du parcours. La preparation native, le relais et le redeploiement reel sur VM103 restent a qualifier. Aucun commit, push ni reconstruction.


## W109-217 - Verification WAPT apres import de setup.py

VM103, paquet 7787-1 : la ligne SQLite est franchie, puis WAPT 7393 refuse le setup.pyc genere nativement apres extraction et import. Le second controle du template utilise check_package_signature sur ce repertoire extrait. Le template ajoute temporairement uniquement setup.pyc a la racine a manifest_filename_excludes pour ce second appel et restaure la liste d'origine dans finally. Le controle natif du manifeste, des fichiers signes et des autres fichiers supplementaires est conserve.

Qualification locale PASS via Wapt.install_wapt() du veritable WAPT Community 1.8.2.7393. Le paquet de test utilisant le template complet a ete signe dans un processus distinct avec une cle de test. L'installateur reel 7783, son certificat public autorise et le moteur signe 7785 ont ete reutilises. Les processus d'installation ont vu le premier controle sans bytecode puis l'import natif produire setup.pyc. Le cas normal a franchi le second controle, les controles du paquet et des empreintes, le verificateur Authenticode isole reel, la collecte SQLite et du snapshot, puis la verification de l'URL source. L'appel --prepare-authenticated-payload a ete intercepte avant CreateProcess et ses arguments et son snapshot verifies. La programmation du relais n'a pas ete atteinte. Aucune autre incompatibilite 7393 observee sur ce segment.

PASS rejet d'un fichier supplementaire nested/setup.pyc et d'un fichier signe altere. PASS restauration de la meme liste d'exclusions apres succes et apres les deux exceptions. Les trois extractions temporaires ont ete nettoyees par WAPT. Limites : profil, SQLite et cle WAPT temporaires, pas de serveur reel, aucun staging effectif, aucun relais ni migration sur VM109. La preparation native et la suite restent a qualifier sur VM103. Diff W109-217.diff dans PADIT-transfer. Aucun commit, push ni reconstruction.


## W109-228 - Contrat du snapshot historique et reprise apres le premier redemarrage

VM103, paquet 7788-1 : PASS installation depuis scrab, remontee native OK et declenchement du relais au redemarrage. Le relais a revendique PRECHECK, desactive la tache et franchi le controle d'inactivite historique avant de lever Unknown object member: "install_dir". Le JSON ne contenait pas ce champ. Le controle SQLite OK dans le runtime historique et le demarrage de l'orchestrateur n'ont pas ete atteints. WAPTService est reste Running et l'agent 7393 en place.

Le template renseigne install_dir a partir de son argument existant, schema 1 conserve. La lecture directe GetJSON a corrompu les caracteres accentues et hors page ANSI dans la sonde. CheckRelayInactivity reutilise donc le parseur UTF-8 existant du snapshot. Aucun nouveau controle et aucune modification de la machine a etats. last_error reste null pour cette exception car elle est journalisee hors CommitState.

Qualification : un paquet de test signe en processus separe a ete installe via Wapt.install_wapt() du runtime reel 7393. Le moteur signe livre 7788 a effectue la verification Authenticode isolee reelle. Le snapshot transmis avant staging contenait les 15 champs du schema 1 et le repertoire d'installation natif attendu. Le staging n'a pas ete lance. La sonde Pascal liee aux unites deja compilees a teste le parseur partage, ResolvePath et RunLockedInstaller : chemins standard, accentue et hors ANSI exacts, dbpath relatif coherent lorsque Python et Pascal utilisent le meme repertoire de travail, et appel reel de --verify-package-ok dans 7393. RUNNING et version erronee refuses, OK exact accepte. Une configuration personnalisee combinant dbpath relatif et AppDirectory NSSM distinct reste hors de cet essai. Le moteur n'a pas ete reconstruit. Une seconde sonde a enchaine VerifyHistoricalPreparationIdle, via les unites natives deja compilees et le WAPTService reel en fonctionnement sur VM109, puis le parseur corrige et --verify-package-ok dans 7393. PASS, ExitCode=0, avec le snapshot issu de Wapt.install_wapt() et le statut OK positionne dans sa base de test. L'entree CheckRelayInactivity du relais reel, qui exige l'etat protege et un declenchement revendique, reste a qualifier sur VM103.

Abandon conditionnel compatible avec le PRECHECK revendique signale. Employer une copie authentifiee du moteur 7788 hors de l'arbre a archiver. Le moteur exige l'identifiant exact, le snapshot enregistre, les marqueurs concordants, une tache correspondante desactivee et inactive, aucune sauvegarde et aucun installer.pending. Laisser le moteur archiver puis deployer une nouvelle revision signee et attendre son OK sur scrab avant le prochain redemarrage naturel. Aucun acces ni changement VM103, aucun commit, push ni reconstruction.


## W109-237A / W109-238 - Confiance HTTPS a l'export et nouvelle version apres PRECHECK_FAILED

Sur VM103, 7789 a franchi le controle OK, le relais et le precontrole local, puis echoue sur /ping avec CERT_TRUST_IS_UNTRUSTED_ROOT (0x20). ManifestMatches et BundleMatches sont vrais. Le bundle compte 120 certificats et omet le certificat autosigne waptworm SHA256 DER C134809707C34CBC9FBdd56F9F7038C9C413EDDCAFB1036122BEEB5750AA6EAE. Les bundles historiques 7778 et 7785 qui le contiennent passent CheckHttps sur waptworm. Le bundle standard seul reproduit 0x20.

La generation d'agent reutilise le dossier natif utilisateur ssl/server de la console pour conserver le PEM valide via son controle HTTPS existant. En mode 0, le generateur de transition reutilise aussi ce dossier. Le profil de transport et les magasins Windows ne changent pas. Avant la signature et l'export, les sessions natives verifient les URL /ping et /Packages avec le PEM destine au paquet et exigent HTTP 200. Requetes HEAD reelles PASS sur waptworm avec le PEM approuve de 7785. Cinq tests Python 7789 PASS, dont concordance du PEM emballe, reutilisation du certificat utilisateur, refus avant signature et interruption. La fenetre console modifiee et l'export signe complet restent a qualifier.

Lors d'une nouvelle preparation authentifiee, le moteur peut archiver automatiquement une ancienne tentative revendiquee PRECHECK_FAILED avec le verrou et la routine existants. Il verifie le snapshot precedent et n'accepte qu'une version superieure du meme paquet de transition. Il exige l'absence de sauvegarde et d'installateur en suspens, conserve le controle de la tache et preserve les preuves dans l'archive. Aucune reprise en arriere-plan si la cible est temporairement indisponible. Une nouvelle version affectee par OldServ permet une nouvelle tentative lorsque la cible revient.

Le pilote Pascal isole compile. Son essai NTFS est bloque au moment de creer le stockage protege sous Codex (Win32 1307), avant l'archivage. Le scenario reel VM103 7789 en PRECHECK_FAILED puis installation d'une version superieure corrigee reste a qualifier avec le moteur signe a venir. Aucun changement de VM103, aucun commit, push ni reconstruction du produit ou du moteur livre.


## W109-241 / W109-242 - Archivage PRECHECK_FAILED qualifie sous Maintenance

W109-240A avait valide les cinq refus : meme version, version inferieure, autre paquet, sauvegarde presente, installateur en suspens. L'essai positif etait bloque par ValidateState, qui refusait preparation_archiving en PRECHECK_FAILED lors de la sauvegarde de l'intention. W109-241 aligne cette garde sur les deux etats admis par le parcours d'archivage. Les autres preconditions de l'archivage sont conservees.

W109-242 PASS sur VM109 sous Maintenance administrateur en stockage isole. L'essai positif a archive la tentative 1.8.3.7789-1 {7057F12C-2C8E-4EC4-93EE-4DA0277EF747} en PRECHECK_FAILED apres rejet HTTPS, avec les preuves inchangees, puis prepare 1.8.3.7790-1 {9A5DE4E9-9D32-4F02-8F59-FF3F411693E2} en PRECHECK. Le rapport confirme les SHA256 du journal, du snapshot, du manifeste et des marqueurs du relais archives. Preuves dans C:/Users/Public/Documents/PADIT-transfer/W109-240A-result-1aea6898d87742d4b2a9802b969ff92b. Les cinq refus acquis n'ont pas ete rejoues. Le deploiement reel sur VM103 reste a qualifier.

## W109-243 - Integration locale de W109-238 et W109-241

Branche release/1.8.3, base 588ff48926467bba9f0f8502ca4ceb868d52cb8b. Build attendu 7790. W109-243.diff et W109-243-incremental.bundle exportes dans PADIT-transfer. SOGrid, sondes et artefacts compiles exclus. Aucun push, aucune reconstruction ni intervention sur VM103.


## W109-249 - Diagnostic du verificateur Authenticode 7790 et preferences HTTPS

Sur VM107, le generateur 7790 signale Isolated Authenticode verifier refused the installer avec ou sans elevation apres correction de la confiance HTTPS. Cette exception Python masque le motif natif sur stderr. Sur VM109, l'agent 7790 reel de waptworm et son inventaire correspondent au SHA256 EC31AE91164319142D27E6F0ECA76AE38FAEAEC99F5FF4B10B649B906129E4F8. Le signataire est le meme certificat public WAPT autosigne 0790007d que pour l'agent 7785, SHA256 DER 1FD856F87E68B468839639287AA08E4413869C81D78E069CD6B1917CDD456734. Les deux agents ont une entree de certificat PE, un signataire et un certificat CMS, SHA256 et un horodatage RFC 3161. Les moteurs livres 7785 et 7790 valident l'agent 7790 sous Codex sans elevation. Le motif natif de l'echec VM107 reste a capturer avec son moteur et son profil actif. Script W109-249-authenticode.py dans PADIT-transfer; il ne signe ni ne publie.

Maintenance constate la meme erreur de verification HTTPS dans les preferences de WAPT Community 1.8.2.7393, apres recuperation du certificat. Observation compatible avec un comportement herite, sans attribution a OpenSSL 3.5.9 ou Lazarus 4.8. Le refus d'ecriture sans elevation est coherent avec le dossier ssl/server de Program Files en lecture pour les utilisateurs. Aucune correction des preferences engagee.


## W109-250 / W109-251 - Construction locale et export du paquet de transition

VM107, W109-250 : le moteur 7790 valide l'agent et son inventaire 7790 via le script autonome sans elevation. Le profil, les empreintes du moteur et de l'agent, et le certificat WAPT 0790007d concordent. Les dossiers observes par Syncthing correspondent a la seconde verification, pendant l'assemblage. Le generateur construisait sous la destination d'export. Le moteur 7790 reproduit ExitCode=1 avec un chemin UNC et stderr a local Windows drive path is required, avant la verification de la signature.

L'espace temporaire des entrees et de l'assemblage est choisi sur un volume fixe local. Les controles et la signature s'y executent. Seul le fichier WAPT final est copie vers la destination, avec creation exclusive et controle cooperatif de l'interruption pendant la copie. En cas d'exception, le fichier incomplet est supprime et le dossier de construction est nettoye. Les erreurs natives Authenticode conservent le code retour et la sortie du verificateur, dont stderr. Le moteur et ses controles restent inchanges.

Qualification VM109 avec le runtime 7790 : cinq tests cibles PASS couvrant export local, refus d'ecrasement, interruption pendant la copie, sortie native et nettoyage sur erreur de signature. Generation sur fixtures PASS vers un dossier local, un UNC SMB de boucle locale et un lecteur reseau temporaire, depuis un certificat public et une cle WAPT de test chiffree reellement lus sur UNC par les methodes WAPT natives. Dans les trois cas, les deux appels au verificateur utilisaient des fichiers locaux, la destination etait vide avant le transfert, et le seul fichier final a ete signe et verifie nativement par WAPT. Les telechargements et le verdict Authenticode etaient simules dans ces trois essais. Le lecteur a ete retire. La generation avec les cle et depot reels dans la console VM107 reste a qualifier.

Diff W109-251.diff exporte dans PADIT-transfer. Aucun commit, push ni reconstruction du produit ou intervention sur VM103.

## W109-260 - Assemblage Windows 7791 et reprise native sur VM103

VM103, qualification reelle 7791 : generation console VM107, import sur WAPT historique, archivage automatique de PRECHECK_FAILED, nouvelle preparation, relais au redemarrage, HTTPS, sauvegarde, Inno, validation locale et COMPLETED acquis. UUID et paquets historiques conserves. Enregistrement waptworm acquis a 10:06:45, heure locale. Restent en echec : affichage Natif, hosts.padit_transition NULL, joignabilite Socket.IO, sauvegarde et staging non purges, migration.json absent.

Le constructeur copie le runtime autonome, puis synchronise les fichiers produit depuis le commit. common.py etait omis de cette liste. Le common.py du produit 7791, du runtime autonome et de WAPT 7393 local sont identiques (SHA256 400268948E5B2619218BF5D4EC65C328D7D4B4B03C7ECD0F7F45AB794C51CA4F); service.py et waptservice_socketio.py correspondent au depot. Le common.py du commit 8cd2299c4860ae3bc49d6570e2a3cfb59416d1ad definit Wapt.finalize_migration et Wapt.migration_id. L'assemblage synchronise maintenant common.py et supprime le common.pyc herite dans le seul repertoire de sortie. Runtime autonome inchange.

Audit par chemin des 141 fichiers texte produit suivis par Git presents dans l'assemblage 7791 (sources et recettes/configuration, hors dependances et binaires). Apres normalisation CRLF, seul common.py differe parmi les sources comparees. revision.txt differe aussi et correspond a la revision 8cd2299c generee par le constructeur. Aucune autre correction engagee.

### Reprise ciblee VM103, apres validation Maintenance uniquement

Operation sous PowerShell administrateur. Elle remplace le seul module incoherent, sans relancer le paquet ou le relais ni modifier la configuration, les certificats, la base SQLite, le plan ou les preuves de transition. Conserver le module retire hors de l'arbre d'installation. Le service peut automatiquement supprimer la sauvegarde et le staging des qu'il recoit l'acceptation de l'inventaire complet. Si ces preuves doivent etre examinees avant la purge, le faire avant de reactiver le service.

```powershell
$ErrorActionPreference = 'Stop'
$app = 'C:\Program Files (x86)\wapt'
$transition = Join-Path $env:ProgramData 'PADIT\Transition'
$source = 'C:\Users\Public\Documents\PADIT-transfer\W109-260-common-7791.py'
$module = Join-Path $app 'common.py'
$expected = '8EE154FBB3D9BBF2886842F032678C43AFBC4C400A5D6417BC73D32878E1B6B7'
$historical = '400268948E5B2619218BF5D4EC65C328D7D4B4B03C7ECD0F7F45AB794C51CA4F'
$state = Get-Content -LiteralPath (Join-Path $transition 'state.json') -Raw | ConvertFrom-Json
if ($state.state -ne 'COMPLETED' -or -not $state.local_install_verified -or $state.finalizing) {
    throw 'Etat inattendu. Arreter et examiner les preuves.'
}
if ((Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash -ne $expected) {
    throw 'Empreinte du common.py correctif inattendue.'
}
if ((Get-FileHash -LiteralPath $module -Algorithm SHA256).Hash -ne $historical) {
    throw 'Empreinte du common.py installe inattendue.'
}
$state | Select-Object transition_id, state, local_install_verified
(Get-Service WAPTService) | Select-Object Name, Status
$copy = Join-Path $env:LOCALAPPDATA ('W109-260-common-7393-' + [guid]::NewGuid().ToString('N') + '.py')
Copy-Item -LiteralPath $module -Destination $copy
if ((Get-FileHash -LiteralPath $copy -Algorithm SHA256).Hash -ne $historical) {
    throw 'La copie du module retire ne correspond pas a l original.'
}
Stop-Service WAPTService
(Get-Service WAPTService).WaitForStatus('Stopped', [TimeSpan]::FromSeconds(30))
Copy-Item -LiteralPath $source -Destination $module -Force
foreach ($name in 'common.pyc', 'common.pyo') {
    $cache = Join-Path $app $name
    if (Test-Path -LiteralPath $cache -PathType Leaf) { Remove-Item -LiteralPath $cache -Force }
}
if ((Get-FileHash -LiteralPath $module -Algorithm SHA256).Hash -ne $expected) {
    throw 'Empreinte incorrecte apres copie. Laisser le service arrete et examiner.'
}
Start-Service WAPTService
(Get-Service WAPTService).WaitForStatus('Running', [TimeSpan]::FromSeconds(30))
```

Le service relit state.json en COMPLETED et programme l'inventaire natif complet signe. Le serveur inscrit la provenance si les quatre blocs requis sont appliques. Le client enregistre localement leur acceptation, puis lance la cloture native avec le service actif. Ne pas lancer le moteur de cloture manuellement. Verification de bout en bout : meme UUID, fiche Migré, provenance confirmee pour le serveur cible et le meme transition_id, journal FINALIZED, migration.json dans ProgramData et backup/staging absents ou vides. En cas d'echec avant acceptation, garder state.json et la sauvegarde pour le diagnostic. Ce parcours peut qualifier la provenance et le nettoyage a partir de la tentative existante. Il ne qualifie pas le futur installateur corrige. Aucune commande executee sur VM103.

### Socket.IO, collecte en lecture seule

Les refus de 10:06:26 et 10:06:27 precedent l'enregistrement de 10:06:45. Le client Socket.IO est independant du planificateur qui journalise l'AttributeError. Les deux versions de get_auth_token sont identiques. Collecter avant le redemarrage du service pour distinguer la reprise spontanee de l'effet d'un redemarrage. Consulter waptservice.log et ses rotations (dossier log sous l'installation par defaut ou chemin reel des parametres NSSM). Rechercher apres 10:06:45 : demande de jeton, message Websocket connect params, refus/exception avec delai de relance, ou Socket IO listening. Les lignes Websocket token peuvent contenir un secret et doivent etre censurees avant partage.

```powershell
$nssm = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\WAPTService\Parameters'
@($nssm.AppStdout, $nssm.AppStderr) | Where-Object { $_ } | Sort-Object -Unique | ForEach-Object {
    $log = [Environment]::ExpandEnvironmentVariables($_)
    Get-ChildItem -LiteralPath (Split-Path -Parent $log) -Filter ((Split-Path -Leaf $log) + '*') -File |
        Select-String -Pattern 'get_websocket_auth_token|Websocket connect params|Websocket token:|Socket.IO listening|Socket IO Stopped|Starting socketio|Unable to get auth token|403|401' |
        ForEach-Object {
            '{0}:{1} {2}' -f $_.Filename, $_.LineNumber, ($_.Line -replace '(Websocket token:).*', '$1 [masque]')
        }
}
```

Sur waptworm, relever les entrees d'acces de VM103 a partir de 10:06:45 pour get_websocket_auth_token, la connexion Socket.IO (ressource effective de la console/du service) et update_host, en conservant heure, fuseau, methode et statut et en masquant les parametres sensibles. Verifier aussi les motifs de refus applicatifs, un HTTP 200 ne garantit pas la delivrance du jeton. L'absence de nouvelle demande, un jeton refuse ou une connexion refusee apres remise du jeton orientent vers trois etapes distinctes. Joignabilite a qualifier separement.

Qualification locale limitee a la comparaison de fichiers, au parseur PowerShell du constructeur et a la verification du diff. Aucun commit, push, build produit ni intervention VM103.

## W109-263 - Cloture native de la migration 7791

VM103, W109-262B/C PASS apres installation du common.py du commit 7791 et redemarrage : agent joignable, pastille verte, statut Migré, inventaire et paquets historiques conserves, reprise des taches normales et disparition de l'AttributeError. La cloture echoue toutes les dix secondes pour {C34E93C5-ABCD-4262-960A-68A8CCAA3DB7} sur Unexpected fields in state document. state.json, backup et staging restent presents; migration.json absent.

Le validateur reconnaissait finalizing=true en COMPLETED, mais ne le comptait pas dans le nombre de champs admis. La correction ajoute uniquement ce champ au comptage. Le rejet des champs inconnus, l'exigence COMPLETED et la valeur true sont conserves. Save valide et persiste l'intention avant toute suppression; le rollback refuse une intention deja persistante. W109-260 reste inclus dans le diff.

Qualification Win32 sous FPC 3.2.2 : compilation ciblee du moteur PASS (sans build produit). Cinq cas PASS dans le validateur Pascal compile, sur un COMPLETED de forme representative de VM103. L'unite de test temporaire expose uniquement la procedure Validate pour l'appeler directement depuis la sonde, avec le meme corps que celui du moteur. COMPLETED sans intention et avec finalizing=true acceptes; finalizing=false et VERIFYING avec finalizing=true refuses; champ inconnu refuse. Aucune sonde integree. Le moteur de serie impose le stockage de production et WAPTService Running pour la cloture; il refuse le stockage isole. La cloture integrale et sa reprise interrompue restent a qualifier sur une VM de test dediee, avec son propre stockage de production et son relais prealablement revendique et desactive. Aucun moteur de test ne doit ecrire dans le stockage de production de VM109. Sur cette fixture, retenir un fichier de staging ouvert sans partage de suppression pour interrompre la purge apres persistance de finalizing; verifier la fermeture du rollback avec le mecanisme natif, liberer le fichier et relancer la cloture. Verifier FINALIZED, la conservation de la provenance et l'absence de fichiers restants. Ne pas simuler l'interruption sur VM103.

### Remplacement cible VM103 apres validation Maintenance

Utiliser le moteur corrige signe via la chaine Authenticode habituelle, avec SHA256 du fichier signe communique par Maintenance. Verifier sa signature, le signataire produit attendu et le SHA256 avant installation. Le binaire de compilation fourni porte le suffixe unsigned et ne doit pas etre installe sur VM103 tel quel.

En PowerShell administrateur, verifier en lecture seule que state.json indique COMPLETED, local_install_verified renseigne et transition_id {C34E93C5-ABCD-4262-960A-68A8CCAA3DB7}. Relever l'etat de backup/staging et l'absence de migration.json. Copier le moteur installe dans un dossier de preuves hors de Program Files et de ProgramData/PADIT/Transition. Arreter WAPTService et attendre Stopped pour eviter une relance concurrente. Copier uniquement le moteur signe vers C:/Program Files (x86)/wapt/wapttransition.exe et reverifier le SHA256 en place. Demarrer WAPTService. Le service utilise l'acceptation d'inventaire deja acquise et relance automatiquement --finalize-local-transition pour le meme GUID. Laisser le service appeler le moteur; ne pas relancer le relais, l'installateur, le paquet ou le rollback. Une relance du service peut declencher la purge definitive immediatement.

Criteres PASS VM103 : FINALIZING puis FINALIZED dans transition.log, migration.json en COMPLETED avec le meme GUID et finalizing=true, state.json absent, backup et staging vides ou absents, VM103 toujours Migré et joignable, sans repetition de Unexpected fields in state document. Conserver les journaux et la provenance. Aucune commande executee sur VM103.

## W109-264A/B/C/D - Cloture reelle qualifiee sur VM103

PASS sous Maintenance avec common.py du commit 7791 et le moteur corrige signe Thouet Software. Apres redemarrage du service, inventaire natif accepte, classification Migré et joignabilite obtenues. W109-260 et W109-263 sont valides sur ce parcours reel.

Transition {C34E93C5-ABCD-4262-960A-68A8CCAA3DB7} : FINALIZING a 09:51:15.695Z, FINALIZED a 09:51:17.039Z. migration.json conserve le meme identifiant; state.json absent; backup et staging a 0 element chacun. Aucune modification manuelle de state.json, aucun ajout de certificat au magasin Windows et aucune migration rejouee.

Restent a qualifier : migration integrale avec le futur build 7792 sans intervention manuelle; reprise apres interruption de la finalisation; rollback reel; joignabilite automatique sans redemarrage supplementaire. La cause initiale du defaut Socket.IO n'est pas etablie. La joignabilite observee apres redemarrage ne valide pas la reconnexion automatique.

Integration consolidee W109-260/W109-263 sur release/1.8.3 depuis 8cd2299c4860ae3bc49d6570e2a3cfb59416d1ad. Export du diff et du bundle incrementaux W109-264 dans PADIT-transfer. Aucun push ni build complet.

---

## W109-273J — Checkpoint du 8 décembre 2026

### Référence officielle

- Branche : release/1.8.3
- Commit produit : 4b703bc376f29268f51f1175ea016f665832404a
- Build Windows : 1.8.3.7793
- Serveur Debian 12 : 1.8.3.7793
- Dépôt Codex synchronisé sur 4b703bc3.
- SOGrid local et artefacts de compilation préservés.

### Qualification du 7792

- VM102 et VM104 : migration et finalisation automatiques PASS.
- Joignabilité Socket.IO : FAIL.
- Ne pas refaire les validations déjà acquises.

### Correction Socket.IO — W109-269

- Correctif intégré dans 4b703bc3.
- 12/12 tests isolés PASS.
- Renouvellement automatique des jetons observé sur VM106.
- Connexion effective et reconnexion réelle restant à qualifier.
- Correctif conservé.

### Qualification du 7793 — W109-271

VM105 :
- Installation Inno réussie.
- Blocage en VERIFYING.
- Tray PADIT 7793 lancé par Explorer lors d'une ouverture RDP.
- Cause : raccourcis historiques Common Startup encore actifs.
- Service WAPT arrêté, sauvegarde vérifiée conservée.

VM106 :
- Installation et vérification locale PASS.
- Etat COMPLETED, service actif, finalisation absente.
- Enregistrement refusé pour conflit d'identité cryptographique.
- UUID identique, mais clés historiques et cible différentes.
- Refus sécurisé conforme au mécanisme de protection.

### Décision RC1 concernant VM106

ABANDON du chantier des autorisations collectives.

Le scénario VM106 n'est pas représentatif du parc de production,
dont la base cible proviendra de la restauration de la base historique.

- Aucun développement relatif aux autorisations collectives.
- Aucun changement de la politique d'enregistrement classique.
- Conservation de allow_unauthenticated_registration=True.
- Conservation des protections cryptographiques de transition.
- Conflits exceptionnels à documenter.
- Ne pas rouvrir ce chantier pour RC1.

### Correction Startup — W109-273A à I

Solution retenue :
- Sauvegarde indépendante des raccourcis Common Startup.
- Tâche temporaire SYSTEM sur événement USER32 1074.
- Suspension des raccourcis à l'arrêt, pas au déploiement.
- Fonctionnement historique préservé avant extinction.
- Vérification de la suspension complète au démarrage.
- Report sans consommation du relais si preuve incomplète.
- Report également en cas d'expiration du verrou.
- Aucune suspension tardive avant Inno.
- Attente bornée des processus existants : 60 secondes.
- Restauration après réussite, abandon ou rollback réussi.
- Issue terminale durable avant republication.
- Republication idempotente et récupérable.
- Aucune GPO, ACL supplémentaire ou modification des exécutables.

Diff final NON INTEGRE :

W109-273I.diff
Taille : 64534 octets
Fichiers : 11
SHA256 :
D48CD7EBD10516AC95F46743F0132A3B17DD1975F8AFA94A7CA5DE0B646ED553

Emplacement :
C:\Users\Public\Documents\PADIT-transfer\W109-273I.diff

W109-273H.diff conservé comme sauvegarde intermédiaire.

Tests Codex :
- Compilation Win32 ciblée PASS.
- 5 scénarios natifs Startup PASS.
- 5 tests Python PASS.
- git diff --check PASS.
- git apply --reverse --check PASS.

Limites restant à qualifier :
- Sauvegarde protégée : Win32 1307 sous Codex.
- Déclenchement réel de la tâche SYSTEM à l'arrêt.
- Report suivi d'un deuxième redémarrage.
- Contention réelle du verrou.
- Arrêt annulé pouvant laisser les raccourcis suspendus.
- Ouvertures de session simultanées.
- Windows 7 SP1.
- Reprise depuis un état terminal sur stockage protégé.

### Reprise jeudi 10 décembre 2026 — W109-274A

1. Récupérer W109-273I.diff depuis PADIT-transfer.
2. Appliquer le diff et qualifier sous Maintenance.
3. Vérifier notamment le test VerifyProtectedBackup.
4. Qualifier le mécanisme de tâche planifiée à l'arrêt.
5. Intégrer et pousser le correctif après validation.
6. Construire le produit 1.8.3.7794.
7. Rejouer les migrations depuis les snapshots VM105 et VM106.
8. Utiliser une identité cible cohérente pour VM106.
9. Valider FINALIZED, Migré et joignabilité automatique.

Snapshots VM105 et VM106 disponibles.
VM102, VM103 et VM104 conservées pour les autres qualifications.

Ne pas refaire les investigations W109-271 à W109-273.
Ne pas rouvrir les autorisations collectives.
Ne pas ajouter de complexité préventive.
Privilégier les qualifications réelles et la simplicité.

### Autres acquis RC1

- Robustesse PostgreSQL et Unicode déjà corrigée : 7538c6a9.
- Tests de non-régression associés : 60/60 PASS.
- Qualification opérationnelle restante, pas de nouveau développement.
- Périmètre RC1 inchangé.

Fin de journée : développement gelé.
Prochain chantier : W109-274A.

---

## W109-274 à W109-282 — Qualification Windows du 10/12/2026

### Référence officielle validée

- Branche : release/1.8.3
- Commit produit : 1c5b6399c95048934644172271c56ec2ac9938a0
- Version : PADIT Community 1.8.3.7796
- Serveur : Debian 12 Bookworm, waptworm
- Windows : x86, runtime existant inchangé
- Setup Windows signé : 39762184 octets
- SHA256 :
  A0F9EF42FAF46831CF24A92D667685886FE99133A70A39AED7650BF5779FACCE
- DEB serveur et setup 7796 construits et installés.
- Services waptserver, nginx et postgresql actifs.
- Configuration serveur inchangée.

### Suspension des raccourcis Startup historiques

Objectif : empêcher le lancement concurrent du tray et de session-setup
pendant la migration Windows.

W109-274 :
- Tests natifs Startup sous Maintenance administrateur : 8/8 PASS.
- Sauvegarde NTFS protégée : PASS.
- Équivalence des chemins courts 8.3 et longs : PASS.
- Restauration après interruption et idempotence : PASS.
- Qualification réelle du déclencheur USER32 1074 sur VM109 : PASS.
- Tâche de qualification supprimée, preuves conservées.

W109-275 / W109-277 :
- Commit 041728b117ed54c6bfc90e02cbabfe2c8eb84403.
- Build 7795.
- Deux tentatives de migration sur VM101 différées.
- La tâche USER32 1074 démarre, mais sa bonne exécution
  avant extinction de Windows n'est pas garantie.
- Première tentative : SCHED_S_TASK_TERMINATED (0x41306).
- Le report préserve l'installation et le service historiques.
- Mécanisme USER32 1074 abandonné pour la RC1.

### Architecture Startup définitive retenue pour la RC1

W109-279 :
- Suspension immédiate des raccourcis à la fin du déploiement
  du paquet de transition, avant armement du relais.
- Sauvegarde et vérification de la suspension.
- Maintien du service WAPT historique jusqu'au redémarrage.
- Vérification au démarrage avant engagement de la migration.
- Restauration après succès, abandon ou rollback.
- Suppression du déclencheur USER32 1074 et du code associé.
- Compromis accepté : le tray et session-setup ne sont plus
  lancés automatiquement lors des nouvelles ouvertures de
  session entre le déploiement et le redémarrage.
- Les processus déjà lancés ne sont pas arrêtés par cette suspension.

Diff W109-279A :
- 5 fichiers modifiés.
- 33 insertions, 152 suppressions, réduction nette de 119 lignes.
- SHA256 :
  385C54990FDF2B00E03ACF410D3A5ADD432348848DA2673409594785CCD6A958
- Compilation ciblée Win32 : PASS.
- Tests Python : 6/6 PASS.
- Tests du relais : 8/8 PASS.
- Tests Startup sous Maintenance administrateur : 8/8 PASS.
- Win32 1307 en session non élevée : problème de privilèges,
  pas une régression démontrée du moteur.

Commit officiel intégré et poussé :
1c5b6399c95048934644172271c56ec2ac9938a0

### W109-282 — Premier essai 7796 sur VM101

- Suspension Startup franchie.
- Relais consommé.
- Échec : Historical WAPT service is not stable.
- WAPTService en état PAUSED, supervisé par NSSM.
- Le processus Python historique échoue sur :
  ImportError: No module named requests.
- Répertoire lib/site-packages entièrement absent.
- Transition restée en PRECHECK.
- Installation PADIT non commencée.

Après restauration du snapshot :
- site-packages présent.
- Import requests 2.26.0 : PASS.
- WAPTService Running.
- Aucun état de transition existant.

La console historique proposait simultanément :
- waptupgrade 1.8.2.7393-16.
- padit-transition 1.8.3.7796-1.
- Paquet machine.

Hypothèse principale : réinstallation historique waptupgrade
concomitante, potentiellement interrompue par le redémarrage.

La responsabilité exacte de waptupgrade dans la disparition
de site-packages lors du premier essai n'est pas formellement
démontrée.

### W109-282 — Observation réelle de fullwaptupgrade

Le 10/12/2026, heures locales :

13:31:13 : création de la tâche fullwaptupgrade.
13:31:18 : lancement de c:\windows\temp\waptdeploy.exe.
13:32:00 : suppression de la tâche fullwaptupgrade.
13:34:13 : événement de fin d'action waptdeploy.exe, code retour 0.

Conclusion démontrée :
L'absence de la tâche planifiée ne suffit pas à garantir
la fin de la mise à niveau historique.

Après cette exécution :
- Runtime historique intact.
- requests 2.26.0 importable.
- WAPTService Running.
- Dépendances du paquet machine conservées.
- Déploiement du paquet de transition effectué séparément,
  après la fin de waptupgrade.

### W109-282P/Q/R — Migration nominale 7796 : PASS

VM101, UUID E49FDFFF-2589-461F-ADF1-0CFDF214FB17.

Avant redémarrage :
- Paquet de transition préparé.
- Runtime Python historique intact.
- WAPTService Running.
- Deux raccourcis Startup absents.

Chronologie UTC du 10/12/2026 :
12:38:33 PRECHECK.
12:38:39 Préparation authentifiée terminée.
12:40:35 Relais consommé.
12:40:37 Paquet historique OK et WAPT idle.
12:40:40 Contrôles locaux PASS.
12:41:01 PREPARED.
12:41:17 BACKUP_IN_PROGRESS.
12:44:27 BACKUP_VERIFIED.
12:45:42 INSTALLING.
12:46:42 Résultat durable de l'installateur enregistré.
12:46:44 VERIFYING.
12:50:08 Publication locale vérifiée.
12:50:37 COMPLETED.
12:51:23 FINALIZING, rollback closed.
12:51:25 FINALIZED, données temporaires supprimées.

Durée du relais à FINALIZED : environ 10 min 50 s.

Validation finale :
- Console PADIT : Migré.
- Console PADIT : Joignable OK.
- UUID conservé.
- Paquets historiques visibles dans l'inventaire.
- WAPTService Running.
- Raccourci tray restauré.
- Raccourci session-setup restauré.
- state.json absent.
- migration.json présent.
- backup : vide.
- staging : vide.

Aucune intervention manuelle après redémarrage.
Aucun redémarrage supplémentaire.
Aucun redémarrage manuel du service.
Aucune remontée forcée d'inventaire.

Le build 7796 devient la référence de migration nominale
validée. Il ne constitue pas encore une validation globale RC1.

### W109-283 — Cohabitation avec waptupgrade (prioritaire RC1)

Sécuriser la migration en présence d'une mise à niveau
de l'agent WAPT historique.

Exigences :
- Détecter la tâche fullwaptupgrade.
- Détecter une mise à niveau encore active après suppression
  de cette tâche, notamment waptdeploy.exe et son installateur.
- Examiner également le risque de réinstallation historique
  concomitante au déploiement du paquet de transition.
- Attente bornée à cinq minutes uniquement si nécessaire.
- Poursuite immédiate si aucun conflit n'est détecté.
- Si le conflit persiste, différer la migration sans consommer
  irréversiblement le relais.
- Préserver l'installation historique et ses possibilités
  de reprise.
- Ne pas considérer un runtime incomplet comme un service
  historique sain ou inactif.
- Ne jamais interrompre ni supprimer arbitrairement waptupgrade.
- Ne pas imposer le retrait des dépendances waptupgrade
  des paquets machines.
- Réutiliser les mécanismes existants.
- Aucune nouvelle infrastructure sans nécessité démontrée.
- Journalisation explicite des conflits et reports.
- Privilégier une correction minimale et maintenable.

Attention : une attente après redémarrage ne peut pas réparer
une installation historique déjà interrompue avant celui-ci.
Le risque avant redémarrage doit également être étudié.

### Qualifications restantes avant RC1

- W109-283 : cohabitation avec waptupgrade.
- Rollback réel.
- Reprise après interruption.
- Migration suivie d'un waptupgrade PADIT puis désinstallation.
- Transitions successives A vers B vers C à version identique.
- Marquage historique et reprise après sinistre.
- Windows 7 SP1 / Server 2008 R2.
- Qualification opérationnelle de la robustesse PostgreSQL.
  Correctif existant : 7538c6a9, tests déjà validés.
- Migration en présence d'Apex One.
- Scénario avec vérification HTTPS de l'agent activée.

### Infrastructure et maintenance

- Conserver VM101 migrée en 7796 et son snapshot historique.
- Ne pas créer de nouvelles VM de qualification sans nécessité.
- VM109 : espace disque limité.
- Nettoyage Codex du 10/12/2026 : gain net de 157,6 Mio.
- Prévoir un nettoyage conséquent des anciens worktrees,
  produits compilés et répertoires Lazarus PCP.
- Préserver BuildKit, outillage, runtime validé, dépôts,
  travaux locaux et preuves utiles.
- Simplification des constructeurs maintenue dans la roadmap.

### Point de reprise

Prochain chantier : W109-283.
Base officielle produit : 1c5b6399.
Build nominal de référence : 1.8.3.7796.
Ne pas refaire les validations déjà acquises.

## W109-292 — Simplification radicale de la transition (2026-12-11)

### Integration

- Reference historique : 560bce2d / build 1.8.3.7799.
- Etudes W109-290A/B : PASS.
- Implementation W109-291A et corrections W109-291B.
- Diff cumulatif : W109-291B.diff.
- SHA256 : D42BEEA01BEEF67DC78AAB4DABF73094C25A9C52F835092D4A9470452D260976
- Commit officiel : 70ad7903.
- Integration et push : PASS.
- 30 fichiers, 1108 ajouts, 15554 suppressions.

### Architecture retenue

- wapttransition.exe autonome et simplifie.
- Installation Inno classique, inspiree de waptupgrade.
- Une seule tache ONSTART sous SYSTEM.
- Aucune modification de waptexit, des GPO ou des raccourcis.
- Conservation des donnees et de l'identite historiques.
- Authentification du paquet et verification de l'installateur.
- Trois tentatives d'installation au maximum.
- Trois reprises d'enregistrement au maximum.
- Une tentative par demarrage naturel.
- Report sans consommation de tentative si waptupgrade actif.
- Rearmement par redeploiement du meme paquet authentifie.
- Aucun rollback ni sauvegarde integrale.
- Journalisation locale et conservation des donnees en cas d'echec.

### Qualification

- Compilation ciblee Win32 et tests Codex : PASS.
- Migration reelle du nouveau moteur : a qualifier.
- VM101 conserve une ancienne preparation 7799 bloquee.
- Construction produit suivante sans reconstruction du runtime.

### Post-RC1

- Reporting et supervision centralises cote serveur.
- Alertes administrateur par mail.
- Detection des postes sans connexion ou inventaire recent.

### Principe directeur

Privilegier les mecanismes natifs WAPT, la simplicite,
la rapidite et la maintenabilite.
Traiter les echecs par des nouvelles tentatives plutot
que par une architecture transactionnelle complexe.
