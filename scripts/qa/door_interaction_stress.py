"""Perform 30 consecutive real door transitions in a selected, local Studio Play.

Python 3.10+. Prerequisite: a profile whose phone and language settings are accessible.
Only exterior staging, viewport selection and camera direction are prepared. No door
transition, job or language is invoked through a remote or module by the test.
"""
import argparse
import json
import time
from pathlib import Path

from interior_doors import Play, StudioMCP
from ui_screen_atlas import Atlas


def test_doors(play, output):
    doors = sorted(play.listing(), key=lambda d: (d[1] != "Station", d[1], d[0]))
    first, extras = {}, []
    for door in doors:
        if door[1] in first:
            extras.append(door)
        else:
            first[door[1]] = door
    sequence = (list(first.values()) + extras)[:30]
    assert len(sequence) == 30 and len({r[0] for r in sequence}) == 30
    play.observe_prompts()

    def room():
        return play.lua("return game.Players.LocalPlayer:GetAttribute('InteriorId') or ''", "Client")

    def expect_room(value):
        deadline = time.monotonic() + 5
        while room() != value:
            if time.monotonic() > deadline:
                raise RuntimeError(f"Expected room {value!r}; observed {room()!r}")
            time.sleep(0.12)

    rows = []
    atlas = None
    initial_device = play.lua("return game.StudioDeviceSimulatorService:GetDeviceAsync()", "Client")
    initial_language = play.lua("return game.Players.LocalPlayer:GetAttribute('InterfaceLocale') or 'ru'", "Client")

    def device(name):
        play.lua(f"game.StudioDeviceSimulatorService:SetDeviceAsync({json.dumps(name)});return 'ok'", "Client")
        time.sleep(0.6)
        ui = Atlas(play, output.parent, "doors", name, "")
        ui.calibrate()
        return ui

    def set_language(ui, language):
        if play.lua("return game.Players.LocalPlayer:GetAttribute('InterfaceLocale')", "Client") != language:
            ui.tap("Phone")
            ui.tap("AudioSettings")
            ui.tap("Language" + language.upper())
            ui.tap("CloseCivic")

    try:
        expect_room("")
        for i, (name, template, _, _) in enumerate(sequence):
            if i in (0, 15):
                atlas = device("default" if i == 0 else "samsung_galaxy_a06")
            language = "en" if (i // 5) % 2 == 0 else "ru"
            if i % 5 == 0:
                set_language(atlas, language)
            time.sleep(1.35)
            play.lua(f"""
local player=game.Players:GetPlayers()[1]
local door=assert(workspace.City.Doors:FindFirstChild({json.dumps(name)}))
local forward=(door.CFrame.LookVector*Vector3.new(1,0,1)).Unit
local pos=door.Position+forward*4.8+Vector3.yAxis*0.8
player:RequestStreamAroundAsync(pos,3)
local character=player.Character
character:PivotTo(CFrame.lookAt(pos,pos-forward)*character.HumanoidRootPart.CFrame:ToObjectSpace(character:GetPivot()))
return 'ready'
""")
            play.look()
            if i < 15:
                play.key("W")
            time.sleep(0.4)
            if i < 15:
                play.key("E")
            else:
                atlas.tap("Interact")
            expect_room(template)
            if i % 3 == 0:
                atlas.tap("Phone")
                atlas.tap("CloseCivic")
            time.sleep(1.35)
            play.lua("""
local p=game.Players.LocalPlayer
local eye=p.Character.HumanoidRootPart.Position+Vector3.yAxis*1.2
local exit=workspace.Interiors[p:GetAttribute('InteriorId')].Exit
local direction=((eye-exit.Position)*Vector3.new(1,0,1)).Unit
workspace.CurrentCamera.CFrame=CFrame.lookAt(eye,eye+direction*15)
return 'ready'
""", "Client")
            time.sleep(0.3)
            view = play.exit_view(template)
            if i >= 15 or i % 2 == 0:
                atlas.tap("Interact")
            else:
                play.key("E")
            expect_room("")
            rows.append({"door": name, "room": template, "locale": language, "touch": i >= 15, "exit": view})
            output.write_text(json.dumps(rows, ensure_ascii=False, indent=2))
    finally:
        atlas = device(initial_device)
        set_language(atlas, initial_language)


if __name__ == "__main__":
    args = argparse.ArgumentParser()
    args.add_argument("--studio-id", required=True)
    args.add_argument("--output", type=Path, default=Path("build/px/repeat-doors.json"))
    opt = args.parse_args()
    opt.output.parent.mkdir(parents=True, exist_ok=True)
    with StudioMCP() as connection:
        test_doors(Play(connection, opt.studio_id, "SamaraCity.rbxl", opt.output.parent), opt.output)
