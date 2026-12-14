# Changelog

## Windows agent 0.6.20 - 2026-12-13

- Connect to SCM before loading configuration and constructing collectors;
  request startup time in OnStart and log startup UTC phases.
- Report clean startup exceptions as 1064 while retaining Application evidence
  and the existing non-crash recovery policy.
- Add guarded disposable Windows acceptance, exact-MSI native/external
  backpressure, default-cadence soak and real-agent native LibreNMS storage tests.
- Activate saved configuration during bootstrap reapply, including known old
  process identity checks and bounded verification across process replacement.
- Add retained-config uninstall/reinstall file-restoration checks, independent
  bounded WMI-fault recovery, revision-bound receipts and repeated cold-boot
  acceptance criteria, including exact-package CLI and clean startup faults.
- Verify shutdown through a required native kernel event chain; order events by
  timestamps, retain missing EventLog shutdown markers for diagnosis, and hash
  all boot-check helpers. Bound identity queries to the exact seed CD.
- Recover a current-boot pre-dispatch 1053 timeout through a small native
  SYSTEM task action, with bounded installer deferral and a three-start cap.
  Respect deliberate stops, Manual/Disabled and clean configuration failures.
- Require a trusted SYSTEM task identity, owner and protected permissions before
  snapshot or rollback. Reject conflicting tasks without modifying or elevating
  them; retain a protected persistent MSI transaction journal.
- Qualify the final MSI on Server 2019/2022, including real task recovery,
  failed repair/upgrade rollback, uninstall/fresh installation and public reapply.
  Preserve the original unrecovered failure and all unqualified fixture runs;
  the system-wide stall mechanism remains unproven. Overlay 0.6.38 is preserved.

## Overlay 0.6.38 - 2026-12-12

- Run the integration capability probe as the LibreNMS service account when
  a managed updater stages the package in a root-only directory.

## Overlay 0.6.37 - 2026-12-12

- Show all desktop pools returned by the Horizon pod API, including manual
  and full-clone pools, published RDS desktops, and new pool types.
- Retry failed desktop pool inventory reads against the next Connection
  Server and retain the last successful snapshot when all candidates fail.
## Overlay 0.6.36 - 2026-11-30

- Support native LibreNMS 26.11.0 Windows Agent polling and first application
  registration through an additive module and a small compatibility adapter.
  Keep the 26.5.1 legacy handler and remove duplicate cache-based parsing.
- Preserve application/RRD identity, respect soft deletion, and keep native
  SNMP discovery from retiring agent-owned applications. Installation migrates
  active legacy ownership metadata without restoring deleted rows.
- Publish explicit current/stale/unknown/malformed telemetry validity without
  deleting retained SQL or independent central Horizon data. Existing RRD
  schemas and Windows agent 0.6.17 are unchanged. No alert rules are enabled.
- Add reusable native integration checks, backward PHP fixture checks, package
  reapply/core-refresh tests, and a bounded compatibility/early-warning CI design.
- Create the standard reapply-command directory during installation. Rollback
  disables the additive module before removing its files.
## Windows agent 0.6.19 - 2026-12-03

- Verify controlled existing upgrades from 0.6.11/0.6.16/0.6.17, with exact
  previous-package rollback proof, preserved collector/access choices and metric
  identities, advancing normal polls and observed service stability. Full fleet
  acceptance remains incomplete; immutable MSI/overlay bytes are unchanged.

- Verify the final published MSI in a controlled four-canary upgrade from 0.6.18,
  including native PowerShell 4.0/5.1, exact binary hashes, preserved restrictions,
  normal LibreNMS storage and advancing measurements. Retain SQL/Horizon data
  and application/metric identities. This does not authorize fleet deployment.

- `install-agent.ps1 -AllowedClients` limits who can read the agent to listed
  pollers (IP addresses or CIDR ranges) and scopes the firewall rule to the same
  list. Upgrades keep the saved list; earlier installers cleared it on every
  run. Connections from the host itself are always accepted. Without a list the
  agent still answers any client, as before.
- The MSI no longer creates an unscoped firewall rule and now tells Windows to
  restart the service after an unexpected exit. A direct MSI install opens no
  port; the one-command installer owns the rule. The installer also removes the
  unscoped rule that agents up to 0.6.13 created, which later upgrades had left
  in place.
- The agent restarts itself if collection stalls: when no snapshot completes
  within `listener.watchdogSeconds` (default 900, never under three refresh
  intervals, `0` disables) or a timed-out collector stays unfinished that long,
  it logs the collector involved and exits for Windows to restart it. A
  collector is no longer started again while its previous timed-out run is
  still going.
- The agent log is capped at about 10 MB with one rolled copy, and a failed
  log write can no longer stop collection.
- Concurrent connections are limited and slow readers are disconnected.
  Helper processes are stopped on cancellation and cannot outlive the service.
- The installer reports success only after the agent returns a complete
  snapshot, waiting up to two minutes for the first collection.
- Protocol sections, application identity and RRD schemas are unchanged.
- Publish as 0.6.19 to distinguish final bytes from the earlier 0.6.18 canary.
  Verify old firewall-rule removal instead of trusting netsh exit 1; fail the
  bootstrap when hardening is incomplete while retaining the installed MSI.
  Acquire the socket stream before arming its deadline, and add native Windows
  child-job/socket tests plus installer boundary checks. Overlay 0.6.36 is unchanged.

## Overlay 0.6.35 - 2026-11-13

- Pod discovery accepts any Connection Server named `<site>-<name>` in the pod's
  DNS suffix. Gateway-named servers that are real pod members (for example
  `<site>-horizon-gw`) previously rejected the whole pod as ambiguous; a member
  of another site still does.
- Discovery skips a site whose Horizon login was rejected for 24 hours (state
  `backoff`), keeping the original failure time while skipping, so a short
  discovery timer does not repeatedly fail the shared read-only account.
  Only a check that proves the login worked clears the wait. `--retry-now`
  overrides; a malformed back-off file stops discovery before any login; one
  discovery runs at a time, from reading the configuration through apply.
  Preview follows the same back-off.
- Windows agent `0.6.17` is unchanged.

## Overlay 0.6.34 - 2026-11-10

