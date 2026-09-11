"""Run the unchanged M3 source verifier and record its own logical IO."""
import argparse
import ctypes
import json
import pathlib
import time

from stutter_m3_source import verify


def counters():
    class IO(ctypes.Structure):
        _fields_ = [(name, ctypes.c_ulonglong) for name in
                    ('read_ops', 'write_ops', 'other_ops', 'read', 'write', 'other')]
    kernel = ctypes.WinDLL('kernel32', use_last_error=True)
    kernel.GetCurrentProcess.restype = ctypes.c_void_p
    kernel.GetProcessIoCounters.argtypes = [ctypes.c_void_p, ctypes.POINTER(IO)]
    data = IO()
    if not kernel.GetProcessIoCounters(kernel.GetCurrentProcess(), ctypes.byref(data)):
        raise ctypes.WinError(ctypes.get_last_error())
    return {'read': data.read, 'write': data.write}


def audited_verify(repo, receipt_path, output, verifier=verify):
    if output.exists():
        raise ValueError('Never overwrite a source IO receipt')
    row = {'purpose': 'source_verification_io_not_mode_switch', 'ok': False,
           'scope': 'verifier process logical read/write; excludes Git child IO and physical disk attribution',
           'source_receipt': str(receipt_path), 'threshold_bytes_sec': 33554432}
    before = counters()
    start = time.perf_counter()
    try:
        receipt = json.loads(receipt_path.read_text(encoding='utf-8-sig'))
        verifier(repo, receipt)
        row['ok'] = True
    except Exception as error:
        row['error'] = str(error)
        raise
    finally:
        after = counters()
        elapsed = time.perf_counter() - start
        row.update(elapsed_seconds=elapsed, read_bytes=after['read'] - before['read'],
                   write_bytes=after['write'] - before['write'])
        row['logical_bytes_sec'] = (row['read_bytes'] + row['write_bytes']) / max(elapsed, 1e-9)
        row['at_or_above_32mib_sec'] = row['logical_bytes_sec'] >= 33554432
        output.write_text(json.dumps(row, indent=2) + '\n', encoding='utf-8')
    print('M4_SOURCE_VERIFIED io_receipt=' + str(output), flush=True)
    return row


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repo', required=True, type=pathlib.Path)
    parser.add_argument('--receipt', required=True, type=pathlib.Path)
    parser.add_argument('--output', required=True, type=pathlib.Path)
    args = parser.parse_args()
    audited_verify(args.repo.resolve(), args.receipt, args.output)
