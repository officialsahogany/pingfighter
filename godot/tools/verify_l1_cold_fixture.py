"""Verify the private copied fixture's source/import linkage and record mutation evidence."""
import argparse
import hashlib
import json
import re
from pathlib import Path


def snapshot(receipt_path):
    receipt = json.loads(receipt_path.read_text(encoding='utf-8-sig'))
    project = Path(receipt['worktree']) / 'godot'
    cache = Path(receipt['private_imported'])
    records = json.loads((receipt_path.parent / 'fixture_import_records.json').read_text(encoding='utf8'))
    journal = receipt_path.parent / 'copied_fixture.jsonl'
    files, issues = {}, []
    for local, expected in [('assets', receipt.get('source_io_root')),
                            ('scripts', str(Path(receipt['runtime_source_io_root']) / 'scripts') if receipt.get('runtime_source_io_root') else None),
                            ('scenes', str(Path(receipt['runtime_source_io_root']) / 'scenes') if receipt.get('runtime_source_io_root') else None),
                            ('.godot/imported', str(cache))]:
        if expected and (project / local).resolve() != Path(expected).resolve():
            issues.append({'path': local, 'issue': 'private_physical_source_mismatch'})
    for line in journal.read_text(encoding='utf8').splitlines():
        row = json.loads(line)
        if row['kind'] == 'project_metadata':
            continue
        path = Path(row['destination'])
        stat = path.stat()
        if stat.st_size != row['bytes']:
            issues.append({'path': str(path), 'issue': 'copy_size_changed'})
        files[str(path)] = {'size': stat.st_size, 'mtime_ns': stat.st_mtime_ns, 'copied_sha256': row['sha256']}
    for row in records:
        config = project / row['path']
        if hashlib.sha256(config.read_bytes()).hexdigest() != row['import_sha256']:
            issues.append({'path': row['path'], 'issue': 'import_changed'})
        for name in row['md5_files']:
            stamp = cache / Path(name).name
            match = re.search(r'source_md5="([0-9a-f]+)"', stamp.read_text(encoding='utf8'))
            if not match or match[1] != row['source_md5']:
                issues.append({'path': name, 'issue': 'copied_source_cache_mismatch'})
    return {'files': files, 'issues': issues, 'source_import_count': len(records),
            'copy_journal_sha256': hashlib.sha256(journal.read_bytes()).hexdigest()}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--receipt', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--compare', type=Path)
    args = parser.parse_args()
    result = snapshot(args.receipt)
    if args.compare:
        before = json.loads(args.compare.read_text(encoding='utf8'))
        if before['files'] != result['files'] or before['copy_journal_sha256'] != result['copy_journal_sha256']:
            result['issues'].append({'issue': 'fixture_changed_during_leg'})
    args.output.write_text(json.dumps(result, indent=2), encoding='utf8')
    print('L1_COLD_FIXTURE', 'GREEN' if not result['issues'] else 'RED',
          'files', len(result['files']), 'imports', result['source_import_count'],
          'issues', len(result['issues']))
    if result['issues']:
        print(json.dumps(result['issues'][:20]))
    raise SystemExit(0 if not result['issues'] else 1)
