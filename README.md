# LibreNMS Windows Agent

Canonical universal source and public distribution repository for the LibreNMS
Windows Agent and LibreNMS server overlay.

The Windows agent listens on TCP `6556` and emits Checkmk-style
`windows_agent_*` sections. The LibreNMS overlay teaches LibreNMS how to parse
those sections and show the `Windows Agent` application.

The current published overlay is `0.6.38` and the current Windows agent is
`0.6.20`. They are versioned independently. See `CURRENT-STATE.md` for release
status.

Overlay `0.6.37` displays every desktop pool the Horizon collector can read,
including full clones, manual pools, and published RDS desktops. If a pool
request fails, the collector tries another Connection Server and keeps the
last successful snapshot if every candidate fails. Overlay `0.6.38` supports
installing that release from a root-only staging directory.

Overlay `0.6.34` added optional Horizon pool reporters, so each pool's alert
metrics live on one pod server at a time instead of on every member (see the
central Horizon section below). Overlay `0.6.35` lets discovery accept
gateway-named pod members and backs off a site whose Horizon login is rejected.

Overlay `0.6.36` repairs native LibreNMS 26.11.0 polling and first application registration, preserves 26.5.1, prevents duplicate legacy parsing, and records explicit telemetry validity. The Windows agent protocol is unchanged. See [compatibility, native tests, limits and rollback](docs/librenms-compatibility.md).

On 26.11.0, enable the device's native UnixAgent polling method. Installation adds the Windows Agent module through the native loader; it does not enable new device connection methods across the inventory. Include `windows-agent` when overriding poll modules at the command line.

Agent `0.6.19` publishes the hardening tested in the earlier `0.6.18` canary:
preserved poller allowlists and matching firewall rules, service recovery and a
collection watchdog, bounded logs/connections and helper-process cleanup. The
installer reports incomplete firewall hardening as a failure even when the MSI
has installed successfully. Controlled existing-installation upgrades from
0.6.11, 0.6.16, 0.6.17 and 0.6.18 to the published 0.6.19 MSI have passed exact
binary, configuration, service-stability and fresh LibreNMS storage checks.
This is bounded validation;
full fleet acceptance remains incomplete. See [agent hardening and rollout limits](docs/agent-hardening.md).
Reusable [clean Windows and final-package acceptance checks](docs/windows-acceptance.md)
cover isolated VM lifecycle, native network backpressure and service recovery.
Agent `0.6.20` connects to SCM before constructing collectors and adds
[bounded startup-timeout recovery](docs/startup-recovery.md) for a process that
never connects. Native acceptance covers Server 2019/2022, guarded retries,
installer rollback and configuration-preserving reapply. Wider role/OS coverage
remains bounded by the acceptance report.

## Primary Runbook

Use this path for a normal installation or upgrade.

### 1. Confirm LibreNMS Device Discovery

The Windows machine should already exist in LibreNMS, normally through SNMP.
The overlay does not discover Windows hosts; it adds Windows Agent visibility
to existing LibreNMS devices.

Each LibreNMS poller that may own the Windows device must be able to reach the
Windows host on TCP `6556`.

### 2. Enable LibreNMS Poller Modules Globally

Enable the LibreNMS `Applications` and `Unix Agent` poller modules globally so
new Windows Agent devices do not need per-device module changes.

GUI path:

1. Open LibreNMS.
2. Go to `Global Settings` -> `Poller` -> `Poller Modules`.
3. Enable `Applications`.
4. Enable `Unix Agent`.

CLI path from the LibreNMS server:

```bash
cd /opt/librenms
sudo -u librenms ./lnms config:set poller_modules.applications true
sudo -u librenms ./lnms config:set poller_modules.unix-agent true
sudo -u librenms ./lnms config:get poller_modules.applications
sudo -u librenms ./lnms config:get poller_modules.unix-agent
```

### 3. Install The LibreNMS Overlay

Run this on the LibreNMS management/web node and on every distributed poller
node that may poll Windows Agent devices:

```bash
curl -fsSL https://raw.githubusercontent.com/wildbillwilly-a51/librenms-windows-agent/main/install.sh | sudo bash
```

The overlay installs:

- `unix-agent` parser support for `windows_agent_*` sections.
- `windows-agent` application polling support.
- LibreNMS application page and graph definitions.
- A systemd reapply timer so the overlay can be restored after LibreNMS
  updates.

