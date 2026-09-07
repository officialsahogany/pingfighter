"""Compare exact Vulkan RGBA pixels; no tolerance and no image transformations."""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np
from PIL import Image


def compare(before, after):
    a = np.asarray(Image.open(before).convert('RGBA'))
    b = np.asarray(Image.open(after).convert('RGBA'))
    if a.shape != b.shape:
        raise ValueError(f'Capture dimensions differ: {a.shape} != {b.shape}')
    difference = np.abs(a.astype(np.int16) - b.astype(np.int16))
    return {'before': str(before), 'after': str(after),
            'size': [a.shape[1], a.shape[0]],
            'before_rgba_sha256': hashlib.sha256(a.tobytes()).hexdigest(),
            'after_rgba_sha256': hashlib.sha256(b.tobytes()).hexdigest(),
            'changed_channels': int(np.count_nonzero(difference)),
            'changed_pixels': int(np.count_nonzero(np.any(difference, axis=2))),
            'maximum_channel_difference': int(difference.max()),
            'rgba_identical': bool(np.array_equal(a, b))}


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('before', type=Path)
    parser.add_argument('after', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--expect', choices=['same', 'different'], required=True)
    args = parser.parse_args()
    result = compare(args.before, args.after)
    result['expected'] = args.expect
    args.output.write_text(json.dumps(result, indent=2), encoding='utf-8')
    print(json.dumps(result))
    raise SystemExit(0 if result['rgba_identical'] == (args.expect == 'same') else 1)
