"""Verify exact-port SYN/guest FIN identity separately from native runtime gates.

Accepts Ethernet IPv4 TCP classic pcap or enhanced-packet pcapng captures.
Only packet headers and controller socket metadata are examined. No wall clocks
are compared. Unsupported/truncated capture formats fail closed.
"""
import argparse
import ast
import hashlib
import json
import pathlib
import re
import socket
import struct


def require(condition, message):
    if not condition:
        raise ValueError(message)


def tcp_header(frame, linktype, port):
    ip = 0
    if linktype == 1:
        require(len(frame) >= 14, 'Truncated Ethernet header')
        kind = struct.unpack_from('!H', frame, 12)[0]
        ip = 14
        if kind == 0x8100:
            require(len(frame) >= 18, 'Truncated VLAN header')
            kind = struct.unpack_from('!H', frame, 16)[0]
            ip = 18
        if kind != 0x800:
            return None
    else:
        require(linktype in (101, 12), 'Unsupported capture link type')
    require(len(frame) >= ip + 20, 'Truncated IPv4 header')
    if frame[ip] >> 4 != 4 or frame[ip + 9] != 6:
        return None
    header_size = 4 * (frame[ip] & 15)
    require(header_size >= 20, 'Invalid IPv4 header size')
    # Fragmented traffic cannot establish a complete TCP flow identity here.
    require(struct.unpack_from('!H', frame, ip + 6)[0] & 0x3fff == 0, 'Fragmented TCP packet')
    tcp = ip + header_size
    require(len(frame) >= tcp + 14, 'Truncated TCP header')
    source, destination = struct.unpack_from('!HH', frame, tcp)
    if port not in (source, destination):
        return None
    return dict(source=socket.inet_ntoa(frame[ip + 12:ip + 16]),
                destination=socket.inet_ntoa(frame[ip + 16:ip + 20]),
                sourcePort=source, destinationPort=destination, flags=frame[tcp + 13])


def capture_packets(path, port=6556):
    data = pathlib.Path(path).read_bytes()
    require(len(data) >= 24, 'Capture is too short')
    rows = []
    def append(frame, linktype):
        row = tcp_header(frame, linktype, port)
        if row is not None:
            rows.append(row)
    classic = {b'\xd4\xc3\xb2\xa1': '<', b'\xa1\xb2\xc3\xd4': '>',
               b'\x4d\x3c\xb2\xa1': '<', b'\xa1\xb2\x3c\x4d': '>'}
    if data[:4] in classic:
        endian = classic[data[:4]]
        require(struct.unpack_from(endian + 'HH', data, 4) == (2, 4), 'Unsupported pcap version')
        linktype = struct.unpack_from(endian + 'I', data, 20)[0]
        offset = 24
        while offset < len(data):
            require(offset + 16 <= len(data), 'Truncated pcap record')
            length = struct.unpack_from(endian + 'I', data, offset + 8)[0]
            offset += 16
            require(offset + length <= len(data), 'Truncated pcap packet')
            append(data[offset:offset + length], linktype)
            offset += length
    else:
        require(data[:4] == b'\x0a\x0d\x0d\x0a', 'Unsupported capture format')
        offset, endian, interfaces = 0, None, []
        while offset < len(data):
            require(offset + 12 <= len(data), 'Truncated pcapng block')
            if data[offset:offset + 4] == b'\x0a\x0d\x0d\x0a':
                endian = {b'\x4d\x3c\x2b\x1a': '<', b'\x1a\x2b\x3c\x4d': '>'}.get(data[offset + 8:offset + 12])
                interfaces = []
            require(endian is not None, 'Missing pcapng section byte order')
            kind, length = struct.unpack_from(endian + 'II', data, offset)
            require(length >= 12 and length % 4 == 0 and offset + length <= len(data), 'Invalid pcapng block size')
            require(struct.unpack_from(endian + 'I', data, offset + length - 4)[0] == length, 'Mismatched pcapng block trailer')
            body = data[offset + 8:offset + length - 4]
            if kind == 1:
                require(len(body) >= 8, 'Truncated pcapng interface')
                interfaces.append(struct.unpack_from(endian + 'H', body)[0])
            elif kind == 6:
                require(len(body) >= 20, 'Truncated enhanced packet')
                interface, _, _, captured, _ = struct.unpack_from(endian + 'IIIII', body)
                require(interface < len(interfaces) and 20 + captured <= len(body), 'Invalid enhanced packet')
                append(body[20:20 + captured], interfaces[interface])
            else:
                require(kind not in (2, 3), 'Unsupported pcapng packet block')
            offset += length
    return rows


