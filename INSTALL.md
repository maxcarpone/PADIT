# PADIT — Fresh Installation Guide

[Français](INSTALL.fr.md) · [Home](README.md) · [Release notes](RELEASE_NOTES.md)

This guide describes how to set up a new PADIT Community 1.8.3 RC1 infrastructure, from a Debian 12 server through the first deployment on a Windows host.

Reference build **1.8.3.7812** (`release/1.8.3`, `407c3682`). The project targets Windows 10 and 11 with x86 binaries. Testing did not cover every edition and version. Earlier Windows versions are outside RC1 qualification.

To take over an existing WAPT Community infrastructure, consult the [server migration guide](WAPT_DR_DEBIAN10.md) and the [agent transition guide](TRANSITION.md). Do not install PADIT over a legacy server by following this procedure.

## 1. Prerequisites

- Dedicated physical or virtual server running Debian 12 Bookworm amd64.
- Stable IP address, fully qualified domain name (FQDN), and working DNS resolution from the server and hosts.
- Administrative access to the server and access to Debian repositories.
- Windows administration workstation with local administrator privileges to install the console and generation tools.
- Windows x86 agent (also usable on qualified Windows x64 systems). No Unix agent or native Windows x64 product in this RC1.

Indicative sizing, to be adapted to fleet and repository size: 2 vCPUs, 4 GiB of RAM and 50 GiB of disk space for a small environment; 4 vCPUs, 8 GiB and 100 GiB or more for several hundred hosts. These are not measured minimum requirements or capacity guarantees. Allow separate space for backups and the growth of inventories and packages.

## 2. Prepare Debian

Example used in this guide: `padit.example.org`, address `192.0.2.10`. Replace these values with those of your infrastructure. Configure the static address and DNS according to your environment before continuing.

From an administrative session (commands use sudo; omit sudo in a root session):

```bash
sudo hostnamectl set-hostname padit.example.org
hostname -f
getent hosts padit.example.org
ip -br address
```

Create the corresponding DNS record. Also check `/etc/hosts`: do not retain conflicting entries for the new name. Keep the localhost entries. The fully qualified name must resolve to the appropriate address from the clients; a local result of 127.0.1.1 does not prove that client DNS works.

```bash
sudo apt update
sudo apt upgrade
sudo apt install ca-certificates curl wget
timedatectl status
```

Check time synchronization. If no NTP mechanism has already been configured, enable the one selected for your infrastructure (for example, systemd-timesyncd). Incorrect time can cause certificate and communication errors.

### Network

Allow hosts and the console to reach the server over HTTPS (TCP 443). TCP port 80 may be required depending on the selected HTTP/redirect configuration. Restrict SSH (TCP 22) to administration networks if used. Do not expose PostgreSQL to the client network. Firewall, proxy and DNS rules must be adapted to the site.

## 3. Download the PADIT packages

