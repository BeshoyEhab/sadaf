#!/usr/bin/env python3
"""Hermetic fake portal server for tests/captive_portal_probe_test.sh.

Usage: fake_portal_server.py <online|no-content|redirect|redirect-no-location|html|error500> [--tls <cert> <key>]

Binds 127.0.0.1:0 and prints the chosen port on its first stdout line, then
serves canned responses. No external network access, no sudo.

`redirect-no-location` is the 3xx-without-Location classifier branch (the
probe must fall back to the probed URL); `error500` is a hard HTTP error
(must classify `unknown <url> 500`).

`--tls <cert> <key>` serves the same canned responses over HTTPS, so the
probe's https-first path can be tested hermetically (the test trusts the
fixture's self-signed cert through CURL_CA_BUNDLE). Without it the server
speaks plain HTTP, which also exercises the TLS-failure fallback.
"""
import ssl
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer

ONLINE_BODY = b"NetworkManager is online\n"
HTML_BODY = b"<html><body>Please sign in</body></html>"
ERROR_BODY = b"Internal server error\n"
REDIRECT_LOCATION = "http://portal.example.test/login"

if len(sys.argv) < 2:
    print("usage: fake_portal_server.py <online|no-content|redirect|"
          "redirect-no-location|html|error500> [--tls <cert> <key>]",
          file=sys.stderr)
    sys.exit(2)
MODE = sys.argv[1]
TLS_CERT = None
TLS_KEY = None
if len(sys.argv) >= 5 and sys.argv[2] == "--tls":
    TLS_CERT = sys.argv[3]
    TLS_KEY = sys.argv[4]
elif len(sys.argv) != 2:
    print("usage: fake_portal_server.py <mode> [--tls <cert> <key>]",
          file=sys.stderr)
    sys.exit(2)


class Handler(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        pass  # keep test output pristine

    def _respond(self, status, body=b"", ctype="text/plain", extra=()):
        self.send_response(status)
        if status != 204 and body:
            self.send_header("Content-Type", ctype)
        if status != 204:
            self.send_header("Content-Length", str(len(body)))
        for key, value in extra:
            self.send_header(key, value)
        self.end_headers()
        if body:
            self.wfile.write(body)

    def do_GET(self):
        if MODE == "online":
            self._respond(200, ONLINE_BODY, "text/plain")
        elif MODE == "no-content":
            self._respond(204)
        elif MODE == "redirect":
            self._respond(302, extra=[("Location", REDIRECT_LOCATION)])
        elif MODE == "redirect-no-location":
            # 3xx with no Location header: curl's %{redirect_url} is empty.
            self._respond(302)
        elif MODE == "html":
            self._respond(200, HTML_BODY, "text/html")
        elif MODE == "error500":
            self._respond(500, ERROR_BODY, "text/plain")
        else:
            self._respond(500, b"unknown mode\n")


server = HTTPServer(("127.0.0.1", 0), Handler)
if TLS_CERT:
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain(TLS_CERT, TLS_KEY)
    server.socket = context.wrap_socket(server.socket, server_side=True)
print(server.server_address[1], flush=True)
server.serve_forever()
