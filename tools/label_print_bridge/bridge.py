"""Jewel Mitra LAN print bridge. Uses the installed Studio renderer and driver.

No changes are made to the LabelPrint Studio installation or saved designs.
"""
import argparse
import base64
import copy
import html
import json
import math
import mimetypes
import os
from pathlib import Path
import re
import secrets
import shutil
import socket
import sqlite3
import subprocess
import sys
import threading
import tempfile
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, unquote

HERE = Path(__file__).resolve().parent


def pairing_page(studio, state, token, port):
    addresses = sorted({a[4][0] for a in socket.getaddrinfo(socket.gethostname(), None, socket.AF_INET)
                        if not a[4][0].startswith(('127.', '169.254.'))})
    pairings = [{'app': 'JewelMitraLabelBridge', 'version': 1,
                 'address': f'http://{address}:{port}', 'key': token} for address in addresses]
    vendor = (Path(studio) / 'web/vendor/qrcode.min.js').read_text(encoding='utf-8')
    page = '''<!doctype html><html><head><meta charset="utf-8"><title>Pair Jewel Mitra</title>
<style>body{font-family:Segoe UI,sans-serif;background:#f3f5f8;color:#10182c;margin:40px auto;max-width:820px;padding:20px}
.card{background:white;padding:24px;border-radius:18px;margin:20px 0;text-align:center}img{max-width:100%;image-rendering:pixelated}
code{font-size:20px}p{line-height:1.6}</style></head><body>
<h1>Connect Jewel Mitra</h1><p>On your phone, open <b>Inventory &rarr; printer icon &rarr; Scan laptop pairing QR</b>.
Scan the code below. Keep the print bridge running.</p><div id="codes"></div>
<p>If connection fails, connect the laptop to your phone hotspot, then run <b>Show Pairing QR</b> again
to update this code. QR pairing fills your address and key; it still needs a working Wi-Fi connection.</p>
<script>__VENDOR__</script><script>
const pairings = __PAIRINGS__;
for (const data of pairings) {
 const qr = qrcode(0, 'M'); qr.addData(JSON.stringify(data)); qr.make();
 const card = document.createElement('div'); card.className = 'card';
 const image = document.createElement('img'); image.src = qr.createDataURL(7, 28); image.alt = 'Jewel Mitra pairing QR';
 const address = document.createElement('p'); address.textContent = data.address;
 card.append(image, address); document.querySelector('#codes').append(card);
}
</script></body></html>'''.replace('__VENDOR__', vendor).replace('__PAIRINGS__', json.dumps(pairings))
    state = Path(state)
    state.mkdir(parents=True, exist_ok=True)
    target = state / 'pairing.html'
    target.write_text(page, encoding='utf-8')
    (state / 'pairing.json').write_text(json.dumps(pairings), encoding='utf-8')
    return target


def item_label(original, sku, weight):
    """Replace item data only, retaining every saved design/style property."""
    label = copy.deepcopy(original)
    qr_count = sku_count = wt_count = 0
    for element in label['elements']:
        if element['type'] in ('qr', 'barcode'):
            element['value'] = sku
            qr_count += 1
        if element['type'] == 'text':
            text = element.get('html', '')
            text, n = re.subn(r'\b[GS]-[A-Z]+-\d+\b|\{SKU\}|\{SKID\}', html.escape(sku), text)
            sku_count += n
            text, n = re.subn(r'(?i)(wt\s*:\s*)\d+(?:\.\d+)?|\{WT\}',
                              lambda m: (m.group(1) or '') + f'{weight:.3f}', text)
            wt_count += n
            element['html'] = text
    if not (qr_count and sku_count and wt_count):
        raise ValueError('Layout must contain a QR/barcode, SKU text and wt: number (or {SKU}, {WT}).')
    return label