Overlay `0.6.32` adds a first-level SQL Server tab with instance and issue
filters, expandable evidence, separate-unit trends and qualified application
metrics for future alert rules. It uses existing agent data, preserves the agent
release and existing RRD schemas, and enables no alert rules. See the
[qualified metrics contract](docs/sql-qualified-metrics.md).

Overlay `0.6.31` adds SQL Server component and performance visibility for agents
that report the new SQL sections. The SQL inventory shows per-instance edition,
patch level, listener state and process ID, plus expectedness-aware Agent and
component health. Server-level counters add blocking, memory grants, page life,
connections, workload rates and SQL Agent job-failure deltas. Two new RRD
families preserve the original SQL graph schema; SQL graphs remain available
through LibreNMS graph definitions rather than inline on the application page.
No alerts are created or enabled.

Older agents remain compatible: the existing instance inventory still renders,
while new health fields default to zero and performance counters remain
unavailable until an updated agent reports them. A missing counter or a job
counter without a usable delta is `-1`, displayed as `-`, never a measured zero.
Job failures describe the change between the agent's latest two collections,
not a daily or lifetime total. Host totals include only readable instances;
compare `sql_perf_counters_ok` with `sql_perf_instances` before treating them as
complete. See `docs/suggested-alerts.md` for optional metric conditions.

The FactoryTalk application view is issue-first. Its operational view shows a
health assessment, recommended next action, core service state, runtime CPU and
memory, Linx connections, transaction utilization, native snapshot state, and
the five busiest FactoryTalk processes. Complete product, service, process,
port, and native-counter rows remain available under `Inventory and raw
diagnostics`; additional graphs are also collapsed separately. These display
cues do not create LibreNMS alerts. Only the FactoryTalk collector's scored
health result and stopped core services are presented as issues. Optional
listeners, non-core services, runtime/native availability, and cumulative
counter values remain informational.

The Horizon application view is a problems-first operational workspace. It
leads with actionable conditions and pool capacity, defaults trends to 30
days, and keeps platform health, collector reliability, and complete
diagnostics available below. Every pool expands in place into a bounded,
filterable machine inventory; machine rows can be selected for focused state,
evidence, and next-action detail. Connection Server conditions open local
server detail instead of leaving the Horizon workspace.
Horizon configuration replication (AD LDS) and per-member Horizon domain
access remain separate from the Windows/Microsoft AD collector.

Central clone-pool policy is capacity-first. A single machine state taxonomy
decides, independently, whether a machine is available for a new session, how
severe its own state is, and whether it counts as a problem machine. Machine
rows use a three-colour model: red for genuinely down machines, yellow for
machines intentionally out of service, and unflagged for healthy ones.

- A machine is red/down when it is genuinely broken (agent unreachable, agent
  errors, error, provisioning error, already-used) or when a disconnected session
  has been stuck past its reclaim window.
- A disconnected session is normal and reconnectable: it counts as in-session and
  is not flagged until it outlives its reclaim window, at which point it is stuck
  and unavailable to other users. The threshold is the pool's own
  logoff-after-disconnect timer, capped by an adjustable global fallback so a pool
  set to Never still surfaces; no per-pool configuration is required.
- Machines intentionally withheld (maintenance, disabled) are yellow. Machines
  still becoming ready (provisioning, customizing) are informational.
- Pool severity is driven by spare capacity: fewer than the minimum ready spares
  (default two) with faulted or stuck machines present is critical; fewer than the
  minimum with nothing broken (a fully utilised or recycling pool) is a warning;
  more than one machine unavailable is a warning even when spare capacity remains.
- A machine state the overlay does not recognize is reported as incomplete and
  excluded from capacity scoring. Not knowing a state is not evidence of a
  problem. The Horizon machine inventory shows the capacity treatment, severity,
  and problem-machine flag for every reported state.

This visibility does not enable LibreNMS notifications. Release 0.6.14's
Windows-side API prototype remains disabled by default. Overlay release 0.6.20
provides the cluster-safe, poll-triggered centralized collector and the new
operational UI. See
[Horizon monitoring design](docs/horizon-monitoring.md) for scope and setup.

### Central Horizon API Collector (Overlay 0.6.20)

