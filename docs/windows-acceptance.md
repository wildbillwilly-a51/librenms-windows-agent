# Clean Windows and final-package acceptance

These checks qualify specific immutable MSI bytes on recorded Windows builds.
Keep OS media, generated local credentials, disks and operational receipts outside
the public checkout. Use disposable, non-domain Windows guests on an isolated
network. Do not run fault injection on production or a shared CI runner.

Record the actual Windows edition/build, installation type, PowerShell version,
.NET Framework release, package checksums and loaded runtime paths. A clean
evaluation image does not reproduce a patched production server or its installed
roles. Staged local delivery does not qualify the public HTTPS download route.

## VM interlock

The lifecycle and watchdog scripts require a matching computer name, exact SMBIOS
UUID and per-run UUID on a read-only seed CD. The guest must not be domain joined.
Create `marker.json` on that CD with `computerName`, `vmUuid` and `runId` strings.
Pass the same values from the VM driver; UUID byte-order mismatches fail closed.
The guard runs before the destructive cleanup scope or any process suspension.
It is a lab interlock, not an authorization mechanism.
For QEMU 8.2 legacy BIOS guests, expose the 32-bit SMBIOS entry point so Windows
can read the system-product UUID; see [QEMU issue 2008](https://gitlab.com/qemu-project/qemu/-/issues/2008).
Fix missing firmware data in the VM driver rather than relaxing this interlock.

Run `tests/installer/Test-DisposableVmGuard.ps1` for the mocked fail-closed checks.
Then confirm the real guard in each guest before starting the suite. Give guests
synthetic local accounts; never domain join them or copy operator credentials.

## Package lifecycle

In the guest, stage the published bootstrap, `SHA256SUMS`, matching MSI/config
under `artifacts/`, and optionally a retained previous MSI with a separate
previous package root containing its matching config/checksum manifest. Serve that pinned
copy through a loopback HTTP server. Invoke
`tests/installer/Invoke-ElevatedInstallerAcceptance.ps1` with `InstallerScript`,
`BaseUrl`, `Version`, `TestRoot`, the four VM identity parameters, and a single
test poller address in `AllowedClients`. Set `PreviousBaseUrl` for legacy rollback;
the current public checksum manifest contains current releases only.
For the tested 0.6.17 rollback, set `PreviousAllowedClients` to the poller list
plus `127.0.0.1`: that binary requires explicit loopback permission for the local
readiness probe. Return-to-current verification requires the original client list.
`CorruptPackageBaseUrl` can point to a
separate deliberately altered test copy with the original checksum manifest.
Never alter the published artifact itself.

The suite checks checksum refusal, legacy upgrade/configuration preservation,
separate uninstall/reinstall rollback, fresh bootstrap installation, matching
managed firewall policy, healthy same-version reapply with configuration activation,
stopped-service behavior, full non-warming TCP responses, uninstall,
occupied-port refusal, reinstall and final cleanup. It leaves no agent installed.
File recovery is a separate retained-configuration uninstall/reinstall path:
with the service stopped, remove Core.dll or alter its bytes without changing
its PE version, and alter the executable configuration file. Each reinstall must
restore the known-good managed-file hash and preserve user configuration bytes.
Never deliberately load an altered DLL; restore the known-good backup in cleanup.
Healthy same-version reapply does not promise Windows Installer file repair.

Configuration activation also requires an actual source-policy regression on
each OS. Install allowing one isolated poller; confirm a second poller receives
no payload. Reapply with both pollers allowed, without a manual service restart.
The added poller must now receive a complete healthy payload, and the running
process must postdate the saved configuration. An independent denied source must
remain blocked; a narrowly scoped disposable firewall exception may separately
prove application-level rejection, then must be withdrawn. Check the saved
allowlist and managed firewall scopes after each step. A process timestamp alone
does not prove the new policy is active.
Use the current hardened bootstrap with the previous version and explicit client
list for a legacy reinstall: the tested older MSI rewrites its firewall scopes.
Do not assume retained firewall residue survives the older MSI. A fresh-install rollback is uninstall plus an explicit
residue decision; the legacy-version round trip is a separate regression.

## Native final-package backpressure

Build `tests/LibreNMS.WindowsAgent.NativeTests` normally, but copy only its test
executable alongside the runtime extracted from the exact MSI. Use
`Invoke-FinalPackageNativeTests.ps1 -StageOnly` with the expected Core and Service
SHA256 values to stage it in a new directory. Do not copy build-tree runtime
assemblies. The executable verifies both loaded `Assembly.Location` paths and
hashes before exercising the service's actual child-job implementation.

With no installed listener, allow the isolated Linux controller to reach the test
executable on TCP 6556. Run `Invoke-ExternalBackpressure.py --help` for its WinRM,
TCP endpoint, checksum, executable, VM interlock and log arguments. Supply its password through
an environment variable containing only a generated lab-account credential.
Install `tests/installer/requirements-windows-lab.txt` in an isolated controller
environment. Older distro NTLM packages can fail with OpenSSL 3's disabled MD4;
use the pinned modern client rather than enabling legacy OpenSSL providers.
The controller uses NTLM message encryption and holds the
native test's WinRM invocation open and streams complete progress lines from that
invocation. A second session performs setup and diagnostic clock observations.
Basic authentication and `AllowUnencrypted` are unnecessary.

The component host uses the shipped accept loop and default 16-client/30-second
limits with a synthetic 16 MiB section and small socket buffers. The fixture
configures a zero send buffer before listen by replacing its empty listening
socket before the shipped accept loop starts. Setting it after listen did not
produce pending writes on the tested Windows runtime. Product assemblies remain
unchanged. Sixteen external
non-readers must hold all slots before the seventeenth receives EOF with zero
payload and the slot-limit Debug message. A reset fails this controller's check.
Every admitted writer
must emit its actual 30-second pending-write warning. All slots must return; a
normal external reader must receive the full response. This repeats twice with
resource bounds and no server errors. Missing backpressure is inconclusive/fail.
The controller requires two measured slot-limit Debug events, 34 measured
admissions and a rejection within each native ten-second Stopwatch window. The
fixture's printed cycle summary contains a literal rejection count; it is not
measurement evidence. Host/guest wall-clock brackets are diagnostic because
shell startup and clock adjustment can make them inconclusive. This replaces an
earlier auxiliary wall-clock validity check; retain its original inconclusive
receipts when using the monotonic method.

Controller success alone does not establish which connection caused rejection.
Retain a separate header-only packet capture and verify each cycle has exactly
the 16 known pending SYN flows plus the extra connection before the normal
reader, with guest-sent FIN and no guest-sent RST on the extra flow before the normal reader's SYN.
Together with zero EOF, the native measured events and subsequent complete
normal response, this proves identity and ordering without comparing machine
clocks. Record capture scope and the absence of other guest clients; NIC captures
do not independently observe guest loopback traffic.
Run `Verify-BackpressureCapture.py --controller-log <log> --capture <pcap>` on
each capture. It accepts Ethernet IPv4 TCP classic pcap and enhanced-packet
pcapng, reports capture/log hashes and explicit guest-to-controller FIN direction,
and fails unsupported or truncated formats. Its offline regression suite is
`test_backpressure_capture.py`. This checks packet identity only; require the
native runtime/controller results separately.
Windows can buffer entire large loopback writes, so loopback silence alone is
never proof. Remove the temporary component firewall rule when finished.

## Installed-service watchdog

Install the same pinned final MSI separately after the lifecycle/component
checks and verify normal operation. First stage `Assert-DisposableVm.ps1`,
`VmAcceptanceTask.ps1`, `Invoke-VmProbeLauncher.ps1` and
`Invoke-VmIndependentProbe.ps1` together. Run the Linux/Windows controller
`Invoke-VmIndependentProbe.py --help` for its explicit WinRM endpoint, generated
local-account password environment variable, VM identity, seed-marker and guest
test/output directory parameters. Use the pinned lab Python requirements.
The controller deletes a still-active WinRS launch shell, proves its process is
gone while the scheduler helper remains alive, then requires later completion
and exact task deletion. A normally completed child before disconnect is not
proof. Receipts bind the exact guest/run and task-helper source hash.

Then invoke `Invoke-VmWatchdogAcceptance.ps1` with that guest's
`IndependentProbeReceiptPath`, VM identity, new output directory and expected
installed Core/Service hashes. It uses accelerated cache/watchdog timings 5/180;
this must exceed the measured healthy full-profile collection time. Earlier 5/30
draft timing was invalid on a healthy full profile and is not accepted coverage.

A unique manual-only guest SYSTEM task has no triggers. Its helper arms only
after a new cache-publication log entry, checks the original agent identity,
then pauses the originally captured WMI providers. It immediately resumes them
on agent exit or its independent 300-second kernel-wait cap. Late startup refuses
to suspend; the scheduler's 15-minute lifetime exceeds the bounded helper work,
and hard termination is disabled. Source XML uses the native UTF-16 encoding;
helper stdout/stderr are retained. No WMI/CIM queries occur while suspended.
Terminal and result receipts record the pause-helper and observer SHA256 values;
retain those exact script revisions alongside the receipts. The earlier revision
of a fault does not qualify a later changed helper.

Require at least 150 seconds of unchanged snapshots, the snapshot watchdog reason
naming a WMI-dependent collector, old-process exit, SCM7031, an automatic new
process and complete fresh healthy post-resume data. Record Exit(1) versus an
explicitly evidenced FailFast backstop. New provider creation or no genuine stall
is inconclusive. The parent allows 600 seconds for the helper and waits no later
than its absolute 720-second cleanup bound; it restores exact original config
bytes and deletes the exact task only after native release proof. If that proof
is missing, power off only the disposable VM before further work; do not kill its
independent resumer or restart services while providers may remain suspended.
Return an unproven VM to its clean baseline before another test. If the observer
was lost but a bounded terminal receipt proves release, use
`Restore-VmWatchdogAcceptance.ps1` with the same identity/seed and fault output
directory. It checks the protected original config checksum and defaults, deletes
only the manifest's exact task, restores bytes and restarts the service. This
recovers the lab; it does not qualify an interrupted fault. The next fault and
default soak reject leftover acceptance tasks.

The original configuration is restored and verified before restart/soak. The
accelerated fault proves the mechanism, not the production 240/900 cadence.
Separately observe normal default refreshes past the default watchdog window,
reboot only the disposable guest, and verify startup, hashes, access restrictions
and fresh telemetry. Record CPU, memory, handles, service failures and collector
errors. Do not infer role-specific qualification when the role is absent.

Use `Test-AgentCommandLine.ps1` against the exact MSI-extracted executable and
Core hashes in a fresh output directory. It runs help, unknown argument,
validation, malformed config, one-shot metadata collection, support bundle,
redirected credential refusal and foreground listener modes. The fixture uses
only its own generated configuration and an ephemeral loopback port. An
interactive Windows session also checks the implicit foreground mode; a WinRM
session records that case as not run. It never installs or stops a service.

Before boot testing, use `Invoke-VmStartupFailureAcceptance.ps1` separately for
`occupied-port`, `bad-json` and `missing-config`, with the disposable identity,
seed and exact installed hashes. The two faults require a clean ServiceBase
stop with Win32 exit 1064, service-specific exit zero, exactly one matching
ServiceBase Application error, no agent crash events, and no recovery restart
through at least 65 seconds. Missing config retains default-config startup.
The fixture restores config bytes, its security descriptor and service state,
and verifies the managed firewall policy is unchanged. Its observation switch
is only for retained-package diagnosis and makes no acceptance claim.

The service connects to SCM before configuration and collectors initialize,
then requests a 60-second startup wait hint in OnStart. Startup logs record
process, OnStart, config-loaded and listener-ready UTC. OnStart time is an upper
bound for dispatcher connection, including thread-pool scheduling delay; use
native Services ETW events when measuring connection itself. Bad configuration
and bind failures report 1064 and retain the ServiceBase Application exception.
If startup fails after the logger opens, the log can have a startup line without
completion; the detailed exception is retained in the Application event log.
Recovery actions for non-crash failures are not enabled. Explicit command-line
modes retain their behavior; a non-interactive no-action invocation with bad
config now reaches ServiceBase instead of failing config validation first.

Startup is a separate gate: repeat at least five cold boots in isolation and
five under a declared concurrent workload. Record guest CPU/RAM, host capacity
and workload, boot UTC, EventLog 6005, the service Running event and agent startup
log time. Require automatic startup without manual intervention, no agent
7009/7000/7011/7022/7023 startup failure or 7031/7034 termination, unchanged runtime/configuration/access policy, and a
complete healthy payload whose source time follows the boot and is at most
480 seconds old at the default 240-second refresh interval. Healthy counters
without current source freshness do not pass. Preserve failed
boots. A demonstrated connect timeout left the automatic service stopped without
SCM recovery; later manual startup or earlier successful boots do not clear that
failure. Diagnose it before accepting the package, without changing global
service timeouts or security controls.
`Invoke-VmBootAcceptance.ps1` makes these checks reusable. Supply the disposable
identity/seed, exact package hashes/version, a controlled-shutdown receipt with
`utc`, `systemEventRecordId`, `lastBootUtc` and `configSha256`, and a new empty output directory. It never starts
or restarts the agent. It requires a new boot, current EventLog 6005, exactly one
startup completion belonging to the current process, ordered startup phases and
at most 55 seconds from OnStart entry to completion (five seconds of margin).
Every boot requires a timestamp-bound native shutdown chain after the receipt's
event baseline: one shutdown.exe shutdown request (1074), one kernel shutdown
with StopTime (Kernel-General 13), one kernel startup matching the current OS
boot (12), and one current Kernel-Boot 20 reporting both prior shutdown and boot
good before EventLog startup (6005). Reject 41, 6008 and clock changes during
the chain. Record 6006 and Kernel-Power 109 for diagnosis; their absence alone
does not decide cleanliness. Cross-boot RecordID order does not establish time
order. The native LastBootId is diagnostic, without an assumed registry counter.
`Test-VmShutdownChain.ps1` checks synthetic invalid chains without touching a VM.
Receipts hash the boot script and its shutdown, identity, task and log helpers.
The identity guard uses bounded CIM queries and queries only the exact seed CD.
It records the process-to-OnStart upper bound separately from native dispatcher
connection time. No dispatcher margin is inferred from a presumed system timeout.
Event Log and automatic services can start in parallel, so 6005
need not precede the process. A loaded-boot controller must record the concurrent
workload's start/end and prove overlap with OnStart through listener readiness.
Use `Invoke-VmDefaultSoak.ps1` with the same identity/hash parameters for a
minimum 960-second check at 240/900. It requires stable process identity, three
advancing snapshots spanning at least 480 seconds, complete responses, no new
collector/service failures, unchanged configuration and bounded resources.
Source age includes collection time plus the subsequent refresh delay; the test
permits at most two refresh intervals of source age, still below the watchdog.
`AgentLogContinuity.ps1` checks the original byte prefix, monotonic length and
unchanged rotated-file content on every sample. Rotation, rewriting or truncation
fails the observation instead of hiding new errors behind an old line count.

## Actual LibreNMS storage

Use `tests/librenms-overlay/native-live-agent.php` as the LibreNMS user in a
disposable database with `WINDOWS_AGENT_ISOLATED_TEST=1`. Arguments are root,
synthetic `.example.test` endpoint alias, `first|repeat|refresh|unavailable`, and receipt path.
It creates no application manually: native polling must register and store the
real TCP payload. Later phases require stable existing metric/RRD identities;
`refresh` also requires changing measurements and freshness. `unavailable` requires
unknown health and the existing unreachable sentinel while retaining identities.
Retain the poll logs.
Set `WINDOWS_AGENT_EXPECTED_HOST` to the Windows agent's actual metadata hostname
when checking multiple endpoints. The fixture compares it with the stored
application payload and records `agent_host` in the receipt, so a healthy reply
from the wrong guest cannot satisfy that check. Verify controller aliases still
resolve to each intended guest after container restarts.
The native output recognizer distinguishes actual CLI exception/error lines from
historical exception text inside collected events or verbose SQL data. Stage
`native-output-check.php` beside the fixture; its classification regression is
`test-native-output-check.php`.
For the legacy core's unavailable phase, supply an optional final argument with
the port of an isolated SNMP companion using synthetic community `public`.
Legacy ping-only polling skips the applications handler when no agent data
arrives; that shape cannot prove an immediate unknown update. Existing expiry
still makes the page report stale health. Test working SNMP plus the real agent
for full legacy negative-path coverage. Record whether SNMP is synthetic; this
does not substitute the Windows TCP payload or qualify a Windows SNMP role.
Run against each known-good tagged LibreNMS target; the fixture matrix separately
covers malformed/stale payloads, SQL and independent central Horizon precedence.

## Release gate and ongoing checks

The [startup recovery helper](startup-recovery.md) needs native Task Scheduler
coverage as well as ordinary healthy boots. In an identified disposable VM,
run `Invoke-VmStartupRecoveryAcceptance.ps1` against the installed helper hash
with `recover`, `manual`, `disabled`, `bad-json`, and finally `budget`. The last
case exhausts this boot's budget; reboot before another positive test. Capture
completed action events, including native HRESULT-wrapped exit codes. A fresh,
complete payload must report the expected version, all default collectors and
its actual byte length; a cache-warming response cannot qualify recovery.

Separately inject an automatic boot dispatcher timeout, restore only the
original image path after its SCM event, and observe recovery without manually
starting the service. Require a clean shutdown/boot chain and one recovered
startup. Exercise an actual unrelated MSI transaction across the scheduled
check: no service start or budget use while busy, then automatic recovery after
it completes. Verify repair and failed major-upgrade rollback restore the
previous disabled task definition and permissions, uninstall removes owned
state, and the public bootstrap respects `-StartService 0`. Keep fault-package
copies and operational receipts outside the public distribution.

Run portable/native component, installer and public-safety checks for each source
change. Before broadening an MSI rollout, repeat the clean guest lifecycle,
external backpressure and installed-service recovery against its final bytes on
the supported Windows/Framework matrix. Reuse clean snapshots after verifying
identity and absence of an installed agent. Keep destructive VM work on a
dedicated disposable runner; ordinary hosted CI runs only non-destructive tests.

Record tagged LibreNMS coverage separately from experimental development-image
early warning. A scheduled development-image job may report drift, but cannot
certify future releases. Preserve exact failed receipts and obtain findings
review before treating a new matrix as accepted. Production canary monitoring
and role-specific soak remain separately authorized operational steps.
