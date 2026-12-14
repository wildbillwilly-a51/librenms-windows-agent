# Codex Handoff

## Objective

Complete the startup-recovery repair with Claude, publish the qualified package,
then upgrade and verify only the two owner-approved secondary canaries.

## Current State

Agent 0.6.20 is published in release commit
`3e3083bee0c41bda6b668c0a580d67fe2d1fbf53`. The canonical MSI is:
`8300d78fc1a1f2f9d77eae95b1f58f387e3ae08c331a2e7b1af8468c983628ed`.
Its helper is
`52229fd82bd4ad47ddb9d253b73e12929ab6aba2314fd79def5de54686c5aec2`.
Native qualification passed. Claude found no blocker to publication or the two
authorized canaries. Both received fresh installations with MSI/bootstrap exit0,
exact binaries, SYSTEM task security and restricted access/firewall scope.
Their processes, configuration and host boot times stayed stable while complete
23-collector payloads and real uptime measurements advanced. One canary gained
its application through normal polling, then advanced stored measurements across
two polls with one application and all 227 metric identities preserved. The other
needs owner approval for a new monitoring inventory record. No inventory write has been performed.
The upstream Horizon changes and immutable overlay 0.6.38 are preserved.

The helper provides current-boot 1053 eligibility, bounded installer deferral,
three recovery starts per boot/service lifetime, and a persistent protected MSI
journal. It validates task identity, ownership and permissions before trusting
rollback XML. See [the design, native matrix and limits](startup-recovery.md).

## Validation Completed

- Release build, 106 portable checks, installer metadata/extraction, compiled
  privacy and non-System rejection; current PHP parser/application/SQL/telemetry/
  Horizon fixtures, output classification and offline SQL graph fixtures.
- Exact MSI installation, seven lifecycle transactions, failed repair/major
  rollback, uninstall/fresh installation, predecessor upgrade, bootstrap stop/
  reapply and conflicting task rejection on Server 2019/2022 Desktop Experience.
- Real full-telemetry task recovery and healthy boots on both guests. Server
  2022 also passed automatic single-attempt recovery, actual unrelated-MSI
  deferral and failed fresh-install cleanup.
- Server 2019's original single-attempt boot fixture remains unqualified because
  path restoration arrived after the first retry started. A separate observation
  proved two bounded attempts, one healthy startup, full telemetry and no manual
  start. The final normal boot passed the unchanged strict verifier.
- Core/Service source matches the earlier candidate. PE method/body/handler,
  reference and resource comparisons match; the Git build stamp and binary hashes
  changed. Earlier unaffected watchdog, soak, backpressure and LibreNMS storage
  evidence is reused with that explicit limitation.

## Relevant Decisions

Preserve all failed/unqualified receipts. The original system-wide pause's cause
remains unproven. Do not count warming payloads or change normal boot criteria.
Task Scheduler action codes may be HRESULT-wrapped. Test task security through
actual descriptors; definition updates can retain old permissions.
Private operational evidence stays outside this public checkout.

## Next Action

Await the owner's inventory-write decision for the unregistered canary before
adding it through the native device API/CLI. Both owned lab guests and observers
are stopped. Broader rollout remains outside the approved two-canary scope.