class Bridge:
    def __init__(self, studio, state, dry_run=False):
        self.studio, self.state, self.dry_run = Path(studio), Path(state), dry_run
        self.state.mkdir(parents=True, exist_ok=True)
        token_file = self.state / 'pairing-key.txt'
        if not token_file.exists():
            token_file.write_text(secrets.token_urlsafe(24), encoding='utf-8')
        self.token = token_file.read_text(encoding='utf-8').strip()
        self.worker_token = secrets.token_urlsafe(32)
        self.lock = threading.Lock()
        self.last_worker = 0
        self.db = sqlite3.connect(self.state / 'jobs.sqlite', check_same_thread=False)
        self.db.row_factory = sqlite3.Row
        self.db.execute('CREATE TABLE IF NOT EXISTS jobs (id TEXT PRIMARY KEY, sku TEXT, weight REAL, status TEXT, error TEXT, created REAL)')
        self.db.execute("UPDATE jobs SET status='unknown', error='Bridge restarted. Check the printer before reprinting.' WHERE status='printing'")
        self.db.commit()

    def settings(self):
        return json.loads((self.studio / 'data/settings.json').read_text(encoding='utf-8'))

    def label(self, sku, weight):
        original = json.loads((self.studio / 'data/library/barcode.lbl').read_text(encoding='utf-8'))
        return item_label(original, sku, weight)

    def submit(self, body):
        key, sku, weight = body.get('id', ''), body.get('sku', ''), body.get('netWeight')
        if not isinstance(key, str) or not re.fullmatch(r'[a-zA-Z0-9_-]{1,100}', key):
            raise ValueError('Invalid job ID')
        if not isinstance(sku, str) or not re.fullmatch(r'[A-Z0-9-]{1,64}', sku):
            raise ValueError('Invalid SKU')
        if isinstance(weight, bool) or not isinstance(weight, (int, float)) or not math.isfinite(weight) or weight <= 0 or weight > 1000000:
            raise ValueError('Net weight must be positive and finite')
        self.label(sku, weight)  # fail before accepting an unusable template
        with self.lock:
            row = self.db.execute('SELECT * FROM jobs WHERE id=?', (key,)).fetchone()
            if row and (row['sku'] != sku or row['weight'] != weight):
                raise ValueError('This job ID already belongs to different item data')
            if not row:
                if time.time() - self.last_worker > 15:
                    raise ValueError('Print worker is offline. Restart the laptop bridge.')
                self.db.execute('INSERT INTO jobs VALUES (?,?,?,?,?,?)', (key, sku, weight, 'queued', '', time.time()))
                self.db.commit()
            return self.job(key)

    def job(self, key):
        row = self.db.execute('SELECT * FROM jobs WHERE id=?', (key,)).fetchone()
        if row is None:
            raise ValueError('Print job not found')
        return dict(row)

    def next_job(self):
        self.last_worker = time.time()
        with self.lock:
            row = self.db.execute("SELECT * FROM jobs WHERE status='queued' ORDER BY created LIMIT 1").fetchone()
            if not row:
                return {'job': None}
            self.db.execute("UPDATE jobs SET status='rendering' WHERE id=?", (row['id'],))
            self.db.commit()
        try:
            return {'job': dict(row), 'label': self.label(row['sku'], row['weight']), 'settings': self.settings()}
        except Exception as exc:
            self.finish(row['id'], 'failed', str(exc))
            return {'job': None}

    def finish(self, key, status, error=''):
        with self.lock:
            self.db.execute('UPDATE jobs SET status=?, error=? WHERE id=?', (status, error[:1000], key))
            self.db.commit()

    def rendered(self, body):
        key = body['id']
        with self.lock:
            job = self.job(key)
            if job['status'] != 'rendering':
                return job
            self.db.execute("UPDATE jobs SET status='printing' WHERE id=?", (key,))
            self.db.commit()
        # Never automatically retry after handing data to the Windows spooler.
        try:
            if body.get('error'):
                self.finish(key, 'failed', str(body['error']))
            elif self.dry_run:
                png = base64.b64decode(body['preview'].split(',', 1)[1], validate=True)
                (self.state / 'last-preview.png').write_bytes(png)
                self.finish(key, 'previewed')
            else:
                sys.path.insert(0, str(self.studio))
                from app.printing import print_pages
                pages = [{'w': int(p['w']), 'h': int(p['h']), 'bits': base64.b64decode(p['bits'], validate=True), 'copies': 1}
                         for p in body['pages']]
                if len(pages) != 1:
                    raise ValueError('Expected exactly one print page')
                print_pages(pages, body['settings'], 'Jewel Mitra ' + job['sku'])
                self.finish(key, 'sent')
        except Exception as exc:
            self.finish(key, 'unknown', f'Check printer before reprinting: {exc}')
        return self.job(key)


