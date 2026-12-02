import importlib.util
import json
from pathlib import Path
import tempfile
import unittest

PACKAGING = Path(__file__).resolve().parents[1]
PROJECT = PACKAGING.parents[1]
spec = importlib.util.spec_from_file_location('build_deb', PACKAGING / 'build_deb.py')
deb = importlib.util.module_from_spec(spec)
spec.loader.exec_module(deb)


class DebianPackagingTests(unittest.TestCase):
    def test_version_and_prerelease_ordering(self):
        self.assertEqual(deb.version_parts('2.14.0+17'), ('2.14.0', '17', '2.14.0-17'))
        self.assertEqual(deb.version_parts('2.14.0-beta.1+17')[2], '2.14.0~beta.1-17')
        with self.assertRaises(ValueError):
            deb.version_parts('2.14.0\nDepends: bad')

    def test_public_maintainer_cannot_inject_control_fields(self):
        self.assertEqual(deb.check_maintainer('Synthetic QA <qa@example.invalid>'), 'Synthetic QA <qa@example.invalid>')
        for value in ('', 'Name only', 'Name <a@b>\nDepends: other'):
            with self.assertRaises(ValueError):
                deb.check_maintainer(value)

    def test_edition_metadata_and_owned_payload_preserve_user_data(self):
        config = deb.load_config(PROJECT)
        with tempfile.TemporaryDirectory() as directory:
            work = Path(directory)
            bundle = work / 'bundle'
            (bundle / 'lib').mkdir(parents=True)
            assets = bundle / 'data/flutter_assets'
            assets.mkdir(parents=True)
            header = bytearray(64)
            header[:6] = b'\x7fELF\x02\x01'
            header[18] = 62
            (bundle / config['binary']).write_bytes(header)
            for name in ('libflutter_linux_gtk.so', 'libapp.so'):
                (bundle / 'lib' / name).write_bytes(header)
            (assets / 'version.json').write_text('{"version":"2.14.0","build_number":"17"}')
            (assets / 'NOTICES.Z').write_bytes(b'synthetic test notices')
            deb.validate_bundle(bundle, config)
            stage = work / 'stage'
            deb.stage_payload(PROJECT, bundle, stage, config)
            wrapper = (stage / 'usr/bin' / config['binary']).read_text()
            self.assertIn('id -u', wrapper)
            self.assertIn('exit 77', wrapper)
            self.assertIn('"$@"', wrapper)
            self.assertTrue((stage / 'opt' / config['package'] / 'data/flutter_assets/NOTICES.Z').exists())
            self.assertTrue((stage / 'usr/share/applications' / (config['application_id'] + '.desktop')).exists())
            self.assertFalse((stage / 'home').exists())
            self.assertEqual(list((stage / 'DEBIAN').iterdir()), [])  # no destructive maintainer hooks
            (bundle / 'accounts.sqlite').write_bytes(b'synthetic private data')
            with self.assertRaises(ValueError):
                deb.validate_bundle(bundle, config)

    def test_workflow_is_manual_private_safe_and_nonpublishing(self):
        candidates = [PROJECT.parent / '.github/workflows/linux-deb.yml',
                      PROJECT.parent.parent / '.github/workflows/linux-deb.yml']
        workflow = json.loads(next(p for p in candidates if p.exists()).read_text())
        self.assertEqual(set(workflow['on']), {'workflow_dispatch'})
        self.assertEqual(workflow['permissions'], {'contents': 'read', 'actions': 'read'})
        self.assertFalse(workflow['on']['workflow_dispatch']['inputs']['free_usage_confirmed']['default'])
        jobs = workflow['jobs']
        for job in jobs.values():
            self.assertEqual(job['runs-on'], 'ubuntu-24.04')
            self.assertIn('inputs.free_usage_confirmed', job['if'])
        if deb.load_config(PROJECT)['package'] == 'get-etv':
            self.assertIn('github.event.repository.private == true', jobs['build']['if'])
        text = json.dumps(workflow)
        self.assertNotIn('secrets.', text)
        self.assertNotIn('contents: write', text)
        self.assertNotIn('gh release', text)
        self.assertNotIn('git push', text)
        self.assertNotIn('self-hosted', text)


if __name__ == '__main__':
    unittest.main()
