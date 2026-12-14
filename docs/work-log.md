# Work Log
## 2026-12-13 — Bounded startup recovery and final-package qualification

- Added a small native SYSTEM task action around the pre-dispatch failure window,
  current-boot/1053 eligibility, bounded MSI deferral and a three-start cap. Kept
  normal stop, Manual/Disabled and clean startup-failure behavior.
- Protected MSI task snapshots across reboot and rejected foreign task identity,
  ownership or permissions before rollback could replay XML as SYSTEM.
- Passed exact-package native install/reapply, predecessor upgrade, failed repair
  and major-upgrade rollback, uninstall/fresh installation, task conflict rejection,
  complete telemetry recovery and healthy boots on Server 2019/2022. Server 2022
  also passed real unrelated-MSI deferral and failed fresh-install cleanup.
- Preserved the unqualified Server 2019 single-attempt boot case; separate native
  evidence proves bounded recovery after the fixture repaired the path late.
  Retained earlier failures and the unproven underlying host-pause mechanism.
- Reconciled current Horizon/overlay commits and preserved immutable overlay
  0.6.38. Rebuilt with the current source revision; unchanged Core/Service code
  matched method/handler/reference/resource comparisons for regression reuse.
- Portable, installer, privacy and PHP parser/application/SQL/telemetry/Horizon
  checks passed. SQL graph fixtures passed in an offline retained official image.
  Claude reviewed the final code and supplied findings without a blocker for
  publication and the two approved canaries. Published the exact qualified MSI
  after complete snapshot/history safety checks; public download hash matches.
- Installed both approved canaries through the existing operator route. Verified
  exact bytes, protected task, restricted firewall/client policy, no host reboot,
  stable process/configuration and advancing healthy telemetry from the poller.
  Normal monitoring registered one application and refreshed changing stored
  measurements across two normal polls with all 227 metric identities stable.
  The second inventory addition
  awaits the owner's separate write-access decision. No wider rollout occurred.
- Verified healthy native task runs return guard12 with zero starts and no helper
  Application1010; stopped both retained guests and all task-owned observers.

## 2026-12-04 — Candidate package acceptance and shutdown proof

- Kept agent 0.6.20 unpublished while qualifying the exact MSI on disposable
  Server 2019/2022 guests. Runtime/bootstrap bytes remain the post-build reviewed
  version; test and documentation changes required no MSI rebuild.
- Passed installation/reapply/rollback and retained-config file restoration,
  startup faults, configuration activation, independent watchdog recovery,
  default-cadence soaks, native socket limits and changing LibreNMS storage.
- Completed five isolated and five qualifying paired boots per OS. Preserved a
  genuine automatic-start timeout and uncounted shutdown-evidence attempts.
- Replaced the bare EventLog marker prerequisite with a required native kernel
  shutdown chain after auditing all 18 prior qualifying boots. Added synthetic
  rejection cases, bounded exact-drive identity queries and helper hash receipts;
  the current full verifier passed natively on both guests and two new boots.
- Claude reviewed the actual revised logic and found no blocking bug or false
  pass. Final native storage passed on both versions and guests, including the
  expected-host check. The independent never-connects diagnostic did not retry
  with either non-crash recovery flag; owned services/processes were removed.
  Final Claude findings review found no blocking code/evidence bug and agreed
  with the retained release hold. No production upgrade or public release occurred.

## 2026-12-04 (Bootstrap repair and acceptance in progress)

- Implement the reviewed config-activation repair without changing immutable
  agent/overlay payloads. Five focused mocked cases and 14 existing installer
  checks passed. Native Server 2022 reapply admitted newly allowed pollers and
  retained rejection of an independent denied source without manual restart.
- Expand native lifecycle checks to retained-config uninstall/reinstall after
  missing or same-version modified managed files. Server 2022 passed 22 MSI
  transactions with known-good file restoration and preserved config bytes.
- Prove helper independence using the public Python controller and actual
  launching-shell termination. Correct the fault helper's scalar receipts,
  cleanup method, timing bounds and scheduler completion checks. The revised
  accelerated WMI fault passed on Server 2022 with sustained frozen data,
  watchdog Exit(1), automatic recovery, fresh telemetry and clean provider/task
  cleanup. Later receipt-hash/partial-suspension safeguards need a new run.
- Preserve a later Server 2019 cold-boot failure: SCM connect timeout left the
  automatic agent stopped without recovery. Earlier successful boots do not
  clear this gate. Isolated/load diagnosis and the remaining Server 2019 matrix
  are pending; no runtime workaround or production change has been made.
- Continue Claude source/findings review under the owner's explicit allowance
  for additional consultations. Add public source-policy and repeated cold-boot
  procedures and bind fault receipts to script revisions. Post-fault default
  soak, final matrix/findings review, public audit and publication remain open.

## 2026-12-03 (Clean-VM acceptance in progress)

- Verify the immutable final MSI on clean Server 2019/2022 Desktop Experience
  evaluation guests with recorded Framework, exact runtime hashes and strict
  non-domain/CD/name/UUID interlocks. Lifecycle, retained-version rollback,
  restricted ingress, default 960-second soaks and automatic boot startup passed.
- Exercise actual shipped code against external stalled writers twice per OS;
  require all sixteen native deadline warnings, seventeenth-client rejection,
  recovered full responses, runtime loading and child-job cleanup proof.
- Poll real Windows payloads through native LibreNMS 26.5.1/26.11.0; verify
  automatic registration, changing measurements/freshness and stable metric/RRD
  identities. Qualify the legacy unavailable path with working synthetic SNMP
  plus real Windows TCP; preserve the failed ping-only immediate-unknown check.
- Record the demonstrated same-version bootstrap reload defect separately from
  healthy reapply. Damaged-file repair and the revised independent WMI-stall
  fixture remain unqualified. Claude reviewed the initial plan; additional
  defect-design and actual findings reviews remain pending at the skill call cap.
- Keep production rollout held, immutable agent/overlay bytes unchanged, private
  operational evidence outside this repository, and these changes uncommitted
  until the remaining implementation/review gates are resolved.

## 2026-12-12 (Overlay 0.6.38 root-only staging)

- The managed 0.6.37 install stopped before copying payload files because
  the LibreNMS account could not open the capability probe in root-only
  staging. The installer now streams the probe to PHP under that account.
- Passed native install, polling, reapply, and rollback from root-only staging
  on LibreNMS 26.5.1 and 26.11.0 (26 and 30 checks), all 136 overlay fixture
  checks, installer syntax, and 88 packaged PHP lints. Reused the portable
  Windows agent results from the preceding build.
- Overlay SHA-256 `faebe1bb5a6931b42b584077898302053bdca3989c574bd407ea97500e3ff3d7`.

## 2026-12-12 (Horizon desktop pool inventory)

- Include every desktop pool returned by the Horizon pod API. Show the reported
  pool type, source, and status for manual, full-clone, published RDS, and
  unfamiliar pool types. Keep capacity scoring scoped to instant and linked clones.
- Passed Horizon collector and reporter fixtures, parser and concurrent-save
  fixtures, dashboard rendering, PHP syntax, and diff checks. Fixtures also cover
  missing status and continued clone-only alert metrics.
- Work Partners review found that a failed pool request could clear both pool
  lists and report complete coverage. Reproduced the failure offline. Use the
  collector's failover and stale-snapshot behavior for failed inventory reads.
  Regression fixtures cover timeout, invalid response shape, first collection,
  and a valid empty inventory. The final lead check covers empty HTTP bodies
  and empty JSON objects, which must enter failover as failed reads.
- Built overlay 0.6.37 with the release builder. All 136 overlay fixture
  checks, portable agent tests, installer syntax, and packaged PHP lint passed.
  Verified the payload manifest and preserved the published Windows agent
  package and configuration. Overlay SHA-256:
  `4002b4e0b3242db93ae7f3634ae8765492d35ef0c7e7b574c08642a91b383573`.

## 2026-12-03 (Legacy upgrade validation)

- Verify successful direct upgrades from 0.6.11, 0.6.16 and 0.6.17 to the exact
  published 0.6.19 MSI. Accepted bootstrap/MSI runs returned zero. Match original
  package/family identities and extracted binaries before installation; retain
  protected original configuration backups and exact rollback packages.
- Preserve configured collectors/access, application/metric identities and
  SQL/independent central Horizon data. Allow only reviewed configuration defaults.
  Check normal LibreNMS polls, later changed measurements, stable service process
  and start times, configured recovery and no new service-failure/watchdog errors
  over the observation window. Check temporary tasks/connections before release.
- Keep host installer exceptions explicitly held, with the original working
  agent/configuration retained. Do not treat successful paths as full fleet
  acceptance or automatically replay an uncertain MSI. Empty allowlists remain
  open; an upgrade does not silently establish a new access policy.
- Native operational checks covered migration/recovery, MSI metadata,
  reconciliation/deadlines, equivalent timestamp formatting, explicit held-host
  monitoring, credential retention after rejected bundles and terminal cleanup.
  Claude reviewed design/code/native preparation; later operational corrections
  and live acceptance were verified by the lead. Operational scripts/identities
  and detailed evidence remain private. This public change is documentation only.
- Preserve immutable agent/overlay bytes. No core/overlay, alert handling,
  global policy or reboot was part of this validation. Clean-machine,
  sustained-backpressure and final deliberate fault-injection limits remain.

## 2026-12-03 (Final MSI canary rollout)

- Upgrade four existing 0.6.18 canaries to the immutable published 0.6.19 MSI,
  using the public bootstrap and native PowerShell 4.0/5.1. All MSI exits were
  zero. Verify installed binary hashes, automatic service health and recovery settings,
  unchanged configuration content and matching scoped firewall rules. Unlisted
  workstation connections closed without returning payloads.
- Require each host's normal LibreNMS poll to store the new version before
  advancing. Preserve application/metric IDs and counts, SQL inventory and
  independent central Horizon data. Confirm later changed snapshots and zero
  reported collector failures/timeouts. Retain exact matching old MSI packages
  and protected host-local configuration backups. Operational identities,
  scripts and evidence remain outside this public repository.
- Correct the earlier unsupported attribution that old canaries predated the
  final watchdog read fix: matching retained packages contain the stuck-record
  type; an exact source-commit attribution was not established.
- Claude challenged the rollout design and reviewed scripts. Later orchestration
  corrections and live acceptance were verified by the lead. Operational details
  remain in the private deployment evidence.
- No broader fleet, LibreNMS core/overlay, alert, credential-store or access-policy
  change was made by this rollout. No reboot or deliberate live recovery fault
  injection was performed; clean-machine/direct-old-version and sustained socket
  backpressure limits remain. Public update is documentation only; package and
  overlay bytes are unchanged. Retained upgrade lab services remain stopped.

## 2026-12-03 (Windows agent 0.6.19 hardening release)

- Reconciled the preserved 0.6.18 hardening branch with overlay 0.6.36. Use a
  new agent version so final bytes remain distinguishable from earlier canaries;
  preserve all published artifacts and the overlay bytes. The Windows metadata
  producer is unchanged apart from its assembly version; regenerate its shared
  synthetic wire fixture from the actual source.
- Retain allowlist/firewall scoping, bounded logging/client handling, the
  snapshot/unfinished-collector watchdog, Windows recovery and service child-job
  cleanup. Verify legacy-rule removal, preflight the verification API before
  deletion, still attempt replacements after later verification failure, and
  report incomplete hardening without rolling back an already committed MSI.
  Acquire the socket stream before its close deadline can run.
- Validation: 106 portable checks; three native Windows Framework checks using
  the actual service job and socket writer; 14 installer assertions; real
  read-only firewall COM lookup on standard-user Windows PowerShell 5.1;
  agent-only release build, exact MSI extraction/config validation and MSI table
  assertions. The forced immediate deadline proves real socket closure and
  handler completion, not interruption of an already-pending write or sustained
  backpressure at the default threshold.
- Native LibreNMS integration with the regenerated 0.6.19 wire fixture passed
  26 checks on 26.5.1 and 30 on 26.11.0, including first registration, changing
  values, isolation, install/reapply and rollback. PHP parser39/page39/SQL32/
  Horizon38/reporter17/telemetry16 and 88 source lint checks passed. Test resources
  were removed on exit. Operational evidence remains outside the public tree.
- Earlier 0.6.18 canaries responded with advancing timestamps during a bounded
  follow-up. One endpoint had a transient TCP connection gap that recovered;
  its cause is unconfirmed and privileged health inspection was incomplete.
  Final 0.6.19 has not been service-installed by these tests. Controlled rollout,
  the full elevated clean-machine matrix and direct 0.6.11 upgrade remain
  installation-specific acceptance. No fleet or overlay deployment, alert
  handling, production configuration change or access-policy change was made.
- Claude challenged the design, reviewed the imported hardening and corrective
  source, and separated publication requirements from operational rollout gates.
- Extracted-payload audit caught local PDB paths in an unpublished candidate:
  incremental compilation reused developer assemblies despite no-symbol options.
  Force a clean mapped-path service build and check actual staged binaries for
  private build paths before packaging. Rebuild and revalidate the unpublished
  candidate; no published version was overwritten. The prior 0.6.17 compiled
  payload was independently checked and remains unchanged.
- Claude reviewed the packaging correction. The lead additionally closed the
  UTF-16 offset gap in the compiled-path guard and verified five privacy cases
  plus the actual extracted final binaries. Secret scanning also covered
  extracted ASCII/UTF-16 binary strings, rather than relying on a scanner's
  default treatment of binary files.

## 2026-11-30 (Overlay 0.6.36: native LibreNMS compatibility)

- Reconciled source with published 0.6.35; preserved independent feature branches
  and immutable releases. Reproduced missing first registration on 26.11.0 and
  demonstrated two parser executions in one 26.5.1 SNMP-plus-agent poll.
- Added native capability detection, an additive module, isolated shared parser,
  stable registration and absolute telemetry validity. Partial validity updates
  preserve sibling SQL/Horizon data and metrics. Soft deletion requires explicit
  restoration; new agent-owned apps survive SNMP discovery.
- Validation: native retained-lab checks on both tagged cores; reusable isolated
  harness; package install, repeated reapply and full overlay-file loss/recovery;
  existing parser/page/Horizon/reporter/SQL fixtures on PHP 8.3 and 8.4, five SQL
  graph renders, 16 telemetry checks, source/package lint and 94 portable checks.
  Exact result receipts and image identities remain outside the public tree.
- Native tests use headers produced by the actual metadata collector and cache
  warming renderer (`checkmk_tcp`, four-part version, round-trip UTC). Coverage
  includes reachability versus clock/collector validity, normal full polling,
  explicit module overrides and stable validity-metric identity through recovery.
- Claude reviewed design and corrected implementation. The lead separately
  verified final test-harness credential generation/log redaction after that
  review; no fixed database credential is embedded in the reusable harness.
- The official images use Alpine/PHP 8.4. PHP 8.3 coverage is source/fixture
  validation, not native Ubuntu deployment certification. Legacy agent-only
  connection failure falls back to absolute expiry. Future releases, distributed
  storage and production rollout remain separate acceptance work. No host was
  deployed, and notification-policy behavior is outside this change.
## 2026-11-24 (Windows agent 0.6.18 hardening, unreleased)

- Pre-rollout review with Codex of agent 0.6.17 for primary servers found:
  agent and firewall open to any client, with the installer clearing any
  allowlist on upgrade; collector timeouts ineffective for synchronous
  collectors, so a hung query could freeze data indefinitely; unbounded log
  that could stop collection on a write failure; no service recovery action.