- Add optional Horizon pool reporters. A pod lists its servers in priority
  order (`pod reporters --site X --hosts a,b,c`), or one `{site}` template
  covers every pod (`pod reporters --template '{site}-vcs1,{site}-vcs2'`); a
  site list overrides the template. Only the first listed server that is up
  keeps the per-pool `horizon_pool_*` alert metrics, so one bad pool alerts
  once instead of once per pod member. It fails over down the list and moves
  back to the first server when it recovers. Each server decides at its own
  poll against the live device table; servers dropped from the list are queued
  and retried until told. Member pod pages are unchanged and the device page
  shows which server reports. Nothing changes until reporters are configured.
  Windows agent `0.6.17` is unchanged.

## Overlay 0.6.33 - 2026-10-28

- Preserve core graph-row HTML and native lazy loading. Remove the SQL-only
  image rewrite that inserted quotes into escaped tooltip attributes, breaking
  the graph markup and tab parentage in overlay 0.6.32.
- Replace the flat graph stub with a generic native-renderer golden fragment
  and require SQL graph HTML to remain byte-identical. No agent, metric or
  RRD changes; previous published artifacts remain unchanged.

## Overlay 0.6.32 - 2026-10-28

Overlay-only release using existing agent data; Windows agent `0.6.17` is
preserved byte-for-byte. No alert rules are enabled.

- Add instance/issue selectors, stable evidence links and native Performance,
  Services and Collection disclosures, preserving global attention and coverage.
  Share SQL qualification with additive metrics, retain payload expiry across
  cached repeats and distinguish missing/reset evidence from measured zero.
- Save application data through a locked re-read and merge; re-project complete
  central Horizon metrics so concurrent updates and central-only health/vendor
  fields survive a poll. Preserve legacy agent-only metrics and RRD layouts.
- Document proposed SQL alert validity, policy/state ownership, prioritized
  database/log/job/backup collection and filter/expandable-detail navigation.
  Identify source freshness, reset semantics and unknown/recovery limits;
  optional query collection remains future agent work.
- Promote detected SQL engines to a first-level tab using existing agent data,
  with five decision tiles, named attention, explicit collection coverage and
  expandable instance evidence. Keep SQL status consistent with Overview and
  avoid duplicate SQL warnings in generic Roles.
- Add separate-unit performance views over existing SQL RRD datasets, preserve
  gaps for negative unavailable samples and bins containing them, and lazy-load SQL graph images.
  Preserve agent code, protocol, RRD schemas and previous released artifacts.

- Propose an automatically detected SQL Server role tab, prioritize existing
  decision-grade signals and document optional bounded database/log/backup/job
  collection. Correct earlier permission, integrity-time and counter-interval
  guidance; additional collection remains outside this release.

## Windows agent 0.6.17 - 2026-10-27

Agent-only release. Overlay `0.6.31` (below) is unchanged and already carries the
matching overlay support; the bullets here marked as overlay changes shipped there.
Canary-tested on a multi-instance SQL Server 2017 host running Windows Server 2012 R2
before publication.

- `install-agent.ps1` runs on PowerShell 4.0 again. Its .NET Framework prerequisite
  check called `Get-ItemPropertyValue`, a PowerShell 5.0 cmdlet, so since `0.6.15`
  the one-command Windows installer failed immediately on stock Windows Server 2012 R2,
  which is in scope and ships PowerShell 4.0. The check now uses `Get-ItemProperty`.
  The script stopped after downloading and verifying artifacts and before changing
  anything, so affected hosts were left on their previous version.
- Per-instance TCP endpoints are now read from the registry
  (`HKLM\SOFTWARE\Microsoft\Microsoft SQL Server\<key>\MSSQLServer\SuperSocketNetLib\Tcp\IPAll`)
  instead of filtering host listeners to ports 1433 and 1434. The old filter stamped the
  same guessed port list onto every instance, which was wrong for any named instance on a
  dynamic port. Rows now carry `listener_ports`, `port_source`
  (`static` / `dynamic` / `dynamic_unassigned` / `disabled` / `unknown`), `tcp_enabled`,
  and `listener_active`, the last verified against the live listener table.
- Engine services are mapped to their `sqlservr.exe` process id (`pid` per instance).
  `unmapped_engine_processes` in the summary counts engine processes that no detected
  service owns, which previously left a silent discrepancy between the process list and
  the instance list. Per-user SQL Server Express LocalDB instances are excluded from it
  and reported as `localdb_processes` instead, so a developer's LocalDB no longer reads
  as a discovery gap. The process path and command line are used only to classify and
  are never emitted.
- Non-engine SQL components are surfaced in a new
  `windows_agent_sql_server_components` section: Analysis Services, Reporting Services,
  Integration Services, Full-Text, Launchpad, PolyBase, the VSS writer, and telemetry,
  each with its component, instance, and state. Previously only the database engine
  became a row, so a stopped SSAS was invisible.
- SQL Agent, component, and SQL Browser state are now expectedness-aware, using the
  same `expected` / `severity` / `reason` / `impact` vocabulary as the Horizon
  collector. A SQL Agent set to `Auto` but stopped while its engine runs is an issue
  (`agents_expected_not_running`); one left on `Manual` or `Disabled` is reported
  separately as `agents_not_expected_running` and does not alert. The SQL Browser is
  only treated as required when a named instance depends on dynamic port resolution.
- Instance rows gained `edition`, `patch_level`, `product_version`, and `login_mode`
  from the registry `Setup` and `MSSQLServer` keys. The existing `version` field
  (the `sqlservr.exe` file version) is unchanged.
- The summary's `health_issues` now rolls up engine, SQL Agent, component, and Browser
  verdicts rather than echoing `instances_not_running`. `instances_total`,
  `instances_running`, `instances_not_running`, and `detected` keep their existing
  meaning, so the documented `sql_instances_not_running` alert is unaffected.
  `listener_ports_total` now counts distinct resolved instance ports.
- Overlay: new `windows-agent-sql-server-health` RRD family (health issues, engines
  down, agent totals, component totals, instances without a listener, listener ports,
  unmapped engines) with a matching graph. The existing `windows-agent-sql-server` RRD
  schema is untouched. The app page SQL table now shows edition, patch level, port
  source, listener state, and pid, adds a component table, and raises attention rows
  for stopped agents, stopped components, missing listeners, and unmapped engine
  processes. New visibility is non-alerting by default.
