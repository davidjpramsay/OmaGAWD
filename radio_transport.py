"""Connect radio streams to vetted addresses while preserving HTTP Host and TLS identity."""
import http.client
import ipaddress
import json
import os
import socket
import subprocess
import threading
import time
import urllib.parse

from bounded_process import run_bounded
from network_policy import public_address
from radio_library import stream_url

MAX_ADDRESSES = 32
MAX_REDIRECTS = 4
OPEN_TIMEOUT = 20
READ_TIMEOUT = 10
REDIRECT_STATUSES = (301, 302, 303, 307, 308)


def resolve(host, port, timeout, stopping):
    try:
        result = run_bounded(['/usr/bin/python3', '-B', os.path.abspath(__file__), host, str(port)],
                             limit=8192, timeout=min(4, timeout), cancel=stopping)
    except (ValueError, subprocess.SubprocessError) as exc:
        raise OSError('Could not resolve radio destination.') from exc
    if result.returncode: raise OSError('Could not resolve radio destination.')
    return json.loads(result.stdout)


def endpoints(host, port, timeout, stopping):
    try:
        literal = ipaddress.ip_address(host)
    except ValueError:
        addresses = resolve(host, port, timeout, stopping)
    else:
        addresses = [str(literal)]
    if not 1 <= len(addresses) <= MAX_ADDRESSES: raise ValueError('Invalid radio address list.')
    endpoints = []
    for value in addresses:
        address = ipaddress.ip_address(value)
        if not public_address(address):
            raise ValueError('Radio requires a public network address.')
        if address.version == 4:
            endpoints.append((socket.AF_INET, (str(address), port)))
        else:
            endpoints.append((socket.AF_INET6, (str(address), port, 0, 0)))
    return endpoints


def remaining(deadline, stopping):
    if stopping.is_set(): raise OSError('Radio request cancelled.')
    left = deadline - time.monotonic()
    if left <= 0: raise TimeoutError('Radio connection timed out.')
    return left


def interrupt(sock):
    if sock is not None:
        try: sock.shutdown(socket.SHUT_RDWR)
        except OSError: pass


class IcyResponse(http.client.HTTPResponse):
    # Some Shoutcast servers use an ICY status line with ordinary HTTP headers.
    def _read_status(self):
        original = self.fp
        class StatusReader:
            def readline(self, length):
                line = original.readline(length)
                return b'HTTP/1.0 ' + line[4:] if line == b'ICY 200 OK\r\n' else line
            def close(self):
                original.close()
        self.fp = StatusReader()
        try:
            return super()._read_status()
        finally:
            if self.fp is not None: self.fp = original


def request_radio(parsed, method, deadline, stopping):
    secure = parsed.scheme == 'https'
    port = parsed.port or (443 if secure else 80)
    host = parsed.hostname.encode('idna').decode('ascii')
    candidates = endpoints(host, port, remaining(deadline, stopping), stopping)
    factory = http.client.HTTPSConnection if secure else http.client.HTTPConnection
    connection = factory(host, port, timeout=min(READ_TIMEOUT, remaining(deadline, stopping)))
    connection.response_class = IcyResponse
    dialed = None
    expired = threading.Event()

    def abort():
        expired.set()
        interrupt(connection.sock)
        interrupt(dialed)

    def dial(_address, _timeout, _source_address):
        nonlocal dialed
        for index, (family, address) in enumerate(candidates):
            timeout = min(READ_TIMEOUT, remaining(deadline, stopping))
            dialed = socket.socket(family, socket.SOCK_STREAM)
            try:
                if expired.is_set(): raise TimeoutError('Radio connection timed out.')
                dialed.settimeout(timeout)
                dialed.connect(address)
                return dialed
            except OSError:
                dialed.close()
                if index + 1 == len(candidates): raise

    # Use the original hostname for Host, certificate verification and SNI.
    # Replace only the dial so the hostname cannot be resolved a second time.
    connection._create_connection = dial
    timer = threading.Timer(remaining(deadline, stopping), abort)
    timer.daemon = True
    timer.start()
    response = None
    try:
        target = urllib.parse.urlunsplit(('', '', parsed.path or '/', parsed.query, ''))
        target = urllib.parse.quote(target, safe="/?%:@!$&'()*+,;=[]")
        connection.request(method, target, headers={'Icy-MetaData': '1', 'Accept-Encoding': 'identity',
                                                   'User-Agent': 'OmaGAWD', 'Connection': 'close'})
        response = connection.getresponse()
        if expired.is_set(): raise TimeoutError('Radio connection timed out.')
        return response, connection
    except (OSError, ValueError, http.client.HTTPException):
        if response is not None: response.close()
        connection.close()
        if dialed is not None: dialed.close()
        raise
    finally:
        timer.cancel()


def open_radio(url, method, stopping):
    """Return an open response and its connection; the caller closes both."""
    deadline = time.monotonic() + OPEN_TIMEOUT
    for hop in range(MAX_REDIRECTS + 1):
        url = stream_url(url)
        response, connection = request_radio(urllib.parse.urlsplit(url), method, deadline, stopping)
        if response.status == 200 and response.getheader('Content-Encoding', 'identity').lower() == 'identity':
            return response, connection
        locations = response.headers.get_all('Location', [])
        response.close()
        connection.close()
        if response.status not in REDIRECT_STATUSES:
            raise ValueError('Invalid radio response.')
        if hop >= MAX_REDIRECTS or len(locations) != 1 or not locations[0].strip():
            raise ValueError('Invalid radio redirect.')
        url = urllib.parse.urljoin(url, locations[0])


if __name__ == '__main__':
    import sys
    # System DNS runs in an owned, time-limited helper. Only IP text crosses
    # stdout; the relay verifies every answer before using it.
    records = socket.getaddrinfo(sys.argv[1], int(sys.argv[2]), type=socket.SOCK_STREAM)
    addresses = list(dict.fromkeys(row[4][0] for row in records))
    if len(addresses) > MAX_ADDRESSES:
        raise SystemExit(1)
    print(json.dumps(addresses))
