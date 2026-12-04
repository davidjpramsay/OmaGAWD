"""Transport policy for Jellyfin credentials and public radio destinations."""
import ipaddress
import urllib.parse


class HttpsRequired(ValueError):
    def __init__(self):
        super().__init__('Jellyfin requires an HTTPS server URL with a trusted certificate. '
                         'Set up HTTPS on Jellyfin or a reverse proxy, then sign in with the https:// address.')


def require_https(url):
    if not isinstance(url, str) or any(c.isspace() or ord(c) < 32 or ord(c) == 127 for c in url) or '\\' in url:
        raise HttpsRequired()
    try:
        parsed = urllib.parse.urlsplit(url)
        port = parsed.port
    except ValueError:
        raise HttpsRequired() from None
    if (parsed.scheme != 'https' or not parsed.hostname or parsed.username is not None
            or parsed.password is not None or '#' in url or port == 0):
        raise HttpsRequired()
    return parsed


_IPV6_UNICAST = ipaddress.ip_network('2000::/3')
_TUNNEL_PREFIXES = (ipaddress.ip_network('2002::/16'), ipaddress.ip_network('2001::/32'))


def public_address(address):
    if not address.is_global or address.is_multicast or address.is_reserved:
        return False
    if address.version == 4:
        return True
    # Exclude mapped addresses, NAT64 and IPv6 transition tunnels whose
    # embedded IPv4 destination may not satisfy this policy.
    return address in _IPV6_UNICAST and not any(address in prefix for prefix in _TUNNEL_PREFIXES)
