"""Verify one complete prepared release before upload/refresh. No identities printed."""
import argparse
import csv
import hashlib
import json
from pathlib import Path


def verify(folder):
    manifest = json.loads((folder / 'manifest.json').read_text())
    if manifest['format'] != 2:
        raise ValueError('Preparation format 2 required; regenerate with the managed identity key.')
    names = [f['name'] for f in manifest['files']]
    actual = {p.name for p in folder.iterdir() if p.suffix.lower() in ('.csv', '.tsv')}
    if len(names) != len(set(names)) or actual != set(names):
        raise ValueError('Missing, duplicate or stale prepared files.')
    for entry in manifest['files']:
        name = entry['name']
        if Path(name).name != name:
            raise ValueError('Manifest names must be plain filenames.')
        content = (folder / name).read_bytes()
        if len(content) != entry['bytes'] or hashlib.sha256(content).hexdigest() != entry['sha256']:
            raise ValueError('File does not match manifest checksum.')
        with (folder / name).open(encoding='utf-8-sig', newline='') as stream:
            rows = list(csv.DictReader(stream, delimiter='\t' if name.endswith('.tsv') else ','))
        if len(rows) != entry['rows']:
            raise ValueError('Row count does not match manifest.')
    return len(names)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('folder', type=Path)
    args = parser.parse_args()
    print('Verified prepared files:', verify(args.folder))
