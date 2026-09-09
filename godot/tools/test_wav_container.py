"""GRT-036 rejection legs and stereo sample-preservation checks."""
import struct
import unittest
from wav_container import canonical_wav, read_chunks, validate_canonical_wav


class ContainerTests(unittest.TestCase):
    def test_stereo_samples_are_preserved(self):
        pcm = struct.pack('<hhhh', -32768, 32767, 120, -121)
        payload = canonical_wav(pcm, 48000, 2)
        validate_canonical_wav(payload)
        self.assertEqual(read_chunks(payload)[1][1], pcm)
        self.assertEqual(struct.unpack_from('<I', payload, 4)[0], len(payload) - 8)

    def test_size_truncation_metadata_and_format_are_rejected(self):
        clean = canonical_wav(b'\0' * 8, 44100, 2)
        metadata = clean + b'JUNK' + struct.pack('<I', 2) + b'xx'
        metadata = metadata[:4] + struct.pack('<I', len(metadata) - 8) + metadata[8:]
        wrong_bits = clean[:34] + struct.pack('<H', 24) + clean[36:]
        for payload in [b'', clean[:-1], clean + b'x', metadata, wrong_bits]:
            with self.subTest(payload=payload):
                with self.assertRaises(ValueError):
                    validate_canonical_wav(payload)


if __name__ == '__main__':
    unittest.main()
