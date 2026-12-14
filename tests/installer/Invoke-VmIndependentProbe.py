"""Prove guest scheduler independence by deleting an active WinRS launch shell.

Use generated local credentials for an explicitly authorized disposable VM only.
Stage Assert-DisposableVm.ps1, VmAcceptanceTask.ps1, Invoke-VmIndependentProbe.ps1
and Invoke-VmProbeLauncher.ps1 together in the guest test directory first.
"""
import argparse
import base64
import datetime
import json
import ntpath
import os
from pathlib import Path
import re
import time
import uuid

import winrm
from winrm.protocol import Protocol


def literal(value):
    return "'" + str(value).replace("'", "''") + "'"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("winrm-endpoint", "username", "password-env", "expected-computer-name",
                 "expected-vm-uuid", "run-id", "seed-marker-path", "guest-test-directory",
                 "guest-output-directory", "output"):
        parser.add_argument("--" + name, required=True)
    args = parser.parse_args()
    expected_uuid = str(uuid.UUID(args.expected_vm_uuid))
    run_id = str(uuid.UUID(args.run_id))
    output = Path(args.output)
    if output.exists():
        raise RuntimeError("Preserve existing controller receipt; choose a new output file")
    password = os.environ.pop(args.password_env, None)
    if not password:
        raise RuntimeError("Generated disposable-VM password environment variable is missing")
    guest_root = ntpath.join(args.guest_output_directory, "independent-task-probe-" + uuid.uuid4().hex)
    session = winrm.Session(args.winrm_endpoint, auth=(args.username, password), transport="ntlm",
                           message_encryption="always", read_timeout_sec=70, operation_timeout_sec=60)
    protocol = Protocol(endpoint=args.winrm_endpoint, transport="ntlm", username=args.username,
                        password=password, message_encryption="always", read_timeout_sec=70,
                        operation_timeout_sec=60)

    def ps(script):
        script = script.replace("PROBE_ROOT", guest_root.replace("'", "''"))
        response = session.run_ps("$ErrorActionPreference='Stop'; " + script)
        if response.status_code:
            raise RuntimeError(response.std_err.decode("utf-8", "replace")[-1800:])
        return json.loads(response.std_out.decode("utf-8-sig"))

    launcher = ntpath.join(args.guest_test_directory, "Invoke-VmProbeLauncher.ps1")
    invocation = ("& " + literal(launcher) + " -ExpectedComputerName " + literal(args.expected_computer_name)
                  + " -ExpectedVmUuid " + literal(expected_uuid) + " -RunId " + literal(run_id)
                  + " -SeedMarkerPath " + literal(args.seed_marker_path)
                  + " -OutputDirectory " + literal(guest_root))
    encoded = base64.b64encode(invocation.encode("utf-16-le")).decode("ascii")
    if len(encoded) > 7000:
        raise RuntimeError("Use shorter disposable guest paths")
    shell = None
    meta = None
    result = None
    cleanup_errors = []
    try:
        shell = protocol.open_shell()
        protocol.run_command(shell, "powershell.exe", ["-NoProfile", "-NonInteractive", "-ExecutionPolicy",
                             "Bypass", "-EncodedCommand", encoded])
        deadline = time.monotonic() + 150
        while time.monotonic() < deadline:
            meta = ps(r"if((Test-Path 'PROBE_ROOT\launch.json') -and (Test-Path 'PROBE_ROOT\probe.json.started')){[ordered]@{launch=(Get-Content 'PROBE_ROOT\launch.json' -Raw|ConvertFrom-Json);helper=(Get-Content 'PROBE_ROOT\probe.json.started' -Raw|ConvertFrom-Json)}|ConvertTo-Json -Depth 5 -Compress}else{'null'}")
            if meta:
                break
            error = ps(r"if(Test-Path 'PROBE_ROOT\helper-error.txt'){[ordered]@{error=(Get-Content 'PROBE_ROOT\helper-error.txt' -Raw)}|ConvertTo-Json -Compress}else{'null'}")
            if error:
                raise RuntimeError("Scheduler helper failed: " + error["error"])
            time.sleep(2)
        else:
            raise RuntimeError("Harmless helper did not arm")
        protocol.close_shell(shell)
        shell = None
        for _ in range(10):
            point = ps(r"$l=Get-Content 'PROBE_ROOT\launch.json' -Raw|ConvertFrom-Json;$h=Get-Content 'PROBE_ROOT\probe.json.started' -Raw|ConvertFrom-Json;$old=Get-Process -Id $l.launchPid -ErrorAction SilentlyContinue;$worker=Get-Process -Id $h.processId -ErrorAction SilentlyContinue;[ordered]@{utc=[DateTime]::UtcNow.ToString('o');launchStillAlive=($null -ne $old -and $old.StartTime.ToUniversalTime() -eq [DateTime]::Parse($l.launchStartedUtc).ToUniversalTime());helperAlive=($null -ne $worker);completionAlreadyExists=(Test-Path 'PROBE_ROOT\probe.json')}|ConvertTo-Json -Compress")
            if not point["launchStillAlive"]:
                break
            time.sleep(1)
        if point["launchStillAlive"] or not point["helperAlive"] or point["completionAlreadyExists"]:
            raise RuntimeError("No interval with the launch process gone and helper still alive")
        deadline = time.monotonic() + 120
        while time.monotonic() < deadline:
            final = ps(r"if(Test-Path 'PROBE_ROOT\probe.json'){Get-Content 'PROBE_ROOT\probe.json' -Raw}else{'null'}")
            if final:
                break
            time.sleep(3)
        else:
            raise RuntimeError("Independent helper did not finish")
        if final["state"] != "completed" or datetime.datetime.fromisoformat(final["finishedUtc"].replace("Z", "+00:00")) <= datetime.datetime.fromisoformat(point["utc"].replace("Z", "+00:00")):
            raise RuntimeError("Completion did not follow actual shell termination")
        helper_hash = ps("[ordered]@{hash=(Get-FileHash " + literal(ntpath.join(args.guest_test_directory, "VmAcceptanceTask.ps1")) + " -Algorithm SHA256).Hash}|ConvertTo-Json -Compress")["hash"]
        if helper_hash != meta["launch"]["taskHelperSha256"]:
            raise RuntimeError("Task helper changed during the proof")
        result = dict(result="PASS scheduler helper survived actual launch-shell termination",
                      observationAfterShellTermination=point, worker=final, taskName=meta["launch"]["taskName"],
                      scope="Harmless delay only; no provider suspension", vmUuid=expected_uuid, runId=run_id,
                      computerName=args.expected_computer_name, taskHelperSha256=helper_hash,
                      guestProofPath=ntpath.join(guest_root, "proof.json"))
    finally:
        if shell:
            try:
                protocol.close_shell(shell)
            except Exception as error:
                cleanup_errors.append(str(error))
        if not meta:
            launch = ps(r"if(Test-Path 'PROBE_ROOT\launch.json'){Get-Content 'PROBE_ROOT\launch.json' -Raw}else{'null'}")
            if launch:
                meta = dict(launch=launch)
        if meta:
            name = meta["launch"]["taskName"]
            if not re.fullmatch(r"LibreNMSAgentAcceptance-[a-f0-9]{32}", name):
                raise RuntimeError("Invalid exact task cleanup name")
            ps("& schtasks.exe /Delete /TN " + literal(name) + " /F | Out-Null; if($LASTEXITCODE -ne 0){throw 'Exact helper task deletion failed'}; 'true'")
    if cleanup_errors:
        raise RuntimeError("Launch shell cleanup was not verified: " + "; ".join(cleanup_errors))
    result["exactTaskRemoved"] = True
    payload = base64.b64encode(json.dumps(result).encode("utf-8")).decode("ascii")
    ps(r"[IO.File]::WriteAllText('PROBE_ROOT\proof.json',[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('" + payload + "'))); 'true'")
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(result, indent=2), encoding="utf-8")
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
