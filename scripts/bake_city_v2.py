#!/usr/bin/env python3
"""Bake offline polygon output in a selected Studio Edit document via official MCP.

No publishing, DataStore, plugins, runtime mesh APIs, or gameplay input. A local
HTTP server supplies authoring bytes; only final rbxm files enter the Rojo tree.
"""
from pathlib import Path
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from functools import partial
import argparse
import base64
import json
import os
import threading
import hashlib
import time
import subprocess
import sys
from studio_mcp import StudioMCP
from build_city_v2 import compile_layout

ROOT=Path(__file__).resolve().parents[1]


def decoded(result):
    text='\n'.join(v['text'] for v in result.get('content',[]) if v.get('type')=='text')
    try:return json.loads(text)
    except ValueError:return text


def main():
    p=argparse.ArgumentParser()
    p.add_argument('layout',type=Path)
    p.add_argument('--studio-id',required=True)
    p.add_argument('--prefix',default='prototype')
    p.add_argument('--no-upload',action='store_true',help='Refuse any changed cloud texture')
    args=p.parse_args()
    output=ROOT/'build'/('city-v2-'+args.prefix+'-authoring')
    compile_layout(args.layout,output)
    class Quiet(SimpleHTTPRequestHandler):
        def log_message(self,*_):pass
    server=ThreadingHTTPServer(('127.0.0.1',0),partial(Quiet,directory=str(output)))
    threading.Thread(target=server.serve_forever,daemon=True).start()
    url=f'http://127.0.0.1:{server.server_address[1]}/'
    source=(ROOT/'tests/studio/city-v2/OfflineBaker.luau').read_text()
    with StudioMCP() as studio:
        def run(code):
            return decoded(studio.call('execute_luau',dict(studio_id=args.studio_id,datamodel_type='Edit',code=code)))
        initial=run("assert(game:GetService('RunService'):IsStudio() and not game:GetService('RunService'):IsRunning() and game.GameId==0,'Unpublished Studio Edit only');return {http=game.HttpService.HttpEnabled}")
        # Upload only changed original masks; every ID and exact PNG hash is
        # retained next to the baked model for reproducibility and re-import.
        manifest_path=ROOT/'assets/city-v2'/(args.prefix+'-paint-atlases.json')
        manifest=json.loads(manifest_path.read_text()) if manifest_path.exists() else {}
        scene=json.loads((output/'scene.json').read_text())
        pending=[]
        for name in scene['paintAtlases']:
            digest=hashlib.sha256((output/name).read_bytes()).hexdigest()
            if manifest.get(name,{}).get('sha256')!=digest:pending.append(name)
        assert not (args.no_upload and pending), 'Cloud upload disabled; changed paint atlases: '+repr(pending)
        for start in range(0,len(pending),6):
            names=pending[start:start+6]
            response=decoded(studio.call('upload_image',dict(studio_id=args.studio_id,imagePaths=[url+name for name in names])))
            for name in names:
                asset=response[url+name]
                manifest[name]=dict(assetId=asset,sha256=hashlib.sha256((output/name).read_bytes()).hexdigest(),size=[1024,1024],source='Original road-geometry raster')
            print(f'Uploaded paint atlases {start+len(names)}/{len(pending)}',flush=True)
        active={name:manifest[name] for name in scene['paintAtlases']}
        manifest_path.write_text(json.dumps(active,ensure_ascii=False,indent=2)+'\n')
        for name in scene['paintAtlases']:
            (ROOT/'assets/city-v2'/(args.prefix+'-'+name)).write_bytes((output/name).read_bytes())
        for chunk in scene['chunks']:
            if chunk.get('paintAtlas'):chunk['paintAtlas']['assetId']=manifest[chunk['paintAtlas']['file']]['assetId']
        (output/'scene.json').write_text(json.dumps(scene,separators=(',',':')))
        try:
            run("game.HttpService.HttpEnabled=true;local m=Instance.new('ModuleScript');m.Name='CityV2OfflineBaker';m.Source="+json.dumps(source)+";m.Parent=game.ServerStorage;_G.CityV2Bake=require(m).start("+json.dumps(url)+");return {started=true}")
            last=None
            while True:
                state=run("local s=_G.CityV2Bake;return {phase=s.phase,progress=s.progress,total=s.total,done=s.done,error=s.error}")
                if state!=last:
                    print(json.dumps(state,ensure_ascii=False),flush=True);last=state
                if state.get('done'):break
                time.sleep(1)
            if state.get('error'):raise RuntimeError(state['error'])
            dest=ROOT/'assets/city-v2'
            for field,suffix in [('model','scene'),('region','terrain-region')]:
                info=run("local b=game:GetService('SerializationService'):SerializeInstancesAsync({_G.CityV2Bake."+field+"});_G.CityBExport=buffer.tostring(game:GetService('EncodingService'):Base64Encode(b));return {length=#_G.CityBExport}")
                temp=output/(suffix+'.rbxm')
                with temp.open('wb') as f:
                    for start in range(0,info['length'],48000):
                        part=run(f"return {{payload=string.sub(_G.CityBExport,{start+1},{start+48000})}}")
                        f.write(base64.b64decode(part['payload']))
                final=dest/(args.prefix+'-'+suffix+'.rbxm')
                os.replace(temp,final)
                print(f'Saved {final.relative_to(ROOT)} ({final.stat().st_size} bytes)',flush=True)
            # The footprint inventory is the baked model's reproducible scanner
            # input; exact collision/render sampling remains a Studio gate.
            (dest/(args.prefix+'-surfaces.json')).write_bytes((output/'surfaces.json').read_bytes())
            (dest/(args.prefix+'-network.json')).write_bytes((output/'network.json').read_bytes())
            metrics=run("local n,c,t,l=0,0,0,0;for _,o in _G.CityV2Bake.model:GetDescendants()do n+=1;if o:IsA('BasePart')then c+=1 end;if o:IsA('PartOperation')then t+=o.TriangleCount end;if o:IsA('Light')then l+=1 end end;return{instances=n,parts=c,csgTriangles=t,lights=l,cells=workspace.Terrain:CountCells()}")
            inventory_path=dest/(args.prefix+'-surfaces.json')
            inventory=json.loads(inventory_path.read_text());inventory['bakeStats']=metrics
            inventory_path.write_text(json.dumps(inventory,separators=(',',':')))
            print(json.dumps(metrics),flush=True)
            subprocess.run([sys.executable,str(ROOT/'scripts/_archive/city-v2/audit_city_v2.py'),'--studio-id',args.studio_id,'--prefix',args.prefix,'--save'],check=True,cwd=ROOT)
        finally:
            run('game.HttpService.HttpEnabled='+str(initial['http']).lower()+';return true')
            server.shutdown()


if __name__=='__main__':
    main()
