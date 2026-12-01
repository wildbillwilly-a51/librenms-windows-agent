# LibreNMS Overlay

This overlay makes the Windows Agent data visible in LibreNMS.

It adds:

- `includes/polling/unix-agent/windows_agent.inc.php`
- `includes/polling/applications/windows-agent.inc.php`
- a shared adapter/parser under `includes/windows-agent/`
- an additive native WindowsAgent polling module on LibreNMS 26.11.0
- `includes/html/pages/device/apps/windows-agent.inc.php`
- application graph definitions for reachability, reboot state, watched
  services, classified services, Event Logs, watched processes, watched TCP
  ports, role visibility, Windows performance depth, AD/DC local health, VMware
  Horizon, TLS health, backup/storage, and Datto backup health

The overlay depends on LibreNMS `unix-agent` already being enabled for the
Windows device. It does not replace SNMP polling and does not change the
Windows-side agent protocol.

The adapter supports the tested LibreNMS 26.5.1 and 26.11.0 paths. On 26.11.0,
enable the device's native UnixAgent method; installation registers the additive
`windows-agent` module. Include it in explicit `-m` poll overrides. No core
module is replaced. First-time registration requires this module; the ordinary
applications include alone can update only an existing enabled application.
Soft-deleted applications are not recreated; explicitly restore their existing
identity to retain graphs. Source observation expiry and `agent_data_valid`
distinguish current telemetry from retained inventory. No alerts are enabled.
On legacy agent-only devices, a failed connection may remain last-observed until
absolute expiry because no native handler executes on that failure path.

The overlay promotes detected SQL engines to a first-level SQL Server
tab after Active Directory, FactoryTalk and Horizon. Five tiles lead with engine
services, local TCP listeners, scheduled work, blocking and pending memory grants.
One issue model drives Overview, SQL status and named attention; generic Roles
keeps a navigation link. Expandable instance evidence supports keyboard and
small screens. SQL performance views reuse the existing RRD family, group units,
mask negative unavailable samples and lazy-load graph images inside disclosures.
No SQL queries, agent changes, RRD schema changes or alerts are introduced.

Counter coverage and collection age qualify the verdict. Evidence older than
15 minutes is labeled stale; the payload has no configurable poll-cadence field.
On SQL collector failure without retained engine rows, Overview and Roles show
unknown collection state and no SQL tab. The current parser does not retain a
last-good SQL snapshot. Component-only hosts do not create an engine tab.

The app page is grouped by purpose under tabs and starts with a compact health
overview. Section detail tables and trend graphs are collapsed by default so
not-detected roles stay visible without blank tables or graph-heavy panels.
FactoryTalk uses an issue-first operational view: a status and next-action
banner, six key metrics, actionable conditions, and the five busiest runtime
processes appear before any inventory. Complete process metrics, product and
service inventory, ports, native Counter Monitor output, and Linx counter rows
remain available in nested disclosures. Primary FactoryTalk trends appear
first, while secondary graphs are one additional disclosure deeper. Issue
counts come only from the FactoryTalk collector's scored health result and
stopped core services. Optional listeners, non-core services, runtime/native
availability, cumulative send failures, and transaction utilization remain
informational and do not change section health.

Horizon uses the same compact operational pattern: collector-confirmed health,
next action, six key service/listener/certificate metrics, and collapsed raw
inventory appear before its two trend graphs. Issue rows correspond only to
the Horizon collector's scored automatic-service, required TCP 443,
expired-certificate, and critical-expiry checks. Optional configured listeners
remain visible without becoming health issues.

The package also installs opt-in central Horizon tools under
`<librenms-root>/windows-agent-overlay/`:

- `horizon-central-config.php` atomically manages the protected LibreNMS
  credential, add-only discovery, pod definitions, validation, worker, and
  fallback;
- `horizon-central-collector.php` queries each configured pod once and merges
  its aggregate snapshot into the existing `windows-agent` application;
- `horizon-central-lib.php` contains the bounded HTTPS client, failover,
  discovery, privacy filtering, and clone-pool scoring logic.
