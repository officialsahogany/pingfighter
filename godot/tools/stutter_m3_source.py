"""Freeze an explicit base plus uncommitted M3 source; never call it committed."""
import argparse
import hashlib
import json
import os
import pathlib
import subprocess
import time

EXACT_HASH_SUFFIXES = {'.gd', '.gdshader', '.tscn', '.tres', '.godot', '.cfg', '.import', '.uid', '.ps1', '.py', '.json'}
_last_lane_check = 0.0


def check_lane():
    global _last_lane_check
    now = time.monotonic()
    if now - _last_lane_check < 1:
        return
    _last_lane_check = now
    flag = pathlib.Path('D:/tmp/stutter_audit_0902/LANE_BUSY.flag')
    if flag.exists() and flag.read_text(encoding='utf-8-sig').strip() != os.environ.get('PINGFIGHTER_MEASUREMENT_LANE_TOKEN', ''):
        raise ValueError('foreign measurement lane; source hashing stopped')


def digest(path):
    h = hashlib.sha256()
    with path.open('rb') as f:
        while block := f.read(4 * 1024 * 1024):
            check_lane()
            h.update(block)
    return h.hexdigest()


def git(repo, *args):
    return subprocess.check_output(['git', '-C', str(repo), *args]).decode('utf-8').strip()


def source_paths(repo):
    raw = subprocess.check_output(['git', '-C', str(repo), 'ls-files', '-z', '--cached', '--others', '--exclude-standard', '--', 'godot'])
    return sorted(set(p.decode('utf-8') for p in raw.split(b'\0') if p))


def verify(repo, receipt):
    if git(repo, 'rev-parse', 'HEAD') != receipt['base_head']:
        raise ValueError('candidate base HEAD changed')
    if git(repo, 'diff', '--cached', '--name-only'):
        raise ValueError('candidate index changed')
    paths = source_paths(repo)
    expected = {f['path']: f for f in receipt['files']}
    # Godot may materialize UID metadata. It is admitted only when included
    # in a fresh freeze BEFORE all formal legs, never silently during a leg.
    if paths != sorted(expected):
        raise ValueError('source path set changed: ' + str(sorted(set(paths) ^ set(expected))[:12]))
    for relative in paths:
        check_lane()
        path, row = repo / relative, expected[relative]
        stat = path.stat()
        if path.suffix in EXACT_HASH_SUFFIXES or stat.st_size != row['size'] or stat.st_mtime_ns != row['mtime_ns']:
            if digest(path) != row['sha256']:
                raise ValueError('source hash changed: ' + relative)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode', choices=['freeze', 'verify'])
    parser.add_argument('--repo', type=pathlib.Path, required=True)
    parser.add_argument('--receipt', type=pathlib.Path, required=True)
    parser.add_argument('--previous-receipt', type=pathlib.Path, help='Reuse unchanged large-asset hashes from a completed prior freeze; all code is rehashed')
    args = parser.parse_args()
    repo = args.repo.resolve()
    if args.mode == 'verify':
        receipt = json.loads(args.receipt.read_text(encoding='utf-8-sig'))
        verify(repo, receipt)
        print('M3_SOURCE_VERIFIED files=' + str(len(receipt['files'])), flush=True)
        return
    if args.receipt.exists():
        raise ValueError('never overwrite a source freeze')
    if git(repo, 'diff', '--cached', '--name-only'):
        raise ValueError('index must be empty before freeze')
    head = git(repo, 'rev-parse', 'HEAD')
    previous = {}
    previous_hash = None
    if args.previous_receipt:
        previous_hash = hashlib.sha256(args.previous_receipt.read_bytes()).hexdigest()
        prior = json.loads(args.previous_receipt.read_text(encoding='utf-8-sig'))
        if prior.get('source_kind') != 'base_plus_uncommitted_hash_frozen_candidate' or prior.get('base_head') != head or pathlib.Path(prior['repository']).resolve() != repo:
            raise ValueError('prior source freeze does not belong to this base and repository')
        previous = {row['path']: row for row in prior['files']}
    rows = []
    reused = 0
    for relative in source_paths(repo):
        check_lane()
        path = repo / relative
        stat = path.stat()
        old = previous.get(relative)
        if old and path.suffix not in EXACT_HASH_SUFFIXES and stat.st_size == old['size'] and stat.st_mtime_ns == old['mtime_ns']:
            sha256 = old['sha256']
            reused += 1
        else:
            sha256 = digest(path)
        rows.append({'path': relative, 'sha256': sha256, 'size': stat.st_size, 'mtime_ns': stat.st_mtime_ns})
    receipt = {'schema': 1, 'source_kind': 'base_plus_uncommitted_hash_frozen_candidate',
               'base_head': head, 'branch': git(repo, 'branch', '--show-current'),
               'repository': str(repo), 'files': rows,
               'previous_receipt': str(args.previous_receipt) if args.previous_receipt else None,
               'previous_receipt_sha256': previous_hash, 'reused_unchanged_asset_hashes': reused,
               'scoped_status': git(repo, 'status', '--short', '--', 'godot'),
               'patch_sha256': hashlib.sha256(subprocess.check_output(['git', '-C', str(repo), 'diff', '--binary', '--', 'godot'])).hexdigest()}
    verify(repo, receipt)
    args.receipt.parent.mkdir(parents=True, exist_ok=True)
    args.receipt.write_text(json.dumps(receipt, indent=2) + '\n', encoding='utf-8')
    print('M3_SOURCE_FROZEN files=%d receipt=%s' % (len(rows), args.receipt), flush=True)


if __name__ == '__main__':
    main()
