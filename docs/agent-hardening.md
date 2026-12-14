# Windows agent hardening

Agent 0.6.19 publishes the safeguards developed and canaried as 0.6.18, plus
verified legacy-firewall removal and a socket-deadline ordering fix. It uses a
new version so the final release is distinguishable from earlier canary bytes.
Overlay 0.6.36 and all published older MSI/config/archive bytes are preserved.

## Behavior and operator settings

- Supply poller IP addresses or CIDR ranges with `install-agent.ps1 -AllowedClients`.
  Upgrades preserve an existing list when that parameter is omitted. An explicit
  `'*'` clears it; no list retains the historical allow-any behavior. Local
  loopback remains accepted for installer readiness. This plaintext listener is
  intended for a trusted monitoring network; it adds no transport encryption.
- The bootstrap owns Domain/Private program-and-port firewall rules with the
  same allowlist. The MSI itself opens no port. Old exact-name rules, including
  the unscoped pre-0.6.14 rule, are removed and checked. The verification API is
  preflighted before deleting anything. If a later check fails, scoped replacements
  are still attempted and the overall deployment fails. A removal/query/creation failure causes the bootstrap to fail after MSI
  installation; the service stays installed for diagnosis, rather than claiming
  a successful hardened deployment or rolling back a committed MSI transaction.
- The service checks monotonic snapshot age and unfinished timed-out collectors
  on a dedicated watchdog thread. `listener.watchdogSeconds` defaults to 900,
  has a floor of three refresh intervals, and can be disabled with zero. Listener
  termination also triggers recovery. Windows restarts an unexpected exit after
  60 seconds. A separate forced-exit backstop protects against a blocked logger
  or finalizer. A timed-out run is not started again while still unfinished.
- Logs roll at about 10 MB with one retained copy; log-write failures do not
  propagate into collection. At most 16 clients are processed concurrently and
  the write deadline is 30 seconds. Cache-warming responses do not satisfy the
  bootstrap's readiness check.
- A Windows kill-on-close job contains the service and its direct descendants;
  helper cancellation also attempts to stop the helper. If job attachment fails,
  the service logs a warning and continues. WMI/COM/SCM-created processes and
  console/`--once` execution are outside this service-job guarantee.

The overlay independently expires source observations after 900 seconds. Cache
refresh time plus worst collection time must remain below that bound; ordinary
poll scheduling adds further observation delay. A larger watchdog threshold
does not extend telemetry validity. The default cache refresh is 240 seconds.
If the oldest abandoned collector finishes, the watchdog may learn of another
unfinished run at the next snapshot; the original start time is retained.

## Validation and limits

Run the portable suite, installer boundary checks and native Windows suite:

```powershell
dotnet run --project tests/LibreNMS.WindowsAgent.Tests -c Release
powershell.exe -NoProfile -File tests/installer/Test-InstallerHardening.ps1
dotnet build tests/LibreNMS.WindowsAgent.NativeTests -c Release
.\tests\LibreNMS.WindowsAgent.NativeTests\bin\Release\net462\LibreNMS.WindowsAgent.NativeTests.exe
```

The native suite targets .NET Framework 4.6.2 and runs on the installed Windows
Framework runtime. It kills its own disposable job host while a real child is
running, then checks the child exits. It invokes the actual Framework socket
writer with normal reads and a forced immediate deadline. The latter requires
observing the deadline branch and completion after real socket closure; Windows
may buffer ordinary large loopback writes without waiting for a reader. This
  does not prove interruption of a write already pending: the immediate close
  can precede the write. Sustained backpressure at the normal 30-second threshold
  also remains unexercised. It
installs no service, collects no workstation inventory and needs no elevation.
The separate .NET 8 tests cover full listener operation and client-slot reuse.

Earlier 0.6.18 service canaries covered Server 2012 R2/2019/2022, upgrades from
0.6.13/0.6.16/0.6.17, preserved configuration, rejected non-pollers and actual
crash/watchdog recovery. One upgrade had transient service-start access failures
before successful installation; their cause remains unconfirmed. The final
0.6.19 MSI is checked by administrative extraction, version/config validation
and MSI table assertions. A subsequent controlled rollout upgraded four existing
0.6.18 canaries through the published bootstrap on native Windows PowerShell
4.0 and 5.1. All MSI exits were zero, exact installed binary hashes matched the
published package, and service startup and recovery configuration, saved configuration and scoped
firewall rules passed verification. Unlisted clients received no payload.

Normal LibreNMS polls stored 0.6.19 with the existing application and metric IDs,
metric counts, SQL inventory and independent central Horizon data preserved.
Later snapshots advanced with changed measurements and zero reported collector
failures/timeouts. Exact previous MSI identities and extracted binary hashes were
matched before installation; protected host-local configuration backups remain.

Follow-up controlled upgrades from 0.6.11, 0.6.16 and 0.6.17 also passed.
Original registered MSI family/package identities and extracted binaries matched
retained published packages before installation. Existing application/metric
identities, SQL inventory and independent central Horizon data were retained.
Normal polls and later changed snapshots advanced without reported collector
failures/timeouts. Stable service process IDs/start times, configured recovery
and absence of new service-failure/watchdog errors were checked over at least
the default watchdog observation window. Temporary tasks and connections were
checked before releasing the credential process.

Configuration preservation keeps configured collector lists and client access.
It does not enable deliberately omitted collectors or restrict an existing empty
allowlist. The reviewed migration allows known default additions while retaining
these choices. Inspect the resulting access scope during an operator rollout.

This existing-installation evidence does not establish full fleet acceptance.
Host-side Windows Installer failures require separate investigation; retain the
original package/configuration and avoid automatic retry of an uncertain MSI.
The full elevated clean-machine matrix, sustained socket backpressure and
deliberate fault injection on the final installed release remain unexercised.
No LibreNMS core or overlay deployment was part of this agent rollout.

The actual metadata producer is unchanged except its assembly version. Its
shared contract fixture is regenerated from source for 0.6.19 and exercised
through native discovery, polling and storage on the two certified LibreNMS
tags. See [the compatibility report](librenms-compatibility.md) for core/runtime
and distributed-deployment limits. No alert is created or enabled by this release.

## Upgrade and rollback

Retain the previous MSI, matching configuration and a configuration backup.
Use the public bootstrap to upgrade; it preserves the saved allowlist. Include
all pollers that may own the device when initially specifying that list. Verify
fresh source timestamps, successful collector counts and rejection of an
unlisted client before expanding rollout. Publication updates no installed host.

MSI blocks an in-place downgrade. To roll back, retain the saved configuration
and explicit poller list, uninstall the new MSI, and use the current hardened
bootstrap with `-Version <previous-version> -BaseUrl <retained-package-root> -AllowedClients <saved-poller-list>`
against the retained matching MSI/config/checksums. Verify the restored config
and both managed firewall scopes. Older public bootstraps clear the allowlist;
older MSIs can rewrite existing firewall exceptions broadly. A raw older-MSI
reinstall therefore requires explicit configuration/firewall restoration before
acceptance. Do not open the listener broadly for recovery.
Retain the previous release's checksum manifest as well as its payloads; the
current public manifest does not retain every older package entry.
Agent 0.6.17 also requires explicit `127.0.0.1` permission for the bootstrap's
local readiness probe. Include it alongside the saved pollers when testing that
rollback; current-agent reinstallation can restore the original configured list.
