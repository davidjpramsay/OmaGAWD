"""A disposable, explicitly trusted TLS certificate for local HTTP fixtures."""
from functools import cache
from pathlib import Path
import ssl
import subprocess
import tempfile
from unittest.mock import patch


@cache
def certificate():
    directory = tempfile.TemporaryDirectory(prefix='omagawd-test-tls-')
    cert = Path(directory.name) / 'cert.pem'
    key = Path(directory.name) / 'key.pem'
    subprocess.run(['openssl', 'req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-days', '1',
                    '-keyout', str(key), '-out', str(cert), '-subj', '/CN=localhost',
                    '-addext', 'subjectAltName=DNS:localhost,DNS:radio.fixture.test,IP:127.0.0.1'],
                   check=True, capture_output=True, timeout=10)
    return directory, cert, key


def serve_tls(test, server, trust=True):
    _, cert, key = certificate()
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain(cert, key)
    server.socket = context.wrap_socket(server.socket, server_side=True)
    if trust:
        test.enterContext(patch.dict('os.environ', {'SSL_CERT_FILE': str(cert)}))
    return f'https://127.0.0.1:{server.server_port}'
