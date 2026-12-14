import importlib.util
import pathlib
import socket
import struct
import tempfile
import unittest

spec = importlib.util.spec_from_file_location('capture', pathlib.Path(__file__).with_name('Verify-BackpressureCapture.py'))
capture = importlib.util.module_from_spec(spec)
spec.loader.exec_module(capture)


def frame(source=20000, destination=6556, flags=2):
    eth = bytes(12) + b'\x08\x00'
    ip = bytearray(20)
    ip[0], ip[9] = 0x45, 6
    ip[12:16], ip[16:20] = socket.inet_aton('192.0.2.1'), socket.inet_aton('192.0.2.2')
    tcp = bytearray(20)
    struct.pack_into('!HH', tcp, 0, source, destination)
    tcp[12], tcp[13] = 0x50, flags
    return eth + ip + tcp


def block(kind, body):
    body += bytes((-len(body)) % 4)
    size = len(body) + 12
    return struct.pack('<II', kind, size) + body + struct.pack('<I', size)


class CaptureTests(unittest.TestCase):
    def read_bytes(self, data):
        with tempfile.TemporaryDirectory() as directory:
            path = pathlib.Path(directory) / 'headers.pcap'
            path.write_bytes(data)
            return capture.capture_packets(path)

    def test_classic_orders_and_timestamp_variants(self):
        for magic, endian in [(b'\xd4\xc3\xb2\xa1', '<'), (b'\xa1\xb2\xc3\xd4', '>'),
                              (b'\x4d\x3c\xb2\xa1', '<'), (b'\xa1\xb2\x3c\x4d', '>')]:
            packet = frame()
            data = magic + struct.pack(endian + 'HHIIII', 2, 4, 0, 0, 64, 1)
            data += struct.pack(endian + 'IIII', 1, 0, len(packet), len(packet)) + packet
            with self.subTest(magic=magic):
                self.assertEqual(self.read_bytes(data)[0]['sourcePort'], 20000)

    def test_enhanced_packet_and_invalid_trailer(self):
        packet = frame()
        data = block(0x0a0d0d0a, struct.pack('<IHHq', 0x1a2b3c4d, 1, 0, -1))
        data += block(1, struct.pack('<HHI', 1, 0, 64))
        data += block(6, struct.pack('<IIIII', 0, 0, 0, len(packet), len(packet)) + packet)
        self.assertEqual(len(self.read_bytes(data)), 1)
        with self.assertRaises(ValueError):
            self.read_bytes(data[:-4] + bytes(4))

    def test_truncated_packet_and_unsupported_link(self):
        packet = frame()
        data = b'\xd4\xc3\xb2\xa1' + struct.pack('<HHIIII', 2, 4, 0, 0, 64, 1)
        data += struct.pack('<IIII', 1, 0, len(packet), len(packet)) + packet
        with self.assertRaises(ValueError):
            self.read_bytes(data[:-1])
        with self.assertRaises(ValueError):
            capture.tcp_header(packet, 99, 6556)

    def fixture(self):
        lines, packets = [], []
        def incoming(port):
            return dict(source='192.0.2.1', destination='192.0.2.2', sourcePort=port, destinationPort=6556, flags=2)
        for cycle in (1, 2):
            base = cycle * 10000
            for port in range(base, base + 16):
                lines.append("CONTROL_SOCKET cycle=%d kind=pending local=('192.0.2.1', %d) remote=('192.0.2.2', 6556)" % (cycle, port))
                packets.append(incoming(port))
            for kind, port in [('extra', base + 16), ('normal', base + 17)]:
                lines.append("CONTROL_SOCKET cycle=%d kind=%s local=('192.0.2.1', %d) remote=('192.0.2.2', 6556)" % (cycle, kind, port))
            packets.append(incoming(base + 16))
            packets.append(dict(source='192.0.2.2', destination='192.0.2.1', sourcePort=6556, destinationPort=base + 16, flags=17))
            packets.append(incoming(base + 17))
        return '\n'.join(lines) + '\n', packets

    def test_identity_and_retransmits(self):
        text, packets = self.fixture()
        packets.insert(1, dict(packets[0]))
        result = capture.verify(text, packets)
        self.assertEqual([r['finDirection'] for r in result], ['guest-to-controller'] * 2)

    def test_missing_reset_wrong_direction_late_and_foreign_flow_fail(self):
        text, packets = self.fixture()
        variants = [packets[:17] + packets[18:],
                    [dict(p, flags=4) if i == 17 else p for i, p in enumerate(packets)],
                    [dict(p, source='192.0.2.1', destination='192.0.2.2', sourcePort=10016, destinationPort=6556) if i == 17 else p for i, p in enumerate(packets)],
                    packets[:17] + [packets[18], packets[17]] + packets[19:],
                    packets[:5] + [dict(packets[4], source='192.0.2.99')] + packets[5:]]
        for bad in variants:
            with self.subTest(length=len(bad)), self.assertRaises(ValueError):
                capture.verify(text, bad)

    def test_duplicate_or_incomplete_controller_endpoints_fail(self):
        text, packets = self.fixture()
        for bad in [text + text.splitlines()[0] + '\n', text.replace('kind=extra', 'kind=unknown', 1),
                    text + 'CONTROL_TIME {"event": "cycle_failure"}\n']:
            with self.assertRaises(ValueError):
                capture.verify(bad, packets)

    def test_both_cycles_reject_fin_then_reset_fin_reset_and_wrong_syns(self):
        text, packets = self.fixture()
        for offset in (0, 19):
            fin = packets[offset + 17]
            variants = [packets[:offset + 18] + [dict(fin, flags=4)] + packets[offset + 18:],
                        [dict(p, flags=0x15) if i == offset + 17 else p for i, p in enumerate(packets)],
                        packets[:offset + 16] + packets[offset + 17:],
                        packets[:offset + 8] + [packets[offset + 16]] + packets[offset + 8:offset + 16] + packets[offset + 17:],
                        packets[:offset + 5] + [dict(packets[offset + 4], sourcePort=40000)] + packets[offset + 5:]]
            for bad in variants:
                with self.subTest(cycle=offset // 19 + 1, length=len(bad)), self.assertRaises(ValueError):
                    capture.verify(text, bad)

    def test_vlan_fragment_and_unsupported_pcapng_packets(self):
        packet = frame()
        vlan = packet[:12] + b'\x81\x00\x00\x01\x08\x00' + packet[14:]
        self.assertEqual(capture.tcp_header(vlan, 1, 6556)['sourcePort'], 20000)
        fragmented = bytearray(packet)
        fragmented[20:22] = b'\x20\x00'
        with self.assertRaises(ValueError):
            capture.tcp_header(fragmented, 1, 6556)
        header = block(0x0a0d0d0a, struct.pack('<IHHq', 0x1a2b3c4d, 1, 0, -1))
        for kind in (2, 3):
            with self.assertRaises(ValueError):
                self.read_bytes(header + block(kind, bytes(8)))


if __name__ == '__main__':
    unittest.main()
