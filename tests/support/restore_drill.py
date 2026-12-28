"""Exercise the test CLI against the local discovery, KV and TCP fixtures."""
from contextlib import ExitStack
import json
import os
from pathlib import Path
import re
import select
import signal
import socket
import sqlite3
import subprocess as sp
import sys
import tempfile
import time
import urllib.request


CLI, API = sys.argv[1:]
HTTP = urllib.request.build_opener(urllib.request.ProxyHandler({}))
PORTS = set()


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def free_port():
    while True:
        with socket.socket() as sock:
            sock.bind(('127.0.0.1', 0))
            port = sock.getsockname()[1]
            if port not in PORTS:
                PORTS.add(port)
                return port


def wait_for(label, probe, timeout=30):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        try:
            value = probe()
            if value:
                return value
        except (OSError, ValueError):
            pass
        time.sleep(0.1)
    raise RuntimeError('Timed out: ' + label)


class Peer:
    def __init__(self, path):
        self.path = path
        path.mkdir(mode=0o700)
        self.env = dict(HOME=str(path), BUDDYDRIVE_CONFIG_DIR=str(path),
                        BUDDYDRIVE_DATA_DIR=str(path), NO_PROXY='*', no_proxy='*')
        self.control = free_port()
        self.port = free_port()
        self.daemon = None
        self.config = path / 'config.toml'
        self.id = self.run('init').split('Buddy ID: ')[1].splitlines()[0]
        self.set('api-base-url', API)
        self.set('relay-region', 'test')
        self.config.write_text(self.config.read_text().replace(
            'listen_port = 41721', f'listen_port = {self.port}'))
        require(API in self.config.read_text(), 'local API not configured')

    def run(self, *args, data='', expected=0):
        result = sp.run([CLI, *args], env=self.env, cwd=self.path,
                        input=data, capture_output=True, text=True, timeout=20)
        require(result.returncode == expected, 'CLI failed: ' + args[0])
        return result.stdout + result.stderr

    def set(self, *args):
        self.run('config', 'set', *args)

    def setup_recovery(self):
        with sp.Popen([CLI, 'setup-recovery'], env=self.env, cwd=self.path,
                      stdin=sp.PIPE, stdout=sp.PIPE, stderr=sp.DEVNULL) as child:
            try:
                if child.stdout is None:
                    raise RuntimeError('missing recovery output pipe')
                output = b''
                deadline = time.monotonic() + 15
                while b'Word 3: ' not in output:
                    require(select.select([child.stdout], [], [], max(0, deadline-time.monotonic()))[0],
                            'no recovery prompt')
                    chunk = os.read(child.stdout.fileno(), 4096)
                    require(chunk, 'recovery prompt ended early')
                    output += chunk
                words = re.findall(rb'\d+\. ([a-z]+)', output)
                require(len(words) == 12, 'expected twelve words')
                answer = b''.join(words[i] + b'\n' for i in (2, 6, 10))
                result, _ = child.communicate(answer, timeout=20)
                require(child.returncode == 0 and b'Config synced to relay.' in result,
                        'recovery upload failed')
                return b' '.join(words).decode()
            finally:
                if child.poll() is None:
                    child.kill()

    def http(self, endpoint, post=False):
        require(self.daemon is not None and self.daemon.poll() is None, 'daemon exited: ' + self.path.name)
        url = f'http://127.0.0.1:{self.control}/{endpoint}'
        with HTTP.open(url, data=b'' if post else None, timeout=2) as response:
            return json.load(response)

    def start(self):
        self.daemon = sp.Popen([CLI, 'start', '--port', str(self.control)], cwd=self.path,
                               env=self.env, stdout=sp.DEVNULL, stderr=sp.DEVNULL)
        wait_for('daemon readiness', lambda: self.http('status')['buddy']['id'] == self.id)

    def stop(self):
        if self.daemon and self.daemon.poll() is None:
            try:
                self.daemon.terminate()
                self.daemon.wait(timeout=8)
            except sp.TimeoutExpired:
                self.daemon.kill()
                self.daemon.wait()
                raise

    def session(self, transport, after=0):
        def finished():
            for row in self.http('sessions')['sessions']:
                if row['id'] > after and row['outcome'] != 'running':
                    require(row['outcome'] == 'ok' and row['via'] == transport,
                            f"unexpected session: {row['outcome']} via {row['via']}")
                    return row
        return wait_for(self.path.name + ' ' + transport + ' session', finished)


