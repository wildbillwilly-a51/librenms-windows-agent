# Codex Handoff

## Objective

Publish the hardened Windows agent and verify the final MSI on the four
owner-approved existing canaries, preserving the independent overlay release.

## Current State

Agent 0.6.19 is published and the controlled four-canary upgrade from 0.6.18 is
complete. Exact installed binary hashes match the published MSI. All four passed
native installation and monitoring acceptance. Configuration/restrictions,
service recovery, application/metric identities and SQL/central Horizon data
were preserved. Later snapshots advanced with changed measurements and zero
reported collector failures/timeouts. The temporary credential process exited.

Overlay 0.6.36 and all immutable artifacts are unchanged. No broader fleet,
LibreNMS core/overlay or alert changes were made by this rollout. Private
operational identities, controller scripts and evidence remain outside this
public repository. Original worktrees and unrelated work are preserved.

## Validation Completed

- Release: 106 portable, three native Windows Framework, 14 installer and five
  compiled-payload privacy checks; exact MSI extraction/version/config/tables,
  clean mapped-path build, committed history/archive and public byte audits.
- Native tagged LibreNMS integration: 26 checks on 26.5.1 and 30 on 26.11.0,
  install/reapply/rollback; PHP parser39/page39/SQL32/Horizon38/reporter17/
  telemetry16 and 88 lint checks. Lab resources remain stopped or removed.
- Final MSI service upgrades: native Windows PowerShell 4.0/5.1, zero MSI exits,
  exact installed binaries, preserved configuration and firewall restrictions,
  automatic running services and configured recovery. Unlisted workstation
  clients received no payload. Every host passed normal LibreNMS storage and
  later changed-cache observations before completion.
- Complete previous MSI ProductCode/PackageCode and extracted binary contents
  matched every installed canary before upgrading. Protected host-local
  configuration backups and exact previous packages remain for rollback.
- Claude challenged the design and reviewed source/scripts. Later orchestration
  corrections and live rollout findings were verified by the lead.

## Relevant Decisions

Keep 0.6.19 distinct from earlier canary bytes; never recut published artifacts.
Earlier 0.6.18 packages were byte-matched, and their stuck-record metadata means
the previous pre-fix source attribution was unsupported. Retain operator rollout
control and scoped restrictions. No automatic downgrade or reboot was performed.
See docs/agent-hardening.md for rollback and runtime evidence.

## Remaining Limits

This is bounded canary evidence, not fleet acceptance. Direct 0.6.11 upgrade,
full clean-machine acceptance, sustained normal-threshold socket backpressure,
and deliberate fault injection against the final installed service remain
unexercised. The native target lab used Alpine/PHP 8.4; native Ubuntu/distributed
integration limits remain in docs/librenms-compatibility.md. No compatibility
promise covers unknown releases.