- Owner asked for low-maintenance fixes in the public agent rather than a
  redesign. Chosen with Codex: installer-owned scoped firewall and preserved
  allowlist; service watchdog plus Windows restart instead of collector
  isolation; capped log; connection cap and write deadline; kill-on-close job
  for helper processes; stricter installer readiness check.
- Validation: 105 portable checks (12 new); MSI build checks assert no MSI
  firewall table and the restart configuration; installer parses and its
  allowlist validation was exercised on Windows PowerShell 5.1. Canary on a
  Windows Server 2012 R2 / PowerShell 4.0 SQL host through the one-command
  installer from local staging: upgrade from 0.6.17 kept the configuration,
  applied the allowlist and scoped firewall rules, readiness waited through the
  warming placeholder; a non-poller was rejected while pollers kept polling
  and LibreNMS reported the new version; a killed process and a forced
  watchdog exit were each restarted by Windows about 60 seconds later.
- Canaries on three more test servers (Server 2019 and 2022, from 0.6.16 and
  0.6.13) also succeeded: allowlist applied, scoped rules, restart recovery
  configured, a non-poller rejected, LibreNMS reporting the new version. The
  0.6.13 host still had that version's unscoped port rule under the bare name
  `LibreNMS Windows Agent TCP 6556`, which no later upgrade removed; the
  installer now deletes it (netsh matches rule names exactly, so the two
  current rules are untouched). Re-running the updated installer on that host
  removed the legacy rule and left only the two scoped rules.
- Not yet exercised: a write blocked long enough to hit the deadline (Windows
  buffered even a 32 MB response for a non-reading loopback client), helper
  cleanup with a child actually running, and the upgrade from 0.6.11. Codex
  reviewed the implementation
  and the follow-up fixes; the last fix (re-checking stuck runs when read) is
  covered by tests but was not re-reviewed.

## 2026-11-13 (Overlay 0.6.35: discovery member rule and back-off)

- A real pod rejected by discovery: its gateway-named server is a Connection
  Server, and discovery required every member to be `<site>-vcsN`. Widened to
  `<site>-<name>` in the DNS suffix; other-site members still reject the pod.
- Added a 24-hour per-site back-off after a rejected login, recorded in the
  collector state directory, with `--retry-now`, a run lock and fail-closed
  parsing, so a scheduled discovery can run every 15 minutes.
- Validation: central runner 38 (3 new: member rule through discoverFromEndpoint,
  three-run back-off without alternation plus expiry/clear/keep, malformed
  state); reporter 17, parser 39, page 39, SQL qualification 32; full PHP lint.
  Mutations of the member rule, the back-off keep rule and the skip each fail a
  test. Codex reviewed the plan (no alternation, run lock, fail closed, preview
  accounting, test through the real path).

## 2026-11-10 (Overlay 0.6.34: Horizon pool reporters)

- Owner chose one active reporter per pod for the per-pool `horizon_pool_*`
  metrics: ordered per-pod list or one `{site}` template, first server that is
  up keeps the metrics, strict priority with move-back. Decided at each
  device's save against the live device table; dropped servers are queued in
  collector state until delivery succeeds. Default unchanged until configured.
- Released from the published 0.6.33 base with only the reporter changes; an
  unrelated agent prototype and an unreleased per-pool observation design stay
  on their development branch.
- Native LibreNMS `update_application` deletes stored application metrics that
  a non-empty save omits, so a non-reporter's pool rows go at its next poll.
- Validation: reporter runner 17 scenarios (gate, cleanup and template
  mutations each fail it), central 35, parser 39, page 39, SQL qualification
  32, portable agent checks through the release build; full source PHP lint;
  extracted package: 83 PHP lints, reporter and central runners pass against
  the packaged helper. SQL graph fixtures skipped (rrdtool absent locally).
  Agent MSI and config hashes unchanged.
- Codex reviewed the plan, the implementation (lossy cleanup, empty host list),
  the template (writer validation, gateway naming in examples) and the release
  base; all findings fixed and confirmed.

## 2026-10-28 (Overlay 0.6.33 corrective release)

- Operator approved a new immutable overlay release and cluster deployment
  after 0.6.32 live acceptance found the native tooltip markup defect. Package
  the reviewed native-HTML correction; set installer/capability default to
  0.6.33. Preserve both prior overlay artifacts and agent 0.6.17 bytes.
- Release validation: 94 portable checks; all four extracted-package PHP suites,
  82 packaged PHP lints and 83 source/payload comparisons; shell syntax,
  unchanged SQL RRD definitions, and preserved agent source/installer/artifacts.
  Reuse the correction's source-bound native golden/negative-control and ten
  generic browser runs with verified raw production styles. Claude source/pixel
  review found no blocker. No alert rules or agent rollout.
- Published commit `f5176d2` passed the full public snapshot scan (309 files,
  2599 objects/archive members, zero findings) and 22 pinned/main raw URL
  comparisons. Approved deployment verifies exact installed/staged payloads,
  healthy services, backend exclusion and updater current/no-op.
- Live SQL acceptance now passes: native graph parentage and tooltip image,
  filters/no-match/clear, Performance/Collection, SQL/Overview agreement, direct
  Collection link, native icons and 390-pixel mobile details without horizontal
  clipping. Browser diagnostics are clean. Normal polling retains 33 qualified
  metrics with correct expiry and missing/zero jobs; all eight SQL graph types
  render and all three existing SQL RRD families are fresh.
- The earlier 0.6.32 UI failure is superseded by 0.6.33; prior artifacts remain
  immutable. Agent 0.6.17 source, installer, MSI/config and alert rules are unchanged.

## 2026-10-28 (Native graph markup correction; unreleased)

- Removed post-processing of core graph-row HTML after the live release check
  demonstrated quotes inserted inside escaped tooltip attributes. Installed
  core already supplies lazy loading for visible graph images.
- Added a generic native graph-row golden fixture from the inspected core,
  including escaped tooltip images. All 39 page fixtures preserve its bytes;
  the regression fails against immutable 0.6.32 as a negative control.
- Browser checks use the observed production styles, native graph-row shape
  and actual tooltip script with generic fixture data. Structural checks cover
  24 intact graph anchors, seven sibling tab panes, no leaked attributes,
  valid tooltip handlers and a rendered popup image. Ten interaction runs cover
  desktop/mobile/dark/no-JavaScript behavior. Claude found no blocking source
  or visual issue. Its glyph-fidelity finding was traced to text conversion in
  the browser asset export; fresh raw server CSS hashes and U+E114 live-DOM
  comparison corrected the harness. Lead verification after review extends
  byte identity to every SQL graph type and repeats the browser captures.
  No version bump, new artifact, public push or corrective
  deployment is authorized yet. Agent work remains separate.

## 2026-10-28 (Overlay 0.6.32 release)

- Package the existing-data SQL role tab, instance/issue filters, disclosures,
  separate-unit graphs, qualified metrics and locked application-data merge.
  Set the public overlay installer default and capability version to 0.6.32.
  Preserve the 0.6.17 agent MSI/config, agent source and Windows installer.
- Validation: 93 portable agent checks; 32 qualification assertions, 39 parser
  and 39 page fixtures, 35 Horizon checks against extracted release bytes;
  82 packaged PHP lint checks and shell syntax. All 83 payload files match
  source. Existing SQL RRD schemas and previous release payloads are unchanged.
  Reuse the source-bound ten-case browser and graph evidence for unchanged UI.
- Installed-core preflight confirms double precision, 64-character metric keys
  and 33 qualification metrics. The actual save seam ran in a short outer
  transaction and rolled back with application/metric rows identical. This is
  not a sustained-contention test. No alert rules or agent deployments.
- Publication commit `0cb8f92` passed the full snapshot scan (307 files, 2506
  objects/archive members, zero findings) and 22 pinned/main public URL checks.
  Operator-authorized cluster rollout completed; all five application nodes
  match all 83 installed/staged payloads, required services are active and
  backends remain overlay-free. Normal polling emits 33 qualified metrics and
  all eight SQL graph types render. Agent 0.6.17 is unchanged.
- Live SQL filters/disclosures work, but native graph tooltip HTML is corrupted
  by the SQL image rewrite, disrupting tab layout. Acceptance is incomplete.
  Published 0.6.32 remains immutable; do not broaden rollout before correction.

## 2026-10-28 (SQL overlay controls and qualification)

- Added native instance/issue selectors, clear/no-match status, stable evidence
  links and one-level Performance/Services/Collection disclosures. Global tiles,
  attention, coverage, host trends and inventory remain unfiltered. URL reload,
  normal GET without JavaScript and SQL deep links on other first-role hosts work.
- Extracted a shared SQL evaluation for page interpretation and additive qualified
  metrics. Explicit timestamp/state checks, an advancing save/render clock,
  retained expiry for cached payloads, independent job validity and reset/unknown
  handling preserve measured zero and known bad partial evidence. Legacy fields,
  agent source, protocol and RRD schemas remain unchanged. No rules were enabled.
- Replaced the early-model save with a short locked re-read/merge. Shared Horizon
  projection preserves concurrent central JSON, all central scalar metrics
  (including health/vendor fields), previous changed values and current pool keys.
  Other data siblings survive; agent-only metric behavior is preserved. RRD I/O
  stays outside the transaction. Mode changes during RRD work remain a known limit.
- Claude reviewed the plan, source and four generic light/dark/mobile screenshots,
  then verified clock/link/focus corrections in source. Its final response found
  no remaining blocker. Peer execution did not include tests, browser or hashes.
- Validation: 32 qualification assertions, 39 parser and 39 page fixtures, 35
  Horizon checks and 88 source/test PHP syntax results passed. Deterministic
  interleaving models upstream metric cast/change/delete semantics and verifies
  both JSON and metrics. Ten source-bound Edge runs and ten captures cover scope,
  clear/no-match, reload, evidence/focus, keyboard, no-JavaScript GET, role deep
  links, malformed input, canonical-origin fallback, mobile and scoped dark CSS.
  No relevant browser errors or horizontal clipping. Unchanged graph source/PNG
  hashes and lazy-loading behavior were checked; graph math tests were reused.
- Temporary non-release package: 83 payload files match source; all 82 packaged
  PHP files linted. Documentation links, complete public-snapshot safety and Git
  checks passed. Agent/MSI/release tests are inapplicable to this overlay batch.
  Real DB locking/deadlocks, installed schema/core, production shell/theme and
  alert lifecycle remain rollout/pilot checks. No release or deployment performed.

## 2026-10-28 (SQL alerting and details investigation)

- Investigated alert possibilities and page content with Claude as a read-only
  source/design partner. Retained a prioritized database/log/job/backup proposal,
  optional local-query boundary, policy and persisted-evaluation ownership,
  instance dropdown/filter design and bounded expandable evidence hierarchy.
- Verified page/legacy-metric guard differences and reset-plus-available semantics
  against current source. Pinned upstream LibreNMS checks cover metric updates,
  deletion, numeric storage, rule recovery on lost matches and entity identity.
  Documented absolute expiry, partial-object monitoring gaps, count-only alert
  limits, distinct-sample dwell and separate unverified/recovery behavior.
- Recorded a possible stale-snapshot overwrite between the poller and central
  Horizon publisher, including overlapping metric writes. Future SQL persistence
  must use save-time re-read/merge, locked sample transitions and consistent
  metric projection; no production loss was observed or runtime fix made here.
  Final metric-ownership and rollout clarifications were source-checked by Codex
  after Claude's last response; runtime validation remains an implementation gate.
- Validation: Microsoft and LibreNMS primary sources, source-to-proposal tracing,
  Claude critique/reconciliation, Markdown/local links, full public-snapshot
  safety scan and Git diff checks. The inspected upstream core is reference
  evidence; installed schema/core and actual alert lifecycle remain pilot checks.
  No runtime/build tests apply to this documentation-only change. Agent code,
  grants, alert rules, versions, published artifacts and deployments are unchanged.

## 2026-10-27 (existing-data SQL Server tab)

- Implemented an engine-evidence-gated first-level SQL tab with five summary
  tiles, one shared issue/verdict model, named attention, coverage/freshness,
  keyboard-operable instance disclosures and scoped light/dark/mobile styling.
  SQL state also drives Overview; generic Roles keeps a pointer without duplicate
  SQL warnings. Collector failures remain unknown without manufacturing a role.
- Added five performance graph views over existing DS, with explicit units and
  host aggregation, negative/consolidation masking and lazy images. Agent source,
  protocol, application metrics, RRD schemas and released payloads are unchanged.
- Claude reviewed the source and seven rendered views. Applied its graph-order,
  compilation-scale, coverage-wording, multi-issue and contrast refinements.
  Corrected a stale graph screenshot by binding refreshed screenshots to source
  and PNG hashes. Claude re-inspected the corrected source and pixels and found
  no remaining correctness or visual blocker. Read-only schema inspection confirmed the existing canary
  performance RRD includes AVERAGE, MIN and MAX RRAs; no schema was changed.
- Validation: 30 page and 30 parser fixtures, 35 Horizon checks, 81 PHP lint
  results (79 overlay and two runners), five real RRDtool PNG/export checks,
  and nine source-bound Edge/Playwright views passed. Desktop/mobile, light/dark,
  native keyboard evidence, tab pointer, lazy graph loading and no clipping or
  relevant browser errors were checked. The temporary non-release package's
  80 payload files match source, including all eight new SQL PHP files; all 79
  packaged PHP files linted. Complete public-safety and diff checks passed.
- Agent/MSI tests were not run because those paths are unchanged. Production
  theme/print-graphrow integration remains a rollout check. No release or
  deployment was performed; the overlay work is saved separately from the agent.

## 2026-10-27 (SQL Server role-tab research)

- Compared the advisory research report with the SQL collector, parser,
  application data, existing first-level role tabs and graph definitions.
  Documented a five-tile SQL tab proposal, a SQL-scoped unsurfaced-data audit
  and prioritized additive agent collection; no product code or version changes.
- Consulted Claude as a read-only source/design partner. Reconciled cadence
  gaps, detection evidence, narrow PDH log-capacity alternatives and permission
  limits against Microsoft and LibreNMS primary documentation. Corrected the
  earlier survey's universal SYSTEM/sysadmin claim and CHECKDB/I/O guidance.
- Validation: Microsoft/LibreNMS primary-source checks, a Redgate comparison,
  source-to-proposal tracing and two Claude review exchanges completed. Applied
  the peer's stale-survey/grant-text corrections; final wording/source additions
  checked by Codex. Markdown references/local links, scoped privacy/credential
  scan and `git diff --check` passed. Runtime/build/release tests are not
  applicable to this documentation-only change; no new SQL queries or rollout.

## 2026-10-27 (agent 0.6.17: built, canary-installed, release committed locally)

- Objective: cut agent `0.6.17` agent-only, keeping overlay `0.6.30`, build locally
  without committing, and canary it on the SQL test host through `install-agent.ps1`.
  No publishing. Overlay `0.6.31` waits for separate overlay work.
- Bump: `Directory.Build.props` (`Version`, `AssemblyVersion`, `FileVersion`) and the
  `install-agent.ps1` default `-Version`. `install.sh` and `capabilities.json` stay at
  overlay `0.6.30`. Release-facing docs (`README.md`, `CURRENT-STATE.md`, the
  `CHANGELOG.md` release heading) are left for the publish step.
