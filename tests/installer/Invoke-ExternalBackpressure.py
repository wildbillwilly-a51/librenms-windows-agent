"""Drive exact-package native checks across a real Windows TCP boundary.

Requires pywinrm on an isolated Linux controller and a disposable Windows guest.
The password environment variable is for a synthetic lab account only. WinRM uses
NTLM message encryption; neither Basic nor AllowUnencrypted is required.
"""
import argparse
import base64
import codecs
import concurrent.futures
import datetime
import json
import os
import re
import socket
import sys
import threading
import time
import types

import winrm
from winrm.exceptions import WinRMOperationTimeoutError


class NativeStream:
    """One Protocol, shell and incremental decoder owned by one worker."""
    def __init__(self):
        self.condition = threading.Condition()
        self.text = ''
        self.stderr = bytearray()

    def snapshot(self):
        with self.condition:
            return self.text

    def stderr_snapshot(self):
        with self.condition:
            return bytes(self.stderr)

    def run(self, protocol, command):
        shell = None
        command_id = None
        stdout_parts, stderr_parts = [], []
        decoder = codecs.getincrementaldecoder('utf-8')('replace')
        finished = False
        code = None
        deadline = time.monotonic() + 900
        setup_operation_timeout = protocol.operation_timeout_sec
        try:
            shell = protocol.open_shell()
            encoded = base64.b64encode(command.encode('utf-16-le')).decode('ascii')
            command_id = protocol.run_command(shell, 'powershell.exe',
                ['-NoProfile', '-NonInteractive', '-EncodedCommand', encoded])
            # Shell/process creation needs the normal setup budget. Only Receive
            # uses short operations so progress reaches the controller promptly.
            protocol.operation_timeout_sec = 2
            while not finished:
                if time.monotonic() >= deadline:
                    raise TimeoutError('Native command exceeded its 900-second observation cap')
                started = time.monotonic()
                try:
                    out, err, code, finished = protocol.get_command_output_raw(shell, command_id)
                except WinRMOperationTimeoutError:
                    continue
                stdout_parts.append(out)
                stderr_parts.append(err)
                with self.condition:
                    self.text += decoder.decode(out, final=finished)
                    self.stderr.extend(err)
                    self.condition.notify_all()
                control('receive', duration_seconds=time.monotonic() - started,
                        stdout_bytes=len(out), stderr_bytes=len(err), finished=finished)
            if code is None or code < 0:
                raise RuntimeError('Native command ended without an explicit exit status')
        finally:
            protocol.operation_timeout_sec = setup_operation_timeout
            # Attempt both cleanups even when the worker or first cleanup fails.
            try:
                if command_id is not None:
                    protocol.cleanup_command(shell, command_id)
                    control('cleanup_command', result='completed')
            finally:
                try:
                    if shell is not None:
                        protocol.close_shell(shell)
                        control('close_shell', result='completed')
                finally:
                    with self.condition:
                        self.condition.notify_all()
        return types.SimpleNamespace(status_code=code,
            std_out=b''.join(stdout_parts), std_err=b''.join(stderr_parts))


_output_lock = threading.Lock()


def emit(*parts, flush=True):
    with _output_lock:
        sys.stdout.write(' '.join(str(part) for part in parts) + '\n')
        sys.stdout.flush()


def control(event, **fields):
    emit('CONTROL_TIME ' + json.dumps(dict(event=event, utc=datetime.datetime.now(
        datetime.timezone.utc).isoformat(), epoch=time.time(),
        monotonic=time.monotonic(), **fields)), flush=True)


def complete_marker(text, marker):
    # Require a complete stdout line and exact cycle, including across chunks.
    return re.search(r'(?m)^' + re.escape(marker) + r'(?: [^\r\n]*)?\r?\n', text)


