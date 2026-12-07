"""Check benchmark provenance when vendor directories are ordinary Git files."""
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('benchmark_build',ROOT/'PicoRV32_Project/benchmarks/build.py')
builder=importlib.util.module_from_spec(spec);spec.loader.exec_module(builder)

class FirmwareProvenanceTests(unittest.TestCase):
    def test_plain_vendor_directories_use_pinned_revisions(self):
        # A parent repository HEAD must never masquerade as an upstream version.
        pinned={'coremark':'1'*40,'embench':'2'*40}
        scratch=ROOT/'build/test_firmware_provenance';scratch.mkdir(parents=True,exist_ok=True)
        with tempfile.TemporaryDirectory(dir=scratch)as temporary:
            root=Path(temporary);(root/'vendor/coremark').mkdir(parents=True);(root/'vendor/embench').mkdir()
            (root/'vendor/UPSTREAM_REVISIONS.json').write_text(json.dumps(pinned))
            with patch.object(builder,'ROOT',root),patch.object(builder.subprocess,'check_output',side_effect=AssertionError('unexpected parent Git lookup')):
                self.assertEqual(builder.upstream_revisions(),pinned)

    def test_pins_match_the_supplied_firmware_manifests(self):
        pinned=json.loads((builder.ROOT/'vendor/UPSTREAM_REVISIONS.json').read_text())
        for name in ['aes_like','coremark','embench_crc32']:
            manifest=json.loads((builder.ROOT/'fpga_images'/name/'manifest.json').read_text())
            self.assertEqual(pinned,manifest['upstream_commits'])

if __name__=='__main__':
    unittest.main()
