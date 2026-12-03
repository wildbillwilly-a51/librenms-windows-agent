# Codex Handoff

## Objective

Verify owner-approved existing-installation upgrades to the published hardened
Windows agent, preserving the independent overlay and existing monitoring data.

## Current State

Agent 0.6.19 is published. Controlled upgrade paths from 0.6.11, 0.6.16, 0.6.17
and 0.6.18 passed exact published binary, configuration, service-stability and
native LibreNMS storage checks. Application/metric identities and SQL/independent
central Horizon data were preserved. Later snapshots changed without reported
collector failures/timeouts. Configured collectors/client access were retained;
empty allowlists remain open. Protected original packages/configuration remain
available for rollback.

Full fleet acceptance remains incomplete because host-side Windows Installer
exceptions require separate investigation. Private operational handoff/evidence
records the remaining scope. Preserve working old installations and reconcile
their state before another MSI action. This does not establish an agent
binary/protocol defect or authorize host maintenance beyond the owner's scope.

Overlay 0.6.36 and all immutable artifacts are unchanged. No LibreNMS core/overlay,
alert handling, global policy change or reboot was performed. Operational
identities, credentials, scripts and detailed evidence stay outside this public
repository. Unrelated work and existing worktrees are preserved.

## Validation Completed

- Release: 106 portable, three native Windows Framework, 14 installer and five
  compiled-payload privacy checks; exact MSI extraction/version/config/tables,
  clean mapped-path build and committed public history/archive/byte audits.
- Tagged native LibreNMS: 26 checks on 26.5.1 and 30 on 26.11.0, package
  install/reapply/rollback; PHP parser39/page39/SQL32/Horizon38/reporter17/
  telemetry16 and 88 lint checks. No lab services started for the live rollout.
- Native Windows PowerShell 4.0/5.1 upgrades; exact prior MSI/package/binary proof;
  accepted bootstrap/MSI exits zero; preserved configuration/access; automatic
  services/recovery; normal polls and later changed measurements; stable process
  and start times over the watchdog observation window; final task/connection
  cleanup and credential-process exit checked.
- Native operational regression cases covered migration/recovery, MSI metadata,
  reconciliation/deadlines, timestamp equivalence, held-host monitoring, bundle
  rejection with credential retention, partial acceptance and cleanup. These
  private operational checks do not imply clean-machine acceptance.
- Claude challenged design and reviewed code/native preparation findings.
  Later operational corrections and live acceptance were lead-verified.

## Remaining Limits

Full clean-machine acceptance, sustained normal-threshold socket backpressure
and deliberate fault injection on the final installed service remain unexercised.
Earlier canaries exercised recovery faults. Native target lab coverage used
Alpine/PHP 8.4; Ubuntu/distributed limits remain in docs/librenms-compatibility.md.
No compatibility promise covers unknown releases.

## Next Action

Continue the remaining host-side installer investigation under its approved
private operational scope, then require fresh installation/monitoring acceptance
before marking that rollout complete.