Once the [PADIT release](https://github.com/maxcarpone/PADIT/releases) is available, place the two Debian packages for 7812 in the same directory. The last two rows identify the executables embedded in the Windows package.

| File | SHA256 |
|---|---|
| `padit-waptserver-1.8.3.7812-407c3682-debian-12-amd64.deb` | `866fc94e8dd2bf14f92b2a78018047efd5929e1bc003523b42d2990eae80b8cf` |
| `padit-waptsetup-1.8.3.7812-407c3682-windows.deb` | `2023f9cb75bd99ab478252bc1f0035120067a3b7daf33dd29add21031c7177bd` |
| `waptsetup-tis.exe` | `1973e02324e2fefea13e2b7eeaf5624898bc8799e288d776978626c0d06cbacf` |
| `waptdeploy.exe` | `1a2e35ee454a1cefc9181def763cfd5e3475e891bc5c76a9974b0ed24bf41e46` |

The first provides the server; the second provides the Windows components used to install the console and generate agents. The internal package names remain `tis-waptserver` and `tis-waptsetup` for historical compatibility.

Use files from the same release. Verify their SHA-256 checksums against those published with that release. If a `SHA256SUMS` file accompanies the deliverables and every file it references is present:

```bash
sha256sum -c SHA256SUMS
```

Do not proceed if there is a mismatch. Do not add the old WAPT Community APT repositories to install PADIT.

## 4. Install and configure the server

From the directory containing both files:

```bash
sudo apt install ./padit-waptserver-1.8.3.7812-407c3682-debian-12-amd64.deb ./padit-waptsetup-1.8.3.7812-407c3682-windows.deb
```

Then perform the initial server configuration. The historical post-configuration script is:

```bash
sudo /opt/wapt/waptserver/scripts/postconf.sh
```

Read the interactive questions before answering them. Set a strong administrator password, keep credentials safe and select a registration policy appropriate to your fleet. Do not enable unauthenticated registration by default without understanding its implications. This policy is useful in certain mixed AD/non-domain fleets, but permits registration without prior authentication; restrict network access accordingly.

Configure an HTTPS certificate that matches the server FQDN and is trusted by clients. An internal infrastructure may use its own certificate authority. Verify the certificate and its chain before trusting them; do not permanently disable TLS verification to resolve a trust issue. The RC1 console does, however, have a specific limitation described in section 5.

### Commissioning checks

```bash
systemctl is-active postgresql nginx waptserver wapttasks
dpkg-query -W tis-waptserver tis-waptsetup
curl -I https://padit.example.org/
# If the generated certificate is self-signed, after verifying its identity:
curl --cacert /opt/wapt/waptserver/ssl/cert.pem https://padit.example.org/ping
```

All four services must be active. The HTTPS portal must respond without certificate errors from a client with the appropriate trust chain. To diagnose a failure:

```bash
sudo journalctl -u waptserver -u wapttasks -u nginx -u postgresql -n 100 --no-pager
```

Do not automatically reinstall the packages if a service fails to start: examine the error message first.

## 5. Install the Windows console

From the administration workstation, open `https://padit.example.org/` in a browser. Download the installer offered by the portal. The base installer is not yet the customized agent for your infrastructure.

Before running it, verify its origin and Authenticode signature. If the release uses a private signing authority, verify its root certificate and fingerprint through a trusted channel before installing it in the Windows certificate store. Never trust a root merely to make a warning disappear. Authenticode signing and HTTPS trust are distinct.

Run the installer with the necessary privileges, install the administration tools and open the PADIT console.

**Silent installation with the classic Community setup**

Setup 7812 checks whether the Microsoft Visual C++ 2008 x86 runtime (VC9) is needed. The redistributable is not bundled. If the prerequisite is missing, allow network access to Microsoft for the direct download of KB2538243. Setup verifies its SHA256 before installing it silently.

Before silent deployment, the administrator must verify and approve the Authenticode root CA. Classic setup installs it without displaying the interactive confirmation. This CA is distinct from WAPT package signing certificates and the server HTTPS certificate.

Example tested on 7812 from an elevated command prompt

```cmd
waptsetup-tis.exe /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /TASKS="installService,autorunTray,DisableHiberboot,InstallCertificates"
```

`InstallCertificates` copies the certificates available in the installer payload. Generic setup may lack the organization’s trust certificates. It creates the tray shortcut but skips immediate tray launch in silent mode. You may still need to configure the server and repository.

### 5.1. Local console configuration

From the login window, open local configuration using the button next to the server address. On the **Basic** tab:

1. Enter the server FQDN in **WAPT server address**, for example `padit.example.org`.
2. Leave **Specify manually** unchecked if the automatically suggested URLs are suitable: `https://padit.example.org/wapt` for the repository and `https://padit.example.org` for the server.
3. Enable server HTTPS certificate verification. Select the trusted certificate or bundle if needed.
4. Click **Verify**, then confirm with **OK** if the checks succeed. Sign in with the administrator account defined during server configuration.

> Enable HTTPS verification. With an empty `verify_cert` or a value of `0`, the channel remains encrypted but an attacker can impersonate the server and intercept traffic. With `verify_cert=1`, verification uses the configured authorities. A custom path selects the certificate or bundle to use. Verification failures never trigger automatic fallback to an unverified connection.

### 5.2. Server and repository diagnostics

From a browser with the appropriate HTTPS trust configuration, check these two URLs:

| URL | Expected result |
|---|---|
| `https://padit.example.org/ping` | JSON response containing `success: true` |
| `https://padit.example.org/wapt/Packages` | Package index download |

The first red indicator in the preferences may open `/wapt/` in the browser. An HTTP 403 response for this directory is normal when Nginx prohibits directory listing; it does not mean that the `Packages` file is inaccessible. The second indicator opens `/ping`. A download or JSON response obtained after ignoring a TLS warning does not validate HTTPS trust.

### 5.3. HTTPS certificate and diagnostics

Retrieving the certificate may require elevation. Select its path manually if necessary and check it again in each new session. Improvements to retrieval, selection and path retention are deferred to RC2.

If verification fails, check the DNS name, certificate validity, trust chain and selected path. Leave certifi’s `cacert.pem` unchanged. The 7808 defect is fixed. The [historical results](SECURITY_FIXES.md) distinguish console and Python tests.

## 6. Prepare package signing

PADIT retains the historical WAPT package signing mechanism. Using the console certificate management tools, create or select a package signing certificate appropriate to your organization, together with its private key. For a fresh installation, there is no need to reuse keys from an old installation.

Keep the private key protected and backed up on authorized administration workstations. Only the public certificates necessary for package verification should be distributed to agents. Never include a package signing private key in the public repository, an agent or a deployment script.

Do not confuse:

| Certificate | Role |
|---|---|
| HTTPS | Server authentication and transport protection |
| WAPT signing | Package authorization and integrity |
| Authenticode | Windows executable signing |

## 7. Generate the customized agent

Use the agent generation function in the PADIT console. Enter the server and repository addresses, select the necessary trusted public certificates, then adapt the settings to site policy. Retain historical compatibility settings where necessary. Separately check the agent's HTTPS verification policy and associated trusted certificates. Fix `407c3682` normalizes the embedded HTTPS certificate path under `{app}\ssl\server` when checking the agent inventory. The expected Inno code digest remains unchanged.

Agent generation produces an executable and its associated inventory. Publication on the server is performed as a consistent EXE/JSON pair; do not manually replace just one file in the repository. If generation, signing or publication fails, read the diagnostic and do not distribute the incomplete agent.

Once publication succeeds, download the customized agent from the portal. Do not confuse it with the generic console installer.

## 8. Install a first pilot host

Choose a Windows test host with no old WAPT installation to migrate. Run the customized agent with administrator privileges. For automated deployment, the historical Inno Setup silent switches may be used after validation on the pilot; do not force a reboot during this initial qualification.

From an elevated PowerShell session, on a Windows x64 system with the x86 installation in the default path:

```powershell
Get-Service waptservice
& 'C:\Program Files (x86)\wapt\wapt-get.exe' update
```

On Windows x86 or with a custom path, adapt the path. Historical WAPT technical identifiers are retained in this RC1.

In the console, refresh the host grid and verify that the host appears, its inventory is received and its reachability status is correct. A new host installed directly with PADIT must belong to the **Native** category; do not confuse it with a host **Migrated** from WAPT Community.

## 9. First software deployment

Import or create a PADIT-compatible test package, verify its origin and signature, then publish it to the repository. Assign this package to the pilot host using the console and trigger its installation. Choose a package that does not affect host data.

Verify the task result, the presence of the software and the status reported by the agent in the console. Do not confuse a package available in the repository with a package actually installed. Dynamic tracking in the Tasks tab has a historical issue that remains to be reproduced in PADIT; refer to the release notes.

## 10. Checklist before wider rollout

- [ ] DNS and HTTPS access validated from hosts; certificate trust verified separately.
- [ ] Console HTTPS verification enabled, certificate and path checked after reopening.
- [ ] Agent HTTPS policy checked independently of the console policy.
- [ ] Server services active and versions consistent.
- [ ] Console installed and administrator login working.
- [ ] Signing certificates and keys properly managed.
- [ ] Customized agent generated and published without errors.
- [ ] Pilot host registered, inventoried and reachable.
- [ ] First package installed and status confirmed.
- [ ] Backup policy and restore procedure defined.

Then expand deployment progressively. For hosts already running WAPT Community, use the dedicated transition procedure rather than an indiscriminate fresh installation.

## 11. Additional documentation

- [Release notes](RELEASE_NOTES.md)
- [Changelog](CHANGELOG.md)
- [Security report](SECURITY_FIXES.md)
- [Legacy server migration](WAPT_DR_DEBIAN10.md)
- [Legacy agent transition](TRANSITION.md)
- [Historical WAPT 1.8 documentation](https://www.wapt.fr/fr/archives/doc-1.8/) — functional reference from Tranquil IT; the old installation instructions do not replace this PADIT guide.
