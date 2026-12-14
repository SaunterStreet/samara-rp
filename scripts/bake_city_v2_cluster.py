#!/usr/bin/env python3
"""Bake the five reviewed service buildings in Studio Edit. No live storage."""
import argparse,base64,hashlib,json,time
from pathlib import Path
from studio_mcp import StudioMCP
ROOT=Path(__file__).resolve().parents[1]

def source_hash():
 h=hashlib.sha256()
 for path in ['assets/city-v2/cluster-layout.json','tests/studio/city-v2/ClusterBlockBaker.luau','src/shared/world/CityRegistry.luau','assets/city-v2/cluster-art-templates.rbxm','assets/creator-store/templates.rbxmx','src/server/world/CivicScenes.luau']:
  payload=(ROOT/path).read_bytes()
  if path=='src/shared/world/CityRegistry.luau':
   # Only fromLayout is executed by this baker. Runtime Stage G adapters do
   # not change the reviewed block. Keep its actual authoring dependency in
   # the hash, so a desk/door/parking change still requires a fresh bake.
   source=payload.decode()
   payload=source[source.index('function Registry.fromLayout'):source.index('\nlocal function vector')].strip().encode()
  h.update(path.encode());h.update(payload)
 return h.hexdigest()

def decode(r):return json.loads('\n'.join(b['text'] for b in r['content'] if b['type']=='text'))

def main():
 p=argparse.ArgumentParser();p.add_argument('--studio-id',required=True);a=p.parse_args()
 layout=json.loads((ROOT/'assets/city-v2/cluster-layout.json').read_text())
 with StudioMCP() as c:
  def run(code):return decode(c.call('execute_luau',dict(studio_id=a.studio_id,datamodel_type='Edit',code=code)))
  registry=(ROOT/'src/shared/world/CityRegistry.luau').read_text();baker=(ROOT/'tests/studio/city-v2/ClusterBlockBaker.luau').read_text()
  run("assert(game.GameId==0 and not game.RunService:IsRunning(),'Unpublished Edit only');local r=Instance.new('ModuleScript');r.Source="+json.dumps(registry,ensure_ascii=False)+";r.Parent=game.ServerStorage;local b=Instance.new('ModuleScript');b.Source="+json.dumps(baker,ensure_ascii=False)+";b.Parent=game.ServerStorage;local layout=game.HttpService:JSONDecode("+json.dumps(json.dumps(layout,ensure_ascii=False),ensure_ascii=False)+");_G.ClusterBake={done=false};task.spawn(function()local ok,result=pcall(function()return require(b).build(layout,require(r).fromLayout(layout))end);if ok then _G.ClusterBake.result=result else _G.ClusterBake.error=tostring(result)end;_G.ClusterBake.done=true;r:Destroy();b:Destroy()end);return true")
  while True:
   s=run("return {done=_G.ClusterBake.done,error=_G.ClusterBake.error}")
   if s.get('done'):break
   time.sleep(1)
  assert not s.get('error'),s
  for key,file in [('model','cluster-scene.rbxm'),('phones','cluster-phone-models.rbxm'),('terrain','cluster-terrain-region.rbxm')]:
   info=run("local o=_G.ClusterBake.result."+key+";if o:IsA('Model')then o:SetAttribute('ClusterBuildHash',"+json.dumps(source_hash())+")end;local b=game.SerializationService:SerializeInstancesAsync({o});_G.ClusterExport=buffer.tostring(game.EncodingService:Base64Encode(b));return{length=#_G.ClusterExport}")
   with (ROOT/'assets/city-v2'/file).open('wb') as f:
    for start in range(0,info['length'],48000):
     chunk=run(f"return{{payload=_G.ClusterExport:sub({start+1},{start+48000})}}")
     f.write(base64.b64decode(chunk['payload']))
   print('Saved '+file,flush=True)
  info=run("local r=_G.ClusterBake.result.model;local parts={};local count,lights,tri=0,0,0;for _,v in r:GetDescendants()do count+=1;if v:IsA('Light')then lights+=1 end;if v:IsA('BasePart')then table.insert(parts,{name=v:GetFullName(),class=v.ClassName,size={v.Size.X,v.Size.Y,v.Size.Z},cframe={v.CFrame:GetComponents()},transparency=v.Transparency,shape=if v:IsA('Part')then v.Shape.Name else nil,collide=v.CanCollide,specialMesh=v:FindFirstChildOfClass('SpecialMesh')~=nil});if v:IsA('PartOperation')then tri+=v.TriangleCount end end end;_G.ClusterInventory={instances=count,parts=parts,lights=lights,csgTriangles=tri};_G.ClusterInventoryText=buffer.tostring(game.EncodingService:Base64Encode(buffer.fromstring(game.HttpService:JSONEncode(_G.ClusterInventory))));return{length=#_G.ClusterInventoryText}")
  payload=[]
  for start in range(0,info['length'],48000):
   payload.append(run(f"return{{payload=_G.ClusterInventoryText:sub({start+1},{start+48000})}}")['payload'])
  inv=json.loads(base64.b64decode(''.join(payload)))
  # MCP serializes Luau arrays with numeric string keys in some versions.
  def arrays(x):
   if isinstance(x,dict):
    if x and all(k.isdigit() for k in x):return [arrays(x[str(i)]) for i in range(1,len(x)+1)]
    return {k:arrays(v) for k,v in x.items()}
   return [arrays(v) for v in x] if isinstance(x,list) else x
  inv=arrays(inv);inv['sourceHash']=source_hash();inv['sceneHash']=hashlib.sha256((ROOT/'assets/city-v2/cluster-scene.rbxm').read_bytes()).hexdigest()
  (ROOT/'assets/city-v2/cluster-inventory.json').write_text(json.dumps(inv,separators=(',',':')))
  print(json.dumps({k:len(v) if k=='parts' else v for k,v in inv.items() if k not in ('sourceHash','sceneHash')}),flush=True)

if __name__=='__main__':main()
