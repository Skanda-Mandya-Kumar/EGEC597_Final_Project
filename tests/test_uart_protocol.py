"""Validate the published packet example and corrupted serial input."""
import importlib.util
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('capture_uart', ROOT / 'outputs/uart/capture_uart.py')
capture = importlib.util.module_from_spec(spec)
spec.loader.exec_module(capture)
EXAMPLE = 'PICO3,00000000,01,1D,00000000002852C9,000000000006BC14,00000000000002ED,00000000000002ED,00000000000002BB,0000000000151F43,02FAF080,00000000,00000000,00000000,00000000,00,00000000,2A'

class UARTProtocolTests(unittest.TestCase):
    def test_recorded_packet_decodes(self):
        row = dict(zip(capture.HEADERS, capture.parse_frame(EXAMPLE + '\r\n')))
        self.assertEqual((row['workload'], row['status']), ('aes_like', 'PASS'))
        self.assertEqual((row['hits'], row['misses'], row['clock_hz']), (441364, 749, 50000000))

    def test_changed_payload_is_rejected(self):
        with self.assertRaises(ValueError):
            capture.parse_frame(EXAMPLE.replace('000000000006BC14', '000000000006BC15'))

    def test_truncated_packet_is_rejected(self):
        with self.assertRaises(ValueError):
            capture.parse_frame(EXAMPLE[:80])

    def test_field_width_is_checked_after_checksum(self):
        fields = EXAMPLE.rsplit(',', 1)[0].split(',')
        fields[5] = fields[5][1:]
        payload = ','.join(fields)
        check = 0
        for byte in payload.encode('ascii'):
            check ^= byte
        with self.assertRaises(ValueError):
            capture.parse_frame(f'{payload},{check:02X}')

if __name__ == '__main__':
    unittest.main()
