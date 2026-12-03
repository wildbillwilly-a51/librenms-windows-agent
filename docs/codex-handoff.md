# Codex Handoff

## Objective

Finish and publish Windows agent hardening while preserving overlay 0.6.36 and
all immutable prior releases. Leave installed-host rollout explicit.

## Current State

Agent 0.6.19 is the promoted installer default, reconciled from the preserved
0.6.18 branch onto current main. MSI/config and installer default are aligned;
overlay 0.6.36 is unchanged. Original worktrees are preserved. Existing canaries
still run unpublished 0.6.18 bytes built before the final watchdog read fix;
none has been upgraded to the final 0.6.19 MSI by this task. Private deployment
identities and evidence remain outside the public source.

## Validation Completed

- 106 portable checks; 3 native Windows Framework job/socket checks; 14 installer
  assertions; real standard-user PowerShell 5.1 COM lookup, without rule changes.
- Five compiled-payload privacy checks (including both UTF-16 offsets), actual
  extracted binary/path/string audits, and a forced clean mapped-path build.
- Agent-only build and exact MSI administrative extraction, version/config and
  recovery/MSI table checks. All earlier artifacts and overlay bytes preserved.
- Real producer metadata/warming fixture regenerated for 0.6.19; native old/new
  LibreNMS checks26/30, package install/reapply/rollback; PHP parser39/page39/
  SQL32/Horizon38/reporter17/telemetry16 and 88 source lint checks.
- Bounded read-only canary checks found fresh, advancing 0.6.18 telemetry. One
  TCP connection gap recovered with no demonstrated cause; privileged health
  inspection was incomplete. No endpoint, firewall or alert changes.

## Relevant Decisions

Use 0.6.19 rather than recut earlier canary identity. Keep optional allowlists
and preserved settings. Firewall verification is preflighted; after deletion,
replacement rules are still attempted even if later verification fails. Such
failures leave the MSI installed but fail the overall bootstrap. The native
forced-deadline test does not prove sustained backpressure or interruption of
an already-pending write. See docs/agent-hardening.md for scope and limitations.

## Validation Remaining

Claude accepted the final corrective source and packaging correction; exact MSI
extraction passed. The lead verified the later UTF-16 guard alignment correction.
Publication requires the committed snapshot/history/archive safety audit.
Controlled final-MSI service installation,
full elevated clean-machine acceptance, direct 0.6.11 upgrade, and native Ubuntu/
distributed integration remain deployment gates. No fleet GO is implied.

## Next Action

Complete release audit/publication, then report the exact release and remaining
canary/rollout boundary without changing installed hosts implicitly.
