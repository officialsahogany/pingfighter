"""Hydrate declared imports from a matching donor without launching an importer."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil


def digest(path, text=False):
    data = path.read_bytes()
    if text:
        data = data.replace(b'\r\n', b'\n')
    return hashlib.sha256(data).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--project', type=Path, required=True)
    parser.add_argument('--donor', type=Path, required=True)
    parser.add_argument('--report', type=Path, required=True)
    parser.add_argument('--max-gib', type=float, default=16)
    parser.add_argument('--apply', action='store_true')
    parser.add_argument('--metadata-only', action='store_true')
    args = parser.parse_args()
    project, donor = args.project.resolve(), args.donor.resolve()
    if project == donor:
        raise ValueError('The donor must remain read-only')
    receipt = {'project': str(project), 'donor': str(donor), 'applied': args.apply,
               'matched': 0, 'mismatch': [], 'missing': [], 'artifacts': [], 'bytes': 0}
    for imp in project.rglob('*.import'):
        if '.godot' in imp.relative_to(project).parts:
            continue
        source = Path(str(imp)[:-7])
        donor_imp = donor / imp.relative_to(project)
        donor_source = donor / source.relative_to(project)
        if not donor_imp.is_file() or not donor_source.is_file() or not source.is_file():
            receipt['mismatch'].append(str(imp.relative_to(project)))
            continue
        import_sha = digest(imp, True)
        source_sha = digest(source)
        if import_sha != digest(donor_imp, True) or source_sha != digest(donor_source):
            receipt['mismatch'].append(str(imp.relative_to(project)))
            continue
        receipt['matched'] += 1
        declared = set(re.findall(r'res://(\.godot/imported/[^"\r\n]+)', imp.read_text(encoding='utf-8')))
        metadata = set()
        for artifact in declared:
            match = re.match(r'(.+?-[0-9a-f]{32})', artifact)
            if match:
                metadata.add(match[1] + '.md5')
        declared = metadata if args.metadata_only else declared | metadata
        for artifact in sorted(declared):
            src, dst = donor / artifact, project / artifact
            if not src.is_file():
                receipt['missing'].append(artifact)
                continue
            size = src.stat().st_size
            sha = digest(src)
            if dst.is_file() and dst.stat().st_size == size and digest(dst) == sha:
                continue
            receipt['bytes'] += size
            receipt['artifacts'].append({'path': artifact, 'bytes': size, 'sha256': sha,
                                         'source_sha256': source_sha, 'import_sha256_lf': import_sha})
    if receipt['bytes'] > args.max_gib * 1024 ** 3:
        raise ValueError(f"Planned cache exceeds {args.max_gib} GiB: {receipt['bytes']} bytes")
    if args.apply:
        for item in receipt['artifacts']:
            src, dst = donor / item['path'], project / item['path']
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(src, dst)
            if digest(dst) != item['sha256'] or digest(src) != item['sha256']:
                raise ValueError(f"Cache changed during copy: {item['path']}")
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(receipt, ensure_ascii=False, indent=2), encoding='utf-8')
    print(json.dumps({k: v for k, v in receipt.items() if k not in ('artifacts', 'missing', 'mismatch')}))
    print(f"artifacts={len(receipt['artifacts'])} missing={len(receipt['missing'])} mismatch={len(receipt['mismatch'])}")


if __name__ == '__main__':
    main()
