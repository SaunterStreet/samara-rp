"""Run two real local Play sessions. The same StudioMemory profile survives only in this process.

Start from the saved city in Edit. A loopback bridge wraps the test adapter during the
experiment. No DataStore, cloud APIs, or file save is used. Restore the exact Edit source
in finally and check the canonical place checksum. Run with --studio-id <local ID>.
"""
import argparse
from contextlib import contextmanager
from copy import deepcopy
from datetime import datetime
import hashlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import re
import secrets
import threading
import time

from serve_sentence import ROOT, SentencePlay, native


def wait_for(label, operation, timeout=60):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        value = operation()
        if value:
            return value
        time.sleep(.5)
    raise TimeoutError(label)


@contextmanager
def bridge():
    """One isolated account, a sequential pair of Studio servers, no persistent personal data."""
    token = secrets.token_urlsafe(24)
    records = {}
    lock = threading.Lock()

    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def do_POST(self):
            if self.path != '/' + token:
                self.send_error(404)
                return
            size = int(self.headers.get('Content-Length', 0))
            if not 0 < size < 2_000_000:
                self.send_error(400)
                return
            request = json.loads(self.rfile.read(size))
            key = request.get('key', '')
            if not re.fullmatch(r'Player_-?\d+', key):
                self.send_error(400)
                return
            with lock:
                if records and key not in records:
                    self.send_error(409)
                    return
                if request['op'] == 'write':
                    records[key] = request['profile']
                    response = {'ok': True}
                elif request['op'] == 'read':
                    response = {'profile': records.get(key)}
                else:
                    self.send_error(400)
                    return
            result = json.dumps(response).encode()
            self.send_response(200)
            self.send_header('Content-Length', str(len(result)))
            self.end_headers()
            self.wfile.write(result)

    def snapshot():
        with lock:
            return deepcopy(next(iter(records.values()), {}))

    with ThreadingHTTPServer(('127.0.0.1', 0), Handler) as server:
        threading.Thread(target=server.serve_forever, daemon=True).start()
        try:
            yield f'http://127.0.0.1:{server.server_port}/{token}', snapshot
        finally:
            server.shutdown()


