"""Save instrumentation or emit a focused apply_patch for a pinned OFF fixture.

The source checkout is never written by this tool. Apply the emitted patch only
after the previous Godot process has exited; restore before candidate validation.
"""
import argparse
import difflib
import hashlib
import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BASE = '91f719e5ec7442c00c9dfd886175e564451d5c02'
COMMITS = ['d00438a62', 'd7f427670', 'b1f90ecce', 'f782c17ff']


def git(*args):
    return subprocess.check_output(['git', '-C', str(ROOT), *args]).decode('utf-8')


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('mode', choices=['snapshot', 'restore', 'before_plain'] + COMMITS)
    parser.add_argument('--snapshot', type=Path, required=True)
    parser.add_argument('--fixtures', type=Path, required=True)
    args = parser.parse_args()
    if args.mode == 'snapshot':
        paths = set(git('diff', '--name-only', '--', 'godot/scripts').splitlines())
        for commit in COMMITS:
            paths.update(git('diff', '--name-only', commit+'^', commit, '--', 'godot/scripts').splitlines())
        paths = sorted(path for path in paths if path.endswith('.gd'))
        hashes = {}
        for path in paths:
            data = (ROOT / path).read_bytes()
            destination = args.snapshot / path
            destination.parent.mkdir(parents=True, exist_ok=True)
            destination.write_bytes(data)
            hashes[path] = hashlib.sha256(data).hexdigest()
        (args.snapshot / 'paths.json').write_text(json.dumps(paths), encoding='utf-8')
        (args.snapshot / 'manifest.json').write_text(json.dumps({'base': BASE, 'sha256': hashes}, indent=2), encoding='utf-8')
        print(f'FB23_R1_SOURCE_SNAPSHOT_OK paths={len(paths)}')
    else:
        patch = ['*** Begin Patch']
        for path in json.loads((args.snapshot / 'paths.json').read_text('utf-8')):
            current = (ROOT / path).read_text('utf-8')
            if args.mode == 'restore' or path == 'godot/scripts/core/battle_scene_drawer.gd':
                desired = (args.snapshot / path).read_text('utf-8')
            elif args.mode in COMMITS and (args.fixtures / args.mode / path).exists():
                desired = (args.fixtures / args.mode / path).read_text('utf-8')
            else:
                desired = git('show', BASE+':'+path)
            if current == desired:
                continue
            delta = list(difflib.unified_diff(current.splitlines(), desired.splitlines(), n=3, lineterm=''))[2:]
            patch.append('*** Update File: '+str(ROOT / path))
            patch.extend('@@' if line.startswith('@@ ') else line for line in delta)
        patch.append('*** End Patch')
        print('\n'.join(patch))