def handler(bridge):
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, fmt, *args):
            pass  # pairing keys must never appear in access logs

        def send(self, body, code=200, mime='application/json'):
            data = json.dumps(body).encode() if mime == 'application/json' else body
            self.send_response(code)
            self.send_header('Content-Type', mime)
            self.send_header('Content-Length', str(len(data)))
            self.send_header('Cache-Control', 'no-store')
            self.end_headers()
            self.wfile.write(data)

        def do_GET(self):
            self.handle_request()

        def do_POST(self):
            self.handle_request()

        def handle_request(self):
            path = unquote(urlparse(self.path).path)
            local = self.client_address[0] in ('127.0.0.1', '::1')
            auth = self.headers.get('Authorization', '')
            worker = local and secrets.compare_digest(auth, 'Bearer ' + bridge.worker_token)
            phone = secrets.compare_digest(auth, 'Bearer ' + bridge.token)
            try:
                if self.command == 'GET' and local and path == '/':
                    page = (HERE / 'worker.html').read_text(encoding='utf-8').replace('__WORKER_KEY__', bridge.worker_token)
                    return self.send(page.encode(), mime='text/html; charset=utf-8')
                if self.command == 'GET' and local and path.startswith(('/js/', '/vendor/', '/css/', '/i18n/')):
                    web = (bridge.studio / 'web').resolve()
                    file = (web / path.lstrip('/')).resolve()
                    if web not in file.parents or not file.is_file():
                        return self.send({'error': 'Not found'}, 404)
                    data = file.read_bytes()
                    if path == '/js/print.js':
                        data += b'\nexport { renderRows };\n'
                    return self.send(data, mime='text/javascript' if file.suffix == '.js' else mimetypes.guess_type(file.name)[0] or 'application/octet-stream')
                if not (phone or worker):
                    return self.send({'error': 'Pairing key is incorrect'}, 401)
                body = {}
                if self.command == 'POST':
                    size = int(self.headers.get('Content-Length', 0))
                    if not 0 < size <= 10000000:
                        raise ValueError('Invalid request size')
                    body = json.loads(self.rfile.read(size))
                if path == '/health' and self.command == 'GET':
                    return self.send({'ok': True, 'workerReady': time.time() - bridge.last_worker < 15,
                                      'dryRun': bridge.dry_run, 'printer': bridge.settings().get('lastPrinter'), 'layout': 'barcode.lbl'})
                if path == '/jobs' and self.command == 'POST' and phone:
                    return self.send(bridge.submit(body))
                if path.startswith('/jobs/') and self.command == 'GET' and phone:
                    with bridge.lock:
                        result = bridge.job(path[6:])
                    return self.send(result)
                if path == '/worker/next' and worker and self.command == 'POST':
                    return self.send(bridge.next_job())
                if path == '/worker/rendered' and worker and self.command == 'POST':
                    return self.send(bridge.rendered(body))
                return self.send({'error': 'Not found'}, 404)
            except (ValueError, KeyError, OSError) as exc:
                self.send({'error': str(exc)}, 400)
            except Exception as exc:
                self.send({'error': str(exc)}, 500)
    return Handler


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--studio', required=True)
    parser.add_argument('--port', type=int, default=8766)
    parser.add_argument('--dry-run', action='store_true')
    parser.add_argument('--stop', action='store_true')
    parser.add_argument('--pairing', action='store_true')
    args = parser.parse_args()
    stop_file = HERE / '.local/stop'
    if args.stop:
        stop_file.parent.mkdir(parents=True, exist_ok=True)
        stop_file.touch()
        return
    if args.pairing:
        key_file = HERE / '.local/pairing-key.txt'
        if not key_file.exists():
            raise SystemExit('Start Label Printing first to create your pairing key.')
        target = pairing_page(args.studio, HERE / '.local', key_file.read_text(encoding='utf-8').strip(), args.port)
        print('Pairing QR: ' + str(target))
        if os.name == 'nt':
            os.startfile(str(target))
        return
    # Bind before opening the ledger: a second launch must not alter active jobs.
    try:
        server = ThreadingHTTPServer(('0.0.0.0', args.port), BaseHTTPRequestHandler)
    except OSError:
        raise SystemExit('Port 8766 is already in use. If the print bridge is running, use Show Pairing QR instead.')
    stop_file.unlink(missing_ok=True)
    bridge = Bridge(args.studio, HERE / '.local', args.dry_run)
    # A renderer cannot safely resume after a crash. Queued jobs have not printed.
    bridge.db.execute("UPDATE jobs SET status='failed', error='Renderer stopped before printing; submit a new print job.' WHERE status='rendering'")
    bridge.db.commit()
    bridge.label('G-RIN-0001', 1.234)
    edge = next((Path(os.environ.get(env, '')) / 'Microsoft/Edge/Application/msedge.exe'
                 for env in ('ProgramFiles(x86)', 'ProgramFiles', 'LOCALAPPDATA')
                 if (Path(os.environ.get(env, '')) / 'Microsoft/Edge/Application/msedge.exe').is_file()), None)
    if not edge:
        raise SystemExit('Microsoft Edge is required for the Studio renderer.')
    server.RequestHandlerClass = handler(bridge)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    # A crashed bridge can leave Edge running. A fresh profile prevents Edge
    # handing this launch to that old process and then exiting immediately.
    renderer_profile = Path(tempfile.mkdtemp(prefix='renderer-', dir=bridge.state))
    browser = subprocess.Popen([str(edge), '--headless=new', '--disable-gpu', '--no-first-run',
                                '--disable-background-timer-throttling', '--disable-renderer-backgrounding',
                                '--disable-backgrounding-occluded-windows',
                                '--user-data-dir=' + str(renderer_profile),
                                f'http://127.0.0.1:{args.port}/'],
                               stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                               creationflags=subprocess.CREATE_NO_WINDOW if os.name == 'nt' else 0)
    print('Jewel Mitra print bridge' + (' - PREVIEW ONLY' if args.dry_run else ''), flush=True)
    for address in sorted({a[4][0] for a in socket.getaddrinfo(socket.gethostname(), None, socket.AF_INET)}):
        print(f'Laptop address: http://{address}:{args.port}', flush=True)
    print('Pairing key: ' + bridge.token, flush=True)
    print('Keep this window open. Press Ctrl+C to stop.', flush=True)
    target = pairing_page(args.studio, bridge.state, bridge.token, args.port)
    print('Pairing QR: ' + str(target), flush=True)
    if os.name == 'nt':
        os.startfile(str(target))
    try:
        while browser.poll() is None and not stop_file.exists():
            time.sleep(1)
    except KeyboardInterrupt:
        pass
    finally:
        if browser.poll() is None:
            if os.name == 'nt':
                subprocess.run(['taskkill', '/PID', str(browser.pid), '/T', '/F'],
                               stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                               creationflags=subprocess.CREATE_NO_WINDOW)
            else:
                browser.terminate()
            browser.wait(timeout=10)
        server.shutdown()
        bridge.db.close()
        stop_file.unlink(missing_ok=True)
        resolved_profile = renderer_profile.resolve()
        # Only remove the temporary profile created inside this bridge's state.
        if (resolved_profile.parent == bridge.state.resolve()
                and HERE.resolve() in resolved_profile.parents
                and resolved_profile.name.startswith('renderer-')):
            shutil.rmtree(resolved_profile, ignore_errors=True)


if __name__ == '__main__':
    main()
