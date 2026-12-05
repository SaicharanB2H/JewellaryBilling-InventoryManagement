import importlib.util
import json
from pathlib import Path
import tempfile
import time
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('bridge', Path(__file__).with_name('bridge.py'))
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class BridgeTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        library = self.root / 'studio/data/library'
        library.mkdir(parents=True)
        self.label = {'page': {'w': 100, 'h': 15}, 'elements': [
            {'type': 'qr', 'value': 'G-RIN-0004', 'x': 34.39},
            {'type': 'text', 'html': '<div>Jewellers</div>', 'font': 'Tahoma'},
            {'type': 'text', 'html': '<span>G-RIN-0002</span><div>wt: 21 gms</div>', 'x': 35.28},
        ]}
        (library / 'barcode.lbl').write_text(json.dumps(self.label))
        (library.parent / 'settings.json').write_text('{}')
        self.bridge = module.Bridge(self.root / 'studio', self.root / 'state', True)
        self.bridge.last_worker = time.time()

    def tearDown(self):
        self.bridge.db.close()
        self.temp.cleanup()

    def test_both_skus_and_net_weight_change_without_mutating_layout(self):
        result = module.item_label(self.label, 'G-RIN-0001', 12.345)
        self.assertEqual(result['elements'][0]['value'], 'G-RIN-0001')
        self.assertEqual(result['elements'][2]['html'], '<span>G-RIN-0001</span><div>wt: 12.345 gms</div>')
        self.assertEqual(result['elements'][1], self.label['elements'][1])
        self.assertEqual(result['elements'][0]['x'], 34.39)
        self.assertEqual(self.label['elements'][0]['value'], 'G-RIN-0004')

    def test_retries_cannot_create_duplicate_jobs(self):
        body = {'id': 'item-1', 'sku': 'G-RIN-0001', 'netWeight': 12.345}
        self.bridge.submit(body)
        self.bridge.finish('item-1', 'sent')
        self.assertEqual(self.bridge.submit(body)['status'], 'sent')
        self.assertIsNone(self.bridge.next_job()['job'])
        self.assertEqual(self.bridge.db.execute('SELECT COUNT(*) FROM jobs').fetchone()[0], 1)
        with self.assertRaises(ValueError):
            self.bridge.submit({**body, 'netWeight': 5})

    def test_single_worker_claim_and_unknown_print_not_retried(self):
        self.bridge.submit({'id': 'item-1', 'sku': 'G-RIN-0001', 'netWeight': 1})
        self.assertEqual(self.bridge.next_job()['job']['id'], 'item-1')
        self.assertIsNone(self.bridge.next_job()['job'])
        self.bridge.finish('item-1', 'unknown', 'Check printer')
        self.assertIsNone(self.bridge.next_job()['job'])

    def test_bad_weights_and_missing_fields_rejected_before_queueing(self):
        for weight in (0, -1, float('nan'), float('inf'), True, '12'):
            with self.assertRaises(ValueError):
                self.bridge.submit({'id': 'item-1', 'sku': 'G-RIN-0001', 'netWeight': weight})
        with self.assertRaises(ValueError):
            module.item_label({'elements': [{'type': 'text', 'html': 'no fields'}]}, 'G-RIN-0001', 1)

    def test_pairing_page_uses_live_address_and_existing_key(self):
        vendor = self.root / 'studio/web/vendor'
        vendor.mkdir(parents=True)
        (vendor / 'qrcode.min.js').write_text('/* local QR vendor */')
        with patch.object(module.socket, 'getaddrinfo', return_value=[(2, 1, 6, '', ('192.168.31.15', 0))]):
            page = module.pairing_page(self.root / 'studio', self.root / 'state', self.bridge.token, 8766)
        data = json.loads(page.with_suffix('.json').read_text())
        self.assertEqual(data[0]['app'], 'JewelMitraLabelBridge')
        self.assertEqual(data[0]['address'], 'http://192.168.31.15:8766')
        self.assertEqual(data[0]['key'], self.bridge.token)
        self.assertIn('Scan', page.read_text())


if __name__ == '__main__':
    unittest.main()