- `docs/sql-collector-expansion.md` records the investigation behind these fixes and
  surveys the remaining credential-free and DMV-based depth, which is not implemented.
- New config: `collectors.sqlServer.includeComponents` and
  `collectors.sqlServer.includeProcessMapping`, both default `true`.
- No protocol rename, no application identity change, no RRD schema change.

SQL Server server-level performance counters (Tier 1 of
`docs/sql-collector-expansion.md`). Agent publication is tracked separately;
the matching overlay support is shipped in 0.6.31 above.

- New `windows_agent_sql_server_performance` section, one row per detected engine
  instance, carrying server-level counters read through PDH
  (`System.Diagnostics.PerformanceCounterCategory` / `PerformanceCounter`) by the
  account the agent already runs as. No SQL login and no new credential surface.
  PDH rather than WMI because the `Win32_PerfRawData_*` classes mangle a named
  instance into the class name, while the literal object name
  (`SQLServer:` / `MSSQL$<INSTANCE>:`, `SQLAgent:` / `SQLAgent$<INSTANCE>:`) does not.
- Counters collected: Memory Manager total/target server memory and memory grants
  pending; Buffer Manager page life expectancy, cache hit ratio, free list stalls,
  lazy writes and checkpoint pages; General Statistics user connections, processes
  blocked, logins and logouts; SQL Statistics batch requests, compilations and
  re-compilations; `Locks(_Total)` waits, wait time, average wait time, deadlocks
  and timeouts; Access Methods full scans, page splits and forwarded records;
  Latches average wait time; Transactions longest running time, tempdb free space
  and version store size; `Databases(_Total)` transactions, log growths, log bytes
  flushed and log flush wait time; `Database Replica(_Total)` log send and recovery
  queue when an Availability Group is present; and `SQLAgent:Jobs` failed,
  successful, active and queued job counts plus job success rate.
- SQL Agent job counts run from Agent process start, so they are emitted as deltas
  between polls rather than as levels; a backwards step is treated as an Agent
  restart and the current value becomes the delta. `agent_jobs_delta_available`
  says whether a delta exists yet and `agent_jobs_reset` flags the restart.
- Rate counters are sampled twice, with one short window shared by every instance
  on the host, so the sampling cost does not scale with instance count. The window
  is clamped to 250â€“3000 ms and to a quarter of the collector timeout.
- A counter, counter instance, or performance object that is not present is
  reported as `-1`, never as a measured zero, and never raises pressure. A
  read-only probe on one multi-instance SQL Server 2017 host confirmed every counter
  object exists and 19 of the counters return values by name; the rest are still
  unconfirmed, so every read degrades to a shorter row or an empty section rather
  than failing the collector.
- Derived per instance: `memory_used_percent` (total versus target server memory),
  `compilation_percent` (compilations as a share of batch requests, ignored below
  10 batches/sec so an idle instance does not read as a plan cache problem), and
  `memory_pressure` / `buffer_pressure` / `blocking_pressure` / `compile_pressure` /
  `deadlock_pressure` flags rolled into `pressure_issues`. `memory_used_percent` is
  context only and never raises `memory_pressure`: an idle instance sits far below
  its target without being under pressure.
- SQL Agent job counters are read only while the instance's SQL Agent service is
  `Running`, and are reported as `-1` otherwise. The `SQLAgent` counter categories
  stay registered after the Agent stops, so reading them regardless would report a
  stopped Agent as an idle one with zero failed jobs.
- Overlay: new `windows-agent-sql-server-performance` RRD family and graph. Both
  `windows-agent-sql-server` and `windows-agent-sql-server-health` are untouched,
  per the add-a-family rule. Device-level `sql_perf_*` fields carry the host
  aggregates, and per-instance metrics are flattened as `sql_perf_<measure>:<key>`
  â€” the same contract the Horizon pools use â€” so an alert rule can target a single
  instance. The app page SQL section gains a counter table and attention rows for
  blocked sessions, pending memory grants, low page life expectancy, and SQL Agent
  job failures. New visibility is non-alerting by default; suggested rules are
  documented in `docs/suggested-alerts.md` and none is enabled.
- New config, all under `collectors.sqlServer`: `includeCounters` (default `true`),
  `counterSampleMs` (default `1000`), `pageLifeExpectancyWarning` (default `300`),
  `memoryGrantsPendingWarning` (default `1`), `processesBlockedWarning`
  (default `1`), and `compilationPercentWarning` (default `10`).
- Per-database counters, ERRORLOG evidence, and DMV queries remain unimplemented.

## Overlay 0.6.31 - 2026-10-27

Overlay-only release of the SQL support developed with the next Windows agent.
The published agent 0.6.16 MSI and configuration are preserved byte-for-byte.

- Parse SQL component health and server-level performance sections, expose
  per-instance `sql_perf_<measure>:<key>` application metrics, and add the
  `windows-agent-sql-server-health` and `windows-agent-sql-server-performance`
  graph families without changing the original SQL RRD schema.
- Show edition, patch level, listener state, process ID, components and readable
  counters in the SQL inventory, with actionable attention rows and no automatic
  alert creation. LocalDB remains separate from unmapped service engines.
- Preserve unavailable SQL Agent job counts as `-1` in per-instance metrics and
  aggregates, including first samples with no usable delta. The new job-failure
  dataset accepts `-1`; measured zero retains its meaning. Correct the page and
  alert guidance to describe collection deltas rather than lifetime counts.
- Keep older agents compatible and document partial counter totals, deployment
  independence, and the limits of collection deltas as job-event history.

## Overlay 0.6.30 - 2026-09-09

Overlay-only release. Adds per-pool Horizon availability metrics so LibreNMS alert rules
can target individual clone pools. Windows agent `0.6.16` and its artifacts are
unchanged.

- Each Horizon clone pool's availability numbers are flattened into `application_metrics`
  as `horizon_pool_<measure>:<key>`, where the key is the pool name sanitized to
  `[A-Za-z0-9_-]`. Alert rules compare a single metric to a constant, so per-pool
  alerting was impossible while the per-pool numbers lived only in the application data
  blob; this promotes them.