Keep the Windows agent on every Horizon server for local
service/process/listener/certificate telemetry; do not place Horizon API
credentials on those servers or on distributed LibreNMS pollers. On exactly one
LibreNMS management node, the overlay helper stores one read-only service
credential in LibreNMS' protected `.env` and protected pod definitions in
`.horizon-pods.json`.

Every normal `windows-agent` application poll, including an explicit
`lnms device:poll ... --modules="unix-agent,applications"` run, performs a fast
non-secret Redis registration lookup. Only the configured display device can
enqueue its site. A management-node worker consumes those deduplicated hints,
uses a Redis-backed per-site lock and cooldown, and performs the API collection.
An independent five-minute systemd timer provides fallback collection when no
poll emits a trigger. Redis failure never fails a device poll.

The site code and DNS suffix derive the only bootstrap targets, in fixed order:
`abc-vcs1.example.test`, then `abc-vcs2.example.test`. Healthy Connection
Servers returned by the API become later failover candidates after suffix and
pod-identity validation. Gateways are displayed but never used as API targets.
The configured display device is only the LibreNMS page where pod data appears;
it is not the preferred API endpoint or a monitoring dependency.

Installing the overlay alone does not enable discovery, contact Horizon, start
the worker, or create the fallback timer. Setup on the management node:

```bash
cd /opt/librenms
sudo -u librenms php windows-agent-overlay/horizon-central-config.php credential set
sudo -u librenms php windows-agent-overlay/horizon-central-config.php pod discover \
  --dns-suffix example.test
sudo -u librenms php windows-agent-overlay/horizon-central-config.php pod discover \
  --dns-suffix example.test --apply
sudo -u librenms php windows-agent-overlay/horizon-central-config.php config validate
sudo -u librenms php windows-agent-overlay/horizon-central-config.php pod list
sudo -u librenms php windows-agent-overlay/horizon-central-config.php test network --site abc
```

Discovery is preview-only unless `--apply` is present. It groups existing
LibreNMS devices named `<site>-vcs<number>.<dns-suffix>`, requires an enabled
`windows-agent` application, performs strict DNS/TLS/authentication/pod-identity
validation through one seed, accepts API-discovered members, and proposes only
additive enrollment. Existing pod and display-device choices are preserved.
Ambiguous, unreachable, unauthorized, TLS-invalid, and waiting-for-agent sites
are explained and skipped. Pod members may be any `<site>-<name>` server, so a
gateway-named Connection Server does not block discovery. A site whose login is
rejected waits 24 hours before discovery logs in again (`--retry-now` overrides),
so discovery can run on a short timer without repeatedly failing the shared
read-only account.

The password is entered through a hidden prompt and is never accepted on the
command line. `test network` performs DNS and strict TLS checks without a
credential. Run the authenticated API test and enable the worker/fallback only
during an explicitly authorized setup window:

```bash
sudo -u librenms php windows-agent-overlay/horizon-central-config.php test api --site abc
sudo -u librenms php windows-agent-overlay/horizon-central-collector.php --site abc --force
sudo php /opt/librenms/windows-agent-overlay/horizon-central-config.php worker enable \
  --librenms-root /opt/librenms
```

Per-pool alert metrics are copied to every pod member by default, so one bad
pool alerts once per member. To give them one home with failover, list the
servers in priority order; only the first one that is up keeps them, and they
move back to it when it recovers (see `docs/horizon-monitoring.md`):

```bash
sudo -u librenms php windows-agent-overlay/horizon-central-config.php pod reporters --template '{site}-vcs1,{site}-vcs2,{site}-horizon-gw'
sudo -u librenms php windows-agent-overlay/horizon-central-config.php config status
sudo -u librenms php windows-agent-overlay/horizon-central-config.php pod reporters --site abc --hosts abc-vcs2,abc-vcs1
```

The template applies to every site (`{site}` is the site code; missing servers
are skipped); a site list overrides it for one site.

Overlay upgrades do not replace `.env`, `.horizon-pods.json`, or the collector's
last-good state. The display device is only a stable LibreNMS application/data
anchor: its down state does not stop API collection, while deletion of the
device or application produces a bounded reassignment error. Central collection
owns the Horizon API/platform RRD writes, so pollers cannot create duplicate or
conflicting central samples. Failed refreshes retain the last good application
snapshot and write unknown RRD samples.

The central snapshot also records bounded unhealthy-service evidence, bounded
issue-machine detail with explicit truncation, collection duration,
endpoint/request/page counts, returned inventory counts, completeness, and
outcome. These metrics feed a new additive collector-health RRD family; no
existing RRD schema changes.

