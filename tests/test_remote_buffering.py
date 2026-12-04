"""Bounded audio GET recovery, cancelled retries, and real muted mpv playback."""
import io
import json
import socket
import ssl
import struct
import subprocess
import threading
import time
import unittest
import urllib.error
import urllib.request
import wave
from http.client import IncompleteRead
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from tls_fixture import serve_tls
from unittest.mock import patch

from test_backend import Player, FakeMpv, Jellyfin, song
from stream_proxy import StreamProxy, transient_error


class Server:
    def __init__(self, test, respond):
        self.requests = []
        owner = self
        class Handler(BaseHTTPRequestHandler):
            def log_message(self, *args): pass
            def do_GET(self):
                owner.requests.append(dict(self.headers))
                try: respond(self, len(owner.requests))
                except (BrokenPipeError, ConnectionResetError): pass
        self.server = ThreadingHTTPServer(('127.0.0.1', 0), Handler)
        self.url = serve_tls(test, self.server) + '/audio'
        threading.Thread(target=self.server.serve_forever, daemon=True).start()
    def close(self):
        self.server.shutdown(); self.server.server_close()


def body(handler, payload, start=0, tag='"same-file"', truncated=False):
    handler.send_response(206 if handler.headers.get('Range') else 200)
    handler.send_header('Content-Type', 'audio/wav')
    handler.send_header('Content-Length', str(len(payload) - start))
    if tag: handler.send_header('ETag', tag)
    if handler.headers.get('Range'):
        handler.send_header('Content-Range', f'bytes {start}-{len(payload)-1}/{len(payload)}')
    handler.end_headers()
    data = payload[start:]
    handler.wfile.write(data[:len(data)//2] if truncated else data)
    handler.wfile.flush(); handler.close_connection = True


class TransportTests(unittest.TestCase):
    def relay(self, respond):
        server = Server(self, respond); self.addCleanup(server.close)
        proxy = StreamProxy(); proxy.retry_delay = .01; self.addCleanup(proxy.close)
        url = proxy.stream(server.url, {'Authorization': 'private-token'})
        return server, proxy, url

    def test_truncated_transfer_resumes_exact_bytes_without_credential_leak(self):
        payload = bytes(range(256)) * 1024
        def respond(h, n):
            start = int(h.headers.get('Range', 'bytes=0-').split('=')[1].split('-')[0])
            body(h, payload, start, truncated=n == 1)
        server, proxy, url = self.relay(respond)
        with urllib.request.urlopen(url, timeout=3) as response: self.assertEqual(response.read(), payload)
        self.assertEqual(len(server.requests), 2)
        self.assertEqual(server.requests[1]['Range'], f'bytes={len(payload)//2}-{len(payload)-1}')
        self.assertEqual(server.requests[1]['If-Range'], '"same-file"')
        self.assertTrue(all(r['Authorization'] == 'private-token' for r in server.requests))
        self.assertNotIn('private-token', url)
        self.assertIsNone(proxy.failure())

    def test_transient_status_budget_and_success(self):
        for succeed in (False, True):
            def respond(h, n):
                if n < 3 or not succeed: h.send_error(503)
                else: body(h, b'complete')
            server, proxy, url = self.relay(respond)
            if succeed:
                with urllib.request.urlopen(url, timeout=3) as response: self.assertEqual(response.read(), b'complete')
                self.assertIsNone(proxy.failure())
            else:
                with self.assertRaises(urllib.error.HTTPError) as caught: urllib.request.urlopen(url, timeout=3)
                caught.exception.close()
                self.assertIs(proxy.failure(), True)
            self.assertEqual(len(server.requests), 3)

    def test_permanent_errors_redirects_and_certificates_never_retry(self):
        for status in (401, 403, 404, 416, 302):
            def respond(h, n):
                h.send_response(status); h.send_header('Location', '/do-not-follow'); h.end_headers()
            server, proxy, url = self.relay(respond)
            with self.assertRaises(urllib.error.HTTPError) as caught: urllib.request.urlopen(url, timeout=3)
            caught.exception.close()
            self.assertEqual(len(server.requests), 1)
            self.assertIs(proxy.failure(), False)
        error = urllib.error.URLError(ssl.SSLCertVerificationError('certificate failure'))
        self.assertFalse(transient_error(error))
        server, proxy, url = self.relay(lambda h, n: None)
        opener = urllib.request.build_opener()
        with patch('stream_proxy.urllib.request.build_opener') as factory:
            factory.return_value.open.side_effect = error
            with self.assertRaises(urllib.error.HTTPError) as caught: opener.open(url, timeout=3)
            caught.exception.close()
            self.assertEqual(factory.return_value.open.call_count, 1)
        self.assertIs(proxy.failure(), False)

    def test_entity_change_invalid_ranges_and_unvalidated_partial_bytes_stop(self):
        payload = b'a' * 128000
        for failure in ('changed', 'wrong-range', 'no-validator'):
            def respond(h, n):
                if failure == 'wrong-range' and n > 1:
                    body(h, payload, 0)
                else:
                    body(h, payload, len(payload)//2 if n > 1 else 0,
                         tag=None if failure == 'no-validator' else '"changed"' if n > 1 else '"same-file"',
                         truncated=n == 1)
            server, proxy, url = self.relay(respond)
            with urllib.request.urlopen(url, timeout=3) as response:
                with self.assertRaises(IncompleteRead) as caught: response.read()
            self.assertEqual(caught.exception.partial, payload[:len(payload)//2])
            self.assertIs(proxy.failure(), False)
            self.assertEqual(len(server.requests), 1 if failure == 'no-validator' else 2)

    def test_new_engine_can_enforce_the_previous_entity(self):
        server, proxy, url = self.relay(lambda h, n: body(h, b'old', tag='"new"'))
        url = proxy.stream(server.url, {}, expected=(3, '"old"'))
        with self.assertRaises(urllib.error.HTTPError) as caught: urllib.request.urlopen(url, timeout=3)
        caught.exception.close()
        self.assertEqual(len(server.requests), 1); self.assertIs(proxy.failure(), False)

    def test_close_cancels_backoff_and_retired_route_does_not_poison_new_track(self):
        requested = threading.Event()
        def respond(h, n): requested.set(); h.send_error(503)
        server, proxy, url = self.relay(respond); proxy.retry_delay = .2
        def read():
            try: urllib.request.urlopen(url, timeout=2).read()
            except OSError: pass
        thread = threading.Thread(target=read); thread.start()
        self.assertTrue(requested.wait(1))
        proxy.stream(server.url, {})
        thread.join(1)
        self.assertFalse(thread.is_alive()); self.assertEqual(len(server.requests), 1)
        self.assertIsNone(proxy.failure()); self.assertLessEqual(len(proxy.entities), 2)


class Timer:
    instances = []
    def __init__(self, delay, function):
        self.delay, self.function = delay, function; self.instances.append(self)
    def start(self): pass
    def cancel(self): pass
    def fire(self): self.function()  # Deliberately fire even cancelled callbacks.


class RecoveryMpv(FakeMpv):
    def __init__(self, callback):
        super().__init__(callback); self.callback = callback; self.failure = None
    def remote_failure(self): return self.failure
    def remote_entity(self): return (123456, '"original"')


class PlaybackTests(unittest.TestCase):
    def setUp(self):
        self.events = []; self.p = Player(self.events.append, RecoveryMpv)
        self.p.client = Jellyfin('https://example.invalid'); self.p.client.user = 'u'; self.p.client.token = 'secret'
        self.p.songs = [song(0), song(1)]
        self.p.handle({'cmd': 'replace_play', 'ids': ['0', '1']})
        self.timer = patch('backend.threading.Timer', Timer); self.timer.start(); self.addCleanup(self.timer.stop)
        request = patch.object(Jellyfin, 'request', return_value={})
        request.start(); self.addCleanup(request.stop)
        Timer.instances = []
        def close(): self.p.client = None; self.p.close()
        self.addCleanup(close)
    def interrupt(self):
        self.p.mpv.failure = True
        self.p.event({'event': 'end-file', 'reason': 'error'})
        return Timer.instances[-1]

    def test_buffering_and_user_pause_are_independent(self):
        self.p.handle({'cmd': 'visibility', 'visible': True})
        self.assertTrue(self.p.buffering())
        self.assertFalse(self.p.mpv.meter_enabled)
        self.p.event({'event': 'file-loaded'}); self.assertFalse(self.p.buffering())
        self.assertTrue(self.p.mpv.meter_enabled)
        self.p.event({'event': 'property-change', 'name': 'paused-for-cache', 'data': True})
        self.assertTrue(self.p.buffering()); self.assertFalse(self.p.paused)
        self.assertFalse(self.p.mpv.meter_enabled)
        self.p.handle({'cmd': 'pause'}); self.assertTrue(self.p.paused); self.assertFalse(self.p.buffering())
        self.p.event({'event': 'file-loaded'}); self.assertTrue(self.p.paused)
        self.p.handle({'cmd': 'pause'}); self.assertTrue(self.p.buffering())
        self.p.event({'event': 'property-change', 'name': 'paused-for-cache', 'data': False})
        self.assertFalse(self.p.buffering())
        self.assertTrue(any(e.get('buffering') is True for e in self.events))

    def test_exactly_two_recoveries_hold_position_identity_and_entity(self):
        self.p.position = 42; queue = list(self.p.queue)
        for attempt in (1, 2):
            old = self.p.mpv; timer = self.interrupt()
            self.assertEqual(self.p.remote_recoveries, attempt); self.assertTrue(self.p.buffering())
            old.callback({'event': 'property-change', 'name': 'time-pos', 'data': 0})
            self.assertEqual(self.p.position, 42)
            timer.fire()
            self.assertIsNot(self.p.mpv, old); self.assertEqual(self.p.mpv.start, 42)
            self.assertEqual(self.p.mpv.expected_remote_entity, (123456, '"original"'))
            old.callback({'event': 'engine-exited'}); self.assertFalse(self.p.idle)
        self.p.mpv.failure = True; self.p.event({'event': 'end-file', 'reason': 'eof'})
        self.assertIsNone(self.p.mpv); self.assertTrue(self.p.paused)
        self.assertTrue(self.p.session_pending); self.assertEqual(self.p.position, 42)
        self.assertEqual(self.p.queue, queue); self.assertEqual(len(Timer.instances), 2)
        self.assertNotIn('secret', json.dumps(self.events))
        self.p.handle({'cmd': 'pause'}); self.assertEqual(self.p.mpv.start, 42)

    def test_commands_and_account_changes_beat_delayed_recovery(self):
        commands = ({'cmd': 'pause'}, {'cmd': 'stop'}, {'cmd': 'next'}, {'cmd': 'seek', 'seconds': 20},
                    {'cmd': 'prepare_update', 'request': 1}, {'cmd': 'replace_play', 'ids': ['1']},
                    {'cmd': 'clear'}, {'cmd': 'remove', 'keys': [self.p.queue[0]['key']]}, {'cmd': 'logout'})
        for command in commands:
            with self.subTest(command=command['cmd']):
                if not self.p.queue:
                    self.p.client = Jellyfin('https://example.invalid'); self.p.client.user = 'u'
                    self.p.songs = [song(0), song(1)]; self.p.handle({'cmd': 'add', 'ids': ['0', '1']})
                self.p.handle({'cmd': 'play', 'index': 0}); self.p.position = 12
                if command['cmd'] == 'remove': command = dict(command, keys=[self.p.queue[0]['key']])
                timer = self.interrupt()
                self.p.handle(command)
                state = (self.p.mpv, self.p.index, self.p.position, self.p.paused, self.p.idle)
                timer.fire()
                self.assertEqual((self.p.mpv, self.p.index, self.p.position, self.p.paused, self.p.idle), state)
                self.assertFalse(self.p.remote_waiting)

    def test_pausing_retry_and_resuming_never_autoplays_behind_the_user(self):
        self.p.position = 31; old = self.p.mpv; timer = self.interrupt()
        self.p.handle({'cmd': 'pause'}); timer.fire()
        old.callback({'event': 'file-loaded'})
        self.assertTrue(self.p.paused); self.assertIsNone(self.p.mpv)
        self.p.handle({'cmd': 'seek', 'seconds': 17})
        self.assertTrue(self.p.paused); self.assertEqual(self.p.mpv.start, 17)
        self.assertIn(('set_property', 'pause', True), self.p.mpv.commands)

    def test_initial_engine_observations_cannot_replace_held_position_or_pause(self):
        self.p.position = 24; self.p.play(self.p.index, resume=True, autoplay=False)
        for name, value in (('idle-active', True), ('pause', False), ('time-pos', 0), ('duration', 0)):
            self.p.event({'event': 'property-change', 'name': name, 'data': value})
        self.assertEqual(self.p.position, 24); self.assertTrue(self.p.paused)
        self.assertFalse(self.p.idle); self.assertEqual(self.p.duration, 180)

    def test_append_reorder_preserve_pending_recovery_and_close_cancels_it(self):
        self.p.position = 42; key = self.p.queue[0]['key']; timer = self.interrupt()
        self.p.handle({'cmd': 'add', 'ids': ['1']})
        self.p.handle({'cmd': 'move', 'index': 0, 'delta': 1})
        timer.fire()
        self.assertEqual(self.p.queue[self.p.index]['key'], key)
        self.assertEqual(self.p.mpv.start, 42)
        timer = self.interrupt(); self.p.client = None; self.p.close(); timer.fire()
        self.assertIsNone(self.p.mpv); self.assertFalse(self.p.remote_waiting)


class NativePlaybackTests(unittest.TestCase):
    def test_real_mpv_delayed_initial_audio_pause_and_midstream_resumption(self):
        audio = io.BytesIO()
        with wave.open(audio, 'wb') as wav:
            wav.setnchannels(1); wav.setsampwidth(2); wav.setframerate(8000)
            wav.writeframes(struct.pack('<h', 1000) * 8000 * 8)
        payload = audio.getvalue(); gate = threading.Event(); started = threading.Event()
        def respond(h, n):
            if n == 1: started.set(); gate.wait(15)
            start = int(h.headers.get('Range', 'bytes=0-').split('=')[1].split('-')[0])
            body(h, payload, start, truncated=n == 1)
        server = Server(self, respond); self.addCleanup(server.close)
        events = []; p = Player(events.append); p.client = Jellyfin(server.url.rsplit('/', 1)[0])
        p.client.token = 'secret'; p.client.user = 'u'; p.songs = [dict(song(0), duration=8)]
        real = subprocess.Popen
        try:
            with patch('backend.subprocess.Popen', side_effect=lambda args, **kw: real(args + ['--ao=null'], **kw)), patch.object(StreamProxy, 'retry_delay', .01):
                p.handle({'cmd': 'replace_play', 'ids': ['0']})
                self.assertTrue(started.wait(2)); self.assertTrue(p.buffering())
                time.sleep(12)
                self.assertTrue(p.buffering()); self.assertFalse(p.paused)
                p.handle({'cmd': 'pause'}); gate.set()
                deadline = time.monotonic() + 5
                while not p.file_loaded and time.monotonic() < deadline: time.sleep(.02)
                self.assertTrue(p.file_loaded); self.assertTrue(p.paused); self.assertLess(p.position, .1)
                p.handle({'cmd': 'pause'})
                deadline = time.monotonic() + 4
                while p.position < .3 and time.monotonic() < deadline: time.sleep(.02)
                self.assertGreater(p.position, .3); self.assertFalse(p.paused)
                self.assertFalse(any(e.get('type') == 'error' for e in events))
                self.assertGreaterEqual(len(server.requests), 2)
                self.assertNotIn('secret', ' '.join(p.mpv.proc.args))
                p.client = None
                p.close()
        finally:
            gate.set(); p.client = None; p.close()

    def test_real_mpv_rebuilds_after_exhausted_get_retries_and_keeps_restore_position(self):
        audio = io.BytesIO()
        with wave.open(audio, 'wb') as wav:
            wav.setnchannels(1); wav.setsampwidth(2); wav.setframerate(8000)
            wav.writeframes(struct.pack('<h', 1000) * 8000 * 9)
        payload = audio.getvalue()
        def respond(h, n):
            if n <= 3: h.send_error(503)
            else:
                start = int(h.headers.get('Range', 'bytes=0-').split('=')[1].split('-')[0])
                body(h, payload, start)
        server = Server(self, respond); self.addCleanup(server.close)
        events = []; p = Player(events.append); p.client = Jellyfin(server.url.rsplit('/', 1)[0])
        p.client.token = 'secret'; p.client.user = 'u'; p.songs = [dict(song(0), duration=9)]
        real = subprocess.Popen
        try:
            with patch('backend.subprocess.Popen', side_effect=lambda args, **kw: real(args + ['--ao=null'], **kw)), patch.object(StreamProxy, 'retry_delay', .01):
                p.handle({'cmd': 'add', 'ids': ['0']})
                p.index, p.position, p.session_pending = 0, 4, True
                p.handle({'cmd': 'play', 'index': 0}); old = p.mpv
                deadline = time.monotonic() + 7
                while time.monotonic() < deadline and not (p.mpv is not old and p.position > 4.2): time.sleep(.02)
                self.assertIsNot(p.mpv, old)
                trace = [(e.get('position'), e.get('paused'), e.get('idle'), e.get('buffering')) for e in events if e.get('type') == 'state']
                self.assertGreater(p.position, 4.2, (len(server.requests), p.remote_recoveries, trace, [e for e in events if e.get('type') == 'error']))
                self.assertEqual(p.remote_recoveries, 1)
                self.assertEqual(p.index, 0); self.assertEqual(len(p.queue), 1)
                self.assertTrue(any(e.get('buffering') and e.get('position') == 4 for e in events))
                self.assertFalse(any(e.get('type') == 'error' for e in events))
                p.client = None; p.close()
        finally:
            p.client = None; p.close()