- `horizon-central-coordination.php` contains the credential-free Redis
  registration/trigger producer and distributed lock/cooldown coordination;
- `horizon-central-worker.php` consumes deduplicated site wake-ups only on the
  configured collector node;
- `capabilities.json` exposes the generic overlay/config/private-integration
  compatibility contract.

No collection occurs merely because the overlay is installed. The node must
have a local `.horizon-pods.json`, a credential in its protected `.env`, and an
explicitly enabled worker/fallback. Distributed pollers contain only the
non-secret trigger producer; they have no Horizon credential, pod file, or
private CA requirement. Local configuration and state are outside the overlay
manifest, so install, reapply, and rollback do not overwrite them. See
`docs/horizon-monitoring.md` in the source repository for the staged setup and
validation workflow.

Startup type, current state, and status are displayed as service data only; they
are not used as inclusion or exclusion filters. Role, AD/DFSR, and logged-on
user sections are visibility-only. Auto-classified services, logged-on user
metrics, and AD/DFSR metrics do not create alert rules by default.

## Package Install

Build the portable overlay package from the repo:

```powershell
./scripts/build-overlay-package.ps1 -Version <version>
```

The artifact is written to:

```text
artifacts/librenms-windows-agent-overlay-<version>.tar.gz
```

On a LibreNMS host, extract the package and install it:

```bash
tar -xzf librenms-windows-agent-overlay-<version>.tar.gz
cd librenms-windows-agent-overlay-<version>
LIBRENMS_ROOT=/opt/librenms bash ./install-overlay.sh
```

The installer:

- lints all packaged PHP files before copying
- backs up replaced files under
  `/var/backups/librenms-windows-agent-overlay/<timestamp>/`
- installs only files listed in `manifest.txt`
- runs LibreNMS `validate.php`
- stores a copy of the package under
  `/usr/local/lib/librenms-windows-agent-overlay/current`
- installs `/usr/local/sbin/librenms-windows-agent-overlay-reapply`
- skips unchanged files during reapply so update hooks or timers do not create
  backup churn

The reapply command exists so production hosts can restore the overlay after a
LibreNMS update if custom files are removed or replaced:

```bash
librenms-windows-agent-overlay-reapply
```

For LibreNMS update persistence, run the reapply command after every LibreNMS
upgrade. Sites that use LibreNMS' manual update flow can add it as a final
post-update step. Sites that prefer automatic recovery can install the included
systemd timer after confirming the reapply command is idempotent in their
environment.

Optional example systemd units are included under `systemd/` for sites that
want periodic reapply:

```bash
sudo install -m 0644 systemd/librenms-windows-agent-overlay-reapply.service /etc/systemd/system/
sudo install -m 0644 systemd/librenms-windows-agent-overlay-reapply.timer /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now librenms-windows-agent-overlay-reapply.timer
```

Rollback uses the same manifest:

```bash
LIBRENMS_ROOT=/opt/librenms bash ./rollback-overlay.sh
```

Add `--delete-apps` only when you intentionally want to remove the
`windows-agent` application rows and metrics. Add `--remove-state` only
when you also want to remove the persisted package copy and reapply command.

## Remote Deploy

For the Windows Agent test environment, `scripts/deploy-librenms-overlay.sh` builds this
package, copies it to `windows-agent-librenms`, runs `install-overlay.sh`, and then runs
package validation. Override these variables for another LibreNMS instance:

- `WINDOWS_AGENT_LIBRENMS_HOST`
- `WINDOWS_AGENT_LIBRENMS_SSH_USER`
- `WINDOWS_AGENT_LIBRENMS_SSH_KEY`
- `WINDOWS_AGENT_LIBRENMS_ROOT`
- `WINDOWS_AGENT_EXPECTED_APP_COUNT`
- `WINDOWS_AGENT_EXPECTED_METRIC_COUNT`
- `WINDOWS_AGENT_EXPECTED_DEVICE_IDS`

Use `WINDOWS_AGENT_LIBRENMS_DRY_RUN=1` to preview a remote install.
