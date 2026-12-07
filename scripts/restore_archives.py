"""Restore large published data and bitstreams from lossless gzip archives."""
import argparse
import gzip
import hashlib
import json
from pathlib import Path
import tempfile

ROOT = Path(__file__).resolve().parents[1]

def digest(path):
    value = hashlib.sha256()
    with path.open('rb') as handle:
        for block in iter(lambda: handle.read(1024 * 1024), b''):
            value.update(block)
    return value.hexdigest()

def inside_repo(relative):
    """Reject archive metadata that would write outside the cloned repository."""
    path = (ROOT / relative).resolve()
    if not path.is_relative_to(ROOT):
        raise ValueError(f'Path escapes repository: {relative}')
    return path

def restore(entry):
    destination = inside_repo(entry['original_path'])
    archive = inside_repo(entry['published_path'])
    if destination.exists():
        if digest(destination) == entry['original_sha256']:
            return False
        raise ValueError(f'Existing file differs; preserve your edits before restoring: {destination}')
    destination.parent.mkdir(parents=True, exist_ok=True)
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(dir=destination.parent, delete=False) as output:
            temporary = Path(output.name)
            with gzip.open(archive, 'rb') as source:
                for block in iter(lambda: source.read(1024 * 1024), b''):
                    output.write(block)
        if temporary.stat().st_size != entry['original_bytes'] or digest(temporary) != entry['original_sha256']:
            raise ValueError(f'Archive integrity check failed: {archive}')
        # Only replace the new temporary file after its complete integrity check.
        temporary.replace(destination)
        temporary = None
        return True
    finally:
        if temporary is not None:
            temporary.unlink(missing_ok=True)

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--list', action='store_true', help='List archived original filenames without restoring.')
    args = parser.parse_args()
    inventory = json.loads((ROOT / 'publication_inventory.json').read_text(encoding='utf-8'))
    entries = [entry for entry in inventory['files'] if entry.get('compressed')]
    if args.list:
        for entry in entries:
            print(entry['original_path'])
        return
    count = sum(restore(entry) for entry in entries)
    print(f'Restored {count} archived files; matching existing files were preserved.')

if __name__ == '__main__':
    main()