- Seven measures per pool: `horizon_pool_ready` (available ready spares),
  `horizon_pool_ready_percent` (of whole-pool machines), `horizon_pool_machines_total`,
  `horizon_pool_state` (`ok=0 info=1 warning=2 critical=3`; `disabled=-1`,
  `incomplete=-2` sit below `ok`), `horizon_pool_maintenance`,
  `horizon_pool_spare_total`, and `horizon_pool_unready`. Qualifiers keep the trailing
  colon so `horizon_pool_ready:` does not also match `horizon_pool_ready_percent:`.
- A `horizon_pool_availability_metrics` capability advertises support in
  `capabilities.json`.
- Additive to application metrics only. No RRD schema, protocol, or application identity
  change; new visibility stays non-alerting by default.

## Overlay 0.6.29 - 2026-09-09

Overlay-only release. The central Horizon pod view is now visible on every pod member,
not only the collector's display device, from field feedback on 0.6.28 (an operator has
no way to know which node is the reporting one). Windows agent `0.6.16` and its
artifacts are unchanged.

- The central collector fans the same pod-wide snapshot (status, pools, members,
  gateways, conditions) out to every Connection Server in the pod that runs the agent,
  in addition to the display device. Opening any member now shows the identical pod
  view with that member's own local host evidence alongside it. Members are best-effort:
  one that is not monitored or has no windows-agent application is skipped without
  failing the collection.
- Both data and metrics are written to each member, so member graphs populate too. Each
  member's own poll preserves the fanned-out data because the collector stamps the
  central snapshot source, which the parser already keys on â€” no flicker between polls.
- Fan-out is on by default; a pod can opt out with `publish_to_members: false` in the
  pod configuration.
- The Horizon tab freshness line now names the Connection Server that answered the API
  ("Collected â€¦ â€¢ via â€¦"), so the reporting node is visible on every member.
- No RRD schema, protocol, or application identity change.

## Overlay 0.6.28 - 2026-09-04

Overlay-only release. Horizon condition rows now state the real reason, from field
feedback on 0.6.27 (a Connection Server flagged for attention with no visible why).
Windows agent `0.6.16` and its artifacts are unchanged.

- Connection Server (member), standalone gateway, and directory conditions no longer
  ship a hardcoded evidence sentence. Each condition's evidence is now built from the
  affected object's own fields, so the "Conditions requiring attention" row states the
  actual trigger. An invalid Connection Server certificate reads
  `active certificate invalid Â· Horizon status=OK Â· role=â€¦ Â· vâ€¦` instead of the generic
  "Connection Server health or redundancy is degraded"; a degraded gateway carries its
  reported `status=`, type, version, and active-connection count.
- The Connection Server drawer renders an invalid certificate in red and gives a
  certificate-specific next action (renew or rebind the certificate).
- Curated reason labels for the member and gateway condition codes (for example
  `active_certificate_invalid` â†’ "Active certificate is invalid") replace the previous
  auto-title-cased fallback. No RRD schema, protocol, or application identity change.

## Overlay 0.6.27 - 2026-08-28

Overlay-only release. Pool severity refinement and a conditions display fix, from
field feedback on 0.6.26. Windows agent `0.6.16` and its artifacts are unchanged.

- Pool conditions in the Horizon workspace now show the pool's display name instead
  of its internal id (an opaque hash). The collector carries the pool name; the page
  still uses the id for click-through linkage.
- Pool severity is capacity-first and tied to spare capacity rather than only to
  zero-available: fewer than the minimum ready spares (configurable, default two)
  with faulted or stuck machines present is critical; fewer than the minimum with
  nothing broken (a fully utilised or recycling pool) is a warning; more than one
  machine unavailable is a warning even when spare capacity remains; one machine
  unavailable is informational. A stuck disconnected machine counts as faulted, so a
  pool low on spares with stuck machines is critical.
- Updated the pool legend, reason labels, next-action text, and the README clone-pool
  policy section to match. No RRD schema, protocol, or application identity change.

## Overlay 0.6.26 - 2026-08-24

Overlay-only release. Application page UX pass (roadmap Phase 1) plus the Horizon
machine severity model and disconnected-session stuck detection. Windows agent
`0.6.16` and its artifacts are unchanged.

- Gave every application-page tab a uniform summary header: state, a plain-language
  verdict, up to six decision-grade stat tiles, and an attention list, above the
  existing detail panels. Applied to Backup, Roles & Workloads, Security &
  Certificates, Services & Events, and Agent Performance via one shared renderer.
- Replaced the binary machine flag with a three-colour severity model in the
  Horizon inventory: red/critical for genuinely down machines (agent unreachable,
  agent errors, ERROR, provisioning error, already-used), yellow/warning for
  intentionally out-of-service machines (maintenance, disabled), and unflagged for
  healthy ones. Row colour follows the collector's per-machine severity, decoupled
  from the problem-machine flag.
- Added disconnected-session stuck detection. A disconnected session is normal and
  reconnectable until it outlives its reclaim window; past that it is stuck,
  reported red and counted unavailable, with the message that the user has not
  reconnected in the elapsed time and the machine is unavailable to other users.
  The threshold is the pool's own logoff-after-disconnect timer, read from the bulk
  pool payload, capped by an adjustable global fallback (default 240 minutes) so a
  pool set to Never still surfaces. No per-pool configuration is required. Elapsed
  time is measured from the session disconnected_time, falling back to observed
  state age when that field is absent.
- Simplified the machine inventory filter to All, In session, Available, and
  Unavailable, and aligned the pool-capacity column label from Ready to Available.
- Advertised horizon_uniform_tab_summaries and horizon_disconnected_stuck_detection
  in the capability manifest. No RRD schema, protocol, or application identity
  change; the new per-machine fields are section data only.

## Overlay 0.6.25 - 2026-08-20

Overlay-only release. Makes the Horizon machine inventory list agree with the
pool counters. Windows agent `0.6.16` and its artifacts are unchanged.

- The machine inventory list now groups each row by the collector's own placement
  decision instead of re-deriving availability in the page. A disconnected machine
  was correctly counted as unavailable in the pool totals from `0.6.24`, but the
  list still filed any machine that had a session row under the in-session filter.
  That is why the reported pool showed two unavailable machines that were absent
  from the Unavailable filter and appeared only under All.
- Each machine row now carries its placement class and session kind. The inventory
  list categories, the Session column (now Connected / Disconnected rather than
  Present / None), the drawer capacity role, and the pool-condition next-action
  text all read from the collector's decision.