Health is published independently for platform, dependencies, capacity, and
collector reliability, plus an overall rollup. `horizon_pod_summary.state`
remains platform-only and the legacy `health_state` field aliases the overall
state. Disabled Connection Servers are excluded from redundancy; one failed
member while two healthy peers remain is a warning, while only one healthy
enabled member remains critical. CRL Prefetch is optional and appears as one
grouped informational observation when unavailable across the pod. Optional
vendor health/system metrics are fail-soft and never make an otherwise
complete snapshot partial. Current conditions retain bounded first/last-seen,
consecutive-sample, and recovery history.

Use `config status`, `pod list`, and `worker status` for sanitized state.
`capability show` prints the generic overlay/configuration/private-integration
contract without credentials or site-specific knowledge.

### 4. Install Or Update The Windows Agent

Run PowerShell as Administrator on each Windows host:

```powershell
iwr -UseBasicParsing https://raw.githubusercontent.com/wildbillwilly-a51/librenms-windows-agent/main/install-agent.ps1 -OutFile $env:TEMP\install-agent.ps1
& $env:TEMP\install-agent.ps1 -Silent
```

Recommended for production servers: limit who can read the agent to your
LibreNMS pollers. List every poller and the LibreNMS server itself, as IP
addresses or CIDR ranges:

```powershell
& $env:TEMP\install-agent.ps1 -Silent -AllowedClients '192.0.2.10,192.0.2.11,192.0.2.0/28'
```

The list is written to `agent.json` and used to scope the Windows firewall
rule, so the agent and the firewall always agree. Later upgrades keep the
saved list automatically; pass `-AllowedClients` again only to change it, or
`-AllowedClients '*'` to allow any client again. Connections from the host
itself are always accepted. Without a list the agent answers any client that
the network lets reach TCP 6556, which exposes host inventory such as
logged-on user names and service accounts.

The bootstrap verifies that a running service started after the configuration
write. A same-version reapply restarts an older process so saved policy takes
effect; `-StartService 0` leaves the service stopped. Reapply maintains a healthy
installation's configuration. To replace missing or altered program files, keep
a protected configuration backup, uninstall the agent MSI while retaining its
configuration, then reinstall with the bootstrap and the saved poller list.
See the [file-recovery acceptance procedure](docs/windows-acceptance.md).

Direct MSI link:

```text
https://raw.githubusercontent.com/wildbillwilly-a51/librenms-windows-agent/main/artifacts/librenms-windows-agent-0.6.20.msi
```

The default Windows install is normally enough. It installs the
`LibreNMSWindowsAgent` service, listens on `0.0.0.0:6556`, reconciles the
Windows firewall rules, starts the service, and preserves existing config on
upgrade.
On FactoryTalk hosts, the MSI also enables the complete bounded FactoryTalk
feature set, including localhost Counter Monitor snapshots every 15 minutes.
Since 0.6.16 the MSI upgrades prior packages inside its rollback boundary, and
setup reports success only after the installed Windows service reaches
`Running` and returns a valid agent payload. The one-command installer checks
the .NET Framework prerequisite and listener port before changing the host,
runs on Windows PowerShell 4.0 and later (so stock Windows Server 2012 R2 works),
prepares the final configuration before service startup, and retains a verbose
Windows Installer log under
`%TEMP%\librenms-windows-agent\install-agent-<version>-<timestamp>.log`.
The MSI has no agent PowerShell custom actions. Windows Installer installs the
default configuration, preserves an existing `agent.json`, starts the service,
and configures Windows to restart the service after an unexpected exit.
Since 0.6.19 the one-command installer, not the MSI, owns the program-scoped
domain/private firewall rules for TCP 6556, scoped to `-AllowedClients` when a
list is set. A firewall-policy refusal cannot roll back an otherwise valid
installation; the wrapper reports whether the rules were configured.

The agent restarts itself if it stops producing data: when no collection
completes within `listener.watchdogSeconds` (default 900, never less than three
refresh intervals; `0` disables it), it logs the collector that was running and
exits, and Windows restarts it a minute later. The agent log is capped at about
10 MB with one previous file kept as `agent.log.1`.

`0.0.0.0` is the local bind address on the Windows host. It is not the LibreNMS
server or poller IP.

### 5. Enable The Windows Agent Application On The Device

