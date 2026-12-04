"""Loopback audio relay: credentials never enter mpv or follow redirects."""
import secrets
import errno
import http.client
import re
import socket
import ssl
import threading
import urllib.error
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from network_policy import require_https
from radio_library import stream_url
from radio_transport import open_radio


RETRY_STATUSES = frozenset((408, 429, 500, 502, 503, 504))
MAX_MEDIA_BYTES = 1024**4


class StreamFailure(OSError):
    def __init__(self, transient=False):
        self.transient = transient


def transient_error(error):
    if isinstance(error, StreamFailure): return error.transient
    if isinstance(error, urllib.error.HTTPError): return error.code in RETRY_STATUSES
    if isinstance(error, urllib.error.URLError): return transient_error(error.reason)
    if isinstance(error, ssl.SSLError): return False
    return isinstance(error, (TimeoutError, ConnectionError, socket.gaierror,
                              http.client.IncompleteRead)) or (
        isinstance(error, OSError) and error.errno in (
            errno.ENETDOWN, errno.ENETUNREACH, errno.EHOSTUNREACH, errno.ETIMEDOUT,
            errno.ECONNRESET, errno.ECONNREFUSED, errno.ECONNABORTED, errno.EPIPE))


def response_extent(response):
    """Validate response framing before forwarding bytes or resuming a range."""
    raw = response.headers.get('Content-Length')
    if len(response.headers.get_all('Content-Length', [])) > 1 or response.headers.get('Content-Encoding', 'identity') != 'identity': raise StreamFailure()
    if raw is not None and (not raw.isascii() or not raw.isdecimal()): raise StreamFailure()
    length = int(raw) if raw is not None else None
    if length is not None and length > MAX_MEDIA_BYTES: raise StreamFailure()
    if response.status == 206:
        match = re.fullmatch(r'bytes ([0-9]+)-([0-9]+)/([0-9]+)', response.headers.get('Content-Range', ''))
        if not match: raise StreamFailure()
        start, end, total = map(int, match.groups())
        if not 0 <= start <= end < total <= MAX_MEDIA_BYTES: raise StreamFailure()
        if length is not None and length != end - start + 1: raise StreamFailure()
        return start, end, total
    if response.status != 200: raise StreamFailure()
    return 0, length - 1 if length is not None else None, length


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


class LimitedHTTPServer(ThreadingHTTPServer):
    max_connections = 8
    client_timeout = 10

    def __init__(self, *args, **kwargs):
        self.slots = threading.BoundedSemaphore(self.max_connections)
        self.clients = set()
        self.clients_lock = threading.Lock()
        super().__init__(*args, **kwargs)

    def process_request(self, request, address):
        if not self.slots.acquire(blocking=False):
            self.shutdown_request(request)
            return
        request.settimeout(self.client_timeout)
        with self.clients_lock:
            self.clients.add(request)
        try:
            super().process_request(request, address)
        except Exception:
            with self.clients_lock:
                self.clients.discard(request)
            self.slots.release()
            self.shutdown_request(request)
            raise

    def process_request_thread(self, request, address):
        try:
            super().process_request_thread(request, address)
        finally:
            with self.clients_lock:
                self.clients.discard(request)
            self.slots.release()

    def server_close(self):
        with self.clients_lock:
            clients = list(self.clients)
        for client in clients:
            try:
                client.shutdown(socket.SHUT_RDWR)
            except OSError:
                pass
        super().server_close()