- Updated the pool legend and the pool next-action text to describe the
  faulted-versus-exhausted policy. Both still described the superseded count-based
  rules, which contradicted the pool states shown beside them.
- Added an app-page assertion that a disconnected machine with a session row
  renders under the unavailable category, which is the exact case that was wrong.
- No RRD schema, protocol, or application identity change.

## Overlay 0.6.24 - 2026-08-20

Overlay-only release. Makes a machine holding a disconnected session read as
unavailable. Windows agent `0.6.16` and its artifacts are unchanged.

- Session presence alone no longer means "in use". The collector records whether
  each session is connected or disconnected, and only an active session counts a
  machine as in session. Previously every session row marked its machine as in
  use regardless of session state, so machines with disconnected sessions were
  folded into the in-session count and a pool could report zero unavailable while
  holding disconnected machines.
- A machine holding a disconnected session is reported as occupied, so it appears
  as unavailable in the pool spare breakdown without being scored as a fault.
- A disconnected session overrides an inventory state that still claims the
  machine is available, because the session is the authority on availability.
- Added a test pinning the reported pool shape: a pool of connected, disconnected
  and available machines must report the disconnected ones as unavailable, keep
  them out of both the in-session count and the problem-machine count, and stay
  healthy while ready capacity remains.
- No RRD schema, protocol, or application identity change.

## Overlay 0.6.23 - 2026-08-13

Overlay-only release. Corrects the disconnected-session classification and a
spare-accounting gap in `0.6.22`. Windows agent `0.6.16`, its versioned
configuration, and the Windows installer are unchanged and their published bytes
are untouched.

- A disconnected session is now classified as occupied: unavailable, but neither
  available nor faulted. `0.6.22` reported it as healthy, which reads as
  available to an operator. Releases before `0.6.22` reported it as a warning and
  counted it as a problem machine. Neither was correct, and this state had never
  been classified correctly.
- Closed a spare-accounting gap introduced in `0.6.22`. A machine in an occupying
  state with no corresponding session row was excluded from both the in-use and
  the spare totals, so it disappeared from the capacity breakdown entirely.
  Occupied machines are now counted in the spare total and reported as unready,
  so they stay visible as unavailable without being scored as faults.
- Pool totals now reconcile in both directions, and the tests assert it: the
  spare breakdown sums to the spare total, and in-use plus spares equals the
  machine total. A state can no longer be dropped from the accounting silently.
- A pool with no ready capacity because every machine is occupied reports
  capacity exhaustion rather than an undetermined readiness state.
- Replaced the README description of clone-pool policy, which still documented
  the superseded count-based rules including treating a fully in-session pool as
  critical.
- No RRD schema, protocol, or application identity change. The occupied counter
  is published as a section field only.

## Overlay 0.6.22 - 2026-08-12

Overlay-only release. Phase 0 of the application page roadmap: Horizon machine
state and pool capacity correctness. Windows agent `0.6.16`, its versioned
configuration, and the Windows installer are unchanged and their published bytes
are untouched.

- Replaced three disagreeing machine-state code paths with a single state
  taxonomy that decides four properties independently: whether a machine is
  placement capacity, how severe its own state is, whether it counts as a problem
  machine, and whether the state was recognized at all. The per-machine severity
  and the aggregate counts now derive from the same table, so a displayed row can
  no longer disagree with the totals.
- Full utilisation is no longer reported as a fault. A pool whose machines are all
  serving users reports capacity exhaustion with its own reason code, distinct
  from faulted capacity. Previously any fully utilised pool scored critical, which
  made the capacity health scope saturate and stop carrying information.
- Spares that are intentionally withheld, or still becoming ready, no longer score
  as failures. Only genuinely faulted spares can drive a pool critical, and they
  do so only when no ready capacity remains.
- An unrecognized machine state is reported as incomplete and excluded from
  capacity scoring instead of falling through to a warning. Not knowing a state is
  no longer treated as evidence of a problem.
- Aligned the problem-machine definition with the vendor's documented problem-VM
  states, including the agent error family, so the collector's vendor comparison
  metric can converge.
- A fault on a machine that is serving a session is still reported as a fault; it
  is only excluded from free capacity.
- The published machine state distribution now carries the capacity treatment,
  severity, and issue flag for each reported state, and the Horizon machine state
  inventory surfaces them. A state the overlay does not recognize is now visible on
  the page rather than requiring access to the collector's state directory. State
  strings and counts only; no machine identifiers.
- Removed two uncalled functions whose logic contradicted the classifier actually
  in use.
- Advertised `horizon_machine_state_taxonomy` in the capability manifest. No RRD
  schema, protocol, or application identity change; the new spare breakdown is
  published as section fields only.

## Application page UX roadmap - 2026-08-12

- Added `docs/app-page-ux-plan.md`, the execution roadmap for a full application
  page evaluation, correctness, and polish package: a Horizon machine-state and
  capacity correctness fix, a uniform tab contract with a shared summary renderer,
  per-role research to decide which metrics lead, an audit of collected-but-
  unsurfaced data, pool drawer refinement, and the validation strategy and release
  sequencing for each phase. Planning only; no agent, overlay, installer,
  protocol, or release behavior changed.

## Overlay 0.6.21 - 2026-08-10

Overlay-only release. Windows agent `0.6.16`, its versioned configuration, and
the Windows installer are unchanged, and their published bytes are untouched.

- Promoted the first-order role detections to their own application-page tabs,
  each shown only while that role is detected: `Active Directory`
  (`dc_detected`), `FactoryTalk` (`detected`), and `Horizon` (renamed from
  `Horizon Operations`). Role tabs render before `Overview` in a fixed order, and
  the first tab present is the landing tab.
- Moved Active Directory Summary, AD/DC Local Health, AD Replication Targets, and
  FSMO Roles off `Roles & Workloads` and onto the Active Directory tab, and moved
  the FactoryTalk operational view onto the FactoryTalk tab. DFSR Replication
  Health renders on the Active Directory tab on a detected domain controller and
  otherwise stays on `Roles & Workloads`, since DFSR also runs on file servers.
