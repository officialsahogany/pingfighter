"""Apply a completed, hash-verified preview without repeating its full scan.

Imports and source assets are revalidated, artifacts are checked before/after
copy, then production importer source checksums are copied by the M2 helper.
"""
import argparse
import json
import pathlib
import shutil

from prepare_stutter_m3_cache import check_environment, copy_metadata, digest, physical


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--plan', required=True, type=pathlib.Path)
    parser.add_argument('--receipt', required=True, type=pathlib.Path)
    args = parser.parse_args()
    if args.receipt.exists():
        raise ValueError('never overwrite a copy receipt')
    receipt = json.loads(args.plan.read_text(encoding='utf-8-sig'))
    source, target = pathlib.Path(receipt['source']), pathlib.Path(receipt['target'])
    if source == target or target.parent.name != 'bosspong_m3_loadout_03d23dc9d' or not receipt['allowed']:
        raise ValueError('wrong or unadmitted preview')
    physical(source)
    physical(target)
    check_environment(True)
    if shutil.disk_usage(target).free - receipt['additional_bytes'] - receipt['staging_bytes'] < 80 * 1024**3:
        raise ValueError('80 GiB reserve required')
    cache = target / '.godot/imported'
    cache.mkdir(parents=True, exist_ok=True)
    receipt.update(plan=str(args.plan), copied=0, copied_bytes=0, complete=False)
    verified = set()
    def save():
        args.receipt.write_text(json.dumps(receipt, indent=2) + '\n', encoding='utf-8')
    save()
    for index, row in enumerate(receipt['artifacts']):
        check_environment()
        relative = row['source_asset']
        if relative not in verified:
            if digest(target / relative) != row['source_sha256'] or digest(source / relative) != row['source_sha256']:
                raise ValueError('source changed after preview: ' + relative)
            if digest(target / (relative + '.import')) != row['import_sha256'] or digest(source / (relative + '.import')) != row['donor_import_sha256']:
                raise ValueError('import changed after preview: ' + relative)
            verified.add(relative)
        origin, destination = source / '.godot/imported' / row['name'], cache / row['name']
        physical(origin)
        physical(destination)
        before = digest(origin)
        if destination.exists():
            if digest(destination) != before:
                raise ValueError('preserve differing cache: ' + str(destination))
        else:
            shutil.copyfile(origin, destination)
            if digest(destination) != before or digest(origin) != before:
                raise ValueError('artifact changed during copy: ' + str(origin))
            receipt['copied'] += 1
            receipt['copied_bytes'] += row['bytes']
        row['sha256'] = before
        if index % 100 == 0:
            save()
            print('M3_CACHE_COPY %d/%d bytes=%d' % (index, len(receipt['artifacts']), receipt['copied_bytes']), flush=True)
    receipt['complete'] = True
    receipt['free_after'] = shutil.disk_usage(target).free
    save()
    copy_metadata(source, target, args.receipt)
    print('M3_CACHE_VERIFIED_COPY_OK copied=%d bytes=%d' % (receipt['copied'], receipt['copied_bytes']), flush=True)


if __name__ == '__main__':
    main()