def socket_rows(text, cycle, kind):
    pattern = r'(?m)^CONTROL_SOCKET cycle=' + str(cycle) + r' kind=' + kind + r' local=(\([^\r\n]+?\))(?: remote=|\r?$)'
    rows = [ast.literal_eval(value) for value in re.findall(pattern, text)]
    require(all(isinstance(r, tuple) and len(r) == 2 and isinstance(r[1], int) and 0 < r[1] < 65536 for r in rows), 'Invalid controller endpoint')
    return rows


def verify(text, packets, port=6556):
    require('"event": "cycle_failure"' not in text, 'Controller recorded a cycle failure')
    proof = []
    previous_normal = -1
    for cycle in (1, 2):
        pending = socket_rows(text, cycle, 'pending')
        extras, normals = socket_rows(text, cycle, 'extra'), socket_rows(text, cycle, 'normal')
        require(len(pending) == 16 and len(set(pending)) == 16 and len(extras) == len(normals) == 1, 'Expected sixteen pending, one extra and one normal endpoint')
        extra, normal = extras[0][1], normals[0][1]
        ports = {row[1] for row in pending}
        require(len(ports) == 16 and extra not in ports and normal not in ports | {extra}, 'Controller ports overlap within a cycle')
        syn = lambda p: p['destinationPort'] == port and p['flags'] & 2 and not p['flags'] & 16
        normal_syn = [i for i, p in enumerate(packets) if syn(p) and p['sourcePort'] == normal]
        starts = [i for i, p in enumerate(packets) if syn(p) and p['sourcePort'] in ports]
        require(starts and normal_syn, 'Missing pending or normal SYN')
        first, last = min(starts), min(normal_syn)
        require(first > previous_normal, 'Capture cycle windows must be ordered and disjoint')
        # Compare full guest-side endpoints, not source ports from unrelated hosts.
        incoming = [p for p in packets[first:last] if syn(p)]
        require({p['sourcePort'] for p in incoming} == ports | {extra}, 'Unexpected or missing SYN flow')
        require(len({(p['source'], p['destination'], p['sourcePort']) for p in incoming}) == 17, 'Expected exactly seventeen unique incoming SYN flows')
        extra_syn = [i for i in range(first, last) if syn(packets[i]) and packets[i]['sourcePort'] == extra]
        require(extra_syn, 'Missing extra SYN')
        first_pending = [next(i for i in range(first, last) if syn(packets[i]) and packets[i]['sourcePort'] == p) for p in ports]
        require(max(first_pending) < extra_syn[0], 'Extra SYN preceded the sixteen pending SYNs')
        peer = packets[extra_syn[0]]
        flow = [i for i in range(extra_syn[0], last) if
                packets[i]['source'] == peer['destination'] and packets[i]['destination'] == peer['source'] and
                packets[i]['sourcePort'] == port and packets[i]['destinationPort'] == extra]
        fins = [i for i in flow if packets[i]['flags'] & 1]
        require(fins and not any(packets[i]['flags'] & 4 for i in flow), 'Extra needs a guest-sent FIN and no guest reset')
        require(extra_syn[0] < fins[0] < last, 'Guest FIN must precede normal SYN')
        proof.append(dict(cycle=cycle, uniqueSynFlowsBeforeNormal=17, extraPort=extra,
                          normalPort=normal, extraSynIndex=extra_syn[0], extraFinIndex=fins[0],
                          normalSynIndex=last, finDirection='guest-to-controller', guestResetCount=0))
        previous_normal = last
    return proof


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--controller-log', type=pathlib.Path, required=True)
    parser.add_argument('--capture', type=pathlib.Path, required=True)
    parser.add_argument('--agent-port', type=int, default=6556)
    args = parser.parse_args()
    text = args.controller_log.read_text(encoding='utf-8-sig')
    proof = verify(text, capture_packets(args.capture, args.agent_port), args.agent_port)
    print(json.dumps(dict(result='PASS packet identity only; native runtime gates remain separate',
                          controllerLogSha256=hashlib.sha256(args.controller_log.read_bytes()).hexdigest(),
                          captureSha256=hashlib.sha256(args.capture.read_bytes()).hexdigest(), cycles=proof), indent=2))


if __name__ == '__main__':
    main()