- Added an Active Directory dashboard matching the existing role-dashboard
  pattern: state and next action from the reported health contract, stat tiles for
  health issues, core services down, SYSVOL/NETLOGON publication, replication
  failures, FSMO state and time sync, plus an attention list built from stopped
  core services, missing shares, unhealthy replication partners, and unhealthy
  FSMO roles. No agent or protocol change was required.
- Fixed nine Horizon graphs that no longer rendered anywhere after Horizon was
  promoted to its own tab. The graph list was still being built but never
  consumed, so state, listener, runtime, health-contract, API, pod, and clone-pool
  trends were unreachable. Every role tab now exposes its graphs through a
  consistent `Trends` disclosure that preserves the `Additional graphs` grouping.
- Replaced the tab navigation and tab panes with one registry and a single
  active-tab computation. The previous code derived the active tab twice, so
  adding conditional tabs could have produced zero or several active panes.
- Corrected two references left behind by the earlier Horizon promotion: the
  `Roles & Workloads` issue indicator no longer reports Horizon, FactoryTalk, or
  AD/DC problems that render on other tabs, and the Horizon API notice no longer
  points at `Roles & Workloads` for local host evidence.
- Undetected roles now appear only in the `Detected Roles` inventory table rather
  than as empty `Not detected` sections, and a detected role whose detail is
  absent renders an explicit notice instead of a blank tab.

## Release workflow rules - 2026-08-10

- Added a `Release And Publication` section to `AGENTS.md` codifying the public
  GitHub repository as the install source for both the agent and the overlay:
  one version per batch of work, publication as part of finishing release work,
  a newly published version becoming the installer default in the same commit,
  and an explicit note that mixed deployed versions are called out at handoff.
- Strengthened the artifact rule so published overlay, MSI, and versioned config
  artifacts are immutable. A fix needed after publication now ships as the next
  version instead of new bytes behind an already-published version number.
- Replaced pinned example version numbers in the `AGENTS.md` validation block
  with a placeholder so the rules file does not go stale on every release, and
  recorded `CURRENT-STATE.md` as the version source of truth. No agent, overlay,
  installer, protocol, or release behavior changed.

## Documentation maintenance - 2026-07-28

- Filled in `docs/project-summary.md`, which was still an empty template, with
  stable purpose, status, architecture, entry points, interfaces, commands, and
  constraints orientation. Version-specific facts continue to live in
  `CURRENT-STATE.md` and objective state in `docs/codex-handoff.md`, so the
  summary does not duplicate release numbers.
- Added a `CLAUDE.md` entry point that imports `AGENTS.md` so the existing
  project rules apply without duplicating them. No agent, overlay, installer,
  protocol, or release behavior changed.

## Overlay 0.6.20 / Windows agent 0.6.16 - 2026-07-26

- Added an explicit Horizon health contract with independent platform,
  dependency, capacity, collector, and overall states; stable reason codes;
  impact; disabled-member exclusion; and Connection Server redundancy rules.
- Classified CRL Prefetch as an optional informational observation, scored
  gateway services only when configured, and added state-specific handling for
  Connection Servers, replication, domains, service accounts, gateways,
  machines, certificates, collector freshness, and pool capacity.
- Added bounded condition identity/history with first/last seen, consecutive
  samples, recovery timestamps, and 30-minute transitional-machine handling.
- Added fail-soft optional vendor health/system metrics and a new additive
  health RRD without changing existing schemas.
- Updated the Horizon workspace to consume collector severity, show all health
  scopes independently, group informational observations outside actionable
  conditions, preserve expandable pool/server detail, and explain embedded
  versus absent standalone gateways.
- Validated a sanitized three-member healthy pod: CRL Prefetch down on
  all three members leaves Overall, Platform, Dependencies, Capacity, and
  Collector OK with no conditions requiring attention.

## Windows agent 0.6.16 / Overlay 0.6.19 - 2026-07-26

- Added stable Horizon Windows-service expectedness for core, conditional
  gateway, and optional components. A stopped Manual core service is now
  critical, while disabled CRL Prefetcher, Log Collector, and Script Host
  services remain informational.
- Limited Horizon certificate health to the active `vdm` certificate or an
  explicitly configured thumbprint. Other hostname certificates remain
  inventory and cannot create false health failures.
- Added compatible `expected`, `severity`, `reason`, `impact`, `component`,
  and certificate-active fields without changing existing section names.
- Released the matching Windows agent/MSI and versioned default configuration
  as 0.6.16. Overlay 0.6.19 remains the published overlay for this agent-only
  release checkpoint.

## Overlay 0.6.19 / Windows agent 0.6.15 - 2026-07-26

- Made the Horizon Operations workspace native to both LibreNMS light and dark
  themes, with responsive metric labels and consistent surfaces, borders,
  controls, tables, and detail drawers.
- Added a bounded, sanitized all-machine inventory so each expanded pool can
  filter real rows by all, issue, in-session, ready, or unavailable state.
  Every machine row now opens focused in-place detail.
- Replaced generic Connection Server navigation from conditions and platform
  health with in-place server detail, including unhealthy service evidence.
- Preserved the approved pool policy, 30-day default trend, non-alerting
  behavior, and existing RRD schemas.
- Released Windows agent/MSI 0.6.15 with a rollback-safe bootstrap that no
  longer uninstalls registered packages before replacement, prepares and
  validates the final configuration before service startup, checks the .NET
  Framework prerequisite and listener port before changing the host, and
  retains actionable verbose MSI failure evidence.
- Added a matching versioned/checksummed configuration artifact, conditional
  MSI service startup, a .NET Framework 4.6.2 launch condition, non-fatal
  firewall registration, portable administrative-extraction validation, and a
  clean-host elevated acceptance suite covering 0.6.14 upgrade, fresh install,
  repair, occupied-port refusal, protocol response, uninstall, and cleanup.
- Preserved versioned Windows configuration artifacts byte-for-byte in Git so
  their published raw downloads match `SHA256SUMS`.

## 0.6.18 - 2026-07-25

- Added bounded unhealthy Connection Server service evidence, bounded
  selectable issue-machine evidence, pod-name fallback, and collector
  duration/endpoint/request/page/inventory/outcome observability.
- Replaced percentage-based central pool scoring with the approved count
  policy: one unavailable spare is informational while ready capacity remains,
  two or more is warning, and zero ready or zero placement capacity is
  critical.