class StreamProxy:
    retry_delay = 1.0
    max_retries = 2
    def __init__(self):
        self.route = None
        self.next_route = None
        self.closed = False
        self.stopping = threading.Event()
        self.failures = {}
        self.entities = {}
        self.failure_lock = threading.Lock()
        self.upstreams = {}
        self.upstreams_lock = threading.Lock()
        owner = self

        class Handler(BaseHTTPRequestHandler):
            def log_message(self, *args):
                pass

            def do_HEAD(self):
                self.relay(head=True)

            def do_GET(self):
                self.relay()

            def relay(self, head=False):
                route = next((r for r in (owner.route, owner.next_route) if r and self.path == r[0]), None)
                if not route:
                    self.send_error(404)
                    return
                if route[3]:
                    self.relay_radio(route, head)
                    return
                headers = dict(route[2], **{'Accept-Encoding': 'identity'})
                for name in ('Range', 'If-Range'):
                    if self.headers.get(name):
                        headers[name] = self.headers[name]
                sent, attempts, started = 0, 0, False
                extent, validator = None, None
                live = lambda: not owner.closed and (owner.route is route or owner.next_route is route)
                while live():
                    response = None
                    try:
                        if sent:
                            if extent is None or extent[1] is None or not validator: raise StreamFailure()
                            headers['Range'] = f'bytes={extent[0] + sent}-{extent[1]}'
                            headers['If-Range'] = validator
                        request = urllib.request.Request(route[1], headers=headers, method='HEAD' if head else 'GET')
                        response = urllib.request.build_opener(NoRedirect).open(request, timeout=20)
                        sock = getattr(getattr(getattr(response, 'fp', None), 'raw', None), '_sock', None)
                        with owner.upstreams_lock:
                            if not live(): return
                            owner.upstreams[response] = sock
                        current = response_extent(response)
                        tag = response.headers.get('ETag')
                        if not tag or tag.startswith('W/'): tag = response.headers.get('Last-Modified')
                        owner.validate_entity(route, (current[2], tag))
                        requested = headers.get('Range')
                        if requested:
                            match = re.fullmatch(r'bytes=([0-9]+)-([0-9]*)', requested)
                            if not match or current[0] != int(match[1]): raise StreamFailure()
                            # A zero-offset full response is safe on the initial request only.
                            if response.status != 206 and (sent or current[0] != 0): raise StreamFailure()
                            if match[2] and current[1] != min(int(match[2]), (current[2] or 0) - 1): raise StreamFailure()
                        if sent:
                            if (current[0], current[1], current[2]) != (extent[0] + sent, extent[1], extent[2]) or tag != validator:
                                raise StreamFailure()
                        else:
                            extent, validator = current, tag
                        if not started:
                            self.send_response(response.status)
                            for name in ('Content-Type', 'Content-Length', 'Content-Range', 'Accept-Ranges', 'ETag', 'Last-Modified'):
                                if response.headers.get(name): self.send_header(name, response.headers[name])
                            self.end_headers(); started = True
                        if head: return
                        while live():
                            chunk = response.read1(64 * 1024)
                            if not chunk:
                                if extent[1] is not None and sent != extent[1] - extent[0] + 1:
                                    raise StreamFailure(True)
                                return
                            if extent[1] is not None and sent + len(chunk) > extent[1] - extent[0] + 1: raise StreamFailure()
                            try: self.wfile.write(chunk)
                            except OSError: return  # The consumer sought/stopped; never reconnect it.
                            sent += len(chunk)
                    except (OSError, ValueError, http.client.HTTPException) as exc:
                        transient = transient_error(exc)
                        if isinstance(exc, urllib.error.HTTPError): exc.close()
                        if not live(): return
                        # Never splice bytes without a stable entity validator.
                        retry = transient and (not sent or (validator and extent and extent[1] is not None))
                        if retry and attempts < owner.max_retries:
                            attempts += 1
                        else:
                            owner.mark_failure(route, bool(retry))
                            if not started:
                                status = exc.code if isinstance(exc, urllib.error.HTTPError) and exc.code in (401, 403, 404, 416) else 502
                                try: self.send_error(status)
                                except OSError: pass
                            return
                    finally:
                        if response is not None:
                            with owner.upstreams_lock: owner.upstreams.pop(response, None)
                            response.close()
                    # Bounded backoff checks route ownership without holding the player lock.
                    for _ in range(20 * attempts):
                        if not live() or owner.stopping.wait(owner.retry_delay / 20): return

            def relay_radio(self, route, head):
                response = connection = None
                started = False
                try:
                    response, connection = open_radio(route[1], 'HEAD' if head else 'GET', owner.stopping)
                    sock = getattr(getattr(response.fp, 'raw', None), '_sock', None)
                    with owner.upstreams_lock:
                        if owner.closed or owner.route is not route: return
                        owner.upstreams[response] = sock
                    self.send_response(200)
                    for name in ('Content-Type', 'icy-metaint', 'icy-name', 'icy-genre'):
                        value = response.getheader(name)
                        if value and len(value) <= 1024 and all(ord(c) >= 32 and ord(c) != 127 for c in value):
                            if name != 'icy-metaint' or (value.isascii() and value.isdecimal()
                                                        and len(value) <= 8 and 0 < int(value) <= 16 * 1024**2):
                                self.send_header(name, value)
                    self.end_headers()
                    started = True
                    if not head:
                        while not owner.closed and owner.route is route:
                            chunk = response.read1(64 * 1024)
                            if not chunk: break
                            self.wfile.write(chunk)
                except (OSError, ValueError, http.client.HTTPException) as exc:
                    if not started and not owner.closed:
                        try: self.send_error(403 if isinstance(exc, ValueError) else 502)
                        except OSError: pass
                finally:
                    if response is not None:
                        with owner.upstreams_lock: owner.upstreams.pop(response, None)
                        response.close()
                    if connection is not None: connection.close()

        self.server = LimitedHTTPServer(('127.0.0.1', 0), Handler)
        self.thread = threading.Thread(target=lambda: self.server.serve_forever(poll_interval=.05), daemon=True)
        self.thread.start()

    def stream(self, url, headers, expected=None):
        require_https(url)
        return self._stream(url, headers, expected)

    def radio_stream(self, url):
        return self._stream(stream_url(url), {}, radio=True)

    def _stream(self, url, headers, expected=None, radio=False):
        path = '/' + secrets.token_hex(24)
        self.route = (path, url, dict(headers), radio)
        self.next_route = None
        with self.failure_lock:
            self.failures.clear()
            self.entities = {path: expected} if expected else {}
        return f'http://127.0.0.1:{self.server.server_port}{path}'

    def prefetch(self, url, headers):
        require_https(url)
        path = '/' + secrets.token_hex(24)
        self.next_route = (path, url, dict(headers), False)
        with self.failure_lock:
            self.failures = {k: v for k, v in self.failures.items() if self.route and k == self.route[0]}
            self.entities = {k: v for k, v in self.entities.items() if self.route and k == self.route[0]}
        return f'http://127.0.0.1:{self.server.server_port}{path}'

    def advance(self):
        self.route, self.next_route = self.next_route, None
        with self.failure_lock:
            self.failures = {k: v for k, v in self.failures.items() if self.route and k == self.route[0]}
            self.entities = {k: v for k, v in self.entities.items() if self.route and k == self.route[0]}

    def validate_entity(self, route, entity):
        with self.failure_lock:
            if self.closed or not (self.route is route or self.next_route is route): raise StreamFailure()
            old = self.entities.get(route[0])
            if old is not None and old != entity: raise StreamFailure()
            self.entities[route[0]] = entity

    def entity(self):
        with self.failure_lock: return self.entities.get(self.route[0]) if self.route else None

    def mark_failure(self, route, transient):
        with self.failure_lock:
            if not self.closed and (self.route is route or self.next_route is route):
                self.failures[route[0]] = self.failures.get(route[0], True) and transient

    def failure(self):
        with self.failure_lock: return self.failures.get(self.route[0]) if self.route else None

    def close(self):
        self.route = None
        self.next_route = None
        with self.upstreams_lock:
            self.closed = True
            self.stopping.set()
            upstream_sockets = list(self.upstreams.values())
        # Interrupt blocked upstream reads before closing their buffered streams.
        for upstream in upstream_sockets:
            if upstream:
                try: upstream.shutdown(socket.SHUT_RDWR)
                except OSError: pass
        self.server.shutdown()
        self.server.server_close()
        self.thread.join(timeout=2)