- Build: `build-release.ps1 -Version 0.6.17 -AgentOnly -OverlayVersion 0.6.30
  -UpdateChecksums`. A combined build would force the overlay version to equal the
  agent version, so agent-only is the only way to ship differing versions. Tests,
  MSI build, and the installer integration test passed. `SHA256SUMS` now lists overlay
  `0.6.30` (unchanged hash), config `0.6.17` and MSI `0.6.17`; every hash matches an
  independent recomputation. The `0.6.17` MSI keeps the stable UpgradeCode with a new
  ProductCode. The `0.6.17` config template is byte-identical to `0.6.16`'s; new SQL
  settings come from code defaults.
- Canary: staged `install-agent.ps1`, `SHA256SUMS` and both artifacts on the test host
  and ran `install-agent.ps1 -Version 0.6.17 -BaseUrl file:///<staging> -Silent` as
  LocalSystem through a one-time scheduled task. The `file://` BaseUrl works, including
  checksum verification.
- Defect found: the first run failed in the .NET prerequisite check on
  `Get-ItemPropertyValue`, a PowerShell 5.0 cmdlet; the host is Server 2012 R2 with
  PowerShell 4.0. Present in the published installer since `0.6.15`. Fixed with
  `Get-ItemProperty`; a scan for other PowerShell 5+ constructs found none. The failed
  run changed nothing on the host. The scheduled task reported exit code 0 despite the
  failure; only the captured output showed it.
- Second run: installed. MSI status 0, no `Return value 3`, exactly one product
  registered (`0.6.17`), service running as LocalSystem. About 1.4 s between service
  stop and the new listener. `agent.json` was re-serialized: one semantic difference
  (`%ProgramData%` expanded in `logging.path`, same file), 113 keys otherwise
  identical. The live payload reports `0.6.17.0` with all four SQL sections,
  `counters_missing=0` on every instance, the SQL collector at about 1.6 s, and no
  collector failed or timed out. A production poller fetched the new payload; no
  warnings or errors in the agent log since the upgrade.
- Validation: agent tests passed inside `build-release.ps1`; `install-agent.ps1` parses
  under Windows PowerShell 5.1; the fixed function returns the registry value.
- Not verified: configuration preservation for a customized config (this host's
  config equals the default template, so preservation and overwrite look the same);
  the elevated installer acceptance suite (needs a disposable host, it uninstalls); how
  the production overlay renders the new payload.
- Release commit: while this was in progress, overlay `0.6.31` was published to
  GitHub from a separate branch, built on the same SQL commits and keeping agent
  `0.6.16`. The agent release was moved onto that published commit rather than
  forking from it. The `0.6.17` MSI and config were not rebuilt (the canaried bytes
  are what ship). `SHA256SUMS` now lists overlay `0.6.31` with agent `0.6.17`, and
  every line matches an independent hash. `README.md` and `CURRENT-STATE.md` now
  name agent `0.6.17`. Committed locally only; GitHub publication awaits approval.
- Field state: the test host now runs unpublished agent `0.6.17`. Publish these exact
  bytes. If agent source changes before publication, either ship `0.6.18` or reinstall
  the rebuilt `0.6.17` on the test host, so no host keeps `0.6.17` bytes that differ
  from the published ones.

## 2026-10-27 (publish overlay 0.6.31; preserve separate agent release)

- User approved GitHub publication of overlay 0.6.31. Claude reviewed the
  publication plan and found no remaining overwrite or publication hazard.
- Publish the reviewed artifact unchanged, SHA256
  `fb8c88c844bcfdcfcc98a35674befb25327256c9b19c79d4a0a377a486fda34b`,
  with its matching installer default and checksum in the same snapshot.
  Keep the public agent default at 0.6.16 and preserve those payload bytes;
  agent release preparation and canary validation remain separate.
- The agent collector/installer source paths still match the reviewed protocol
  baseline. Agent bootstrap/version edits and exact next-agent artifacts stay
  outside this overlay publication. No deployed host or overlay node is updated.
- Reused valid candidate evidence: agent suite 93/93, parser/app-page 15/15
  each, Horizon 35/35, source/package lint 71/71 each, 72 manifest entries,
  dataset/schema/byte checks and full public-snapshot safety scan. Publication
  changes only release-status documentation; scan the exact committed tree
  before pushing, then verify public raw installer/manifest/artifact bytes.
- Coordination records the next-agent checksum merge requirement: retain overlay
  0.6.31, hash existing canary-tested agent bytes, avoid rebuilding immutable
  payloads, and integrate current public history without force-pushing.

## 2026-10-27 (overlay 0.6.31 candidate; publication pending)

- Prepared overlay-only 0.6.31 from the existing SQL component/health and
  server-level counter support, in isolation from the separate agent release.
  The published agent 0.6.16 MSI/config and all old artifacts remain unchanged.
- Claude reviewed the plan and identified a release-blocking sentinel defect:
  unavailable SQL Agent job counts were clamped to zero. Per-instance metrics
  and totals now keep `-1`, including first samples without a usable delta;
  the new `jobs_failed` dataset accepts `-1` before its first publication.
  App-page attention and guidance describe collection deltas, not lifetime
  totals. Added stopped-Agent/first-sample and legacy-agent fixtures.
- Updated installer default, capability version assertion, README, candidate
  state and release/continuity documentation. Corrected stale counter
  verification claims using the existing recorded on-host evidence.
- Build: `scripts/build-release.ps1 -Version 0.6.31 -AgentVersion 0.6.16
  -OverlayOnly -UpdateChecksums`; agent console suite 93/93, parser/app-page
  fixtures 15/15 each, central Horizon 35/35 and shell syntax pass.
- Final verification: source/package PHP lint 71/71 each; all 72 payload
  entries match their manifest and source bytes; independent checksums match;
  preserved MSI/config byte-equal the public baseline. Original SQL RRD schema
  is unchanged; new graph datasets match definitions and name-length limits.
  Full public-snapshot scan covered 263 files and 2,371 files/archive members,
  with no findings. Claude final diff review found no remaining blockers.
- The separate agent source still matches the tested SQL contract. Publication
  and deployment remain pending approval; if the agent is promoted first,
  reconcile release metadata before publishing this overlay. Installed-agent
  checks remain with the agent release. Retained job deltas are sampled
  evidence and may miss unpolled cache refreshes; no completeness claim.

## 2026-10-27 (unreleased: on-host verification and LocalDB false alarm)

- Objective: verify the unreleased SQL collector work on the multi-instance SQL Server
  2017 test host, and fix what that turned up. Installation deferred to the next agent
  release.
- Access: local administrator on the test host. PowerShell remoting fails there
  because its transcription policy writes to a network share the remote session cannot
  reach; commands ran instead as one-time LocalSystem scheduled tasks, created,
  run and deleted remotely, with files staged over the admin share and removed
  afterwards. Transcription and module logging were left in place.
- Probe as LocalSystem: `NT AUTHORITY\SYSTEM` connected to all three instances as
  sysadmin; every other section matched the administrator run.
- Development build: run with `--once` as LocalSystem from a temporary folder and a
  copy of the host config with its log redirected, so the installed agent and what
  LibreNMS polls were untouched. No collector failed or timed out; the SQL collector
  took about 1.7 s against a 10 s timeout; `counters_missing=0` on all three
  instances; ports, port sources, listener state, PIDs, edition and Agent verdicts
  were correct.
