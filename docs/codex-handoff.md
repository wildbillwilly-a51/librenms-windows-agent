# Codex Handoff

## Objective

Repair Windows Agent integration across LibreNMS 26.5.1 and 26.11.0 without
replacing core modules, changing the agent protocol or deploying a host.

## Current State

Overlay 0.6.36 is the promoted installer default. A small compatibility adapter,
isolated shared parser and capability-gated additive module support both tagged
cores. Stable application/RRD identities and SQL/Horizon data are retained.
The Windows agent 0.6.17 MSI/config and previously published artifacts are unchanged.
Claude reviewed the design and final corrective diff through work-partners.

## Validation Completed

- Real producer-source metadata/warming contracts at native TCP endpoints;
  26 old-core and 30 target-core checks, including normal first full polling.
- Package install, ownership migration, repeated reapply, full overlay-file
  loss/recovery, and native rollback preserving data/metrics/RRD identity.
- PHP 8.3/8.4 parser39/page39/SQL32/Horizon38/reporter17 fixtures, five SQL graph
  renders, 16 telemetry checks, 94 portable checks, source/package lint and shell syntax.
- Exact package checksum and immutable prior artifacts checked. Native evidence
  remains outside the public tree; see docs/librenms-compatibility.md and work log.

## Relevant Decisions

The installed module owns modern parsing regardless of native selection overrides.
Legacy parser runs once; soft deletion is respected; active legacy ownership is
migrated before discovery resumes. Source expiry is absolute; warm/skewed agents
remain reachable while telemetry is unknown. Legacy immediate-failure limits,
cache refresh bounds, native Ubuntu/distributed and future-core limits are explicit
in the compatibility document. No production deployment or alert-policy change.
