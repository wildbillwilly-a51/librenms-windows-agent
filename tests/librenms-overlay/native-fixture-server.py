"""Synthetic Checkmk endpoint and control API. Use only on an isolated test network."""
import json, socketserver, threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

lock = threading.Lock()
payloads = {}

class Control(BaseHTTPRequestHandler):
    def do_POST(self):
        size = int(self.headers.get('Content-Length', '0'))
        if size > 16 * 1024 * 1024:
            self.send_error(413)
            return
        values = json.loads(self.rfile.read(size))
        with lock:
            payloads.clear()
            payloads.update(values)
        self.send_response(200)
        self.end_headers()
        self.wfile.write(b'{"windows_agent_isolated_fixture":true}')
    def log_message(self, *_): pass

class Agent(socketserver.BaseRequestHandler):
    def handle(self):
        with lock:
            value = payloads.get(str(self.server.server_address[1]), '')
        if isinstance(value, dict):
            value = '<<<check_mk>>>\nVersion: synthetic\nAgentOS: windows\n' + ''.join(
                '<<<' + name + '>>>\n' + body + '\n' for name, body in value.items())
        self.request.sendall(value.encode())

class Server(socketserver.ThreadingTCPServer):
    allow_reuse_address = True

for port in [6556, 6557]:
    server = Server(('0.0.0.0', port), Agent)
    threading.Thread(target=server.serve_forever, daemon=True).start()
ThreadingHTTPServer(('0.0.0.0', 6559), Control).serve_forever()