- Fix: the first run reported the host's per-user LocalDB as an unmapped engine and
  made it the summary's next action. Added `SqlServerPolicy.IsLocalDbProcess`
  (executable path under `\LocalDB\Binn\` or a `-sLOCALDB#` instance switch); the
  collector now reports those as `localdb_processes` and excludes them from
  `unmapped_engine_processes`. Path and command line are never emitted. Overlay
  stores `sql_localdb_processes`. A second `--once` run confirmed
  `unmapped_engine_processes=0`, `localdb_processes=1`, healthy next action.
- Also observed: Availability Group counters read `0`, not `-1`, on an instance with no
  AG. Documented; no code change.
- Tests: new LocalDB classification test (93 agent tests pass, exit 0); the
  `sql-server-multi-instance` fixture now carries `localdb_processes`.
- Validation: `dotnet build -c Release` 0 warnings / 0 errors; agent tests 93 / 0;
  parser and app-page suites 13 / 13 each, Horizon central 35 / 35, all exit 0;
  overlay PHP lint 71 / 71; `bash -n ./install.sh` exit 0.
- Not verified: the agent installed as a service with these changes; deferred to the
  next agent release, which should go to the test host first.

## 2026-10-27 (unreleased: SQL probe evidence and SQL Agent counter gating)

- Objective: act on the first on-host run of `probe-sql-sources.ps1` against the
  multi-instance SQL Server 2017 test host.
- Evidence: the probe confirmed the registry instance inventory, edition, patch
  level and `Tcp\IPAll` ports (cross-checked against SSRP and per-PID sockets), that
  every Tier 1 counter object exists under the literal PDH names, and that 19 Tier 1
  counters return values by exact name. It explained the unowned `sqlservr.exe` as a
  per-user LocalDB instance. Recorded in `docs/sql-collector-expansion.md` under
  "On-host probe results", without host names.
- Fix: the probe showed `SQLAgent$<INSTANCE>:Jobs` categories registered for two
  instances whose Agent services were stopped, contradicting the assumption that the
  object disappears. Added `SqlServerCounterPolicy.ShouldRead`; the reader now reads
  Agent counters only for instances whose Agent service is `Running` and reports
  them as `-1` otherwise.
- Fix: the `Evaluate` comment implied total-below-target memory raises pressure; it
  does not, and the probe showed it should not (idle instances at 5–8% of target).
  Comment corrected; no behaviour change.
- Tests: new `ShouldRead` test, including that every Agent spec is optional so
  skipping never counts against `counters_missing` — 92 agent tests pass, exit 0.
- Validation: `dotnet build -c Release` 0 warnings / 0 errors; agent tests 92 / 0;
  parser and app-page suites 13 / 13 each and Horizon central 35 / 35, all exit 0;
  overlay PHP lint 71 / 71; `bash -n ./install.sh` exit 0.
- Not verified: the collector itself has still not run on a SQL host, the unsampled
  Tier 1 counter names are unconfirmed, and whether LocalSystem can connect to SQL is
  unanswered because the probe ran as an administrator. Four counters typed as
  levels (`Lock Wait Time (ms)`, `Average Wait Time (ms)`,
  `Average Latch Wait Time (ms)`, `Log Flush Wait Time`) are rate or average types;
  they read correctly while any true rate counter forces the second sample, so this
  was left as is.

## 2026-10-16 (unreleased: SQL Server server-level performance counters)

- Objective: implement Tier 1 server-level performance counters from
  `docs/sql-collector-expansion.md`. Scope was server-level only — per-database
  counters, ERRORLOG/event-log evidence, and DMV work were explicitly out and
  remain unimplemented.
- Change (agent core): new `SqlServerCounterPolicy` holds everything pure — the
  counter spec table (object suffix, counter name, counter instance, rate /
  cumulative / optional flags), object-name construction (`SQLServer:` versus
  `MSSQL$<INSTANCE>:`, `SQLAgent:` versus `SQLAgent$<INSTANCE>:`), deduplicated
  object probing, cumulative-counter delta resolution with restart detection,
  the sampling-window clamp, the severity ordinal, and threshold evaluation.
  `SqlServerConfig` gained `IncludeCounters`, `CounterSampleMs`,
  `PageLifeExpectancyWarning`, `MemoryGrantsPendingWarning`,
  `ProcessesBlockedWarning`, and `CompilationPercentWarning`.
- Change (agent service): new `SqlServerCounterReader` does the PDH I/O —
  `PerformanceCounterCategory.Exists` once per object (cached across instances),
  `PerformanceCounter` per spec, two passes with a single shared `Task.Delay`
  between them so the sampling window costs the same for one instance or five.
  `SqlServerCollector` became async, emits the fourth
  `windows_agent_sql_server_performance` section, and keeps the SQL Agent job
  counts' previous reading in an instance field so they can be reported as
  deltas. The existing `_summary`, `_instances`, and `_components` sections are
  byte-for-byte unchanged.
- Degradation was the design constraint, not an afterthought: every PDH failure
  mode (absent category, absent counter, absent counter instance, corrupted
  counter registry, no rights, platform unsupported) yields `-1` for that
  counter, and a total failure yields an empty section. `-1` never raises
  pressure and is never averaged into an aggregate, so an absent counter cannot
  read as a healthy zero.
- Change (overlay): parse the new section, add seventeen device-level
  `sql_perf_*` fields, flatten per-instance metrics as `sql_perf_<measure>:<key>`
  using the Horizon pool contract, add a new
  `windows-agent-sql-server-performance` RRD family (14 datasets; those that can
  carry the `-1` sentinel declare a minimum of `-1`) with a matching graph file,
  add a counter table to the app page SQL section, and add four attention rows
  (blocked sessions, pending memory grants, low page life expectancy, SQL Agent
  job failures). Neither existing SQL RRD family was touched.
- Tests: 14 new `SqlServerCounterPolicy` unit tests — object-name prefixes for
  default and named instances across both scopes, spec table shape, object
  deduplication, delta behaviour on first sample / normal step / restart /
  unreadable counter, health evaluation including the all-sentinel case and the
  idle-instance compile-ratio suppression, derived percentages, state ordinals,
  and the sampling-window clamp against a short collector timeout. 91 agent tests
  pass, exit 0 (was 77). New `sql-server-performance-counters` overlay fixture
  covering a pressured instance and a second instance that published no counters
  at all; it runs in both the parser and app-page suites.
- Validation: `dotnet build .\LibreNMS.WindowsAgent.sln -c Release` 0 warnings /
  0 errors; agent tests exit 0 (91 pass / 0 fail); `run-parser-fixtures` and
  `run-app-page-fixtures` exit 0 (13 / 13 pass) and `run-horizon-central-tests`
  exit 0; overlay PHP lint via WSL PHP 8.3.6 across 71 files, 71 ok / 0 fail.
- Validation skipped / not done: no PDH read has ever been executed against a
  real SQL Server instance, by this collector or by the probe script. The counter
  names, object prefixes, and `_Total` instance choices are product knowledge,
  not observation — the naming and threshold logic is unit tested, the I/O is
  not. The sampling window's real cost on a SQL host is therefore also
  unmeasured; `includeCounters` defaults to `true` on the reasoning that one
  shared window per refresh inside a 10-second collector budget is cheap, which
  is an argument, not a measurement. No MSI build, no deployment, no
  `bash -n ./install.sh` (nothing in the installer changed). No version bump and
  no artifact rebuild, per the one-version-per-batch rule.

## 2026-10-16 (unreleased: SQL Server surface collector correctness)

- Objective: investigate what the SQL role can collect, then fix the defects the
  investigation found in the existing surface collector. Depth tiers (performance
  counters, ERRORLOG evidence, DMV queries) were surveyed but deliberately not built.
- Investigation: pulled the live agent payload from a multi-instance SQL Server 2017
  test host and compared it against an SSRP query to that host's SQL Browser. Five
  defects confirmed, written up in `docs/sql-collector-expansion.md` together with the
  Tier 1–3 survey. A read-only on-box probe script was written to close the remaining
  verification gap; it has not been run.
- Change (agent core): new `SqlServerPolicy` holds the pure logic — service-to-component
  identity, engine/agent/component/Browser classification in the Horizon
  `expected`/`severity`/`reason`/`impact` vocabulary, registry port resolution, and
  next-action selection. `ServiceInventoryRecord` gained `ProcessId`.
- Change (agent service): new `SqlServerRegistryReader` reads instance inventory,
  `Setup` (edition, patch level, version, collation, data root), `MSSQLServer`
  (login mode), and `SuperSocketNetLib\Tcp` + `Tcp\IPAll` (enabled, TcpPort,
  TcpDynamicPorts) from the 64-bit view, falling back to the 32-bit view. Failures are
  swallowed to an empty map so the collector degrades to service evidence alone.
  `SqlServerCollector` was rewritten around these: per-instance ports verified against
  the live listener table, engine-to-pid mapping with an `unmapped_engine_processes`
  count, a third `windows_agent_sql_server_components` section, and a `health_issues`
  rollup that no longer just echoes `instances_not_running`. Existing summary and
  instance keys were preserved.
- Change (overlay): parse the new section, expose eleven new `sql_*` fields, add a new
  `windows-agent-sql-server-health` RRD family and graph (the existing
  `windows-agent-sql-server` schema is untouched, per the add-a-family rule), widen the
  app page SQL table, add a component table, and raise attention rows for stopped
  agents, stopped components, missing listeners, and unmapped engine processes.
- Config: `collectors.sqlServer.includeComponents` and
  `collectors.sqlServer.includeProcessMapping`, both default `true`.
- Tests: 16 new `SqlServerPolicy` unit tests (identity for default/named/host-wide
  services, non-SQL rejection, engine/agent/component/Browser classification including
  the Manual and engine-down cases, all four port-resolution sources, next-action
  precedence) plus two config-default assertions — 77 agent tests pass, exit 0. New
  `sql-server-multi-instance` overlay fixture covering three instances, a critical
  agent, an informational agent, a warning component, a dynamic-unassigned port, and a
  stopped Browser; it runs in both the parser and app-page suites.
- Validation: `dotnet build -c Release` 0 warnings / 0 errors; agent tests exit 0
  (77 pass / 0 fail); `run-parser-fixtures`, `run-app-page-fixtures` and
  `run-horizon-central-tests` each exit 0 (12 / 12 / 35 pass, 0 fail); overlay PHP lint
  via WSL PHP 8.3.6 across 70 files, 70 ok / 0 fail; `bash -n ./install.sh` exit 0.
- Validation skipped: no MSI build and no deployment, so the new collector has not run
  on a real SQL host. Registry reads, port resolution, and process mapping are covered
  by unit tests over synthetic inputs only. No version bump and no artifact rebuild —
  per the one-version-per-batch rule, the bump happens when this is published.

## 2026-09-10 (pending release: count Horizon `info` pools in the estate rollup)

- Objective: close the pre-existing gap logged under 0.6.30 — the agent never emitted
  the `horizon_pools_informational` estate rollup, and `info` pools (one unavailable
  spare while ready capacity remains) were miscounted as `pools_incomplete`.
- Change (agent): added a `ClonePoolsInformational` counter on `HorizonApiMetrics`,
  incremented it on per-pool `health_state == "info"` (removing `info` from the `else`
  that fed `ClonePoolsIncomplete`), and added `pools_informational=` to the
  `windows_agent_horizon_pools_summary` line. The estate `state` on that line now rolls
  up to `info` when only informational pools remain, mirroring the central-lib ladder.
  Additive and non-alerting: `OverallHealth` still warns only on `ClonePoolsIncomplete`,
  so `info` pools no longer trigger a false estate warning.
- Change (overlay): no poller change needed — `windows_agent.inc.php` already reads
  `pools_informational` and maps per-pool `info` → `horizon_pool_state = 1`. The app
  page already renders `info` per pool and correctly excludes it from the "Pool issues"
  count. Updated the stale bug note in `docs/horizon-monitoring.md`.
- Tests: added a .NET `HorizonPoolHealth` `info` classification test; extended the
  `horizon-detected` parser/app-page fixture with an `info` pool; added a central test
  asserting a single-unavailable-spare pool scores `info`/`one_machine_unavailable` and
  rolls up to `pools_informational=1`, `pools_incomplete=0`.
- Validation: `dotnet` agent suite 61/61 (Release); overlay parser 11/11, central 35/35,
  app-page 11/11 on PHP 8.3 (via WSL). No version bump, no build/publish — left to a
  separate release step.

## 2026-09-09 (overlay 0.6.30: per-pool Horizon availability metrics)

- Objective: emit per-pool Horizon availability metrics so LibreNMS alert rules (which
  compare one metric to a constant) can target individual clone pools. Requested by a
  downstream alerting project.
- Change: the overlay poller flattens each `$horizon_pools` row into `application_metrics`
  as `horizon_pool_<measure>:<key>` (key = pool name sanitized to `[A-Za-z0-9_-]`), seven
  measures per pool. `horizon_pool_state` maps the collector's per-pool `health_state` to
  an ordinal (`ok=0 info=1 warning=2 critical=3`; `disabled=-1`, `incomplete=-2`).
  Overlay-only, additive to `$fields`; no agent/protocol change. Added the
  `horizon_pool_availability_metrics` capability. Extended the `horizon-detected` parser
  fixture and documented the contract in `docs/horizon-monitoring.md` and
  `docs/suggested-alerts.md`.
- Validation: overlay parser, app-page, and central fixtures all pass on PHP 8.3; the
  `dotnet` agent test suite passes via the release build; `bash -n install.sh` clean.
- Notes: publishing does not deploy — overlay nodes change only when the operator runs
  the installer. Pre-existing gap logged separately: the collector never emits
  `horizon_pools_informational`, so `info` pools are miscounted as incomplete in the
  estate rollup, while the new per-pool `state` reports `info` correctly.

## 2026-09-09 (overlay 0.6.29: pod view on every member)

- Field follow-up to 0.6.28: a newly added Connection Server showed its own local
  Horizon evidence but the central pod workspace read "Incomplete / not configured,"
  because central data is published only to the pod's display device. The operator
  wants any member to show the same pod status/pools, with no need to know which node
  is the reporting one.
- Verified the enabling mechanism against the live data before designing: the polling
  parser already preserves the central data keys across a device's own polls when the
  stored snapshot carries source=central (which the collector stamps), so seeding a
  member once makes its own polls keep the data — no flicker, and no page or parser
  change needed. The parser's preserved-key list matches the collector's DATA_KEYS.
- Change: the collector's publish path now fans the pod-wide snapshot out to every pod
  member device (display device plus each reported member resolved by name + pod DNS
  suffix), writing both data and metrics so member graphs populate. Members are
  best-effort; a member without the agent app is skipped. Added a pure
  publishTargets() resolver (unit-tested) and left the DB write in publish(). Default
  on, with a per-pod publish_to_members=false opt-out (no config-schema change; the
  validator ignores unknown keys). Also surfaced the reporting endpoint on the tab
  ("Collected … • via …").
- Validation: 34 central collector tests (added a fan-out target-resolution test;
  refreshed the capability-manifest version pin, which had gone stale at 0.6.27 and was
  missed during the 0.6.28 release), 11 parser fixtures, 11 app-page fixtures, full
  overlay PHP lint, all exit 0. Verified publishTargets against real pod topology (it
  produced every member hostname from the reported members plus the DNS suffix). The
  live DB fan-out to member devices runs only inside a real collection and is called
  out for confirmation on first deployment.

## 2026-09-04 (overlay 0.6.28: condition evidence states the real reason)

- Field report: a Horizon tab flagged a Connection Server for attention with no
  visible reason. Diagnosed first, then confirmed against the live collector snapshot
  before changing anything.
- Root cause: the affected host was a Connection Server with an embedded gateway role,
  not a standalone gateway (`horizon_gateways` was empty). Its member row showed
  `certificate_valid=0` → `active_certificate_invalid`, health_state critical, firing
  for weeks. The condition row's reason did say "certificate," but the evidence line
  was a hardcoded "Connection Server health or redundancy is degraded" that pointed the
  operator at redundancy/services (all healthy), so the real cause was effectively
  invisible. Same hardcoded-sentence bug class as the gateway path.
- Fix: added `memberEvidence()` and `gatewayEvidence()` in the collector so member,
  gateway (and reused for the info observation) conditions carry evidence built from
  the object's own fields. Page: curated labels for the member/gateway reason codes, a
  `$horizon_condition_next` helper for certificate/gateway-specific next actions, and
  the Connection Server drawer now renders `Certificate: Invalid` in red with a
  certificate next action.
- Verified the exact post-deploy string by running the real affected member row
  through the updated `memberEvidence()` via reflection:
  `active certificate invalid · Horizon status=OK · role=connection server with
  embedded gateway · v…`. Operator confirmed the invalid certificate is legitimate but
  non-impairing; the fix only makes the reason legible.
- Validation: 33 central collector tests (added a member-certificate evidence
  assertion and a gateway evidence assertion), 11 parser fixtures, 11 app-page
  fixtures, full overlay PHP lint, all exit 0 with stderr inspected.

## 2026-08-28 (overlay 0.6.27: pool severity + conditions fix)

- Deployed 0.6.26 to the cluster and confirmed the stuck-disconnect feature works
  against live data: the field returns session disconnected_time, so machines show
  real durations (one at 2563h). All five nodes byte-matched the published artifact
  and the collector ran clean.
- Operator feedback drove two fixes. First, the Conditions section showed the pool's
  internal id (an opaque hash) instead of its name; the collector now carries the
  pool display name and the page shows it while keeping the id for linkage.
- Second, pool severity: the operator wanted a pool with several long-stuck machines
  and only one available to be critical, not warning. Discussed and chose option B:
  fewer than the minimum ready spares WITH faulted/stuck machines is critical; fewer
  than the minimum with nothing broken (fully utilised or recycling) is a warning.
  This keeps busy and recycling pools out of critical while catching the real
  capacity-loss case. Confirmed with the operator that these states are visual today
  (no alert rules fire); per-pool by-name alerting is a separate, approval-gated
  feature for later.
- Validation: 32 central collector tests, 11 parser fixtures, 11 app-page fixtures,
  69 overlay PHP files linted, test runners linted, all exit 0 with stderr inspected.
  Rendered the workspace and confirmed the pool shows critical with a named
  condition and the updated legend.
- Recovered from a version mix-up earlier in the day: work was briefly targeted at
  0.6.25, which was already published; restored the published baseline and shipped
  the tab/severity/stuck work as 0.6.26, then this pool-severity refinement as 0.6.27.

## 2026-08-24 (overlay 0.6.26: tab UX, machine severity, stuck disconnects)

- Shipped roadmap Phase 1 (uniform tab summary headers via a shared renderer on the
  five bare tabs) together with the Horizon machine severity model and disconnected
  stuck detection, as one release per an explicit decision to land the machine model
  correct in one go rather than shipping an interim and revising it.
- Severity model, confirmed against the vendor machine-state enum and with the
  operator on live pages: red for genuine faults, yellow for intentional
  out-of-service, plain for healthy (available, connected, reconnectable
  disconnected). Row colour driven by collector severity, decoupled from the
  problem-machine flag.
- Disconnected stuck detection: threshold = min(pool disconnect timer, global
  fallback cap, default 240 min). Verified from vendor docs that a disconnected
  session is preserved and reconnectable (not a fault when recent), that the sessions
  API exposes disconnected_time, and that the pool disconnect policy rides in the bulk
  pool payload (settings.session_settings) so no per-pool call is needed.
- Corrected an in-thread over-correction: I briefly agreed disconnected should be red,
  then the operator's reconnect question and the vendor docs established that a recent
  disconnect is normal and only a stuck one is red.
- Caught and recovered from a version error before publishing: I initially bumped this
  work to 0.6.25, but 0.6.25 was already published in a prior session (public
  SHA256SUMS listed it; the artifact returned HTTP 200). Restored the published 0.6.25
  artifact, SHA256SUMS, and the 0.6.25 changelog/CURRENT-STATE/work-log baseline from
  git, kept the source/test/fixture work, and re-targeted everything as 0.6.26. Local
  HEAD equalled origin/main throughout, so nothing was lost.
- Validation: 32 central collector tests (fresh-stays-in-session, stuck via fallback
  cap, pool timer governs over/under, cap-wins-when-pool-longer), 11 parser fixtures,
  11 app-page fixtures, 69 overlay PHP files linted, test runners linted,
  bash -n install.sh, all exit 0 with stderr inspected. Rendered the machine inventory
  and confirmed by button-row count that two critical, one warning, three plain rows
  render, the stuck message appears, and the filter reads All/In session/Available/
  Unavailable.
- Not verified against live API (no credentials): that the field returns
  disconnected_time on sessions and session_settings on the pool list. Both read
  defensively and degrade to observed age / the global cap if absent; the pool-timer
  path engages once confirmed in the field, and the per-machine disconnected_seconds
  now shown makes confirmation easy.

## 2026-08-20 (Phase 0 complete)

- Operator confirmed on the live pages that overlay 0.6.25 resolves the Horizon
  capacity and machine-state correctness work. One pool is a genuine critical
  (0 ready, faulted spares), not saturation; the capacity scope now varies rather
  than holding its worst value; disconnected machines read as unavailable in both
  the pool counts and the machine list; every inventory filter agrees with its
  counter; and flagging is correct: ALREADY_USED (abnormal) is flagged as a fault,
  while a maintenance machine shows unavailable but unflagged because it is a
  deliberate operator action. That was the last Phase 0 exit criterion.
- Recorded one UX finding for Phase 1 from the operator's observation that a
  maintenance machine is visually indistinguishable from a plain unavailable one:
  an intentionally-withheld machine should have a distinct non-alarm affordance,
  separate from the yellow issue flag. No change made now; it belongs with the tab
  contract and shared renderer work.
- No code or artifact change in this entry; docs-only status update. Overlay
  remains 0.6.25, the published installer default.

## 2026-08-20 (overlay 0.6.25, machine list agrees with pool counts)

- Applied 0.6.24 on approval; all five nodes updated, collector ran clean. Operator
  inspection then showed the pool counts were right (2 unavailable) but the machine
  inventory list disagreed: the two disconnected machines showed under All, were
  absent from the Unavailable filter, and did not appear under any availability
  bucket that matched the counter.
- Root cause was a second instance of the same class of defect the taxonomy work
  set out to remove: the app page re-derived availability locally with
  `if hasSession -> sessions elseif ready -> ready else unavailable`, so a
  disconnected machine, which still has a session row, was filed as in session.
  The page was not using the collector's placement decision.
- Fixed by publishing placement and session_kind on each machine row and grouping
  the list, the Session column, the drawer capacity role, and the pool next-action
  text from them, with a fallback to the old derivation only for pre-placement data.
- Also corrected two stale texts contradicted by the page itself: the pool legend
  and the pool next-action map still stated the superseded count-based policy
  (e.g. "0 ready = critical", "no_ready_spares"), while the pools beside them were
  already scored by the faulted-versus-exhausted rules.
- While fixing, two of my own edits broke tests and were caught before publish: an
  undefined `$ready` left behind in the drawer capacity-role line, and an
  over-broad `not_contains "all sessions"` assertion that a legitimately connected
  machine in the same fixture matched. The drawer line now derives its role from
  placement; the assertion was narrowed to the unique `all unavailable` category.
- Added a disconnected-with-session machine row to the central-precedence app-page
  fixture and asserted it renders as `data-machine-category="all unavailable"`,
  which fails on the pre-fix code path.
- Validation: 31 central collector tests, 11 parser fixtures, 11 app-page fixtures,
  69 overlay PHP files linted, test runners linted, `bash -n install.sh`, all exit 0
  with stderr inspected. Packaged artifact verified to publish placement and
  session_kind, carry the page changes, lint clean across 69 files, and reconcile
  its manifest with 70 payload files; agent artifact hashes byte-identical.
- Open, unchanged by this release: the capacity health scope is still pinned at its
  worst value on the affected pod. Whether that is correct (real faulted machines
  with vendor_error around 7) or a remaining scoring issue still cannot be told from
  metrics, because the parser's `windows-agent-horizon-pool-health` RRD write never
  fires and the per-pool reason code is not in any RRD. Pull that instrumentation
  gap forward in the Phase 3 audit.

## 2026-08-20 (overlay 0.6.24, disconnected sessions read as unavailable)

- Applied overlay 0.6.23 to the cluster on approval. All five application nodes
  reported the new version, backends stayed clean, and the collector ran with zero
  errors. Read the Phase 0 oracle from rrdcached's journal rather than the RRD
  files, since the daemon holds writes up to thirty minutes and its socket is not
  readable by the inspecting account. The vendor problem-machine mismatch had moved
  from 3 to 1, but the capacity scope was still pinned at its worst value.
- Operator inspection of a real pool then showed the remaining defect, which no
  metric would have revealed: the pool read 35 total, 31 in session, 4 available,
  0 unavailable, with two machines in a disconnected state. The counts reconciled,
  which proved the two disconnected machines were inside the in-session bucket.
- Root cause: the session collector marked a machine as in-session for any session
  row regardless of session state, so a disconnected session made its machine look
  in use. Only an active session should mean in use; a disconnected session leaves
  the machine unavailable. Fixed by recording session kind per machine and driving
  the in-session bucket from an active session only.
- A disconnected session now also overrides an inventory state that still reports
  the machine as available, since the session is the authority on availability.
- Reproduced the reported pool shape in a probe before and after the change: 31 in
  session and 0 unavailable became 29 in session and 2 unavailable, with the pool
  still healthy, no faulted spares, no problem machines, and totals reconciling.
  Pinned that shape as a test.
- Validation: 31 central collector tests, 11 parser fixtures, 11 app-page fixtures,
  69 overlay PHP files linted, test runners linted, `bash -n install.sh`, all exit 0
  with stderr inspected. Packaged artifact verified to carry the session-kind logic
  and the occupied counters, 69 packaged PHP files lint clean, manifest reconciles
  with its 70 payload files, agent artifact hashes byte-identical.
- Note for the roadmap: the parser writes a `windows-agent-horizon-pool-health` RRD
  family with spare counts, and no such RRD exists on disk, so that write never
  fires. Those are exactly the values that would have made this defect visible from
  metrics instead of requiring operator inspection. Recorded for the Phase 3 audit.

## 2026-08-13 (overlay 0.6.23, disconnected-session correction)

- Acted on operator feedback that two machines in one clone pool showed correctly
  as disconnected but were classified as available. Reproduced it with a probe
  harness against the collector rather than reasoning from the code alone, which
  exposed two distinct defects.
- First, the published classification for a disconnected machine was
  `severity=ok`, and `ok` reads as available. Second, an occupying state with no
  corresponding session row was excluded from both the in-use and the spare
  buckets, so the machines vanished from the capacity breakdown: the probe showed
  a five-machine pool accounting for only three.
- Checked the 0.6.21 artifact before describing the history, and corrected my own
  account: the operator was right that this state had never been classified
  correctly. Before 0.6.22 a disconnected machine fell through to the warning
  fallback and counted as a problem machine; 0.6.22 moved it to healthy. Both are
  wrong in opposite directions, so this was not a regression I introduced but a
  pre-existing misclassification my change had moved rather than fixed.
- Added an `occupied` placement class: unavailable, not faulted, counted in the
  spare total and reported as unready so it stays visible as unavailable, tracked
  in its own counter so scoring never reads occupancy as a fault. A pool with no
  ready capacity because every machine is occupied now reports exhaustion.
- Added reconciliation assertions in both directions, since the accounting hole
  had passed the previous tests: the spare breakdown must sum to the spare total,
  and in-use plus spares must equal the machine total. One of my earlier
  assertions had encoded the wrong mapping and was corrected rather than removed.
- Replaced the README clone-pool policy description, which still documented the
  superseded count-based rules including treating a fully in-session pool as
  critical. Found while bumping version references.
- Validation: 30 central collector tests, 11 parser fixtures, 11 app-page
  fixtures, 69 overlay PHP files linted, overlay test runners linted, and
  `bash -n install.sh`, all exit 0 with stderr inspected. Verified from the
  packaged artifact that the occupied class, the new reason code, and both page
  labels ship, that the capability manifest reports `0.6.23`, that 69 packaged PHP
  files lint clean, and that `manifest.txt` reconciles with its 70 payload files.
  Preserved agent artifact hashes were byte-identical and no `0.6.23` artifact
  existed before the build.
- Field state at handoff: overlay `0.6.22` is deployed on the five application
  nodes and `0.6.23` is published but not applied. The Phase 0 oracle was not read
  under `0.6.22` because rrdcached holds writes for up to thirty minutes and the
  daemon socket is not readable by the inspecting account, so the values on disk
  were still pre-update. Read the oracle after `0.6.23` is applied instead.
- Process note: an earlier claim that the collector had stopped writing was wrong.
  The journal showed uninterrupted five-minute collections; the stale file mtime
  was rrdcached's write delay, a trap already recorded earlier in the same
  session. Confirm collector liveness from the service journal, not from RRD file
  timestamps.
- Also discovered that two Horizon pods are collected, not one, each with its own
  display device and application id. Only one carried the saturated capacity
  signal; the other reads zero throughout and serves as a no-regression check.

## 2026-08-12 (overlay 0.6.22, roadmap Phase 0)

- Implemented and published Phase 0 of `docs/app-page-ux-plan.md`: Horizon machine
  state and pool capacity correctness, as overlay `0.6.22`.
- Built the state taxonomy from the vendor-documented machine state enum, including
  the agent error family that the previous code did not enumerate at all and
  therefore swept into its warning fallback. Aligned the problem-machine definition
  with the vendor's documented problem-VM list so the collector's own vendor
  comparison metric can converge.
- Separated capacity exhaustion from capacity failure. Previously a pool with every
  machine in session scored critical, which is what pinned the capacity scope at
  its worst value; that now reports exhaustion with a distinct reason code.
  Withheld and still-becoming-ready spares no longer score as failures.
- Two of my own errors were caught by tests rather than by review, both worth
  recording. First, an existing test caught that short-circuiting a
  session-bearing machine to healthy suppressed genuine faults on in-use machines;
  session presence now affects placement only, never health or the issue flag.
  Second, one of the new tests caught that the not-placement-capacity shortcut ran
  before the unrecognized-state branch, so unrecognized machines were skipped
  entirely and their pool then scored as having no capacity.
- Also caught a process error: earlier runs of the central suite were piped through
  `tail`, which hid three failing tests behind passing output. Rerunning with the
  exit code and stderr captured surfaced them. Validation for this phase used a
  script that reports the exit code, the pass count, and stderr for every tier.
- Two pre-existing tests asserted the defective behaviour and were rewritten rather
  than deleted, including one whose name encoded it. Added coverage for every
  taxonomy state, an unrecognized state, a fully utilised pool, an all-withheld
  pool, a pending-only pool, and a reconciliation assertion that per-machine issue
  rows match pool issue counts and that the spare breakdown sums to the spare total.
- Validation: 29 central collector tests, 11 parser fixtures, 11 app-page fixtures,
  69 overlay PHP files linted, overlay test runners linted, `bash -n install.sh`,
  all with exit code 0. Verified from the packaged artifact that the taxonomy and
  new reason codes ship, that both dead functions are absent, that
  `capabilities.json` reports `0.6.22` with the new capability flag and an
  unchanged `private_integration_api` range, that 69 packaged PHP files lint clean,
  that the three packaged shell scripts parse, and that `manifest.txt` reconciles
  with its 70 payload files. Preserved agent MSI and config hashes came back
  byte-identical, and no `0.6.22` artifact existed before the build.
- Not verified: the field oracle. The vendor mismatch metric and capacity scope
  behaviour can only be read after this release is applied to overlay nodes, which
  is the operator's action. That is the remaining exit criterion for Phase 0.

## 2026-08-12

- Verified overlay `0.6.21` in the field: all five application nodes report the new
  version with all 70 payload files hash-matching the published artifact, backend
  nodes still carry no overlay, and the sequential rollout order held. Confirmed
  the release diff is exactly two files, the app page and the capability manifest,
  so the polling parser is untouched and no re-poll or RRD exposure is involved.
  Confirmed from the web server error log that the rendered pages produced no
  errors; noted that the Laravel log is not the right evidence for web renders,
  since it had not been written for over a day.
- Established that all four monitored Windows hosts resolve their role tab
  correctly on live payloads, including the negative case: a SQL host detects
  `sql_server`, `backup_storage`, and `security_management` but none of the three
  first-order roles, so it renders no role tab and lands on `Overview`.
- Investigated the reported Horizon pool count inaccuracy and identified it as a
  correctness defect rather than a display issue. Placement readiness counts only
  the single "available" machine state, so in-use, idle, provisioned, and
  maintenance machines all count as unready; pool scoring then reads zero ready
  spares as critical, which makes a fully utilised pool report critical
  permanently. Also found that the machine classifier has no `unrecognized`
  branch and falls through to `warning`, that the per-machine issue flag counts
  `incomplete` as a problem, and that `machineStateIsIssue()` is dead code whose
  logic disagrees with the classifier actually in use.
- Confirmed the defect from live history rather than by reading code alone: the
  capacity and overall scopes held their worst value continuously for 24 hours
  while the vendor's own problem counts varied, and the collector's built-in
  vendor-disagreement metric held a constant non-zero offset. That metric is a
  usable pass/fail oracle for the fix.
- Two candidate defects were investigated and ruled out rather than reported: the
  machine state is normalised before comparison, so there is no case-sensitivity
  bug, and an apparent invalid operator in the pool scoring arithmetic was a search
  tool rendering artifact, not the file contents.
- Added `docs/app-page-ux-plan.md` as the execution roadmap for the application
  page package, sequencing the Horizon correctness fix ahead of the presentation
  work so the UI is designed against correct numbers, and sequencing the
  unsurfaced-data audit ahead of per-role forefront selection so the full set of
  available metrics is known before choosing which lead.
- Validation: documentation and planning only, so no build, test, or packaging
  validation was run. All cluster and agent inspection was read-only.

## 2026-08-10 (overlay 0.6.21 release)

- Published overlay `0.6.21` as an overlay-only release carrying the role-tab
  work below. Bumped the overlay version in `install.sh`, the source capability
  manifest, the capability-manifest test, `README.md`, and `CURRENT-STATE.md`,
  then built with
  `build-release.ps1 -Version 0.6.21 -OverlayOnly -UpdateChecksums`.
- Confirmed no `0.6.21` artifact existed before the build, so no published
  version was re-cut. The preserved MSI and versioned config hashes came back
  byte-identical to the previously published values, and `SHA256SUMS` now pins
  the new overlay alongside the unchanged agent artifacts.
- Documented the tab layout in the `Poll And Verify` runbook step, since the
  application page is what an operator looks at after a poll.
- Validation: `bash -n install.sh`; `install-agent.ps1` parsed; portable .NET
  suite passed; parser, app-page, and central-collector fixtures passed with the
  capability test now asserting `0.6.21`; 69 source overlay PHP files linted
  clean. Extracted the built tarball and re-verified from the packaged bytes:
  `capabilities.json` reports `0.6.21` with every prior capability and the
  unchanged `private_integration_api` range, 69 packaged PHP files lint clean,
  the three packaged shell scripts parse, the shipped app page contains the new
  tab registry, and `manifest.txt` reconciles exactly with the 70 payload files.
  `build-release.ps1` reported PHP unavailable and skipped its own overlay lint
  because PHP lives in WSL rather than on the Windows PATH; that gap is covered
  by the separate WSL lint of both source and packaged PHP.

## 2026-08-10 (overlay app page role tabs)

- Gave each detected first-order role its own application-page tab, following the
  existing Horizon pattern: `Active Directory`, `FactoryTalk`, and `Horizon`,
  each conditional on that role's own detection flag. Confirmed against live
  payloads that all three flags have the same shape and are mutually exclusive on
  real hosts: `ad_dc_health_summary.dc_detected`,
  `factorytalk_summary.detected`, and the existing Horizon surface predicate.
- Moved the AD summary, local DC health, replication targets, and FSMO sections
  onto the Active Directory tab, and the FactoryTalk operational view onto the
  FactoryTalk tab. DFSR follows the domain controller when one is detected and
  otherwise remains on `Roles & Workloads`.
- Built the Active Directory dashboard from fields the agent already reports
  (`state`, `next_action`, core service counts, share publication, replication
  failures, FSMO state, time state), so no agent or protocol change was needed.
- Found and fixed a real defect while restructuring: `$horizon_graphs` was still
  assembled but never read, so nine existing Horizon graph definitions had been
  unreachable from the UI since Horizon was promoted out of `Roles & Workloads`.
  Confirmed all eleven referenced graph files exist, then wired every role tab's
  graphs into a shared `Trends` disclosure rather than deleting the list.
- Replaced the duplicated active-tab logic with one registry plus a single
  `array_key_first` computation, because the nav loop and the pane calls
  previously decided the active tab independently.
- Cleared two stale references from the earlier Horizon promotion: the
  `Roles & Workloads` issue glyph no longer ORs in Horizon, FactoryTalk, and
  AD/DC states, and the Horizon API notice no longer directs users to
  `Roles & Workloads` for local evidence.
- Validation: `php -l` clean on the changed page and on all 69 overlay PHP files;
  all 11 app-page fixtures, the parser fixtures, and the central-collector tests
  pass. Beyond the string assertions, rendered each scenario through the runner's
  `--render` mode and confirmed structurally that exactly one nav item and exactly
  one pane are active in all four cases, that `minimal-agent` shows no role tabs
  and lands on `Overview`, and that `full-domain-controller` (both `dc_detected`
  and FactoryTalk detected) renders Active Directory first, then FactoryTalk.
  Verified by grep that neither `README.md` nor `docs/` documents the tab layout,
  so no doc updates were required.
- Not released. The version is unchanged and no artifact was rebuilt, so the
  published overlay still contains the previous app page and no deployed node
  changes. Publishing this as the next overlay version is a separate step once the
  rendered result has been reviewed.
- Deferred: `SHA256SUMS` still pins only the current artifacts, so rollback by
  `--version` remains unavailable pending a decision on pinning the previous
  version.

## 2026-08-10

- Verified the deployed state of the published releases against the live
  environment rather than the handoff docs, which were stale. Windows agent
  `0.6.16` is running on one host and returns a valid payload with the release's
  Horizon service-expectedness and active-certificate classifications present.
  Overlay `0.6.20` is installed on all five application nodes; all 70 payload
  files hash-match the published artifact on every node, and both backend nodes
  correctly carry no overlay. Central RRD data is current.
- Confirmed via the GitHub API that the public mirror's `main` matches the local
  commit, that the published `SHA256SUMS` is byte-identical to the local file,
  and that the published `install-agent.ps1` is byte-identical to local and
  defaults to the current agent version.
- Set the release workflow in `AGENTS.md`: added a `Release And Publication`
  section (one version per batch, publish as part of release completion, new
  version becomes the installer default in the same commit, mixed deployed
  versions reported at handoff), made published artifacts immutable, and
  de-pinned example version numbers from the validation block.
- Established that publishing cannot move a deployed host: the overlay reapply
  timer execs the locally staged `install-overlay.sh` under the state root and
  performs no download, so rollout timing stays with the operator. This is
  recorded in the new `AGENTS.md` section because it is the reason a published
  version can safely become the installer default immediately.
- Validation: read the reapply install path in `librenms-overlay/install-overlay.sh`
  and the units in `librenms-overlay/systemd/` to confirm no network access in
  the reapply path; confirmed `install.sh` verifies the downloaded overlay by
  exact artifact name against `SHA256SUMS` under `set -euo pipefail`, so a
  version absent from `SHA256SUMS` aborts rather than installing unverified
  bytes. Docs-only change, so no build, test, or packaging validation was run.
- Known gap, not changed: `SHA256SUMS` pins only the three current artifacts, so
  installing a superseded version by `--version` fails the checksum step. Left
  as-is pending a decision on whether to pin the previous version as well.

## 2026-07-28

- Filled in the previously empty `docs/project-summary.md` template with stable
  project orientation: purpose and generic-repo boundary, released status,
  three-project plus overlay architecture, entry points and key paths,
  protocol/runtime/distribution interfaces, standard validation and release
  commands, and durable constraints. Deliberately kept version numbers out of
  the summary so `CURRENT-STATE.md` remains the single version source of truth
  and `docs/codex-handoff.md` remains the objective record.
- Added `CLAUDE.md` containing only an `@AGENTS.md` import so Claude Code
  sessions inherit the existing project rules rather than a second copy of them.
- Validation: verified every asserted command and identifier against the source
  rather than the docs. Confirmed `build-release.ps1` accepts `-Version`,
  `-AgentVersion`, `-OverlayVersion`, `-ArtifactsDir`, `-SkipTests`,
  `-OverlayOnly`, `-AgentOnly`, and `-UpdateChecksums`; confirmed
  `build-msi.ps1` and `build-overlay-package.ps1` accept `-ArtifactsDir`;
  confirmed the test project path and the three overlay fixture runners exist;
  confirmed `net462` in `Directory.Build.props`, port `6556` in
  `AgentConfig.cs`, and service name `LibreNMSWindowsAgent` in
  `installer/wix/Package.wxs`; confirmed Redis use is confined to overlay
  Horizon central tools. Documentation-only change, so agent tests, package
  builds, and PHP fixtures were not rerun and prior release evidence remains
  valid. No deployment was performed.

## 2026-07-26

- Implemented and packaged overlay 0.6.20 around an explicit Horizon health
  contract. Platform, dependency, capacity, collector, and overall health are
  independent; CRL Prefetch is a grouped informational observation; disabled
  members are excluded; redundancy is warning with two healthy peers and
  critical with only one; collector freshness, gateways, domains, service
  accounts, replication, machines, pools, and active certificates use stable
  reason codes and impact. Added bounded condition persistence/recovery,
  fail-soft vendor metrics, and an additive health RRD. The UI consumes the
  emitted severity and keeps observations outside actionable conditions.
  Shared PHP/C# fixtures, a sanitized three-member acceptance case, condition
  recovery, vendor mismatch, and UI contract tests passed. A dedicated rendered
  sanitized three-member page fixture now locks in five healthy scopes, zero actionable
  conditions, one grouped CRL Prefetch observation, and no standalone gateway
  wording. Browser QA in dark mode passed for pool expansion, session and
  unavailable filters (including the empty state and a real unavailable row),
  machine drawers, Connection Server drawers, condition-to-server drilldown,
  page-width containment, and clean browser diagnostics. Overlay SHA-256:
  `a9971b42f6dd4cc97811ea1694298a0ebf96b036f860de974a5acbfa5e3d6718`.
- Built the separately versioned Windows agent/MSI 0.6.16 health-policy
  checkpoint. The local Horizon collector now distinguishes required,
  conditional, and optional services by stable component identity, scores
  stopped Manual core services, keeps unused gateway and optional services
  informational, and limits health to the active Horizon certificate.
  Existing sections remain compatible and add explicit expectedness,
  severity, reason, impact, and certificate scope. Portable tests and
  administrative MSI extraction passed. MSI SHA-256:
  `5a40c9965a44179b09c57e4e3951e55982b983bfd1fd83b4e93cbeaaf5811732`;
  config SHA-256:
  `94fd8b56e0ac2ca15f50dd0ffff1d3f9167032b4717aeecd5b091f336fbe404b`.
- Published the separate agent (`6c80dab`) and overlay (`cfe5674`) release
  commits to GitHub `main`. Commit-addressed and normal raw-`main` downloads of
  the MSI, versioned config, overlay archive, manifest, and installers were
  verified against the committed hashes. Neither release was deployed to a
  Horizon server or LibreNMS application node.
- Built Windows agent/MSI 0.6.15 as an installer reliability release. The
  public bootstrap no longer removes registered packages before replacement;
  it verifies the MSI and matching versioned config, checks x64 Windows, .NET
  Framework 4.6.2, listener syntax, and port ownership, prepares the effective
  configuration before the MSI starts the service, preserves/restores config
  around failure, and retains a verbose MSI log with nearby failure evidence.
  The MSI now has a native .NET launch condition, conditional service startup,
  and non-fatal firewall registration so local firewall policy cannot roll
  back an otherwise valid service installation.
- Added installer source/table assertions, administrative extraction and
  packaged-config validation, an agent-only release path, and an elevated
  clean-host acceptance suite. The exact promoted MSI passed a real 0.6.14 to
  0.6.15 upgrade with configuration preservation, fresh installation,
  same-version repair, occupied-port refusal before MSI changes, reinstall,
  live TCP payload validation, three clean uninstalls, and final residue
  checks. Every MSI log returned zero with no `Return value 3` marker. The 59
  portable .NET tests also passed. MSI SHA-256:
  `80cd00920000c108d0bbe7a73b96289aca40e07231dda88ecd90312e4d622b20`.
  Versioned config SHA-256:
  `79f37b860b2aab30a373fecc7af604b48f0a6d8e416d7057f184544da0816294`.
- Raw-publication verification detected Git line-ending normalization of the
  first versioned config commit before endpoint use. Added a release-artifact
  attribute that preserves the Windows-generated config bytes, retained the
  accepted checksum, moved the bootstrap to a new `-win.json` release URL that
  had never been cached with normalized bytes, and required raw GitHub
  MSI/config/manifest verification after the corrective push.
- Implemented the overlay 0.6.19 Horizon UI correction. The centralized
  snapshot now carries a bounded sanitized all-machine inventory, and expanded
  pools filter actual rows by all, issues, in-session, ready, or unavailable.
  Every machine row opens focused detail, while Connection Server conditions
  and platform members open in-place server evidence instead of a generic
  device dashboard.
- Reworked the Horizon workspace around LibreNMS light/dark theme tokens and
  added explicit responsive pool metric labels. The approved count-based pool
  policy, 30-day default, non-alerting behavior, RRD schemas, and Windows
  agent/MSI 0.6.14 remain unchanged.
- Validation passed: all 59 .NET tests; ten parser fixtures; ten rendered-page
  fixtures; 20 central collector/trigger/worker/discovery cases; all 71
  source/test PHP files and 68 packaged PHP files linted through WSL; Bash
  syntax; ShellCheck; JSON and whitespace checks; checksum, archive, package
  manifest, version, and required-file verification. Desktop dark/light and
  mobile dark browser QA passed for real pool filters, unavailable-machine
  rows, machine and Connection Server drawers, stable in-page navigation,
  30-day default, responsive labels, and page-width containment. The in-app
  browser exposed stale tab handles, so the documented Playwright fallback
  used Microsoft Edge. Overlay SHA-256:
  `b1ebee731985199c0c6661b536a76aa5516b952d351d2b4d83be8977df93644b`.
- Confirmed that the published 0.6.19 artifact was accepted by a downstream
  management updater, deployed from the exact published bytes, and reported
  current/no-op afterward. No public source change was required.

## 2026-07-25

- Implemented and packaged overlay 0.6.18 with the approved Horizon collector
  and UI iteration. The collector now publishes bounded unhealthy service and
  issue-machine evidence, explicit truncation, pod-name fallback, and
  attempt/snapshot observability. Central pool scoring now treats one
  unavailable spare as informational while capacity remains, two or more as
  warning, and zero ready or zero placement capacity as critical.
- Rebuilt the Horizon page around conditions, expandable pools, issue-only
  filtering, a read-only machine drawer, 30-day-default demand/headroom
  trends, platform health, collector reliability, and complete diagnostics.
  Local-only Horizon evidence remains available without central API
  configuration. LibreNMS notifications remain disabled.
- Validation passed: all 59 .NET tests; ten parser fixtures; ten rendered-page
  fixtures; 20 central collector/trigger/worker/discovery cases; 68 packaged
  PHP files plus all source/test PHP linted through WSL; Bash syntax;
  ShellCheck; JSON and whitespace checks; checksum, archive, package manifest,
  and required-file verification; and browser interaction/visual QA for pool
  expansion, issue filtering, machine drawer, Escape close, and trend ranges.
  The release helper's Windows-only PHP probe was unavailable, but the broader
  WSL PHP source and packaged-payload lint passed. Overlay SHA-256:
  `6eb69b7c560b6958a596a117c38298c246bb720ad90700342c31608b1058e829`.
  The Windows agent/MSI remains 0.6.14 with unchanged checksum
  `e2dc68edd5b0aaa1f21828e8292d37b7412dcb0353dcf11db0f458859d759b89`.

- Locked the next Horizon collector requirements without changing code or live
  collection: bounded per-member unhealthy service details, collector
  self-observability, explicit per-pool capacity policy, correct empty
  pod-name fallback, and non-alerting defaults. Made UI information
  architecture and an approved visual concept mandatory before implementation;
  the redesign must prioritize actionable issues, pool headroom, demand,
  platform causes, freshness, and reliability over equal-weight summary cards
  and buried disclosures.
- Approved the UI hierarchy: actionable conditions and pool capacity occupy
  the first viewport, followed by demand trends, platform health, collector
  reliability, and diagnostics. Approved pool semantics make one unavailable
  spare informational when another remains ready, two unavailable spares a
  warning, and zero ready spares critical when the spare set is non-empty.
  Added 24-hour, 7-day, and 30-day trend requirements. Notification rules
  remain separately gated. Approved a critical capacity-exhaustion state for a
  non-empty pool when every machine is in session and no machine remains
  available for another placement; this is distinct from unavailable-spare
  health.
- Added the pool drill-down interaction requirement: every pool expands in
  place, issue machines sort first, and an issue machine opens focused
  evidence and next-action detail without discarding pool context. This
  requires a bounded sanitized per-machine issue inventory with explicit
  truncation rather than only machine-state aggregates.

- Released overlay-only patch 0.6.17 after production validation of 0.6.16
  exposed a redundant Eloquent cast-property mutation. The existing
  fixture-backed central snapshot merge already preserved the correct data;
  removing the redundant post-merge loop eliminates recurring `Indirect
  modification of overloaded property` warnings during normal Windows-agent
  polls. The Windows agent/MSI remains 0.6.14.
- All 59 agent tests, ten parser fixtures including central-data precedence,
  central trigger/worker/discovery tests, source PHP lint, Bash syntax,
  ShellCheck, the overlay-only release build, archive inspection, checksums,
  and public-safety checks passed. Overlay SHA-256:
  `3909e53f592e148282d6b4ff092a07b43a8184dd1f8f8ef1ed3fee087f7dd187`.
- Downstream validation completed a full Windows-agent poll on 0.6.17 with
  zero PHP errors and zero indirect-modification warnings while retaining the
  central Horizon snapshot.

- Released generic overlay 0.6.16 with a poll-safe, credential-free Redis
  trigger producer shared by normal and explicit application polling; a
  collector-only worker with per-site distributed locks/cooldowns; an
  independent five-minute fallback; and single-writer central Horizon RRD
  publication with last-good stale preservation.
- Added preview-first, add-only pod discovery with application readiness,
  strict DNS/TLS/authentication/pod-identity validation, API-member failover,
  ambiguity handling, existing-choice preservation, and non-secret display
  registration. Added the generic schema-2 capability/private-integration
  contract and overlay-only release build support.
- Expanded generic tests for trigger scoping/deduplication/failure isolation,
  worker/fallback locking, offline and deleted display boundaries, discovery
  lifecycle and validation failures, explicit/normal poll path sharing,
  capability compatibility, and managed worker rollback. All 59 agent tests,
  ten parser fixtures, ten app-page fixtures, central fixtures, source and
  packaged PHP lint, Bash syntax, ShellCheck, PowerShell parsing, package
  inspection, checksums, and safety checks passed. Overlay SHA256:
  `677f40a7a03c1547f5c27ee32bb6a44126e83252d474ac6d4d67300652cd5285`.
- Kept the Windows agent/MSI unchanged at 0.6.14. Read-only private-site
  inspection informed the separate private consumer package only; no private
  values entered this repository and no live deployment or poll occurred.

- Migrated the managed project workflow from initial V6 to V7 with the installed
  exact-cohort planner. Check-only revalidation reports current format-3/V7
  state; the private compatibility export is ignored, legacy helper files still
  match tracked `HEAD`, and no product build, remote, or publication action ran.
- Audited the four local Horizon release commits against the fetched public
  `origin/main`, confirmed a clean and strictly fast-forwardable branch, and
  corrected the stale read-first current-state record to distinguish overlay
  0.6.15 from Windows agent/MSI 0.6.14.
- Re-ran all 59 portable agent tests, all ten parser fixtures, all ten app-page
  fixtures, centralized security/failover/lifecycle tests, complete source and
  packaged PHP lint under WSL PHP 8.3, Bash and PowerShell parsing, JSON/XML
  parsing, Git whitespace checks, native release builds, package listing, and
  checksum verification.
- Rebuilt overlay 0.6.15 into temporary output and verified that all 72
  extracted files matched the tracked release payload by path, size, and
  SHA256. The gzip container hash changed only because the build records
  timestamps. The rebuilt 0.6.14 MSI passed service output, 23-collector,
  upgrade/rollback, config-preservation, and firewall-table assertions; its
  generated ProductCode makes the MSI container intentionally non-reproducible.

## 2026-07-22

- Added the opt-in centralized Horizon REST collector and configuration helper
  for a single bounded query per site pod from LibreNMS. Bootstrap order is
  `<site>-vcs1` then `<site>-vcs2`; API-discovered healthy Connection Servers
  extend failover without making gateways eligible, and pod identity is pinned
  to prevent collecting the wrong site.
- Kept Windows agents credential-free and retained their local Horizon
  service/process/listener/certificate telemetry. Central snapshots contain
  aggregate operational data only, take precedence in the existing
  `windows-agent` application, preserve the last good result when collection
  fails, and write unknown rather than false-zero Horizon API RRD samples while
  stale.
- Added secure prompt-only `.env` credential management, atomic pod
  configuration, credential rotation/removal, DNS/TLS and explicitly invoked
  read-only API tests, status output with no secrets, and optional five-minute
  cron management. Overlay packaging does not overwrite credentials, pod
  configuration, or collector state.
- Exercised the no-edit pod lifecycle through the configuration helper and
  corrected rollback so removing the central collector also removes only its
  marker-verified managed cron entry. Credentials, pod definitions, and
  last-good state remain untouched.
- Validated all 59 agent tests, ten parser fixtures, ten app-page fixtures,
  centralized collector/helper security and failover tests, PHP lint, shell
  syntax, package contents, and checksum generation. A local browser render
  also exposed and verified a corrected Horizon status-badge defect with no PHP
  or browser-console warnings. The temporary `0.6.15-candidate` overlay SHA256
  was `3bf8e1374f0d5a1fc6948a47954ddfe68a313b30ed4edf14d63a27f8b8f828f8`.
  No MSI was needed because the Windows agent did not change, and no live
  deployment or Horizon authentication was performed.
- Promoted the centralized implementation as overlay-only release 0.6.15 so
  the existing one-command LibreNMS installer remains unchanged. The Windows
  MSI remains 0.6.14 because no endpoint code changed. Final overlay SHA256:
  `295949ee3e3b19a062837d928b9658fbafb05c429fc9e6a6a5b884f20b9cf074`.

## 2026-07-17

- Split authenticated Horizon REST collection from local Horizon collection so
  an unavailable API cannot suppress local service/process evidence. Added
  bounded read-only collection for Connection Server monitor/config data,
  environment identity, Horizon domain access, gateways, sessions, clone
  pools, and machines.
- Kept three directory scopes explicit: Windows/Microsoft AD remains in the
  Windows AD collector; Connection Server `cs_replications` is labeled Horizon
  configuration replication (AD LDS); and AD-domain monitor data is labeled
  Horizon domain access by pod member.
- Added instant/linked-clone spare-capacity scoring with 50% warning and 90%
  critical defaults, an unconditional critical state when zero spares are
  ready, warning for zero unused capacity, and incomplete state when machine or
  session pagination is unavailable/truncated. Added five focused unit tests.
- Added compact pool/pod/directory/gateway disclosures and an additive Horizon
  platform RRD family. Local service build and 59 core tests pass; fixture JSON
  and sample config validate. PHP lint and rendered UI validation remain
  unavailable locally. No live deployment was performed.
- Promoted release 0.6.14, updated both one-command installer defaults and all
  current-version documentation, and built the native MSI and overlay. Overlay
  SHA256: `151b8389fada2f833d2374e844af83497c75cb44dd7aeefbe15f70b632af08c8`.
  MSI SHA256: `e2dc68edd5b0aaa1f21828e8292d37b7412dcb0353dcf11db0f458859d759b89`.

## 2026-07-16

- Reworked the Horizon app-page presentation without changing the agent
  protocol, RRD schema, or alert configuration. The operational view now leads
  with collector-confirmed health and next action, six compact
  service/process/listener/certificate metrics, issue-specific actions, and a
  nested inventory/raw-diagnostics disclosure. FactoryTalk and Horizon now use
  the same generic role-dashboard styles.
- Added healthy and three-condition Horizon fixtures and validated the
  presentation at 1440-pixel desktop and 390-pixel mobile widths. Both renders
  had six metrics, no horizontal overflow, no yellow alert blocks, and raw
  inventory collapsed by default. Nine parser fixtures and nine app-page
  fixtures passed.
- Researched official Omnissa monitoring interfaces and documented the next
  collection phases in `docs/horizon-monitoring.md`. Credential-free Horizon
  process runtime telemetry is the recommended next addition. Pod component,
  session, machine, pool, farm, gateway, and event visibility should use a
  separately configured read-only Horizon API identity or centralized Event
  Database/Syslog path.
- Rebuilt the in-place 0.6.13 overlay package with SHA256
  `4637ce0531b9294856fb811ca35c66e94bca19ca20318350999ae9329c46d1ea`.
  The Windows MSI remains unchanged at SHA256
  `f80710d424b963da856396eb1e6643a98563e657b666b08ab88e7f571655bda6`.
- Corrected the FactoryTalk page after field feedback showed speculative UI
  heuristics producing a large false-positive issue count. Only the collector's
  `health_issues` result and stopped core services now affect health. Non-core
  services, optional listeners, runtime/native availability, cumulative send
  failures, and transaction utilization remain informational. Replaced the
  large colored alert and repeated issue cards with a compact status row and
  concise health list.
- Rebuilt the corrected 0.6.13 overlay package with SHA256
  `a3a21f87e3dc98731b6b4caf5fe271867a9b4224e3cb06a2501040b84ca0c8d7`.
  The deliberately noisy informational fixture reports zero health issues,
  while the stopped-core-service fixture reports exactly one. All 53 portable
  agent tests, complete PHP lint, eight parser fixtures, eight app-page
  fixtures, shell syntax, and healthy/issue headless renders passed. The MSI
  remains unchanged.
- Reworked the FactoryTalk app-page presentation without changing collection,
  alerts, or RRD schemas. The operational view now leads with status, next
  action, six key metrics, actionable conditions, and the top five runtime
  processes; complete inventory/counter rows and secondary graphs remain in
  nested disclosures. Added healthy, stopped-service/port, missing-data, and
  unavailable-native-snapshot fixture coverage, and corrected the app-page
  fixture runner's stale source filename and duplicated legacy application-name
  expectations.
- Rebuilt the in-place 0.6.13 overlay package. Overlay SHA256:
  `44268bddfdaa44f8702e0fed77aca2722c97b703073ccd93134a32aa69374b36`.
  The MSI was intentionally unchanged at SHA256
  `f80710d424b963da856396eb1e6643a98563e657b666b08ab88e7f571655bda6`.
  JSON parsing, Git whitespace checks, 53 portable agent tests, complete source
  and packaged PHP lint, all eight parser fixtures, all eight app-page fixtures,
  package build, tar listing, manifest/payload inspection, checksum
  verification, and headless healthy-desktop/warning-mobile rendering passed.
  The public-readiness sanitizer passed with 162 included and 29 excluded
  files; its generic history policy still rejects this repository's
  intentionally tracked release artifacts and work log. No LibreNMS deployment
  was performed.
- Removed both agent PowerShell custom actions and their packaged scripts from
  0.6.13. The MSI now installs a permanent never-overwrite `agent.json`, starts
  the automatic service through the standard `ServiceControl` table, and uses
  WiX Firewall extension tables for program-scoped domain/private TCP 6556
  rules. Listener binding is checked synchronously during service startup.
- Rebuilt release 0.6.13 in place. Overlay SHA256:
  `5ce97913b75bc579c6f9f70b0e4f98650d55381b80d4b3e8e0279a68a16a1b65`.
  MSI SHA256:
  `f80710d424b963da856396eb1e6643a98563e657b666b08ab88e7f571655bda6`.
  All portable tests, .NET Framework/WiX builds, native MSI table assertions,
  decompiled payload/config inspection, extracted collector execution, and a
  real TCP listener response passed. PHP remained unavailable, so unchanged
  overlay PHP lint was skipped. No endpoint deployment was performed.
- Diagnosed the follow-up 0.6.13 failure as Windows native command-line parsing:
  quoted MSI directory values ended in a backslash, which consumed the closing
  quote and corrupted later PowerShell arguments. Private endpoint evidence
  remains outside this repository.
- Corrected 0.6.13 in place by deriving the install directory from the installed
  script and the data directory from the MSI registry value, with a safe common
  application-data fallback. Added MSI build assertions that reject explicit
  directory arguments and oversized custom-action commands.
- Rebuilt release 0.6.13 in place. Overlay SHA256:
  `384c77cfb3825dcf45d2528c2d61ad9e4454aa0db77f5b2468d9ed2c01cf631d`.
  MSI SHA256:
  `a866f5feb96095a28b3eacd5e47c5f0b9e5a50d67a258fab2db7419e89964784`.
  The Windows PowerShell 5.1 space-containing-path test, all portable .NET
  tests, .NET Framework/WiX builds, MSI metadata and command assertions, and
  checksum generation passed. PHP remained unavailable, so overlay PHP lint
  was skipped; overlay source behavior is unchanged.
- Diagnosed a generic 0.6.13 major-upgrade failure from private non-production
  evidence. Windows Installer removed the prior package, then the deferred
  configuration action failed while launching the installed agent executable;
  the external deployment wrapper incorrectly reported success despite the MSI
  recording error 1603. Private host evidence remains outside this repository.
- Repaired 0.6.13 in place. The MSI no longer launches the agent executable as
  a PowerShell child merely to revalidate an already parsed configuration;
  instead it verifies the installed file and requires the service to reach
  `Running`. Same-version upgrades are allowed, and `RemoveExistingProducts`
  now runs after `InstallInitialize` so rollback can restore the prior package.
- Preserved older configurations now receive every complete-set FactoryTalk
  property when the MSI feature is enabled, including runtime metrics, native
  interval/timeout defaults, and localhost native-counter mode.
- Rebuilt release 0.6.13 in place. Overlay SHA256:
  `761953ce7db1a376898a55b3184f2356c397d52c874dbbccc7d33bd4b50c162e`.
  MSI SHA256:
  `e5a861ccb0d86a635a6c589306ea1298b5eb62befc4e408ed0803ceff6c2dd87`.
  Validation passed for the exact preserved pilot configuration under Windows
  PowerShell 5.1, all portable .NET tests, warning-free .NET Framework/WiX
  builds, same-version/rollback MSI table assertions, package contents, and
  checksums. PHP remained unavailable; overlay source behavior is unchanged.
- Added the `ENABLE_FACTORYTALK_NATIVE_COUNTERS` MSI property, defaulting to
  enabled. The installer applies `nativeCountersMode=local` to both fresh and
  preserved configurations; setting the property to `0` provides a direct
  rollback without disabling Windows-native FactoryTalk runtime metrics.
- Initially built release 0.6.13 and refreshed the MSI, overlay, current installer
  defaults, documentation, and checksum manifest. Overlay SHA256:
  `e948079cd045fc08bd3d6b6bdef6434e93832bc1393218ca4d6150ca9e7768ab`.
  MSI SHA256:
  `f762c5c137261a8b6d47a4bb5fc167379e8623f51be3514938ecd2c3e302c66e`.
- Validation passed for all portable .NET tests, the .NET Framework service and
  WiX builds, MSI metadata, PowerShell/Bash parsing, package contents, and
  checksums. A non-privileged temporary install-layout test also confirmed the
  enabled and disabled property paths update a preserved configuration and pass
  agent validation. PHP was unavailable locally, so overlay PHP lint was
  skipped; the 0.6.13 overlay source is unchanged from the previously linted
  0.6.12 release.
- Implemented FactoryTalk Windows-native runtime metrics and a safe opt-in
  FactoryTalk Diagnostics Counter Monitor snapshot path. The snapshot runner is
  localhost-only, verifies Rockwell Authenticode trust, skips concurrent/manual
  instances, bounds runtime and XML size, parses an explicit counter allowlist,
  caches sanitized last-good results, and removes temporary XML.
- Extended the overlay with additive FactoryTalk runtime/native protocol
  parsing, five new RRD families, conditional graphs, and runtime/native detail
  views. The established FactoryTalk health RRD and alert behavior are
  unchanged.
- Added portable parser security/allowlist tests and a fabricated overlay
  fixture. .NET tests and the .NET Framework service build passed using the
  installed SDK with supported runtime roll-forward; PHP fixture/lint execution
  was unavailable on this workstation and remains a release-validation item.
- Authenticode interop was validated against a trusted embedded-signature
  control, and the Rockwell signer allowlist correctly rejected the trusted
  non-Rockwell control.
- Built release 0.6.12. Overlay SHA256:
  `1e65f17d76750e0690afef82a806d33670ae60423648dec27209c2a11f899b8d`.
  MSI SHA256:
  `925456f75a8d56c0eeb73af3fc610de4f4379f50a80cb3443e0933c8d8f40582`.
- Added committed sanitized-backup policy that excludes versioned release
  binaries from the source fallback. Release binaries remain checksum-verified
  public distribution artifacts in the canonical repository; the isolated
  backup preserves the audited source snapshot.

## 2026-07-15

- Audited the canonical and legacy repositories before consolidation. All 55
  agent source files matched after the intentional generic namespace, service,
  and protocol renames; the 50 C# test names also matched, and the newer legacy
  commits changed only private project-export context.
- Quarantined the legacy local repository as
  `librenms-windows-agent-legacy`, preserving its modified README, untracked
  export, Git history, and ignored internal artifacts.
- Updated the canonical project name, public installer repository defaults,
  and README URLs from `librenms-windows-agent-installer` to
  `librenms-windows-agent`.
- Renamed the private GitHub repository to `librenms-windows-agent-legacy`,
  renamed the public canonical repository to `librenms-windows-agent`, updated
  both local remotes, and published the canonical commits. The final local
  canonical directory rename is pending because the active Codex workspace
  holds the directory open.
- Validation: installer PowerShell parsing, Bash syntax, `git diff --check`,
  active old-name reference scanning, and release checksum verification passed.
  The isolated backup scanner reported only the intentionally tracked MSI and
  overlay release binaries and no text, credential, or infrastructure finding.

## 2026-07-14

- Migrated the current universal agent core, Windows service collectors,
  portable tests, MSI source, generic sample configuration, LibreNMS overlay
  source, parser/app fixtures, architecture notes, and collector roadmap into
  this repository.
- Added native `build-msi.ps1`, `build-overlay-package.ps1`, and
  `build-release.ps1` workflows; retired the sibling-repository promotion
  script and updated the project boundary, current-state handoff, README,
  release runbook, and Codex guide.
- Preserved the published 0.6.11 artifacts and checksums. Source and staging
  scans found no private hostnames, IPs, usernames, device IDs, or legacy
  branding. C# tests and MSI rebuilding were skipped because no .NET SDK is
  installed; remaining validation is recorded below.
- Validation: native overlay packaging passed. The generated package differs
  from published 0.6.11 only in explicit ordinal manifest ordering and
  scanner-friendly construction of the environment-supplied web login form
  key. PowerShell parsing, JSON/XML structure, project-reference checks,
  portable-Git Bash syntax checks, published artifact checksum verification,
  and imported-source privacy scans passed. PHP lint/fixtures and Python syntax
  compilation were skipped because PHP and Python are unavailable.
- Publication: the local transition commit was created, but the public push is
  pending because non-interactive Git credentials are unavailable in the
  current shell.
- Synchronized the installed new-project setup workflow in the public installer
  repository while preserving project-specific release, validation, and
  public-safety rules.
- Added the versioned workflow marker, managed ignore and line-ending policy,
  autonomous/prototype/portable-resume guidance, and the isolated sanitized
  GitHub backup helper.
- Validation: managed setup check, PowerShell helper parse, and Git diff checks
  passed. The isolated-backup scan inspected committed `HEAD` and blocked only
  on the intentionally published MSI and overlay archives under the
  `unreviewed-binary` rule; no blanket allowances were added. The GitHub CLI is
  also not installed, so isolated GitHub backup remains pending. The existing
  public distribution push is handled by this repository's normal
  verified-snapshot workflow.

## 2026-07-10

- Added the missing primary runbook step to enable the `Windows Agent` application on each LibreNMS device under the device `Applications` tab after installing the Windows agent.
- Clarified that per-device module overrides are separate from the per-device `Windows Agent` application enablement.
- Validation: documentation-only update; `git diff --check` passed.

## 2026-07-07

- Corrected the public README after the 0.6.8 promotion so the direct MSI link, specific overlay version example, `msiexec` install commands, and silent uninstall command point at `librenms-windows-agent-0.6.8.msi`.
- Validation: current README/reference scan and `git diff --check` passed; raw URL checks for the 0.6.8 MSI and overlay were already verified during promotion.

## 2026-07-06

- Promoted overlay package 0.6.6 and Windows MSI from development commit b1b869c with checksums 51850d31f413840ecd455bc6e0aff214a3bc1f911bada8c54ac4b054c947ac89 and 2cab3b4c1609cf1acd9c0f82d042227b9afa7030af096bf8eb1709e1cb15ddce. Validation: generated package tar listing, MSI build, checksum update, public agent --once check, raw URL verification, and legacy-branding scans passed; PHP lint depends on local PHP availability.
- Corrected the public README after the 0.6.6 promotion so direct MSI examples point at `librenms-windows-agent-0.6.6.msi` and diagnostics expect `collectors_run=22`.
- Validation: README stale-reference scan and `git diff --check` passed.

## 2026-07-05

- Added a public README performance and scaling section with observed Windows-agent poller worker-time cost, capacity math for 100-150 Windows devices, and rollout checks using LibreNMS Poller Cluster Health.
- Validation: documentation diff review and `git diff --check` passed for README, work log, and changelog.

## 2026-07-04

- Reworked the public README into a step-by-step primary runbook: confirm SNMP-backed LibreNMS device discovery, enable `Applications` and `Unix Agent` globally, install the overlay on every LibreNMS node/poller, install or update the Windows agent, and poll/verify. Optional per-device overrides, overlay options, MSI properties, rollback, collector expectations, and diagnostics are now in an addendum.
- Fixed stale `install.sh --help` version wording so it no longer names an old default release.
- Validation: README/current-version scan, shell syntax check, PowerShell installer parse, and `git diff --check` passed.

- Promoted overlay package 0.6.5 and Windows MSI from development commit 51180e3 with checksums 2b70bc3b01d3f481930b07246e2bdea46cc457c83c3345ccccd57df71d267575 and 15f5c0f83a38cd2a0fb4f9f1f952cbb35ee38b53833d37a0831dd5fb57172e60. Validation: generated package tar listing, MSI build, checksum update, public agent --once check, and legacy-branding scans passed; PHP lint depends on local PHP availability.

- Promoted overlay package 0.6.4 and Windows MSI from development commit c9e48c3 with checksums 92b04928d69ab3bec8f5f89e5c4cfbe0fca11e6453456dde9e80ec7262c1ac67 and 1a515ccaa735c0eede0eeca6dff64891b498df90fdcffdb6d95f87a08f7bfbfb. Validation: generated package tar listing, MSI build, checksum update, public agent --once check, and legacy-branding scans passed; PHP lint depends on local PHP availability.

- Updated current public instructions and installer docs to reference the promoted 0.6.3 MSI and overlay artifacts.
- Validation: `bash -n`, PowerShell parse, 0.6.3 tar listing, SHA256 checks, current-reference scan, `git diff --check`, and raw URL checks passed.

- Promoted overlay package 0.6.3 and Windows MSI from development commit 6d595f2 with checksums d78bb063ecc6b18900dfb37f42c62074b1d96cd65389e505a5df34d0ce36930a and 05bbf6851568da4bc72096bd4c65c719093c1652a20cff3bf9095aa869124d33. Validation: generated package tar listing, MSI build, checksum update, public agent --once check, and legacy-branding scans passed; PHP lint depends on local PHP availability.

- Updated current public instructions and installer docs to reference the promoted x64 0.6.2 MSI and overlay artifacts.
- Validation: `bash -n`, PowerShell parse, 0.6.2 tar listing, SHA256 checks, current-reference scan, `git diff --check`, and raw URL checks passed.

- Promoted overlay package 0.6.2 and Windows MSI from development commit db0126b with checksums b5418bb1863316bedde423cb3a0c4e43fecf5e28ea3b71eb35cf3ec6c521d212 and 60858d312631ecc4206d8a02dc0ce986eff18d5022238c4d11abc7727f134b47. Validation: generated package tar listing, MSI build, checksum update, public agent --once check, and legacy-branding scans passed; PHP lint depends on local PHP availability.

- Hardened `install-agent.ps1` so it removes prior LibreNMS Windows Agent MSI packages before install, accepts MSI reboot-required success, verifies the installed service executable exists, verifies the expected file version, verifies config creation, and prints the actual service executable path.
- Updated the promotion workflow so `install-agent.ps1` receives the promoted version automatically along with `install.sh`.
- Validation: PowerShell parse for `install-agent.ps1` and `scripts/promote-from-dev-overlay.ps1` passed; `git diff --check` passed.

- Updated current public instructions and installer defaults to reference the promoted 0.6.1 MSI and overlay artifacts instead of stale 0.6.0 examples.
- Validation: `bash -n`, PowerShell parse, 0.6.1 tar listing, SHA256 checks, stale current-reference scan, and `git diff --check` passed.

- Promoted overlay package 0.6.1 and Windows MSI from development commit b97c5c5 with checksums c060f5bd155b3782b512ced1ac617b84a299ea25f261cf55ac0c0b0eabc4a173 and 0e048d6640b791db904f68fc2c85027687e0d9a48b255295e8a760acdb5ce896. Validation: generated package tar listing, MSI build, checksum update, public agent --once check, and legacy-branding scans passed; PHP lint depends on local PHP availability.

- Promoted overlay package 0.6.0 and Windows MSI from development commit 7338e23 with checksums 29d9149b16764b15d7d97f97661d2b75eaa3af4720bae4df3b016a29e6355a4e and eb4a0372106be8e27d91393a8783e9e2a6f1b48d3f49757669542a52babc58ce. Validation: generated package tar listing, MSI build, checksum update, public agent --once check, and legacy-branding scans passed; PHP lint depends on local PHP availability.

- Added README prerequisites for LibreNMS `unix-agent` and `applications`
  poller modules, including global UI, per-device UI, global CLI, per-device
  CLI enablement, and per-device override removal.
- Validation: reviewed upstream LibreNMS module override handling and checked
  the README diff; no installer artifacts changed.

- Promoted overlay package 0.6.0 and Windows MSI from development commit bc23c4b with checksums f83a6a59656681582d4f980ff8d0a4c41fd26f26441c633881701656980fceb2 and 60a0a2fcce8d130cf34e0a6cabdd544e7a69a7156ddd2b17751946a25bfe3d6c. Validation: generated package tar listing, MSI build, checksum update, public agent --once check, and legacy-branding scans passed; PHP lint depends on local PHP availability.

- Promoted overlay package 0.6.0 and Windows MSI from development commit d279011 with checksums 894dcbef1c3afaa30dea04c31a0215d16fb6d9d3222ae2880a12ef8830c09336 and efb500c6bc31cdbf31f9ddd92d37a1522a9501dac59651c0286966d20bbe9881. Validation: generated package tar listing, MSI build, checksum update, public agent --once check, and legacy-branding scans passed; PHP lint depends on local PHP availability.

- Promoted overlay package 0.6.0 and Windows MSI from development commit 9a2a8ea with checksums 34736005d4b758984f10c705721392762303db34e65302df5388448194154cba and b67e10b40cad8e54194ad22a190c7863fddd7a4fc6b44e8a3b6568ee2acb13dc. Validation: generated package tar listing, MSI build, checksum update, public agent --once check, and legacy-branding scans passed; PHP lint depends on local PHP availability.

- Promoted overlay package 0.6.0 and Windows MSI from development commit 7e6f398 with checksums 0ae0f5da0584ff1a1d2fc465ef263b72a0a1466f1fdf4dfe53ee7e7846d69b41 and 33201aefb038b52b5f106712d42b33821f342f93070bdf22530e50292ddf7841. Validation: generated package tar listing, MSI build, checksum update, public agent --once check, and legacy-branding scans passed; PHP lint depends on local PHP availability.

- Promoted overlay package 0.6.0 and Windows MSI from development commit 1e6a425 with checksums 79f77739948c9321d2adb53d06e72b81b04c0e6871d8d08ba4d65e4298018a8e and ebf09c889cab95130f6eda82260d6109876733dd7b19c2be46c8f2dee4092ccb. Validation: generated package tar listing, MSI build, checksum update, public agent --once check, and legacy-branding scans passed; PHP lint depends on local PHP availability.

- Promoted overlay package 0.6.0 and Windows MSI from development commit 1b4b877 with checksums 9448cf920dc5afddc635b3f686f0e4939fc1efc06e5f86ec22ac368a89cab4fc and 2a27b3f2132105bc2b31500cae24af149d4576f8aae128a529f5eb14941104e9. Validation: generated package tar listing, MSI build, checksum update, public agent --once check, and legacy-branding scans passed; PHP lint depends on local PHP availability.

- Promoted overlay package 0.6.0 and Windows MSI from development commit 1eec530 with checksums be12a173d842d5f0b51be5c11badec2ef89d6d5477beb2585e32f6f71ef9054a and de92c2ab32a0077782c3b40b956632781e4bfcdad8c070dd8b9e4b3c6a8c4ced. Validation: generated package tar listing, MSI build, checksum update, public agent --once check, and legacy-branding scans passed; PHP lint depends on local PHP availability.

- Promoted overlay package 0.6.0 from development commit eedf0df with checksum b45e5be3314964dd62909bc085557ba13b4b4386ffca3318bcc5d65eb96a5234. Validation: generated package tar listing, checksum update, and legacy-branding scan passed; PHP lint depends on local PHP availability.

- Created the public generic LibreNMS Windows Agent installer repository with a
  one-command server-side overlay installer and checksum-pinned release payload.
- Added local-first project workflow files so this local Git repo is the
  primary project record and GitHub remains the sanitized public distribution
  mirror.
- Added full project documentation for opening this folder as its own Codex
  project, including current state, read order, release runbook, and upstream
  sync model.
- Added `scripts/promote-from-dev-overlay.ps1` as the official interim
  promotion path from the private development overlay package to the public
  generic installer package.
- Updated the installer workflow so promotion into this repo is the review
  boundary and successful local installer commits automatically push to GitHub.
- Validation: installer syntax, tarball listing, checksum generation, raw
  GitHub URL checks, and legacy-branding scan were run during initial
  publication. PHP lint was skipped because PHP is not installed locally.

## 2026-07-05

- Promoted overlay package 0.6.5 and Windows MSI from development commit 17acd26 with checksums 2d1f8417e4887e5258cb7e9f4e1ac7f33aa1f7c5909e8505cda5e87072e66f9a and 22ba5d2f727056124389369892332d6e411a0c50d97222c1ead485d3aaa6043a. Validation: generated package tar listing, MSI build, checksum update, public agent --once check, and legacy-branding scans passed; PHP lint depends on local PHP availability.

## 2026-07-06

- Promoted overlay package 0.6.6 and Windows MSI from development commit b1b869c with checksums 51850d31f413840ecd455bc6e0aff214a3bc1f911bada8c54ac4b054c947ac89 and 2cab3b4c1609cf1acd9c0f82d042227b9afa7030af096bf8eb1709e1cb15ddce. Validation: generated package tar listing, MSI build, checksum update, public agent --once check, and legacy-branding scans passed; PHP lint depends on local PHP availability.

- Promoted overlay package 0.6.5 and Windows MSI from development commit 3a85b98 with checksums c0a097ca28293a38f184e53a1c6fa4465fecd2b12347bb2d60a357b74f949854 and b8c9828a8ad1ff816bf0e357f99702cfde97f6cda807fa3019c903631ba79666. Validation: generated package tar listing, MSI build, checksum update, public agent --once check, and legacy-branding scans passed; PHP lint depends on local PHP availability.

## 2026-07-07

- Promoted overlay package 0.6.8 and Windows MSI from development commit 9c9626a with checksums b23c43f08d35e10c08c80275d63c8bc74a6790d0bbf927dd1463314adfe2f2d5 and 830a395e5d88e5ea83dc9b03a0d56ce2f02bf9867c5784b17d5c27cc544d8a77. Validation: generated package tar listing, MSI build, checksum update, public agent --once check, and legacy-branding scans passed; PHP lint depends on local PHP availability.

- Promoted overlay package 0.6.7 and Windows MSI from development commit d8eb934 with checksums e7bcef6025c75d701fa935aadd2c8241fdbf464c2579b735e00691b610dd0ad7 and 9856c35ce6b78312b1696e6c5ae18a0cd8b3d8cbdee6c2ed6e2d9a8cf2613658. Validation: generated package tar listing, MSI build, checksum update, public agent --once check, and legacy-branding scans passed; PHP lint depends on local PHP availability.

## 2026-07-08

- Promoted overlay package 0.6.10 and Windows MSI from development commit fca2b3f with checksums 4bd45ecbc2b8ed6c84746add38483846de9ade85457260ad71804e9ee8c34f51 and eb01960ba5a7e37543538bb460604e3de799744e887a5e020f38c0dbf0ed8f70. Validation: generated package tar listing, MSI build, checksum update, public agent --once check, and legacy-branding scans passed; PHP lint depends on local PHP availability.

- Corrected the public README and current project docs after the 0.6.9 promotion so direct MSI links, specific overlay version examples, `msiexec` install commands, and silent uninstall commands point at `librenms-windows-agent-0.6.9.msi`.
- Hardened `scripts/promote-from-dev-overlay.ps1` so future promotions update README/current-version docs and fail before commit if current public docs still contain stale promoted-version references.
- Updated `AGENTS.md`, `docs/release-runbook.md`, and `docs/codex-project-guide.md` to make README current-link/script/artifact updates an explicit release requirement.
- Validation: README/current-version scan, promotion-script PowerShell parse, raw URL checks for the 0.6.9 MSI and overlay, and `git diff --check` passed.
- Promoted overlay package 0.6.9 and Windows MSI from development commit b212262 with checksums 702f6ead433c2d7e80864f5d264ec0c4e0af8f81913388a6639201ace5189c29 and 3b56e59c09668e39e61d600eff629e0accd2b75c9b7810d8354f26d244952492. Validation: generated package tar listing, MSI build, checksum update, public agent --once check, and legacy-branding scans passed; PHP lint depends on local PHP availability.

## 2026-07-09

- Promoted overlay package 0.6.11 and Windows MSI from development commit 751f167 with checksums d6d5045ec8c4b717261a11f63abd821a4fd9b54741e2f3bbd6265520c297d50f and 9c70201e5ba89cc84c7c827f8ae44de67c18d783c6d447334df6855cf53192f8. Validation: generated package tar listing, MSI build, checksum update, public agent --once check, and legacy-branding scans passed; PHP lint depends on local PHP availability.

## 2026-07-16

- Began uncommitted Horizon process telemetry and read-only API work. Added a
  shared bounded process sampler, local Horizon runtime sections, an opt-in
  HTTPS REST client limited to login plus Connection Server/session GETs,
  machine-protected credential provisioning, additive LibreNMS RRDs and graphs,
  and sanitized UI/fixtures. No release artifact, deployment, commit, or push
  was performed. Service/test builds, 54 core tests, configuration and local
  section checks, fixture JSON parsing, diff checks, public-safety scan, and
  temporary overlay/MSI package builds passed. PHP was unavailable, so PHP
  lint, parser/app-page fixtures, and rendered UI review remain.