- Rebuilt the Horizon application page as a problems-first operational
  workspace with expandable pools, issue-only filtering, a read-only machine
  evidence drawer, 24-hour/7-day/30-day trends with 30 days as the default,
  platform health, collector reliability, and complete lower diagnostics.
- Added an additive Horizon collector-health RRD family and a combined
  sessions/headroom graph without changing existing RRD schemas.
- Preserved local-only Horizon diagnostics when central API collection is not
  configured. All visibility remains non-alerting by default.
- Kept the Windows agent/MSI unchanged at 0.6.14.

## 0.6.17 - 2026-07-25

- Removed a redundant Eloquent cast-property mutation after central Horizon
  data had already been merged into the application model. Central data
  preservation is unchanged, while normal Windows-agent polls no longer emit
  `Indirect modification of overloaded property` PHP warnings.
- Kept the Windows agent/MSI unchanged at 0.6.14.

## 0.6.16 - 2026-07-25

- Added a credential-free Redis trigger producer to the shared
  `windows-agent` application polling path, so normal distributed polling and
  explicit device polling enqueue only the registered display device's site
  without contacting Horizon or failing the device poll.
- Added a collector-node trigger worker, per-site distributed lock and
  cooldown, and an independent five-minute systemd fallback. Triggered,
  fallback, and forced manual diagnostics now share one collection path.
- Made the centralized collector the sole writer for central Horizon RRD
  families. Application polls preserve the latest central snapshot without
  duplicate writes; failed refreshes retain last-good data and write unknown
  samples.
- Added generic preview-first, add-only pod discovery for
  `<site>-vcs<number>.<dns-suffix>` devices with application readiness,
  DNS/TLS/authentication, pod-identity, API-member, ambiguity, and existing-pod
  safeguards.
- Added the generic `capabilities.json` overlay/configuration/private-
  integration contract, worker lifecycle/status commands, legacy schedule
  aliases, unit-aware rollback, overlay-only release building, and expanded
  generic fixture coverage. Windows agent/MSI remains at 0.6.14.

## Workflow maintenance - 2026-07-25

- Migrated the managed Codex project workflow from the exact initial V6 cohort
  to local-first V7 without changing agent, overlay, installer, or release
  behavior.

## 0.6.15 - 2026-07-22

- Added an opt-in centralized Horizon API collector for one bounded query per
  pod from LibreNMS, with fixed VCS1/VCS2 bootstrap priority, validated dynamic
  Connection Server failover, gateway exclusion, pod-identity protection, and
  last-good stale-state retention.
- Added an atomic configuration helper for protected `.env` credentials,
  non-secret pod definitions, secure prompting, sanitized status, credential-
  free DNS/TLS tests, an explicitly invoked read-only API test, and optional
  five-minute cron management. No secrets are accepted on command lines.
- Made central Horizon snapshots take precedence over the disabled Windows-side
  API prototype while preserving local telemetry from every agent. Added stale
  UI/source timestamps, unknown RRD samples during failures, and fixture tests
  for security, failover, topology discovery, pagination, pool thresholds,
  stale retention, and upgrade-safe configuration behavior.
- Made rollback remove the marker-verified central Horizon cron entry when the
  collector itself is removed, while retaining credentials, pod definitions,
  and last-good state.
- Promoted the centralized Horizon implementation as overlay-only release
  0.6.15. The Windows agent and MSI remain at 0.6.14 because endpoint code did
  not change.
- Corrected the read-first current-state record to distinguish overlay 0.6.15
  from Windows agent/MSI 0.6.14 and to reflect the available WSL PHP validation
  environment.

## 2026-07-17

- Released 0.6.14 with the read-only Horizon integration as an independent
  `horizon_api` collector, local pod/member and gateway health, Horizon AD LDS
  configuration replication, separately named broker-to-Microsoft-AD access,
  and instant/linked-clone pool health.
- Added configurable 50% warning and 90% critical unready-spare thresholds,
  zero-ready-spare critical handling, incomplete-inventory safeguards,
  aggregate pool state visibility, compact UI disclosures, and a new additive
  Horizon platform RRD family. Alert rules remain opt-in and no live deployment
  is performed by the release build.

## 2026-07-16

- Began an uncommitted Horizon telemetry implementation: generalized the
  FactoryTalk process sampler for shared local runtime metrics, added additive
  Horizon runtime/API protocol sections and RRD families, and scaffolded a
  disabled-by-default read-only REST integration for Connection Server health
  and sanitized session aggregates using a machine-protected credential file.
- Standardized the Horizon application page on the compact FactoryTalk
  operational pattern with collector-confirmed health, focused service,
  listener, and certificate metrics, concise issue actions, collapsed raw
  inventory, and trend disclosure. Added a documented roadmap for local
  Horizon runtime metrics and an opt-in authenticated pod-level integration.
- Corrected the FactoryTalk operational view so only collector-scored health
  issues and stopped core services affect issue state. Removed speculative
  issue promotion for optional services/listeners, supplemental-data
  availability, cumulative counters, and transaction utilization, and replaced
  the oversized warning panel with a compact neutral status row.
- Reworked the FactoryTalk application page into an issue-first operational
  view with recommended next actions, six key metrics, top-five runtime
  processes, nested inventory/raw diagnostics, and secondary graph disclosure.
  All existing FactoryTalk data and graph families remain available and no
  alert behavior or RRD schema changed.
- Replaced the 0.6.13 agent PowerShell custom-action pipeline with native MSI
  configuration installation, service start, and WiX firewall tables. Existing
  configuration is preserved, the complete FactoryTalk defaults are installed
  directly, and listener binding failures now surface during service startup.
- Corrected the repaired 0.6.13 MSI configuration command so quoted directory
  properties cannot consume later PowerShell arguments. The installed script
  now derives its own install path and reads the MSI data path from the registry.
- Repaired the 0.6.13 MSI in place: same-version upgrades are supported, prior
  packages are removed inside the rollback boundary, preserved configurations
  receive the complete FactoryTalk settings, and service startup is now the
  authoritative installation success check.
- Promoted generic overlay and Windows MSI release 0.6.13. Normal MSI installs
  and upgrades now enable the complete bounded FactoryTalk collection set,
  including localhost Counter Monitor snapshots, with an installer-wrapper and
  configuration-file opt-out.
