"""Estimate a checkout including LFS payloads without materializing them."""
import argparse
import os
from pathlib import Path
import re
import subprocess


def estimate(repo, head, allocation_unit):
    if allocation_unit <= 0:
        raise ValueError('Allocation unit must be positive')
    listing = subprocess.check_output(
        ['git', '-C', str(repo), 'ls-tree', '-r', '-z', '-l', head])
    total = 0
    with subprocess.Popen(['git', '-C', str(repo), 'cat-file', '--batch'],
                          stdin=subprocess.PIPE, stdout=subprocess.PIPE) as objects:
        try:
            for entry in listing.split(b'\0'):
                if not entry:
                    continue
                metadata, filename = entry.split(b'\t', 1)
                _, kind, oid, size = metadata.split()
                if kind != b'blob':
                    continue
                length = int(size)
                # LFS pointers can exist only in the selected commit: reading
                # just the current working file misses deleted/different assets.
                if 0 < length <= 1024:
                    objects.stdin.write(oid + b'\n')
                    objects.stdin.flush()
                    header = objects.stdout.readline().split()
                    if len(header) != 3 or header[1] != b'blob' or int(header[2]) != length:
                        raise ValueError('Cannot inspect checkout blob')
                    data = objects.stdout.read(length)
                    if len(data) != length or objects.stdout.read(1) != b'\n':
                        raise ValueError('Incomplete checkout blob')
                    if data.startswith(b'version https://git-lfs.github.com/spec/v1\n'):
                        payload = re.search(rb'^size ([0-9]+)$', data, re.MULTILINE)
                        if not payload:
                            raise ValueError('LFS pointer has no payload size')
                        length = max(length, int(payload[1]))
                local = repo / os.fsdecode(filename)
                if local.is_file():
                    length = max(length, local.stat().st_size)
                total += ((length + allocation_unit - 1) // allocation_unit) * allocation_unit
        finally:
            objects.stdin.close()
        if objects.wait() != 0:
            raise ValueError('Checkout object inspection failed')
    return (total * 6 + 4) // 5  # 20% installation/version margin.


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repository', required=True)
    parser.add_argument('--head', default='HEAD')
    parser.add_argument('--allocation-unit', type=int, default=131072)
    args = parser.parse_args()
    print(estimate(Path(args.repository), args.head, args.allocation_unit))
