"""Use the plugin manifest for both release checks and network client identity."""
import json
import re
from functools import cache
from pathlib import Path

VERSION = re.compile(r'(0|[1-9][0-9]{0,5})\.(0|[1-9][0-9]{0,5})\.(0|[1-9][0-9]{0,5})')


def version(value):
    if not isinstance(value, str) or not VERSION.fullmatch(value):
        raise ValueError('Invalid version')
    return tuple(map(int, value.split('.')))


def manifest_version(directory):
    with (Path(directory) / 'manifest.json').open(encoding='utf-8') as stream:
        manifest = json.load(stream)
    value = manifest.get('version') if isinstance(manifest, dict) else None
    version(value)
    return value


@cache
def current_version():
    # The backend outlives individual Jellyfin requests and radio searches.
    return manifest_version(Path(__file__).resolve().parent)