- Migrated the project-maintenance workflow from version 2 to version 6 with
  adaptive execution, proportional durable memory, and audited Git history.
- Added bounded FactoryTalk Windows-native process runtime metrics and new
  LibreNMS runtime graphs without changing the existing FactoryTalk health RRD.
- Added opt-in, localhost-only FactoryTalk Diagnostics Counter Monitor
  snapshots with Rockwell signature validation, concurrency protection,
  independent throttling, secure allowlist parsing, last-good caching, and raw
  XML cleanup. Native snapshots remain disabled and non-alerting by default.
- Added new FactoryTalk Linx connection, backplane, transaction, and Live Data
  protocol sections, RRD families, application details, and sanitized fixtures.
- Promoted generic overlay and Windows MSI release 0.6.12 with updated public
  installers and checksums.

## 2026-07-15

- Renamed the canonical product repository from
  `librenms-windows-agent-installer` to `librenms-windows-agent` and updated
  public installer defaults and documentation links for the unified agent,
  overlay, MSI, and distribution project.

## 2026-07-14

- Transitioned the repository into the canonical universal development source
  for the Windows agent, collectors, MSI, tests, and LibreNMS overlay.
- Added native generic build and release workflows and retired private-source
  identifier-conversion promotion.
- Synchronized the repository's low-intervention Codex workflow, including
  scoped work tracking, autonomous work packages, prototype and portable-resume
  guidance, and isolated sanitized-backup tooling.

## 2026-07-07

- Corrected the public README current-version examples so the direct MSI link and `msiexec` commands reference the promoted 0.6.8 MSI.

## 2026-07-06

- Promoted generic LibreNMS Windows Agent overlay package and Windows MSI 0.6.6 from validated development commit b1b869c so FactoryTalk/public collector updates install through a real MSI version boundary.
- Corrected the public README to reference the promoted 0.6.6 MSI and the current 22-collector diagnostic output.

## 2026-07-05

- Added public README performance and scaling guidance for Windows-agent poller worker-time cost, rollout batches, and Poller Cluster Health checks.

## 2026-07-04

- Reworked the README into a step-by-step primary install/upgrade runbook with optional module overrides, overlay options, MSI options, rollback, collector expectations, and diagnostics moved into an addendum.

- Promoted generic LibreNMS Windows Agent overlay package and Windows MSI 0.6.5 from validated development commit 51180e3.

- Promoted generic LibreNMS Windows Agent overlay package and Windows MSI 0.6.4 from validated development commit c9e48c3.

- Updated current public instructions and installer docs to reference the promoted 0.6.3 MSI and overlay artifacts.

- Promoted generic LibreNMS Windows Agent overlay package and Windows MSI 0.6.3 from validated development commit 6d595f2.

- Updated current public instructions and installer docs to reference the promoted x64 0.6.2 MSI and overlay artifacts.

- Promoted generic LibreNMS Windows Agent overlay package and Windows MSI 0.6.2 from validated development commit db0126b.

- Hardened the Windows agent PowerShell installer to verify the actual installed executable, config, service, and file version before reporting success.
- Updated the promotion workflow so the Windows installer script default version is maintained automatically.

- Updated current public instructions and installer defaults to reference the promoted 0.6.1 MSI and overlay artifacts.

- Promoted generic LibreNMS Windows Agent overlay package and Windows MSI 0.6.1 from validated development commit b97c5c5.

- Promoted generic LibreNMS Windows Agent overlay package and Windows MSI 0.6.0 from validated development commit 7338e23.

- Added prerequisite documentation for enabling LibreNMS `unix-agent` and
  `applications` poller modules globally or per device.

- Promoted generic LibreNMS Windows Agent overlay package and Windows MSI 0.6.0 from validated development commit bc23c4b.

- Promoted generic LibreNMS Windows Agent overlay package and Windows MSI 0.6.0 from validated development commit d279011.

- Promoted generic LibreNMS Windows Agent overlay package and Windows MSI 0.6.0 from validated development commit 9a2a8ea.

- Promoted generic LibreNMS Windows Agent overlay package and Windows MSI 0.6.0 from validated development commit 7e6f398.

- Promoted generic LibreNMS Windows Agent overlay package and Windows MSI 0.6.0 from validated development commit 1e6a425.

- Promoted generic LibreNMS Windows Agent overlay package and Windows MSI 0.6.0 from validated development commit 1b4b877.

- Promoted generic LibreNMS Windows Agent overlay package and Windows MSI 0.6.0 from validated development commit 1eec530.

- Promoted generic LibreNMS Windows Agent overlay package 0.6.0 from validated development overlay commit eedf0df.

- Added the initial public generic LibreNMS Windows Agent overlay installer.
- Added local-first project workflow tracking for installer maintenance.
- Added Codex-oriented project documentation and upstream sync guidance.
- Added the interim promotion workflow for converting validated development
  overlay packages into generic public installer releases.
- Updated the promotion workflow so installer repo commits automatically sync
  to GitHub after validation.

## 2026-07-05

- Promoted generic LibreNMS Windows Agent overlay package and Windows MSI 0.6.5 from validated development commit 17acd26.

## 2026-07-06

- Promoted generic LibreNMS Windows Agent overlay package and Windows MSI 0.6.6 from validated development commit b1b869c.

- Promoted generic LibreNMS Windows Agent overlay package and Windows MSI 0.6.5 from validated development commit 3a85b98.

## 2026-07-07

- Promoted generic LibreNMS Windows Agent overlay package and Windows MSI 0.6.8 from validated development commit 9c9626a.

- Promoted generic LibreNMS Windows Agent overlay package and Windows MSI 0.6.7 from validated development commit d8eb934.

## 2026-07-08

- Promoted generic LibreNMS Windows Agent overlay package and Windows MSI 0.6.10 from validated development commit fca2b3f.

- Corrected the public README/current docs to reference the promoted 0.6.9 MSI and overlay artifacts, and hardened the promotion workflow so README/current-version references are updated and validated before commit.
- Promoted generic LibreNMS Windows Agent overlay package and Windows MSI 0.6.9 from validated development commit b212262.

## 2026-07-09

- Promoted generic LibreNMS Windows Agent overlay package and Windows MSI 0.6.11 from validated development commit 751f167.
