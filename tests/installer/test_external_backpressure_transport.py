"""Offline checks for streamed WinRM output and fail-closed shell cleanup."""
import contextlib
import importlib.util
import io
import pathlib
import unittest

path = pathlib.Path(__file__).with_name('Invoke-ExternalBackpressure.py')
spec = importlib.util.spec_from_file_location('external_backpressure', path)
driver = importlib.util.module_from_spec(spec)
spec.loader.exec_module(driver)


class Protocol:
    def __init__(self, frames, fail=None):
        self.frames = iter(frames)
        self.calls = []
        self.fail = fail
        self.operation_timeout_sec = 60
        self.timeouts = []

    def open_shell(self):
        self.timeouts.append(('open', self.operation_timeout_sec))
        self.calls.append('open')
        return 'shell'

    def run_command(self, *args):
        self.timeouts.append(('run', self.operation_timeout_sec))
        self.calls.append('run')
        if self.fail == 'run':
            raise OSError('launch failed')
        return 'command'

    def get_command_output_raw(self, *args):
        self.timeouts.append(('receive', self.operation_timeout_sec))
        value = next(self.frames)
        if isinstance(value, Exception):
            raise value
        return value

    def cleanup_command(self, *args):
        self.timeouts.append(('cleanup', self.operation_timeout_sec))
        self.calls.append('cleanup')
        if self.fail == 'cleanup':
            raise OSError('cleanup failed')

    def close_shell(self, *args):
        self.timeouts.append(('close', self.operation_timeout_sec))
        self.calls.append('close')
        if self.fail == 'close':
            raise OSError('close failed')


