# LibreNMS compatibility

The compatibility boundary is the overlay, not the Windows service or Checkmk
protocol. Keep the Windows agent version independent of overlay releases.

## Tested release matrix (overlay 0.6.36)

| LibreNMS tag | Official-image PHP | Native integration | Runtime boundary |
| --- | --- | --- | --- |
| 26.5.1 | 8.4.21 / Alpine | 26 checks passed | Legacy include; agent-only failure expiry limit below |
| 26.11.0 | 8.4.27 / Alpine | 30 checks passed | Native method results and additive module |

Both passed package installation, two local reapplies, removal/restoration of
all installed overlay files, and a subsequent native poll preserving application,
Horizon and RRD identity. The retained isolated environment independently
reproduced the original failures and validated the repair. PHP 8.3 and Ubuntu
PHP 8.4 fixtures/lint passed; these do not certify native Ubuntu deployment.
Known-good claims apply to these tags and tested bytes, not arbitrary future
LibreNMS versions. That overlay release preserved Windows agent 0.6.17.
The later agent 0.6.19 hardening release reran this native matrix with its
regenerated actual-producer metadata/warming fixture and the unchanged 0.6.36
overlay package: 26 and 30 checks passed again. This tests the wire contract;
it does not substitute for final MSI service-install acceptance.

## Integration paths

On LibreNMS 26.5.1, the native UnixAgent include invokes the adapter. The
applications wrapper does not parse the global array cache again. This prevents
duplicate application, RRD and Horizon-trigger writes in one poll.

LibreNMS 26.11.0 provides current-device method results and no longer invokes
custom UnixAgent includes. The package installs the additive `WindowsAgent`
module through the native module loader. It reads that device's UnixAgent
result, registers a first application and runs the same parser. It replaces no
core module. A WeakMap associates processed devices with the native result
object; object-ID reuse cannot suppress later observations.

The module owns parsing when installed, regardless of its order relative to
`applications`. The applications include consumes native `$agent_data` only
when the additive module file is absent. Disabling the module respects the native
global, per-device, per-OS and CLI module-selection rules; it does not activate a
second parser. This fallback supports existing apps on
SNMP-capable devices; it cannot discover a first app. For targeted command-line
polls on 26.11.0, include `windows-agent` in `-m`, or run a normal full poll.

Installation checks the native interface and installs the newer module only
where it is available. The installer registers the new module using the native
configuration repository. `lnms config:set` rejects custom module names because
they are absent from core definitions; the overlay does not modify those core
definitions. Existing explicit module-disable settings survive reapply. The
capability check is an installation boundary, not a promise about future core
releases. A changed interface must fail validation before production rollout.

Module registration is shared database configuration. During a cluster upgrade,
quiesce polling/discovery workers, install the same package on every participating
node, then resume them together. Restart long-lived PHP workers after updates so
they load the new classes; reapply restores files and is not in-process hot reload.

Agent-created applications use `discovered=0`: native SNMP discovery owns and
removes `discovered=1` applications absent from SNMP extend output. The adapter
respects soft deletion and does not recreate a deleted app with a different ID.
An operator must explicitly restore an old application to retain its RRD history.
Install/reapply explicitly migrates active standard Windows Agent identities
from the older overlay's `discovered=1` to agent ownership, preserving IDs,
metrics and data. Soft-deleted rows remain deleted. Apply the overlay before
resuming discovery during an upgrade; already-retired rows require explicit
restoration. An active app takes precedence over an older deleted identity when
both are present from historical delete/recreate behavior.

## Telemetry validity

The source observation time, including the agent's fractional UTC timestamp,
sets an absolute 15-minute validity bound. A repeated observation cannot renew
that bound; permitted clock skew is at most two minutes. A farther-ahead clock is
explicitly unknown (`clock_skew`), and an observation older than 15 minutes is
stale. Inventory waits for a qualifying timestamp; a clock error is not mislabeled
as a transport outage. Older replayed observations cannot replace a newer accepted
one. Missing, malformed and
stale input preserves last-observed inventory and central Horizon data. It
updates validity fields without passing a partial metric list to the core
application updater, which deletes omitted metrics. SQL qualification becomes
unknown when input is invalid; original SQL inventory and counters remain.

The agent's cache refresh interval plus worst-case collection time must stay
below this 900-second validity bound. The default refresh is 240 seconds; a
longer configured cache can intentionally become stale before it refreshes.