def drill(root, transport):
    peers = [Peer(root / 'one'), Peer(root / 'two')]
    a, b = sorted(peers, key=lambda p: p.id)
    source = root / 'documents'
    source.mkdir()
    payload = b'private example\n' + os.urandom(150000)
    original = source / 'personal.txt'
    original.write_bytes(payload)
    original.chmod(0o640)
    os.utime(original, (1700000000, 1700000000))
    code = a.run('add-buddy', '--generate-code', '--id', b.id).split('--code ')[1].split()[0]
    b.run('add-buddy', '--id', a.id, '--code', code)
    closed_hour = (time.localtime().tm_hour + 12) % 24
    for peer, remote in ((a, b), (b, a)):
        peer.set('buddy-sync-window', remote.id, f'{closed_hour:02}:00-{closed_hour:02}:00')
        if transport == 'direct':
            peer.set('buddy-addresses', remote.id, f'/ip4/127.0.0.1/tcp/{remote.port}')
    a.run('add-folder', str(source), '--name', 'docs', '--buddy', b.id)
    empty = root / 'empty'
    empty.mkdir()
    b.run('add-folder', str(empty), '--name', 'empty', '--buddy', a.id)
    phrase = a.setup_recovery()
    require('Config synced successfully!' in a.run('sync-config'), 'second config upload failed')
    print(transport + ': paired and uploaded encrypted config')

    def sync(owner, previous=0):
        require(owner.http('sync', True)['folders'] == 1, 'sync was not queued')
        if transport == 'relay':
            require(b.http('sync', True)['folders'] == 1, 'relay partner not queued')
        return owner.session(transport, previous)

    with ExitStack() as cleanup:
        cleanup.callback(b.stop)
        cleanup.callback(a.stop)
        b.start()
        a.start()
        require(sync(a)['filesSent'] == 1, 'backup did not send exactly one file')
        storage = b.path / 'storage' / a.id
        blobs = list(storage.rglob('*.blob'))
        require(len(blobs) == 1 and blobs[0].with_suffix('.meta').exists(), 'missing encrypted backup')
        for path in storage.rglob('*'):
            if path.is_file():
                require('personal.txt' not in path.name and b'personal.txt' not in path.read_bytes()
                        and b'private example' not in path.read_bytes(), 'plaintext in storage')
        owner = next(storage.glob('*.owner'))
        machine = (a.path / 'machine-id').read_text().strip()
        require(json.loads(owner.read_text())['machine'] == machine, 'wrong original owner')
        a.stop()
        original.unlink()
        print(transport + ': original retired, backup is opaque')
        replacement = Peer(root / 'replacement')
        cleanup.callback(replacement.stop)
        before = replacement.config.read_bytes()
        require('Invalid recovery phrase' in replacement.run('recover', data='invalid words\n', expected=1),
                'invalid recovery words accepted')
        require(replacement.config.read_bytes() == before, 'failed recovery changed config')
        require('Recovery successful!' in replacement.run('recover', data=phrase+'\n'), 'config recovery failed')
        replacement.id = a.id
        replacement.start()
        restored = sync(replacement)
        require(restored['filesReceived'] == 1 and original.read_bytes() == payload, 'restore mismatch')
        require(original.stat().st_mode & 0o777 == 0o640 and int(original.stat().st_mtime) == 1700000000,
                'metadata mismatch')
        current = (replacement.path / 'machine-id').read_text().strip()
        require(current != machine and json.loads(owner.read_text())['machine'] == current, 'takeover missing')
        with sqlite3.connect(replacement.path / 'index.db') as db:
            require(db.execute('SELECT count(*) FROM files WHERE path=?', (original.name,)).fetchone()[0] == 1,
                    'index not rebuilt')
        again = sync(replacement, restored['id'])
        require(again['filesSent'] == again['filesReceived'] == 0, 'unchanged resync transferred data')
        print(transport + ': takeover, bytes, mode, mtime, index and unchanged resync verified')


def interrupt(*_):
    raise SystemExit(1)


signal.signal(signal.SIGTERM, interrupt)
for mode in ('direct', 'relay'):
    with tempfile.TemporaryDirectory(dir='testresults') as directory:
        drill(Path(directory).resolve(), mode)