LibreNMS also requires the `Windows Agent` application to be enabled on each
Windows device. This is separate from the global `Applications` and
`Unix Agent` poller modules.

GUI path:

1. Open the Windows device in LibreNMS.
2. Open the device config/settings page.
3. Go to the `Applications` tab.
4. Enable `Windows Agent`.
5. Save the device settings.

### 6. Poll And Verify

Force a first poll if desired:

```bash
cd /opt/librenms
sudo -u librenms ./lnms device:poll "<DEVICE_ID>" --modules="unix-agent,applications"
```

After polling, open the Windows device in LibreNMS. The `Apps` or
`Applications` view should show `Windows Agent`.

The application page always provides `Overview`, `Roles & Workloads`,
`Security & Certificates`, `Backup`, `Services & Events`, and
`Agent Performance`. Each detected first-order role also gets its own tab,
shown only while that role is detected and placed ahead of `Overview`:
`Active Directory` on a domain controller, `FactoryTalk` on a FactoryTalk host,
and `Horizon` on a Horizon server. The leftmost tab present is the landing tab,
so a role host opens on its role. Roles that were evaluated but not detected are
listed in the `Detected Roles` table on `Roles & Workloads`.

Overlay `0.6.32` also promotes `SQL Server` after these role tabs
when engine evidence is present. It uses existing agent data for service and
local-listener state, sampled blocking/grants and scheduled-work evidence, with
explicit coverage, named attention, expandable instances and separate-unit
trends. Instance/issue dropdowns filter current evidence while attention stays
global; attention links open Performance, Services and identity, or Collection
details. URL/GET controls work without JavaScript. Component-only hosts remain
in generic inventory. Additive [qualified SQL metrics](docs/sql-qualified-metrics.md)
share page validity/reset checks and carry an absolute expiry for a future rule
pilot. No database queries or new alert rules are enabled.

Quick network check from the poller that owns the device:

```bash
WINDOWS_HOST="<windows-hostname-or-ip>"
timeout 5 nc -vz "$WINDOWS_HOST" 6556
timeout 15 bash -c "cat < /dev/null | nc '$WINDOWS_HOST' 6556" | head -40
```

### 7. Plan Poller Capacity

The Windows agent adds poller worker time to each Windows device that has
`Unix Agent` enabled. Field validation with the full default collector set
showed about `8-10` poller worker-seconds per Windows-agent device per poll
cycle. LibreNMS application parsing was negligible, around `0.02` seconds; the
main cost is the poller worker waiting for the TCP `6556` agent payload.

Capacity estimate:

```text
Windows-agent devices * 8-10 seconds = added worker-seconds per poll cycle

100 Windows devices = about 800-1000 added worker-seconds per cycle
150 Windows devices = about 1200-1500 added worker-seconds per cycle
```

Before a broad rollout, check LibreNMS `Poller Cluster Health` and compare
`Worker Seconds Consumed/Maximum` on each active poller. Roll out in batches,
then wait a few normal polling intervals and confirm:

- active pollers are not consistently above about `90%` worker-seconds used;
- `Devices Pending` stays near zero;
- poller `Last Checkin` remains current;
- no single poller receives most of the Windows-agent devices.

If a poller is close to saturation, rebalance devices, add poller capacity, or
tune collector runtime before continuing the rollout.

## Addendum

### Per-Device Module Overrides

Use per-device settings only when a device should differ from the global
LibreNMS module defaults. These settings are different from the per-device
`Applications` tab where `Windows Agent` is enabled.

GUI path:

1. Open the Windows device in LibreNMS.
2. Open device settings.
3. Go to `Modules`.
4. Enable or disable `Applications` and `Unix Agent` for that device.

CLI enable by device ID:

```bash
cd /opt/librenms
DEVICE_ID="<DEVICE_ID>"

sudo -u librenms env DEVICE_ID="$DEVICE_ID" php -r '
chdir("/opt/librenms");
require "includes/init.php";
$device = \App\Models\Device::findOrFail((int) getenv("DEVICE_ID"));
$device->setAttrib("poll_applications", true);
$device->setAttrib("poll_unix-agent", true);
echo "Enabled Applications and Unix Agent for device " . $device->device_id . PHP_EOL;
'
```

CLI remove per-device overrides:

```bash
cd /opt/librenms
DEVICE_ID="<DEVICE_ID>"

sudo -u librenms env DEVICE_ID="$DEVICE_ID" php -r '
chdir("/opt/librenms");
require "includes/init.php";
$device = \App\Models\Device::findOrFail((int) getenv("DEVICE_ID"));
$device->forgetAttrib("poll_applications");
$device->forgetAttrib("poll_unix-agent");
echo "Removed Applications and Unix Agent overrides for device " . $device->device_id . PHP_EOL;
'
```

### Overlay Options

Custom LibreNMS root:

```bash
curl -fsSL https://raw.githubusercontent.com/wildbillwilly-a51/librenms-windows-agent/main/install.sh | sudo env LIBRENMS_ROOT=/path/to/librenms bash
```

Install a specific overlay version:

```bash
curl -fsSL https://raw.githubusercontent.com/wildbillwilly-a51/librenms-windows-agent/main/install.sh | sudo bash -s -- --version 0.6.38
```

Preview without changing the node:

```bash
curl -fsSL https://raw.githubusercontent.com/wildbillwilly-a51/librenms-windows-agent/main/install.sh | sudo bash -s -- --dry-run
```

### Windows Agent Installation

Interactive install after downloading the MSI:

```powershell
msiexec /i librenms-windows-agent-0.6.20.msi /L*V "$env:TEMP\librenms-windows-agent-0.6.20-install.log"
```

Silent install after downloading the MSI:

```powershell
msiexec /i librenms-windows-agent-0.6.20.msi /qn /L*V "$env:TEMP\librenms-windows-agent-0.6.20-install.log"
```

The direct MSI intentionally uses one reliable default path:

- listener `0.0.0.0:6556`
- existing `agent.json` preserved
- complete FactoryTalk collection enabled, including local Counter Monitor
- service installed as automatic, started during installation, and restarted
  by Windows after an unexpected exit
- no firewall rule: since 0.6.19 a direct MSI install opens no port, so allow
  TCP 6556 from the pollers yourself or use `install-agent.ps1`

The one-command `install-agent.ps1` wrapper retains its optional listener,
configuration, service, firewall, and native-counter parameters. It downloads
the MSI and its matching versioned configuration, verifies both checksums,
backs up and prepares the effective configuration, then lets the MSI perform
the upgrade and service transition transactionally. It never uninstalls a
registered MSI before the replacement transaction.

Silent uninstall:

```powershell
msiexec /x librenms-windows-agent-0.6.20.msi /qn /L*V "$env:TEMP\librenms-windows-agent-0.6.20-uninstall.log"
```

### Collector Expectations

All public collectors are enabled by default. They are designed to collect
broad inventory while scoring health only when the host clearly owns that role.

Backup health is expectation-driven:

- `auto`: default; local Datto health is scored only when a local Datto agent
  is detected.
- `local_agent`: Datto is expected locally.
- `agentless_vcenter`: backup is expected through vCenter or the backup
  platform; the Windows guest does not claim job success or failure.
- `none`: no local backup expectation.

FactoryTalk runtime visibility uses bounded local Windows process performance
counters and is enabled by default when FactoryTalk is detected. Release 0.6.14
MSI installs and upgrades enable the complete FactoryTalk feature set by
setting native FactoryTalk Diagnostics Counter Monitor collection to `local`,
including when the existing configuration is preserved. Non-MSI configurations
retain the conservative `disabled` default. The effective MSI configuration is:

```json
"factoryTalk": {
  "mode": "auto",
  "includeRuntimeMetrics": true,
  "nativeCountersMode": "local",
  "nativeCounterIntervalSeconds": 900,
  "nativeCounterTimeoutSeconds": 30,
  "nativeCounterExecutablePath": ""
}
```

The native snapshot collector runs only against `localhost`, accepts only a
trusted Rockwell-signed `FTCounterMonitor.exe`, does not interrupt an existing
Counter Monitor instance, and never returns or retains raw snapshot XML. It
emits only allowlisted aggregate Linx connection, backplane, transaction, and
Live Data client counters. These metrics are informational and non-alerting by
default. The interval is clamped to at least 300 seconds and the timeout to
5-60 seconds.

Change collector expectations in:

```text
C:\ProgramData\LibreNMS\Windows Agent\agent.json
```

Then restart the service:

```powershell
Restart-Service LibreNMSWindowsAgent
```

### Overlay Rollback

Run on a LibreNMS node where the overlay installer has completed:

```bash
cd /usr/local/lib/librenms-windows-agent-overlay/current
sudo bash ./rollback-overlay.sh --librenms-root /opt/librenms
```

Add `--delete-apps` only when you intentionally want to remove existing
`windows-agent` application rows and metrics.

Use the installed rollback script for a local rollback. Passing an older
`--version` to the public bootstrap alone is insufficient: `SHA256SUMS` lists
only the current payloads, so a historical package also needs the matching
checksum manifest from its release commit through `CHECKSUM_URL`.

### Windows Agent Rollback

The agent only adds monitoring data, so the quickest safe rollback on any host
is to stop it or uninstall it; the server itself is unaffected:

```powershell
Stop-Service LibreNMSWindowsAgent; Set-Service LibreNMSWindowsAgent -StartupType Disabled
```

Windows Installer does not allow a newer agent to be replaced by an older one
in place. Keep the previous MSI, matching config/checksums, saved `agent.json`
and poller list. After uninstalling the current MSI, use the current hardened
bootstrap with `-Version <previous-version> -BaseUrl <retained-package-root> -AllowedClients <saved-poller-list>`
to reinstall the previous package and reapply the restrictions. Verify saved
configuration, both managed firewall scopes and a fresh response.
The retained root must include that release's matching checksum manifest;
the current public manifest lists only the current release payloads.
For a 0.6.17 rollback, include `127.0.0.1` in that explicit list for the bootstrap's
local readiness probe; that older binary requires loopback permission explicitly.
An older raw MSI can rewrite firewall exceptions broadly; its reinstall needs
explicit configuration/firewall restoration. Older one-command installers also
clear `allowedClients`. See the [rollback acceptance procedure](docs/windows-acceptance.md).

### Windows Agent Diagnostics

A useful local smoke test on a Windows host:

```powershell
& "C:\Program Files\LibreNMS\Windows Agent\LibreNMS.WindowsAgent.Service.exe" --once --config "C:\ProgramData\LibreNMS\Windows Agent\agent.json" | Select-String '^<<<windows_agent|collectors_run|collect_duration_ms'
```

Expected output includes `<<<windows_agent>>>`, `collectors_run=23`, and
`collectors_failed=0`.

## Development

SQL Server presentation and proposed collection priorities are documented in
[SQL Server role-tab research](docs/sql-server-role-tab-research.md), with the
shared UI contract in [the application-page roadmap](docs/app-page-ux-plan.md).
Proposed alert-ready collection, policy ownership and dropdown/detail navigation
are covered in [SQL Server alerting and details design](docs/sql-server-alerting-and-details-design.md).
The existing-data tab is implemented in overlay `0.6.32`; additional
agent collection remains proposed. Published installers and payloads are unchanged.

Universal agent, collector, MSI, and overlay work is developed directly in this
repository. The source tree uses only the public `LibreNMS.WindowsAgent`
namespaces and `windows_agent_*` protocol; no private identifier-conversion
promotion step is required.

Key paths:

- `src/LibreNMS.WindowsAgent.Core` â€” protocol, configuration, collector runner,
  and shared health logic.
- `src/LibreNMS.WindowsAgent.Service` â€” Windows service host and collectors.
- `tests/LibreNMS.WindowsAgent.Tests` â€” portable console test suite.
- `tests/librenms-overlay` â€” parser and app-page fixtures.
- `installer/` â€” WiX MSI and Windows configuration actions.
- `librenms-overlay/` â€” native generic LibreNMS parser, application, graph,
  installer, rollback, and validation source.

Build and test:

```powershell
dotnet run --project .\tests\LibreNMS.WindowsAgent.Tests\LibreNMS.WindowsAgent.Tests.csproj -c Release
.\scripts\build-overlay-package.ps1 -ArtifactsDir <temporary-output-directory>
.\scripts\build-msi.ps1 -ArtifactsDir <temporary-output-directory>
```

Build both release payloads and refresh `SHA256SUMS` only when intentionally
preparing a release:

```powershell
.\scripts\build-release.ps1 -UpdateChecksums
```

With PHP and RRDtool on `PATH`, validate the SQL performance graph views with
`php tests/librenms-overlay/run-sql-graph-fixtures.php`. It renders synthetic
PNGs and checks measured zero, missing data and consolidated gaps. Use
`--rrdtool=<executable>` or `--output-dir=<temporary-directory>` when needed.