New metrics are `agent_data_valid`, `agent_data_state` (0=current, 1=stale,
2=unknown, 3=malformed), `agent_data_observed`, and `agent_data_expires`.
`agent_up` remains reachability: a correctly framed response, including cache
warming or source-clock skew, is reachable while its telemetry is unqualified.
Missing or malformed agent data reports `agent_up=-1`. The new telemetry RRD family preserves
every existing RRD schema and name. The page shows last-observed evidence and
an explicit warning after expiry, even if polling has stopped. No alert is
enabled automatically. New alert logic should require both valid telemetry and
an unexpired observation; retained inventory metrics alone are not freshness.

On legacy agent-only devices, an unreachable endpoint does not execute the
custom handler, and the native applications module requires SNMP. Their UI and
absolute expiry remain the fallback until a later observation; immediate
unknown-state publication on that legacy path is not certified. On 26.11.0 the
additive module records unknown even when the UnixAgent probe fails.
Reusing the same legacy device model in a long-lived 26.5.1 process can also
fall back to expiry after a failed poll; per-invocation native CLI polling is
the certified legacy path. Disabling a device's UnixAgent method stops updates
and leaves retained data to expire rather than producing per-poll failure writes.

## Reusable native checks

Run on a Docker development host with public package access. The harness builds
a test runtime from the exact official core tag, adding only sudo and the SNMP
test prerequisite. It creates an internal network, a synthetic MariaDB, a
simulated Checkmk/SNMP endpoint and a poller. No host ports or repository-root
mounts are used. Only named generic assets are copied. Generated resources are
stopped and removed on exit; result logs remain in the requested directory.

```powershell
./scripts/build-overlay-package.ps1 -Version integration-test -ArtifactsDir <temporary-directory>
```

```sh
python3 tests/librenms-overlay/run-native-integration.py \
  --release 26.11.0 \
  --package <temporary-directory>/librenms-windows-agent-overlay-integration-test.tar.gz \
  --results <temporary-results-directory>
```

Repeat for `26.5.1`. These are native discovery, polling and storage checks,
including first registration, actual changed values, repeated polls, two
devices, soft deletion, discovery cleanup, missing/malformed/stale input,
Horizon/SQL preservation, RRD identity, package install, repeated local reapply
and loss/reapply of the additive module after a core refresh. Tests require a
complete successful receipt, not just a zero PHP exit status. The native header and cache-warming payload are generated by compiling the actual
AgentMetadataCollector and invoking the actual AgentServer warming renderer with
synthetic context. They retain `checkmk_tcp`, four-part version and round-trip UTC
format. Separate fixture
suites exercise parser, application page, SQL, Horizon and graph rendering.

## Ongoing CI and promotion

The portable suite compiles the actual metadata collector and compares its
wire fields with the shared fixture. Regenerate that fixture deliberately when
the producer contract changes, then rerun both native core checks:

```sh
dotnet run --project tests/LibreNMS.WindowsAgent.Tests -c Release -- \
  --export-metadata-contract tests/fixtures/agent-metadata-contract.json
```

Keep tagged core integration jobs separate from experimental upstream work:

| Job | Required checks | Meaning |
| --- | --- | --- |
| Release and pull request | Both pinned core tags; PHP 8.3/8.4 lint and fixtures; native harness; extracted-package lint and hashes | Regression gate for this exact source/package |
| Weekly pinned-tag run | Same native matrix with refreshed runtime packages; retain image IDs, source revisions and receipts | Detect dependency and image changes |
| Weekly release check | Compare the latest official non-prerelease tag with the certified tag list | Fail or annotate when a new release needs assessment |
| Explicit experimental job | Test a selected upstream commit in an isolated runtime, without publication or installer-default changes | Early warning only; never a support claim |

A failed required job blocks promotion. A new release is added to the certified
matrix only after inspecting its native interfaces and running all required
tests. Do not auto-promote `latest` or `master`. Do not publish a development
package under an immutable release version. Keep evidence out of the public
tree unless it is sanitized synthetic output.

Official-image tests use Alpine PHP 8.4; PHP 8.3 source/fixture checks are a
backward-runtime check, not a native Ubuntu deployment certification. Distributed
pollers, shared RRD storage, production package origins, plugins and rollout or
paired application/database rollback remain installation-specific acceptance.
Site-outage notification policy is a separate investigation.

## Reapply and rollback

The installed reapply command uses only its locally staged package. It downloads
nothing. Reapply restores the additive module after core refresh and preserves
explicit module settings. Updating a public package does not deploy it anywhere.

Use the installed rollback helper and retain the matching package/backup. It
disables the additive module before removing or restoring files, preserving apps
and RRDs unless `--delete-apps` is explicitly requested. Reverting to an overlay
that lacks the 26.11 adapter does not make that overlay compatible with 26.11.
Re-enable the module deliberately after a rollback/reinstall when required:

```sh
sudo -u librenms php /opt/librenms/windows-agent-overlay/integration-capabilities.php /opt/librenms --enable
```