def timing_assessment(before, after, slots_epoch, connect_begin, connect_end):
    low, high = max(before[0], after[0]), min(before[1], after[1])
    if low > high:
        return 'inconclusive-clock', low, high
    if connect_begin + low >= slots_epoch + 10:
        return 'late-harness-connect', low, high
    if connect_end is None or connect_end + high >= slots_epoch + 10:
        return 'inconclusive-connect', low, high
    return 'inside-window', low, high


def native_monotonic_evidence(text):
    slot_lines = re.findall(r'(?m)^SLOTS_FULL cycle=([12]) utc=\S+ elapsed_ms=(\d+)\r?$', text)
    slots = {int(cycle): int(elapsed) for cycle, elapsed in slot_lines}
    rejected = [int(value) for value in re.findall(
        r'(?m)^FIXTURE_EVENT elapsed_ms=(\d+) kind=DEBUG [^\r\n]*concurrent client limit[^\r\n]*\r?$', text)]
    accepted = re.findall(r'(?m)^FIXTURE_EVENT elapsed_ms=\d+ kind=DEBUG Accepted connection from ([^\r\n]+)\.\r?$', text)
    if len(slot_lines) != 2 or set(slots) != {1, 2} or len(rejected) != 2 or len(accepted) != 34 or len(set(accepted)) != 1:
        raise RuntimeError('Expected two actual rejection events and 34 admitted pending/normal connections')
    if slots[2] <= slots[1] + 10000:
        raise RuntimeError('Native rejection windows must be ordered and disjoint')
    evidence = []
    for cycle in (1, 2):
        matches = [value for value in rejected if 0 <= value - slots[cycle] <= 10000]
        if len(matches) != 1:
            raise RuntimeError('Exactly one actual rejection must occur within each native ten-second window')
        evidence.append(dict(cycle=cycle, slots_full_elapsed_ms=slots[cycle],
                             rejection_elapsed_ms=matches[0], rejection_delay_ms=matches[0] - slots[cycle]))
    if sorted(row['rejection_elapsed_ms'] for row in evidence) != sorted(rejected):
        raise RuntimeError('Every actual rejection must belong to exactly one cycle')
    return evidence


