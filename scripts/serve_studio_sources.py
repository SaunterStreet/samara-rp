"""Temporary loopback-only canonical Source importer. No assets uploaded or game HTTP dependency.

Build Rojo sourcemap first; the Studio MCP importer restores HttpEnabled after use.
Only mapped .luau source files are served. No config, credentials or arbitrary file paths.
"""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
from urllib.parse import unquote

ROOT=Path(__file__).resolve().parent.parent
nodes=[];files={}
def visit(node,path):
    entry={'Path':path,'Class':node['className']}
    for filename in node.get('filePaths',[]):
        if filename.endswith('.luau'):
            full=(ROOT/filename).resolve()
            assert full.is_relative_to(ROOT/'src')
            key=full.relative_to(ROOT).as_posix();files[key]=full;entry['File']=key
    nodes.append(entry)
    for child in node.get('children',[]):visit(child,path+[child['name']])
def refresh_manifest():
    nodes.clear();files.clear()
    visit(json.loads((ROOT/'build/sourcemap.json').read_text()),[])
    return json.dumps({'Nodes':nodes,'Sources':len(files)}).encode()
refresh_manifest()
class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        key=unquote(self.path.split('?',1)[0]).lstrip('/')
        if key=='manifest':body=refresh_manifest()
        elif key in files:body=files[key].read_bytes()
        else:self.send_error(404);return
        self.send_response(200);self.send_header('Content-Type','text/plain; charset=utf-8');self.send_header('Content-Length',str(len(body)));self.send_header('Cache-Control','no-store');self.end_headers();self.wfile.write(body)
    def log_message(self,*args):pass
print('Loopback canonical Source importer: 127.0.0.1:34873',len(files),'sources',flush=True)
ThreadingHTTPServer(('127.0.0.1',34873),Handler).serve_forever()