WRAPPER = '''
local memoryNew = MemoryAdapter.new
function MemoryAdapter.new(): any
    assert(game.RunService:IsStudio() and game.GameId == 0 and game.RunService:IsServer())
    local adapter = memoryNew()
    local originalUpdate = adapter.update
    local loaded = {}
    local function exchange(data: any): any
        local http = game:GetService("HttpService")
        return http:JSONDecode(http:PostAsync(ENDPOINT, http:JSONEncode(data), Enum.HttpContentType.ApplicationJson))
    end
    function adapter:update(key: string, transform: (any) -> any): any
        if not loaded[key] then
            self.records[key] = exchange({op="read", key=key}).profile
            loaded[key] = true
        end
        local result = originalUpdate(self, key, transform)
        if result then
            assert(exchange({op="write", key=key, profile=result}).ok)
        end
        return result
    end
    return adapter
end
'''


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--studio-id', required=True)
    args = parser.parse_args()
    original = (ROOT / 'src/server/data/MemoryAdapter.luau').read_text()
    marker = '\nreturn MemoryAdapter\n'
    assert original.count(marker) == 1
    model = 'game.ServerScriptService.Server.data.MemoryAdapter'
    place = ROOT / 'city/SamaraCity.rbxl'
    checksum = hashlib.sha256(place.read_bytes()).digest()
    log = ROOT / 'build/road_order' / f'detention-rejoin-{datetime.now():%Y%m%dT%H%M%S}.ndjson'
    log.parent.mkdir(parents=True, exist_ok=True)
    with log.open('x') as output, bridge() as (url, snapshot), native.StudioMCP() as client:
        def emit(event, **fields):
            row = dict(event=event, at=round(time.time(), 2), **fields)
            print(json.dumps(row, ensure_ascii=False), file=output, flush=True)
            print(event, fields, flush=True)

        def call(name, **kw):
            return native.parse(client.request('tools/call', {'name': name, 'arguments': dict(studio_id=args.studio_id, **kw)}, timeout=90))

        def mode():
            studios = native.parse(client.request('tools/call', {'name': 'list_roblox_studios', 'arguments': {}}))['studios']
            return next((s['mode'] for s in studios if s['id'] == args.studio_id and s.get('file') == place.name and not s.get('persistedToCloud')), None)

        def switch(to_play):
            expected = 'Play' if to_play else 'Edit'
            deadline = time.monotonic() + 150
            while time.monotonic() < deadline:
                if mode() == expected:
                    return
                try:
                    with native.StudioMCP() as lifecycle:
                        native.parse(lifecycle.call('start_stop_play', {
                            'studio_id': args.studio_id, 'is_start': to_play}))
                except (RuntimeError, TimeoutError) as error:
                    if not isinstance(error, TimeoutError) and not any(word in str(error).lower()
                            for word in ("finish", "running", "started", "in progress")):
                        raise
                for _ in range(12):
                    if mode() == expected:
                        return
                    time.sleep(.5)
            raise TimeoutError(f'Original Studio remained in {mode()}, expected {expected}')

        def write_verified(before, after):
            for s in (before, after):
                assert ']====]' not in s
            body = f'assert(not game.RunService:IsRunning() and game.GameId==0);local m={model};assert(m.Source==[====[{before}]====],"Edit source changed");m.Source=[====[{after}]====];return m.Source==[====[{after}]====]'
            assert call('execute_luau', datamodel_type='Edit', code=body) is True

        def observer():
            def ready():
                try:
                    return call('execute_luau', datamodel_type='Server', code='local p=game.Players:GetPlayers()[1];return p~=nil and p.Character~=nil and p.Character.PrimaryPart~=nil')
                except RuntimeError:
                    return False
            wait_for('real player spawn', ready)
            sim = SentencePlay(client, args.studio_id)
            def has_profile():
                try:
                    return sim.receipt()
                except RuntimeError:
                    return None
            wait_for('StudioMemory session open', has_profile)
            return sim

        assert mode() == 'Edit', 'Save local SamaraCity.rbxl, stop other QA, then run from Edit'
        # Server scripts need this flag for their loopback requests. The Edit
        # command bar can access localhost even when Play scripts cannot.
        http_state = "game:GetService('HttpService').HttpEnabled"
        def edit_http(enabled):
            value = 'true' if enabled else 'false'
            return call('execute_luau', datamodel_type='Edit',
                        code=f'assert(not game.RunService:IsRunning() and game.GameId==0);'
                             f'{http_state}={value};return {http_state}=={value}')
        original_http = call('execute_luau', datamodel_type='Edit', code='return ' + http_state)
        assert isinstance(original_http, bool)
        alternate = original.replace(marker, WRAPPER.replace('ENDPOINT', json.dumps(url)) + marker)
        try:
            if not original_http:
                assert edit_http(True) is True
            write_verified(original, alternate)
            switch(True)
            first = observer()
            first.begin()
            first_join = wait_for('normal admission after the DEV threshold', lambda: (r if (r := first.receipt())['detained'] and r['root'][1]<-200 else None))
            assert 1785 <= first_join['seconds'] <= 1800
            emit('entered', seconds=first_join['seconds'], debt=first_join['debt'])
            wait_for('first normal sentence checkpoint', lambda: first.receipt()['seconds'] <= 1765, 95)
            before = first.receipt()
            emit('before normal disconnect', seconds=before['seconds'])
            first.close()
            switch(False)
            def released_record():
                record = snapshot()
                return record if record and not record.get('Lease') else None
            saved = wait_for('normal close must clear the lease', released_record, 35)
            remaining = saved['RoadOrder']['Remaining']
            assert 0 < remaining <= before['seconds'] and before['seconds'] - remaining < 35
            time.sleep(12)
            assert released_record()['RoadOrder']['Remaining'] == remaining
            emit('offline; lease closed', seconds=remaining)
            switch(True)
            second = observer()
            resumed = wait_for('same character inside after rejoin', lambda: (r if (r := second.receipt())['detained'] and r['root'][1]<-200 else None))
            assert resumed['user'] == first_join['user'] and remaining-5 <= resumed['seconds'] <= remaining
            emit('real rejoin', sameUser=True, saved=remaining, loaded=resumed['seconds'], debt=resumed['debt'])
            began = last_key = time.monotonic()
            while True:
                current = second.receipt()
                elapsed = time.monotonic()-began
                if current['seconds']==0 and not current['detained'] and current['distanceToExit']<12:
                    assert current['debt']==0 and abs(elapsed-resumed['seconds'])<32
                    emit('natural release', elapsedSecondSession=round(elapsed, 2), distance=current['distanceToExit'], debt=current['debt'], root=current['root'])
                    second.close()
                    break
                assert elapsed < remaining+75, 'expected automatic release at the exterior door'
                if time.monotonic()-last_key>175:
                    second.keys(['Space'], .12)
                    last_key=time.monotonic()
                emit('remaining', seconds=current['seconds'])
                time.sleep(min(16, max(1, current['seconds']/5)))
        finally:
            if mode() == 'Play':
                switch(False)
            if mode() == 'Edit':
                if not original_http:
                    assert edit_http(False) is True
                check = call('execute_luau', datamodel_type='Edit', code=f'return {model}.Source==[====[{original}]====]')
                if check is not True:
                    write_verified(alternate, original)
                assert hashlib.sha256(place.read_bytes()).digest() == checksum
                emit('restored original source and place checksum')
            else:
                raise RuntimeError('Original Studio unavailable for Edit source verification')


if __name__ == '__main__':
    main()
