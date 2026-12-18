# PADIT Community — Transition of WAPT Community agents

[Français](TRANSITION.fr.md) | [Home](README.md)

This guide describes the gradual transition of Windows computers already running WAPT Community to PADIT Community 1.8.3 RC1. It complements the [server migration guide](WAPT_DR_DEBIAN10.md) and the [installation guide](INSTALL.md).

Target agent **1.8.3.7812** (`release/1.8.3`, `407c3682`).

The objective is to preserve computer identities and assignments without requiring manual reinstallation of each agent or a forced restart of the fleet.

## 1. General principle

The two infrastructures coexist during migration:

| Infrastructure | Role |
|---|---|
| Legacy WAPT Community | Continues to manage computers that have not migrated and distributes the transition package. |
| Target PADIT Community | Hosts the restored data, provides the customized agent and receives migrated computers. |

The transition package is created and signed in the PADIT console, then imported and deployed from the legacy WAPT console. Its installation prepares the computer locally. The agent upgrade takes place at the next natural Windows startup. The engine then confirms registration with the target server.

Do not confuse this package with the usual `<prefix>-waptupgrade` package intended for a conventional agent upgrade. The transition also changes the server to which the agent belongs.

## 2. Prerequisites

- Operational legacy WAPT Community 1.8.2 infrastructure; tested reference scenario: 1.8.2.7393.
- PADIT RC1 server installed on Debian 12, with historical data restored and checked according to the server migration guide.
- PADIT console and legacy WAPT console accessible to the administrator.
- DNS resolution and network access from computers to both infrastructures during coexistence.
- Package-signing certificate authorized by the legacy agents and corresponding private key available on the administration workstation that signs the transition package.
- PADIT agent customized for the target, correctly generated and published.
- Pilot Windows computer with a functioning legacy agent. Choose a non-critical computer first.

The project targets Windows 10 and 11 with x86 binaries. Testing did not cover every edition and version. Earlier Windows versions are outside RC1 qualification. The x86 binaries also run on the tested x64 systems. Native Windows x64 and Unix agents and other WAPT editions are out of scope.

### 2.1. Prepare server addresses

Example used in this guide:

| Parameter | Fictional example |
|---|---|
| Legacy server | `https://wapt.example.org` |
| Legacy repository | `https://wapt.example.org/wapt` |
| Target server | `https://padit.example.org` |
| Target repository | `https://padit.example.org/wapt` |

Adapt these values to the actual installation. The legacy address must match the one actually configured on the agents being migrated; do not arbitrarily substitute an FQDN for an IP address used in their configuration. Do not redirect legacy DNS to the target to simulate a transition.

### 2.2. Prepare trust and certificates

The WAPT signature of the transition package must be recognized by the legacy agents. Also select the public certificates required to verify packages on the target infrastructure. Do not distribute private keys.

Windows executable Authenticode signing and HTTPS trust are mechanisms distinct from WAPT signing. Certificates must correspond to their intended use; follow the checks provided by the generator without bypassing its refusals.

Enable HTTPS verification. With an empty `verify_cert` or a value of `0`, the channel remains encrypted but an attacker can impersonate the server and intercept traffic. With `verify_cert=1`, verification uses the configured authorities. A custom path selects the certificate or bundle to use. Verification failures never trigger automatic fallback to an unverified connection.

Before deployment, also check the prerequisites in the [installation guide](INSTALL.md). Setup 7812 checks whether the Microsoft Visual C++ 2008 x86 runtime (VC9) is needed. The redistributable is not bundled. If the prerequisite is missing, allow network access to Microsoft for the direct download of KB2538243. Setup verifies its SHA256 before installing it silently.

## 3. Generate and publish the target PADIT agent

From the PADIT console, use the usual customized agent generation function, as described in [INSTALL.md](INSTALL.md).

1. Check the target server and repository URLs.
2. Select the authorized public package-signing certificates and adapt settings to site policy.
3. Check agent HTTPS trust settings separately.
4. Generate the agent, using the installer signing settings required by the chosen configuration.
5. Publish the agent to the PADIT server.

The generator produces an executable and its associated JSON inventory. Publication binds both files to the same generation. Do not manually copy an old `waptagent.exe` in place of the new agent or replace either file independently.

Fix `407c3682` normalizes the embedded HTTPS certificate path under `{app}\ssl\server` when checking the agent inventory. The expected Inno code digest remains unchanged.

Check that publication succeeded and that the agent offered by the target portal matches the intended version. The transition generator uses the inputs published in the target repository; an old agent or inconsistent inventory must not be used for migration.

## 4. Generate the transition package

In the PADIT console, open **Tools → Generate a transition package…**.