def wait_for_marker(stream, native, marker, timeout):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        text = stream.snapshot()
        if complete_marker(text, marker):
            return text
        if native.done():
            result = native.result()
            # The final marker may have arrived between snapshot and done().
            text = stream.snapshot()
            if complete_marker(text, marker):
                return text
            raise RuntimeError('Native host exited before ' + marker + '\n' + text + '\n' + result.std_err.decode('utf-8', 'replace'))
        errors = stream.stderr_snapshot().decode('utf-8', 'replace')
        if any(message in text or message in errors for message in
               ('System.InvalidOperationException:', 'System.Net.Sockets.SocketException:')):
            raise RuntimeError(text + '\n' + errors)
        with stream.condition:
            stream.condition.wait(min(0.25, max(0, deadline - time.monotonic())))
    raise TimeoutError('Native test did not reach ' + marker + '\n' + stream.snapshot())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--winrm-endpoint', required=True)
    parser.add_argument('--username', required=True)
    parser.add_argument('--password-env', required=True)
    parser.add_argument('--agent-host', required=True)
    parser.add_argument('--agent-port', type=int, default=6556)
    parser.add_argument('--remote-executable', required=True)
    parser.add_argument('--remote-log', required=True)
    parser.add_argument('--core-sha256', required=True)
    parser.add_argument('--service-sha256', required=True)
    parser.add_argument('--guard-script', required=True)
    parser.add_argument('--computer-name', required=True)
    parser.add_argument('--vm-uuid', required=True)
    parser.add_argument('--run-id', required=True)
    parser.add_argument('--seed-marker', required=True)
    args = parser.parse_args()
    for value in (args.core_sha256, args.service_sha256):
        if not re.fullmatch('[0-9a-fA-F]{64}', value):
            raise ValueError('Expected SHA256')
    password = os.environ.pop(args.password_env)

    def session():
        return winrm.Session(args.winrm_endpoint, auth=(args.username, password),
                             transport='ntlm', message_encryption='always',
                             read_timeout_sec=70, operation_timeout_sec=60)

    def quote(value):
        return "'" + value.replace("'", "''") + "'"

    observer = session()
    stream = NativeStream()

    def clock_bracket():
        before = time.time()
        result = observer.run_ps("[DateTime]::UtcNow.ToString('o')")
        after = time.time()
        if result.status_code:
            raise RuntimeError('Guest clock observation failed')
        guest = datetime.datetime.fromisoformat(result.std_out.decode('utf-8-sig').strip().replace('Z', '+00:00')).timestamp()
        bounds = (guest - after, guest - before)
        control('clock_bracket', host_before=before, host_after=after,
                guest_epoch=guest, offset_low=bounds[0], offset_high=bounds[1])
        return bounds

    def read_log():
        return stream.snapshot()

    def wait_marker(marker, timeout):
        return wait_for_marker(stream, native, marker, timeout)

    command = ("$ErrorActionPreference='Stop'; . " + quote(args.guard_script)
               + '; Assert-DisposableVm -ExpectedComputerName ' + quote(args.computer_name)
               + ' -ExpectedVmUuid ' + quote(args.vm_uuid) + ' -RunId ' + quote(args.run_id)
               + ' -SeedMarkerPath ' + quote(args.seed_marker)
               + "; $ErrorActionPreference='Continue'; $global:LASTEXITCODE=$null; & " + quote(args.remote_executable)
               + ' --package-reliability ' + args.core_sha256 + ' ' + args.service_sha256
               + ' | Tee-Object -FilePath ' + quote(args.remote_log)
               + '; $nativeExit=$LASTEXITCODE; if($null -eq $nativeExit){exit 1}; exit $nativeExit')
    before_clock = clock_bracket()
    timings = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=1) as pool:
        native = pool.submit(stream.run, session().protocol, command)
        for cycle in (1, 2):
            clients = []
            failure = None
            try:
                wait_marker('WAITING_FOR_16 cycle=' + str(cycle), 120 if cycle == 1 else 60)
                for index in range(16):
                    client = socket.socket()
                    clients.append(client)
                    client.setsockopt(socket.SOL_SOCKET, socket.SO_RCVBUF, 1024)
                    client.settimeout(5)
                    control('pending_connect_begin', cycle=cycle, index=index)
                    client.connect((args.agent_host, args.agent_port))
                    control('pending_connected', cycle=cycle, index=index, local=client.getsockname())
                    emit('CONTROL_SOCKET cycle=' + str(cycle) + ' kind=pending local=' + repr(client.getsockname()) + ' remote=' + repr(client.getpeername()), flush=True)
                text = wait_marker('SLOTS_FULL cycle=' + str(cycle), 20)
                line = complete_marker(text, 'SLOTS_FULL cycle=' + str(cycle)).group(0)
                slots_utc = re.search(r'\butc=(\S+)', line).group(1)
                control('slots_full_seen', cycle=cycle, guest_slots_utc=slots_utc)
                connect_before = time.time()
                timing = dict(cycle=cycle, slots=slots_utc, connected=connect_before, connect_end=None, eof=None)
                timings.append(timing)
                control('extra_connect_begin', cycle=cycle)
                with socket.create_connection((args.agent_host, args.agent_port), timeout=3) as extra:
                    timing['connect_end'] = time.time()
                    emit('CONTROL_SOCKET cycle=' + str(cycle) + ' kind=extra local=' + repr(extra.getsockname()) + ' remote=' + repr(extra.getpeername()), flush=True)
                    control('extra_connected', cycle=cycle)
                    try:
                        if extra.recv(1):
                            raise RuntimeError('Seventeenth client received bytes')
                        eof = time.time()
                        timing['eof'] = eof
                        control('extra_zero_eof', cycle=cycle)
                    except ConnectionResetError as error:
                        control('extra_reset', cycle=cycle)
                        raise RuntimeError('Seventeenth client reset instead of the required zero EOF') from error
                text = wait_marker('READY_FOR_NORMAL_READER cycle=' + str(cycle), 50)
                expected = int(re.search(r'READY_FOR_NORMAL_READER cycle=' + str(cycle) + r' bytes=(\d+)', text).group(1))
                control('normal_connect_begin', cycle=cycle)
                with socket.create_connection((args.agent_host, args.agent_port), timeout=10) as normal:
                    control('normal_connected', cycle=cycle, local=normal.getsockname())
                    emit('CONTROL_SOCKET cycle=' + str(cycle) + ' kind=normal local=' + repr(normal.getsockname()) + ' remote=' + repr(normal.getpeername()), flush=True)
                    normal.settimeout(15)
                    received = 0
                    while True:
                        chunk = normal.recv(65536)
                        if not chunk:
                            break
                        received += len(chunk)
                if received != expected:
                    raise RuntimeError('Recovered response was truncated: ' + str(received))
                emit('PASS external cycle', cycle, 'rejected_bytes=0 recovered_bytes=' + str(received), flush=True)
            except Exception as error:
                control('cycle_failure', cycle=cycle, error_type=type(error).__name__)
                failure = error
            finally:
                for client in clients:
                    try:
                        control('pending_close', cycle=cycle, local=client.getsockname())
                    finally:
                        client.close()
            if failure is not None:
                try:
                    failed_native = native.result(timeout=60)
                    emit('NATIVE_STDERR ' + failed_native.std_err.decode('utf-8', 'replace'), flush=True)
                finally:
                    emit('NATIVE_ACCUMULATED_STDERR ' + stream.stderr_snapshot().decode('utf-8', 'replace'))
                    emit(read_log(), flush=True)
                    try:
                        failed_clock = clock_bracket()
                        for item in timings:
                            slots = datetime.datetime.fromisoformat(item['slots'].replace('Z', '+00:00')).timestamp()
                            assessment, low, high = timing_assessment(before_clock, failed_clock, slots, item['connected'], item['connect_end'])
                            control('failed_cycle_timing', cycle=item['cycle'], assessment=assessment,
                                    connect_earliest_guest_epoch=item['connected'] + low,
                                    connect_latest_guest_epoch=item['connect_end'] + high if item['connect_end'] is not None else None,
                                    rejection_deadline_guest_epoch=slots + 10)
                    except Exception as clock_error:
                        control('failed_cycle_timing', assessment='inconclusive', error_type=type(clock_error).__name__)
                raise failure
        result = native.result(timeout=30)
        emit(read_log(), flush=True)
        if result.status_code:
            raise RuntimeError('Native test failed: ' + str(result.status_code))
        if not complete_marker(read_log(), 'PASS exact-package sixteen stalled readers, seventeenth rejection, thirty-second deadlines and full recovery, twice'):
            raise RuntimeError('Native success marker missing')
    for evidence in native_monotonic_evidence(read_log()):
        control('native_monotonic_valid', **evidence)
    # Cross-machine wall-clock bounds diagnose transport lag. They cannot replace
    # the native Stopwatch and may widen due to clock adjustment or shell startup.
    # Qualify flow identity separately from the exact-port SYN/FIN packet evidence.
    try:
        after_clock = clock_bracket()
        for item in timings:
            slots_epoch = datetime.datetime.fromisoformat(item['slots'].replace('Z', '+00:00')).timestamp()
            assessment, low, high = timing_assessment(before_clock, after_clock, slots_epoch, item['connected'], item['connect_end'])
            control('clock_diagnostic', cycle=item['cycle'], assessment=assessment,
                    connect_earliest_guest_epoch=item['connected'] + low,
                    connect_latest_guest_epoch=item['connect_end'] + high if item['connect_end'] is not None else None)
    except Exception as error:
        control('clock_diagnostic', assessment='inconclusive', error_type=type(error).__name__)
    emit('PASS native monotonic deadlines and host readers; packet flow identity requires its separate capture check')


if __name__ == '__main__':
    main()
