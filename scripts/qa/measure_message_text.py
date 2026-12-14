"""Read every live world prompt and measure real TextLabels offscreen without changing controls."""
import argparse
import json
from pathlib import Path
from interior_doors import Play, StudioMCP, ROOT

PROMPTS = """
local out, seen = {}, {}
local total=0
for _,p in workspace:GetDescendants() do
 if p:IsA("ProximityPrompt") then
  total+=1
  local r={id=p:GetFullName(),action=p.ActionText,object=p.ObjectText,detail=p:GetAttribute("InteriorDoor")==true or p.Name=="FactoryStation",key=p.KeyboardKeyCode.Name,hold=p.HoldDuration>0}
  local key=table.concat({r.action,r.object,tostring(r.detail),r.key,tostring(r.hold)},"|")
  if not seen[key] then seen[key]=true;table.insert(out,r) end
 end
end
return game.HttpService:JSONEncode({rows=out,total=total})
"""


def main():
    args=argparse.ArgumentParser(description=__doc__)
    args.add_argument("--studio-id",required=True)
    args.add_argument("--output",type=Path,default=ROOT/"build/px/textfits.json")
    opt=args.parse_args()
    opt.output.parent.mkdir(parents=True,exist_ok=True)
    with StudioMCP() as conn:
        play=Play(conn,opt.studio_id,"SamaraCity.rbxl",opt.output.parent)
        census=json.loads(play.lua(PROMPTS))
        source=(ROOT/"tests/studio/MessageTextFits.luau").read_text()
        blank = [row["id"] for row in census["rows"] if not row["action"].strip() or not row["object"].strip()]
        results=[]
        for w,h,touch in [(1920,1080,False),(705,338,True)]:
            for lang in ("ru","en"):
                json_rows=json.dumps(census["rows"],ensure_ascii=False)
                script="local run=(function()\n"+source+"\nend)()\n"
                script+=f"local prompts=game.HttpService:JSONDecode([==[{json_rows}]==]);return game.HttpService:JSONEncode(run(prompts,{w},{h},'{lang}',{str(touch).lower()}))"
                result=json.loads(play.lua(script,"Client"))
                results.append(result)
                opt.output.write_text(json.dumps({"serverInstances":census["total"],"emptyCaptions":blank,"results":results},ensure_ascii=False,indent=1))
                print(w,h,lang,result["toastCount"],result["promptCount"],"fail",len(result["failures"]),flush=True)
        if blank or any(r["failures"] for r in results):
            raise SystemExit(1)


if __name__=="__main__": main()