Enter the information requested by the dialog: identify the legacy server using the address actually used by the agents, check target addresses, trust and signing elements, and package output settings. Use a package-signing identity recognized by the legacy agents.

Start generation. The generator retrieves the agent and its inventory from the target repository, checks their consistency and prepares the signed WAPT package. The output is a local `.wapt` file intended for the legacy infrastructure.

Keep the output path indicated by the generator. If generation fails, read the diagnostic displayed, correct the configuration or trust elements concerned, then retry. Do not publish an incomplete package or manually modify its contents after signing.

Generation is not yet deployment: no legacy computer should be considered migrated at this stage.

## 5. Import the package into WAPT Community

This step is performed in the **legacy WAPT console**, connected to the source server, not in the target PADIT console.

1. Use the usual function to import a WAPT package from a local file and select the `.wapt` file produced previously.
2. Check the package signing identity and ensure it is authorized by the legacy agents. If the infrastructure's import procedure involves signing again, use only the authorized signing identity intended for that infrastructure, without modifying the transition payload.
3. Publish the package to the legacy repository and check its availability.
4. Select the pilot computer in the host grid and assign the package as a normal dependency.
5. Save the assignment, then trigger update and installation from the legacy console.

Do not immediately assign the package to the entire fleet. Avoid concurrent agent installations or upgrades, particularly a legacy `waptupgrade` package that could reinstall the old agent during transition.

## 6. Process on the pilot computer

### 6.1. Preparation

Installing the package on the legacy agent prepares the transition engine and required files. The engine checks, among other things, input provenance, source configuration, local identity and consistency of the expected files.

A single scheduled task, `PADIT-Transition`, running as SYSTEM at Windows startup, handles the remaining steps. At this stage, the computer has not yet migrated. The package may have been successfully installed while the agent remains attached to the legacy infrastructure.

### 6.2. Next startup

At the next Windows startup, the engine performs the silent upgrade using the PADIT installer. For the pilot, the administrator may choose a normal restart at a suitable time, after the user's work has been closed. In normal operation, allow the next natural startup to occur.

The package does not force a restart. No additional startup GPO, modification to `waptexit` or manual intervention on the scheduled task is required in the nominal path.

The engine preserves the computer identity elements and local data covered by the mechanism: identification mode, required keys and certificates, effective configuration and SQLite database. Server attachment settings are adapted to the target. This is not a full computer backup.

### 6.3. Registration and confirmation

After installation, the engine proceeds with registration on the target server and its confirmation. Successful Inno installation alone is not proof of migration: confirmation on the target server is also required.

The process allows up to three installation attempts and three registration attempts. If installation has already succeeded, recovery prioritizes continuing registration rather than systematically reinstalling. After successful confirmation, the local plan and transition task are removed.

Duration depends on the computer, installation and network availability. Do not impose a fixed timeout beyond which a transition must be considered failed.

## 7. Monitor migration in PADIT

The PADIT console includes a **Transition** column and associated filter buttons:

| State | Meaning |
|---|---|
| Not migrated | Legacy host known to the target, without transition confirmation. |
| Migrated | Host whose transition to PADIT has been confirmed. |
| Native | Host running a PADIT installation with no recorded legacy transition. |

These states are independent of reachability. A migrated host may be temporarily offline; a legacy host visible in the restored data is not necessarily connected to PADIT. Do not rely solely on the connection column or agent version to conclude that a transition has succeeded.

For the pilot, refresh the target console grid and check:

- Presence of the expected host, without unexpected duplicate identities;
- **Migrated** state and, when the computer is online, reachability;
- PADIT agent version;
- Inventory reception and consistency of direct and group assignments;
- Execution and result of a simple remote action, such as updating the package list.

The old console may retain the historical host record. Its presence in that console does not mean that the computer continues to report its inventories there.

## 8. Local diagnostics in case of difficulties

Transition data is stored in the protected directory:

```text
C:\ProgramData\PADIT\Transition\
```

The main elements are `upgrade.json` (transition plan, present for as long as required by the procedure) and `upgrade.log` (local log). Consult these files with appropriate privileges. Do not modify the plan or directory permissions to force execution.

From an elevated PowerShell session, the following commands are for observation only:

```powershell
Get-ScheduledTask -TaskName 'PADIT-Transition' -ErrorAction SilentlyContinue
Get-Service waptservice -ErrorAction SilentlyContinue
Test-Path "$env:ProgramData\PADIT\Transition\upgrade.json"
Get-Content "$env:ProgramData\PADIT\Transition\upgrade.log" -Tail 80
```

The last command assumes the log exists. The absence of the task or plan after successful confirmation is normal; on its own, it cannot distinguish success from a transition that was never prepared.

