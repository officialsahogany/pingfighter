"""Produce a cache-only removal manifest; never removes or rewrites project files."""
import argparse
import ctypes
import hashlib
import json
import os
from pathlib import Path
import re
import stat as stat_module
import subprocess
import time

TEXT_SUFFIXES = {'.import', '.gd', '.tscn', '.tres', '.godot', '.gdshader'}

def sha(path):
    h = hashlib.sha256()
    with open(path, 'rb') as stream:
        for block in iter(lambda: stream.read(2**20), b''):
            h.update(block)
    return h.hexdigest()

def physical(path):
    path = Path(os.path.abspath(path))
    for parent in (path, *path.parents):
        if parent.is_symlink() or parent.is_junction():
            raise ValueError(f'Reparse point rejected: {parent}')
    return path

def prefix(name):
    match = re.match(r'^(.*-[0-9a-f]{32})(?:\.|$)', name)
    return match.group(1) if match else ''

def inventory(project):
    project = physical(project)
    refs, owners, guards = set(), {}, []
    def checked_entry(path):
        attributes = path.lstat()
        if stat_module.S_ISLNK(attributes.st_mode) or getattr(attributes, 'st_file_attributes', 0) & 0x400:
            raise ValueError(f'Reparse point rejected: {path}')
    for directory, folders, files in os.walk(project, followlinks=False):
        checked_entry(Path(directory))
        folders[:] = [f for f in folders if f not in {'.godot', '.git'}]
        # Skipping linked source folders could silently hide a live reference.
        for folder in folders:
            checked_entry(Path(directory, folder))
        for name in files:
            path = Path(directory, name)
            if path.suffix not in TEXT_SUFFIXES:
                continue
            # Ancestors are validated when traversed, and the project ancestry
            # is checked at both ends. Avoid re-reading every ancestor per file.
            checked_entry(path)
            data = path.read_bytes()
            guards.append({'path': str(path), 'sha256': hashlib.sha256(data).hexdigest()})
            text = data.decode('utf-8-sig', 'replace')
            declared = re.findall(r'res://\.godot/imported/([^"\r\n]+)', text)
            refs.update(declared)
            if path.suffix == '.import':
                for output in declared:
                    key = prefix(output)
                    if key:
                        refs.add(key + '.md5')
                        owners[key] = str(path)[:-7]
    guards.sort(key=lambda g: g['path'].lower())
    physical(project)
    signature = hashlib.sha256(json.dumps(guards, sort_keys=True).encode()).hexdigest()
    return refs, owners, guards, signature

def head(project):
    result = subprocess.run(['git', '--no-optional-locks', '-c', 'safe.directory=' + str(project.parent),
                             '-C', str(project), 'rev-parse', 'HEAD'], capture_output=True, timeout=30)
    if result.returncode:
        raise ValueError('Cannot verify project HEAD')
    return result.stdout.decode().strip()

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--project', required=True)
    parser.add_argument('--donor')
    parser.add_argument('--manifest', required=True)
    parser.add_argument('--min-age-minutes', type=int, default=60)
    parser.add_argument('--verify', action='store_true')
    args = parser.parse_args()
    if os.name == 'nt':
        ctypes.windll.kernel32.SetPriorityClass(ctypes.windll.kernel32.GetCurrentProcess(), 0x4000)
    project = physical(args.project)
    if not (project / 'project.godot').is_file():
        raise ValueError('Expected a Godot project root')
    cache = physical(project / '.godot' / 'imported')
    refs, owners, guards, signature = inventory(project)
    if args.verify:
        old = json.loads(Path(args.manifest).read_text(encoding='utf-8-sig'))
        if str(project).lower() != old['project'].lower() or signature != old['guard_signature'] or head(project) != old['head']:
            raise ValueError('Project HEAD or resource references changed; rebuild manifest')
        for entry in old['files']:
            if entry['name'] in refs:
                raise ValueError('Candidate acquired a current reference')
            proof = entry['recovery']
            if proof['kind'] == 'identical_donor':
                if proof['sha256'] != entry['sha256'] or os.path.normcase(proof['path']) == os.path.normcase(entry['path']):
                    raise ValueError('Invalid identical donor proof')
            elif proof['kind'] == 'current_source_and_import':
                if owners.get(prefix(entry['name'])) != proof['path']:
                    raise ValueError('Recovery source is not the current import owner')
            else:
                raise ValueError('Unknown recovery proof kind')
        print('CACHE_MANIFEST_REFERENCES: ok')
        return
    donor = physical(args.donor) if args.donor else None
    files, excluded = [], []
    hash_cache = {}
    def digest(path):
        if str(path) not in hash_cache:
            hash_cache[str(path)] = sha(path)
        return hash_cache[str(path)]
    for entry in sorted(cache.iterdir()):
        physical(entry)
        if not entry.is_file() or entry.name in refs:
            continue
        stat = entry.stat()
        reason = None
        proof = None
        if time.time() - stat.st_mtime < args.min_age_minutes * 60:
            reason = 'recently_modified'
        elif donor and (donor / entry.name).is_file():
            other = physical(donor / entry.name)
            if other.stat().st_size == stat.st_size and digest(other) == digest(entry):
                proof = {'kind': 'identical_donor', 'path': str(other), 'sha256': digest(other)}
        if not reason and not proof:
            source = owners.get(prefix(entry.name))
            if source and Path(source).is_file() and Path(source).stat().st_size > 0:
                physical(source)
                with open(source, 'rb') as stream:
                    is_pointer = stream.read(64).startswith(b'version https://git-lfs.github.com/spec/v1')
                if not is_pointer:
                    proof = {'kind': 'current_source_and_import', 'path': source, 'sha256': digest(source)}
        if reason or not proof:
            excluded.append({'name': entry.name, 'bytes': stat.st_size, 'reason': reason or 'no_recovery_proof'})
            continue
        files.append({'name': entry.name, 'path': str(entry), 'bytes': stat.st_size,
                      'mtime_ns': stat.st_mtime_ns, 'sha256': digest(entry), 'recovery': proof})
    manifest = {'schema': 1, 'project': str(project), 'cache': str(cache), 'head': head(project),
                'created_utc_epoch': time.time(), 'guard_signature': signature, 'guards': guards,
                'referenced_count': len(refs), 'files': files, 'excluded': excluded,
                'candidate_bytes': sum(f['bytes'] for f in files)}
    # Fail if source/code/import references changed while hashes were read.
    if inventory(project)[3] != signature:
        raise ValueError('Project references changed during audit; retry')
    Path(args.manifest).write_text(json.dumps(manifest, indent=2), encoding='utf-8')
    print(json.dumps({'manifest': args.manifest, 'files': len(files), 'candidate_GiB': round(manifest['candidate_bytes']/2**30, 3), 'excluded': len(excluded)}))

if __name__ == '__main__':
    main()
