"""Exercise the credential and public-radio boundaries without external traffic."""
import ipaddress
import socket
import ssl
import threading
import unittest
import urllib.error
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from unittest.mock import Mock, patch

from backend import Jellyfin, Player
from radio_transport import open_radio, public_address
from stream_proxy import StreamProxy
from test_backend import FakeMpv, song
from tls_fixture import serve_tls


class JellyfinPolicyTests(unittest.TestCase):
    def test_http_login_and_saved_sign_in_make_no_request(self):
        url = 'http://127.0.0.1:8096/jellyfin'
        store, events = Mock(), []
        store.load.return_value = dict(url=url, username='u', token='test-token', user='id', device='d')
        player = Player(events.append, FakeMpv, store)
        self.addCleanup(player.close)
        queue = player.queue = [dict(song(1), key='track')]
        player.position = 45
        with patch('backend.urllib.request.build_opener') as opener:
            player.network(dict(cmd='login', url=url, username='u', password='test-password'), 0)
            player.network(dict(cmd='restore'), 0)
        opener.assert_not_called()
        store.clear.assert_not_called()
        self.assertIsNone(player.client)
        self.assertIs(player.queue, queue)
        self.assertEqual(player.position, 45)
        self.assertEqual([e['value'] for e in events if e['type'] == 'restore_retry'], [False])
        errors = [e['message'] for e in events if e['type'] == 'error']
        self.assertEqual(len(errors), 2)
        self.assertTrue(all('trusted certificate' in message for message in errors))
        self.assertNotIn('test-token', str(events))

    def test_plain_http_cannot_be_registered_for_current_or_prefetched_audio(self):
        relay = StreamProxy()
        self.addCleanup(relay.close)
        current = relay.stream('https://example.invalid/track', {'Authorization': 'fixture'})
        for register in (relay.stream, relay.prefetch):
            with self.assertRaisesRegex(ValueError, 'requires an HTTPS'):
                register('http://127.0.0.1:8096/audio', {'Authorization': 'fixture'})
        self.assertTrue(current.endswith(relay.route[0]))
        self.assertIsNone(relay.next_route)

    def test_untrusted_https_does_not_send_credentials(self):
        received = []
        class Handler(BaseHTTPRequestHandler):
            def do_POST(self):
                received.append(self.path)
                self.send_error(400)
        server = ThreadingHTTPServer(('127.0.0.1', 0), Handler)
        url = serve_tls(self, server, trust=False)
        threading.Thread(target=server.serve_forever, daemon=True).start()
        self.addCleanup(server.server_close)
        self.addCleanup(server.shutdown)
        with self.assertRaises(urllib.error.URLError) as error:
            Jellyfin(url).login('fixture-user', 'fixture-password')
        self.assertIsInstance(error.exception.reason, ssl.SSLCertVerificationError)
        self.assertEqual(received, [])


class RadioPolicyTests(unittest.TestCase):
    public_ip = '93.184.216.34'

    def setUp(self):
        self.requests = []
        self.redirects = {}
        owner = self
        class Handler(BaseHTTPRequestHandler):
            def log_message(self, *_): pass
            def do_GET(self):
                owner.requests.append((self.path, self.headers.get('Host'), self.headers.get('Authorization')))
                if self.path in owner.redirects:
                    self.send_response(302)
                    self.send_header('Location', owner.redirects[self.path])
                    self.end_headers()
                else:
                    self.send_response(200)
                    self.send_header('Content-Length', '5')
                    self.end_headers()
                    self.wfile.write(b'radio')
        self.server = ThreadingHTTPServer(('127.0.0.1', 0), Handler)
        self.addCleanup(self.server.server_close)
        self.stopping = threading.Event()
        self.dials = []

    def start(self):
        threading.Thread(target=self.server.serve_forever, daemon=True).start()
        self.addCleanup(self.server.shutdown)

    def route_fixture_dials(self):
        # Exercise a real socket and TLS handshake with no public traffic.
        connect = socket.socket.connect
        def dial(sock, address):
            self.assertEqual(address, (self.public_ip, self.server.server_port))
            self.dials.append(address)
            return connect(sock, self.server.server_address)
        self.enterContext(patch.object(socket.socket, 'connect', dial))

    def test_rejects_private_local_mapped_and_transition_addresses(self):
        for ip in ('127.0.0.1', '10.0.0.1', '169.254.169.254', '100.64.0.1', '224.0.0.1',
                   '::1', 'fe80::1', '::ffff:127.0.0.1', '64:ff9b::7f00:1', '2002:7f00:1::1'):
            with self.subTest(ip=ip):
                self.assertFalse(public_address(ipaddress.ip_address(ip)))
        self.assertTrue(public_address(ipaddress.ip_address('2606:4700:4700::1111')))
        self.assertTrue(public_address(ipaddress.ip_address(self.public_ip)))
        self.start()
        for host in ('127.0.0.1', 'localhost.'):
            with self.subTest(host=host), self.assertRaisesRegex(ValueError, 'public network address'):
                open_radio(f'http://{host}:{self.server.server_port}/direct', 'GET', self.stopping)
        self.assertEqual(self.requests, [])

    def test_rejects_mixed_public_and_private_dns_before_any_dial(self):
        with patch('radio_transport.resolve', return_value=[self.public_ip, '192.168.1.1']), \
             patch('radio_transport.socket.socket') as dial:
            with self.assertRaisesRegex(ValueError, 'public network address'):
                open_radio('http://example.invalid/radio', 'GET', self.stopping)
        dial.assert_not_called()

    def test_redirect_back_to_same_name_rechecks_dns_and_blocks_private_address(self):
        self.start()
        self.redirects['/redirect'] = '/would-be-private'
        self.route_fixture_dials()
        with patch('radio_transport.resolve', side_effect=[[self.public_ip], ['127.0.0.1']]) as resolve:
            with self.assertRaisesRegex(ValueError, 'public network address'):
                open_radio(f'http://radio.fixture.test:{self.server.server_port}/redirect', 'GET', self.stopping)
        self.assertEqual(resolve.call_count, 2)
        self.assertEqual(len(self.dials), 1)
        self.assertEqual([path for path, _, _ in self.requests], ['/redirect'])

    def test_pins_public_https_redirects_and_keeps_host_and_tls_verification(self):
        serve_tls(self, self.server)
        self.start()
        self.redirects['/redirect'] = '/audio'
        self.route_fixture_dials()
        with patch('radio_transport.resolve', return_value=[self.public_ip]) as resolve:
            url = f'https://radio.fixture.test:{self.server.server_port}/redirect'
            response, connection = open_radio(url, 'GET', self.stopping)
            try: self.assertEqual(response.read(), b'radio')
            finally: response.close(); connection.close()
            self.assertEqual(resolve.call_count, 2)
            self.assertEqual(len(self.dials), 2)
            with self.assertRaises(ssl.SSLCertVerificationError):
                open_radio(url.replace('radio.fixture.test', 'different.fixture.test'), 'GET', self.stopping)
        host = f'radio.fixture.test:{self.server.server_port}'
        self.assertEqual(self.requests, [('/redirect', host, None), ('/audio', host, None)])

    def test_saved_private_station_is_rejected_by_relay(self):
        self.start()
        relay = StreamProxy()
        self.addCleanup(relay.close)
        url = relay.radio_stream(f'http://127.0.0.1:{self.server.server_port}/saved')
        with self.assertRaises(urllib.error.HTTPError) as error:
            urllib.request.urlopen(url, timeout=3)
        self.assertEqual(error.exception.code, 403)
        error.exception.close()
        self.assertEqual(self.requests, [])