| Observation | Recommended action |
|---|---|
| Package not installed | Check availability, signature, assignment and legacy agent tasks. |
| Package installed, computer still attached to legacy infrastructure | Check whether a startup occurred and whether preparation succeeded. |
| Installation or registration pending | Examine the log, network availability and target configuration; allow the engine to handle its planned retries. |
| Attempts exhausted or persistent error | Suspend wider deployment, preserve logs and identify the cause before explicitly redeploying. |
| Migrated host not reachable | Check the agent service, network and reconnection; do not repeat transition simply because connectivity was lost. |

Explicit redeployment of the same authenticated package may rearm an exhausted transition after the cause has been corrected. Do not substitute a different package for an active plan, delete protected data or manually invoke internal engine commands. If in doubt, preserve the state for diagnosis.

The RC1 engine has no automatic rollback. A backup of the legacy server does not restore the local installation of an already migrated agent. A legacy agent damaged before transition may require separate repair.

### Same UUID, different public key

If the target server already knows the UUID under a different public key, signature verification fails. Pause the affected rollout and retain the logs. Compare the UUID, host identity and public key fingerprints on the host and in the server record against an independent trusted source. If the discrepancy remains unexplained, investigate further without changing the record.

Once identity is confirmed, back up the required data and have an administrator resolve the record proven to be obsolete. Never delete records automatically or bypass cryptographic checks. If the local installation has already been validated, let registration resume automatically at the next startup without reinstalling the agent. Then verify the **Migrated** status.

## 9. Roll out gradually

After validating the pilot, deploy the package from the legacy server to a limited group, then progressively extend deployment to other groups of computers. Use the site's usual assignment mechanisms.

During coexistence, manage non-migrated computers from WAPT Community and migrated computers from PADIT. Avoid conflicting operations. Changes made to the legacy server after the backup are not automatically replicated to the target: organize their management before wider deployment.

Retain the legacy server, its backups and the means to recover computers until migration has been validated. Remove old transition assignments and decommission the legacy infrastructure only after reviewing remaining computers, any errors and the consequences of these operations. An already migrated computer subsequently receives ordinary upgrades from PADIT; it must not undergo transition again for each new version.

## 10. Validation checklist

- [ ] Target server installed, restored and checked.
- [ ] Customized PADIT agent generated and published with its inventory.
- [ ] Certificates and trust settings checked.
- [ ] Transition package generated from PADIT and imported into legacy WAPT.
- [ ] Successful assignment and installation on a legacy pilot computer.
- [ ] Upgrade executed at natural startup, without manual intervention on the engine.
- [ ] Host confirmed Migrated, with consistent identity and assignments.
- [ ] Inventory and remote action validated.
- [ ] No persistent error in the log; plan and task removed after success.
- [ ] Recovery plan and gradual deployment defined before wider rollout.

## 11. RC1 qualification and limitations

On December 14, 2026, a nominal transition from WAPT Community 1.8.2.7393 was validated on a test computer using the PADIT 1.8.3.7806 milestone: signed preparation, natural startup, successful Inno installation, registration confirmation, removal of the plan and task, and Migrated/Reachable status, without manual intervention on the engine. The process after startup took approximately three minutes in that environment.

Release candidate 1.8.3.7808 subsequently underwent conventional upgrade, remote action and network reconnection tests. The full nominal transition from 7393 was not repeated on build 7808. A fleet-wide production migration has not been qualified.

**7812 qualification.** Agent generation with HTTPS verification enabled, agent publication and transition package creation all passed. With the server still on 7808, migration from WAPT Community 1.8.2.7393 to PADIT agent 7812 succeeded in one reboot without user logon. The host retained its identity and the console received the **Migrated** status. After an administrator resolved an identity collision, registration resumed automatically at the next startup.

The subsequent Debian 12 Bookworm amd64 server upgrade from 7808 to 7812 passed (PASS), as did the post-upgrade API and service checks (PASS). Not all historical scenarios were repeated on 7812.

Abrupt interruptions, atypical configurations and permissions, successive transitions and the diversity of Windows environments still require broader qualification. Transition logging is local; RC1 does not provide comprehensive centralized monitoring of transition errors. Dynamic tracking in the Tasks tab also has a historical issue that remains to be reproduced under PADIT.

## 12. Additional documentation

- [Installing PADIT](INSTALL.md)
- [Server migration from Debian 10 to Debian 12](WAPT_DR_DEBIAN10.md)
- [Release notes](RELEASE_NOTES.md)
- [Security report](SECURITY_FIXES.md)
- [Historical WAPT 1.8 documentation by Tranquil IT](https://www.wapt.fr/fr/archives/doc-1.8/), for usual WAPT package import, assignment and deployment operations.

This guide retains the WAPT technical identifiers necessary for compatibility with legacy infrastructures.
