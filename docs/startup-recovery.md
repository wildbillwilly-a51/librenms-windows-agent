# Startup timeout recovery

Agent 0.6.20 adds bounded recovery for the demonstrated pre-dispatch timeout.
The final MSI completed native acceptance on Server 2019/2022 Desktop Experience
guests. Claude reviewed the final implementation and supplied native findings; no blocker
was found for publication or the two bounded canaries. Publication and rollout
are tracked in the handoff.

Windows service failure actions do not reliably retry a process that never
connects to the service controller. The agent's collector watchdog starts after
that connection, so it cannot cover this earlier window. Configuration and
collector construction remain outside the service's initial connection path.

The MSI installs a separate, short-lived .NET Framework helper and the
`\LibreNMS\Windows Agent Startup Recovery` scheduled task. The task runs as
LocalSystem after SCM event 7000 for the agent's internal or default display name
with error 1053,
delayed 60 seconds. A boot trigger after two minutes covers a timeout
recorded before the event subscription became available. Neither trigger starts
a service without the helper's checks.
Each trigger also repeats eligibility checks every two minutes for ten minutes.
This bounds deferral during an installer transaction or a briefly unavailable
event record. It does not increase the three-start budget. A block lasting beyond
that window requires operator investigation.

The helper requires all of these conditions:

- The caller is LocalSystem and Windows Installer is not executing a transaction.
- The service is Automatic, stopped, and has no SCM process ID.
- Its latest SCM start/state event is a current-boot 7000/1053 timeout, between
  55 seconds and 15 minutes old. A later normal start, stop, or different startup
  error prevents recovery. The service's current exit code alone is insufficient:
  it can be zero after a process exits without ever connecting.
  Monotonic Windows uptime supplies the boot boundary even after System-log
  rollover has removed the original boot event.
- This timeout has not already been handled and fewer than three recovery starts
  have been attempted during the current service lifetime within this boot.
- The timeout is newer than task registration or reapply, preserving an explicit
  installation with `START_AGENT_SERVICE=0` even after an earlier start timeout.

The helper records the attempt before asking SCM to start the fixed service name.
It never executes event data, downloads commands, changes the service image,
kills a lingering process, or changes service timeouts. Concurrent actions are
excluded. The task has no restart-on-failure policy and has a two-minute limit.
Attempts and handled record IDs live in a volatile registry subkey of the service;
reboot or removal of the service clears them. Repair does not reset the counter.
Exhausting the budget requires operator investigation; success does not replenish
the budget within the same boot.

Changing the service to Manual or Disabled prevents recovery. A normal service
stop or a clean configuration failure (1064) also prevents recovery. Event-log
clearing, unavailable events, an old timeout, or a forward clock step beyond
the 15-minute age window fail closed. These guards are
observations, not a transaction with an administrator's simultaneous commands;
use Manual or Disabled when holding a service stopped for maintenance.

The task action and its definition are writable only by administrators and
LocalSystem. Installation runs no PowerShell script and changes no execution
policy. MSI custom actions snapshot the task definition, register after service
startup, remove before service shutdown on uninstall, and restore the snapshot
on rollback. The transaction snapshot persists across reboot and is restricted
to administrators and LocalSystem; it is removed on commit or completed rollback.
An existing task must also have the SYSTEM service-account principal, trusted
owner, and the product's protected administrator/SYSTEM permissions. A matching
description alone is insufficient. Conflicting tasks are preserved and cause
installation to fail; their XML is never elevated during rollback.
The embedded action executable remains available during rollback.
Windows Installer rollback must be enabled. The task does not run during an
active installer transaction.

Inspect the native Task Scheduler Operational action-completion records and the
service's volatile `StartupRecovery` subkey for diagnostics. Task Scheduler can
wrap a nonzero action exit code as `HRESULT_FROM_WIN32(code)`. Last Run Result
can also describe an ignored concurrent repetition rather than the helper's
completed action. Helper exit codes are:

| Code | Meaning |
| --- | --- |
| 0 | SCM accepted the recovery start, or an MSI task action completed |
| 10 | Caller is not LocalSystem |
| 11 | An installer transaction is active or cannot safely be inspected |
| 12 | Service is not Automatic and stopped without an SCM PID |
| 13 | No eligible recent current-boot timeout |
| 14 | Timeout record was already handled |
| 15 | Three-attempt budget exhausted |
| 16 | Another recovery action holds the mutex |
| 17 | Timeout is too recent |
| 18 | Helper action failed |
| 20 | Recovery start also timed out; a new timeout event may trigger a retry |
| 21 | SCM rejected the recovery start with another error |

Use `tests/installer/Invoke-VmStartupRecoveryAcceptance.ps1` only in a guarded
disposable Windows VM. It intentionally changes the real service's image path
to an inert process, verifies a native dispatcher timeout, observes the actual
task, and restores the original configuration. Successful cleanup is not counted
as automatic recovery. The `budget` case consumes the remaining retry budget;
reboot before additional positive cases. Keep normal startup acceptance separate
from recovered startup acceptance.

## Native acceptance and limits

The qualified MSI SHA256 is
`8300d78fc1a1f2f9d77eae95b1f58f387e3ae08c331a2e7b1af8468c983628ed`.

| Check | Server 2019 | Server 2022 |
| --- | --- | --- |
| Real event-task recovery with full fresh telemetry | Pass, one attempt | Pass, one attempt |
| Automatic boot fault recovery | Pass, two bounded attempts after late fixture restoration | Pass, one attempt |
| Normal boot, clean kernel chain and full telemetry | Pass | Pass |
| Repair/major-upgrade rollback, uninstall and fresh install | Pass | Pass |
| Published predecessor upgrade and bootstrap stop/reapply | Pass | Pass |
| Reject conflicting task principal and permissions without elevation | Pass | Pass |
| Actual unrelated-MSI deferral followed by recovery | Earlier recovery layer | Final MSI pass |
| Failed fresh install removes task, service and journal | Not repeated | Pass |

The Server 2019 single-attempt boot fixture was unqualified: its guarded path
restoration arrived after the first recovery start. Preserve that failed receipt.
A separate observation verified two native dispatcher timeouts, one timed-out
recovery action, one successful retry, a single healthy service startup and full
fresh telemetry, without manually starting the service. This is retry coverage,
not a successful single-attempt fixture.

Manual/Disabled, clean 1064 and exhausted-budget controls passed on the preceding
recovery layer; those recovery and trigger code paths are unchanged. The final
package adds the stricter installation/rollback ownership boundary. Core/Service
source also remains unchanged from the earlier candidate: PE comparisons matched
method signatures, bodies, exception handlers, member/type references and managed
resources. Their recorded Git build revision changed, so binary hashes differ.
Earlier watchdog, soak, backpressure and paired LibreNMS storage evidence is
reused for those unchanged code paths; final-package native checks above use the
new exact MSI. Parser, application, SQL, telemetry and central Horizon regressions
also passed after reconciling the current overlay.

The original system-wide pause mechanism remains unproven. Read-only host/WSL
telemetry was active during this qualification; no original-size pause recurred.
This recovery boundary does not certify Server Core, every Framework/Windows
release, installed SQL/Horizon roles or unknown future LibreNMS releases. Keep
normal startup qualification separate from recovered startup, preserve failed
receipts and use guarded disposable systems for faults.

A healthy running service normally produces guard exit 12, an informational
no-op. Task Scheduler may display its HRESULT form as Last Run Result. Keep
these expected guard results distinct from an unexpected exception (18 and
Application error 1010). Canary checks inspect actual task results and monitoring
before treating the new task as operationally quiet.

If an administrator-edited task blocks maintenance, export and inspect its XML
and security first. For a confirmed product task, an authorized administrator
can remove only \LibreNMS\Windows Agent Startup Recovery and rerun the installer
to restore the standard definition. Preserve unrelated conflicting tasks.
An unfinished InstallerTransactions GUID also fails closed: verify that no
transaction is active and retain its snapshot before resolving that exact key.
