"""Photograph the authored rooms in a local running Studio with matched eye positions.

This separate photographic pass may place the observer near a viewpoint for streaming.
Door acceptance itself runs first via interior_doors.py with real E and no camera aim
after entry. This tool does not run a game action, save or publish a place.
"""
import argparse
import json
import time
from pathlib import Path

from interior_doors import CAMERAS, Play, StudioMCP

LIVING = {
    "ApartmentKhrushchev": ((4.2,5.5,11.9),(9.5,3.5,6.8)),
    "ApartmentPanel": ((-7.2,5.5,13.5),(-13.4,3.2,5.8)),
    "ApartmentModern": ((-13.3,5.5,12.6),(-3.7,3.45,4.4)),
}

def photograph(play, room, view, suffix):
    eye,target = view
    def vector(v):
        return "Vector3.new(" + ",".join(str(float(value)) for value in v) + ")"
    coords=json.loads(play.lua(f"""
local model = workspace.Interiors[{json.dumps(room)}]
local origin = model.Origin.CFrame
local eye = origin * {vector(eye)}
local target = origin * {vector(target)}
local player = game.Players:GetPlayers()[1]
local char = player.Character
local root = char.HumanoidRootPart
local back = (eye - target) * Vector3.new(1,0,1)
local observer = eye - Vector3.yAxis*2.2 + back.Unit*2.0
char:PivotTo(CFrame.new(observer) * root.CFrame:ToObjectSpace(char:GetPivot()))
if workspace.StreamingEnabled then player:RequestStreamAroundAsync(eye, 3) end
return game.HttpService:JSONEncode({{{{eye.X,eye.Y,eye.Z}},{{target.X,target.Y,target.Z}}}})
"""))
    # Preload just this room's authored furniture meshes. Do not include UI or city assets.
    play.lua(f"""
local room = workspace.Interiors:WaitForChild({json.dumps(room)},4)
assert(room,"Room did not stream to observer")
local meshes = {{}}
for _,item in room:GetDescendants() do
	if item:IsA("MeshPart") and item.Transparency < 1 then table.insert(meshes,item) end
end
local done = false
task.spawn(function() pcall(game.ContentProvider.PreloadAsync, game.ContentProvider, meshes) done=true end)
local deadline=os.clock()+4
while not done and os.clock()<deadline do task.wait(.05) end
local camera=workspace.CurrentCamera
local eye={vector(coords[0])}
local target={vector(coords[1])}
camera.CameraType=Enum.CameraType.Scriptable
camera.CFrame=CFrame.lookAt(eye,target)
camera.Focus=CFrame.new(target)
-- SurfaceGui visibility and glyph caches follow the rendered camera, not the
-- server's streaming request. Let the exact photo view render before capture.
for _=1,14 do game.RunService.RenderStepped:Wait() end
task.wait(.3)
return tostring(#meshes)
""", "Client")
    # The native capture otherwise takes its own third-person view in Play.
    play.photo(room+suffix,camera_position=coords[0],look_at_position=coords[1])


if __name__=="__main__":
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--studio-id",required=True)
    ap.add_argument("--file",required=True)
    ap.add_argument("--output",required=True,type=Path)
    args=ap.parse_args();args.output.mkdir(parents=True,exist_ok=True)
    with StudioMCP() as connection:
        play=Play(connection,args.studio_id,args.file,args.output)
        camera=json.loads(play.lua('return game.HttpService:JSONEncode({workspace.CurrentCamera.CFrame:GetComponents()})',"Client"))
        outside=json.loads(play.lua("""
local pl=game.Players:GetPlayers()[1]
assert(not pl:GetAttribute("InteriorId"),"Complete the actual door route first")
return game.HttpService:JSONEncode({pl.Character:GetPivot():GetComponents()})
"""))
        try:
            for room,view in CAMERAS.items():
                photograph(play,room,view,"-eye")
                if room in LIVING:
                    photograph(play,room,LIVING[room],"-living")
                print(room,flush=True)
        finally:
            cf="CFrame.new("+",".join(str(n) for n in outside)+")"
            play.lua(f"""
local pl=game.Players:GetPlayers()[1]
local frame={cf}
if workspace.StreamingEnabled then pl:RequestStreamAroundAsync(frame.Position,3) end
pl.Character:PivotTo(frame)
pl.Character.HumanoidRootPart.AssemblyLinearVelocity=Vector3.zero
pl.Character.HumanoidRootPart.AssemblyAngularVelocity=Vector3.zero
return "outside"
""")
            saved="CFrame.new("+",".join(str(n) for n in camera)+")"
            play.lua(f"""
local c=workspace.CurrentCamera
c.CameraSubject=game.Players.LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
c.CameraType=Enum.CameraType.Custom
c.CFrame={saved}
return "restored"
""","Client")
