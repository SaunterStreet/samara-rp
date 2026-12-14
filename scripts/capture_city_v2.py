#!/usr/bin/env python3
"""Fixed Edit-mode review photographs via the official Studio screen_capture.

These are geometry/appearance records, never proof of gameplay input. The source
is the same baked CityV2Roads model; no character or game progress is altered.
"""
import argparse
import base64
import json
import time
from pathlib import Path
from studio_mcp import StudioMCP

ROOT=Path(__file__).resolve().parents[1]
SHOTS=[
 ('city-overhead',[0,3650,500],[0,0,0],45),
 ('centre',[-875,6.5,-577],[-640,4,-650],70),
 ('avenue',[-160,6.5,-211],[260,4,-337],70),
 ('quay',[-450,6.5,-1128],[-100,3,-1146],70),
 ('industry',[1395,6.5,690],[1200,4,650],70),
 ('private',[-1910,6.5,650],[-1840,3,440],70),
 ('highway',[1785,6.5,-245],[2070,4,-300],70),
 ('rail-overpass',[-1080,6.5,-910],[-1070,14,-980],70),
]


def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--studio-id',required=True);p.add_argument('--only');a=p.parse_args()
 out=ROOT/'docs/images/city-v2-roads';out.mkdir(parents=True,exist_ok=True)
 with StudioMCP() as studio:
  def run(code):return studio.call('execute_luau',dict(studio_id=a.studio_id,datamodel_type='Edit',code=code))
  run("assert(not game.RunService:IsRunning(),'Edit only');local c=workspace.CurrentCamera;_G.CityV2PhotoBefore={c.CFrame,c.Focus,c.FieldOfView};return true")
  try:
   for name,pos,look,fov in SHOTS:
    if a.only and name!=a.only:continue
    v=lambda pt:'Vector3.new('+','.join(map(str,pt))+')'
    run(f"task.delay(.5,function()local c=workspace.CurrentCamera;c.CFrame=CFrame.lookAt({v(pos)},{v(look)});c.Focus=CFrame.new({v(look)});c.FieldOfView={fov} end);return true")
    time.sleep(3)
    result=studio.call('screen_capture',dict(studio_id=a.studio_id,capture_id='CityV2_'+name))
    images=[b for b in result['content'] if b.get('type')=='image']
    assert len(images)==1,result
    target=out/(name+'.jpg');target.write_bytes(base64.b64decode(images[0]['data']))
    print(target.relative_to(ROOT),flush=True)
  finally:
   run("task.delay(.5,function()local c=workspace.CurrentCamera;local s=_G.CityV2PhotoBefore;c.CFrame,c.Focus,c.FieldOfView=s[1],s[2],s[3];_G.CityV2PhotoBefore=nil end);return true")


if __name__=='__main__':main()