class StreamingChecks(unittest.TestCase):
    def run_stream(self, protocol):
        stream = driver.NativeStream()
        with contextlib.redirect_stdout(io.StringIO()):
            result = stream.run(protocol, 'synthetic offline command')
        return stream, result

    def test_incremental_utf8_and_marker_boundaries(self):
        p = Protocol([(b'\xc3', b'', -1, False),
                      (b'\xa9\r\nSLOTS_FULL cycle=', b'', -1, False),
                      (b'1 utc=2026-01-01T00:00:00Z\r\n', b'', 0, True)])
        stream, result = self.run_stream(p)
        self.assertEqual(result.status_code, 0)
        self.assertTrue(stream.snapshot().startswith('\u00e9\r\n'))
        self.assertIsNotNone(driver.complete_marker(stream.snapshot(), 'SLOTS_FULL cycle=1'))
        self.assertEqual(p.calls, ['open', 'run', 'cleanup', 'close'])

    def test_exact_cycle_and_complete_stdout_line(self):
        self.assertIsNone(driver.complete_marker('SLOTS_FULL cycle=10\n', 'SLOTS_FULL cycle=1'))
        self.assertIsNone(driver.complete_marker('SLOTS_FULL cycle=1', 'SLOTS_FULL cycle=1'))
        self.assertIsNone(driver.complete_marker('prefix SLOTS_FULL cycle=1\n', 'SLOTS_FULL cycle=1'))

    def test_short_timeout_only_applies_to_receive(self):
        p = Protocol([(b'done\n', b'', 0, True)])
        self.run_stream(p)
        self.assertEqual(p.timeouts, [('open', 60), ('run', 60), ('receive', 2), ('cleanup', 60), ('close', 60)])
        self.assertEqual(p.operation_timeout_sec, 60)

    def test_stderr_cannot_supply_marker(self):
        stream, result = self.run_stream(Protocol([(b'ordinary\n', b'SLOTS_FULL cycle=1\n', 1, True)]))
        self.assertIsNone(driver.complete_marker(stream.snapshot(), 'SLOTS_FULL cycle=1'))
        self.assertEqual(result.status_code, 1)
        self.assertIn(b'SLOTS_FULL', result.std_err)

    def test_receive_timeout_is_not_completion(self):
        stream, result = self.run_stream(Protocol([driver.WinRMOperationTimeoutError(), (b'done\n', b'', 0, True)]))
        self.assertEqual(result.status_code, 0)
        self.assertEqual(stream.snapshot(), 'done\n')

    def test_missing_status_fails_and_cleans_up(self):
        p = Protocol([(b'done\n', b'', -1, True)])
        with self.assertRaises(RuntimeError):
            self.run_stream(p)
        self.assertEqual(p.calls[-2:], ['cleanup', 'close'])

    def test_receive_failure_fails_and_cleans_up(self):
        p = Protocol([OSError('receive failed')])
        with self.assertRaises(OSError):
            self.run_stream(p)
        self.assertEqual(p.calls[-2:], ['cleanup', 'close'])

    def test_cleanup_failure_still_closes_shell(self):
        p = Protocol([(b'done\n', b'', 0, True)], fail='cleanup')
        with self.assertRaises(OSError):
            self.run_stream(p)
        self.assertEqual(p.calls[-2:], ['cleanup', 'close'])

    def test_close_failure_is_not_a_pass(self):
        with self.assertRaises(OSError):
            self.run_stream(Protocol([(b'done\n', b'', 0, True)], fail='close'))

    def test_launch_failure_still_closes_shell(self):
        p = Protocol([], fail='run')
        with self.assertRaises(OSError):
            self.run_stream(p)
        self.assertEqual(p.calls, ['open', 'run', 'close'])

    def test_timing_inside_window(self):
        self.assertEqual(driver.timing_assessment((-0.1, 0.1), (-0.05, 0.05), 100, 101, 101)[0], 'inside-window')

    def test_late_connect_is_harness_invalid(self):
        self.assertEqual(driver.timing_assessment((-0.1, 0.1), (-0.05, 0.05), 100, 111, 111)[0], 'late-harness-connect')

    def test_uncertain_deadline_is_not_inside(self):
        self.assertEqual(driver.timing_assessment((-0.1, 0.1), (-0.1, 0.1), 100, 109.95, 109.95)[0], 'inconclusive-connect')

    def test_clock_disagreement_is_not_inside(self):
        self.assertEqual(driver.timing_assessment((0, 1), (2, 3), 100, 101, 101)[0], 'inconclusive-clock')

    def test_connect_end_bounds_completion(self):
        self.assertEqual(driver.timing_assessment((0, 0), (0, 0), 100, 109.9, 110.2)[0], 'inconclusive-connect')

    def test_marker_arrives_during_done_check(self):
        stream = driver.NativeStream()
        class Future:
            def done(self):
                stream.text = 'SLOTS_FULL cycle=1 utc=2026-01-01T00:00:00Z\r\n'
                return True
            def result(self):
                return type('Result', (), {'std_err': b''})()
        self.assertIn('SLOTS_FULL', driver.wait_for_marker(stream, Future(), 'SLOTS_FULL cycle=1', 1))

    def native_log(self):
        return ('SLOTS_FULL cycle=1 utc=2026-01-01T00:00:00Z elapsed_ms=1000\n'
                'SLOTS_FULL cycle=2 utc=2026-01-01T00:01:00Z elapsed_ms=60000\n'
                'FIXTURE_EVENT elapsed_ms=1200 kind=DEBUG Closed a connection because the concurrent client limit was reached.\n'
                'FIXTURE_EVENT elapsed_ms=60200 kind=DEBUG Closed a connection because the concurrent client limit was reached.\n'
                + ''.join('FIXTURE_EVENT elapsed_ms=100 kind=DEBUG Accepted connection from 192.0.2.1.\n' for _ in range(34)))

    def test_native_stopwatch_evidence(self):
        self.assertEqual([r['rejection_delay_ms'] for r in driver.native_monotonic_evidence(self.native_log())], [200, 200])

    def test_hardcoded_cycle_summary_cannot_supply_rejection(self):
        with self.assertRaises(RuntimeError):
            driver.native_monotonic_evidence(self.native_log().replace('kind=DEBUG Closed a connection', 'kind=INFO Closed a connection') + 'CYCLE 1 warnings=16 rejected=1\n')

    def test_late_native_rejection_is_not_a_pass(self):
        with self.assertRaises(RuntimeError):
            driver.native_monotonic_evidence(self.native_log().replace('elapsed_ms=60200', 'elapsed_ms=70200'))

    def test_invalid_native_event_counts_and_windows(self):
        base = self.native_log()
        accepted = 'FIXTURE_EVENT elapsed_ms=100 kind=DEBUG Accepted connection from 192.0.2.1.\n'
        variants = [base + accepted, base.replace(accepted, '', 1),
                    base + 'FIXTURE_EVENT elapsed_ms=1300 kind=DEBUG concurrent client limit\n',
                    base.replace('elapsed_ms=1200', 'elapsed_ms=900'),
                    base.replace('elapsed_ms=60200', 'elapsed_ms=1300'),
                    base.replace('elapsed_ms=60000', 'elapsed_ms=1100'),
                    base + 'SLOTS_FULL cycle=1 utc=2026-01-01T00:00:00Z elapsed_ms=1000\n',
                    base.replace('from 192.0.2.1.', 'from 192.0.2.2.', 1)]
        for text in variants:
            with self.subTest(text=text[-100:]), self.assertRaises(RuntimeError):
                driver.native_monotonic_evidence(text)


if __name__ == '__main__':
    unittest.main()
