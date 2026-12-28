"""Read the pinned release request. A verification request cannot enable upload."""
import hashlib
import json
import os
from pathlib import Path
import re

HERE = Path(__file__).resolve().parent


def read_request(folder=HERE):
    data = json.loads((folder / 'request.json').read_text(encoding='utf-8'))
    if data.get('mode') not in ('verify', 'publish'):
        raise ValueError('Choose verify or publish')
    for key in ['commit', 'tree']:
        if not re.fullmatch('[0-9a-f]{40}', data[key]):
            raise ValueError('Invalid ' + key)
    if not re.fullmatch('[0-9]{8}-[0-9]{6}', data['version']):
        raise ValueError('Invalid version')
    if data['checks_sha256'] != hashlib.sha256((folder / 'checks.txt').read_bytes()).hexdigest():
        raise ValueError('Test list changed. Regenerate request.json with preflight.py.')
    return data


if __name__ == '__main__':
    request = read_request()
    with open(os.environ['GITHUB_OUTPUT'], 'a', encoding='utf-8') as out:
        for field in ['mode', 'commit', 'tree', 'version']:
            print(f'{field}={request[field]}', file=out)
