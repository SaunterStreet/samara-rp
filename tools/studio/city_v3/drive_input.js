// Evaluate as an expression in the Studio MCP host. Requires one running local
// SamaraCity Play session and ServerStorage.CityV3StreetDrive (test module).
// run(studioId, district, tools) performs one short physical drive in one district.
(async function run(studioId, district, tools) {
    const names = ["Historic", "Business", "Industrial", "Residential", "Private", "Embankment", "Village"];
    if (!names.includes(district)) throw new Error("Unknown district");
    async function invoke(name, args) {
        const result = await tools["mcp__Roblox_Studio__" + name](args);
        if (result.isError) throw new Error(result.content[0]?.text || name);
        return result.content[0]?.text;
    }
    const inventory = JSON.parse(await invoke("list_roblox_studios", {}));
    const studio = inventory.studios.find(s => s.id === studioId);
    if (studio?.file !== "SamaraCity.rbxl" || studio.mode !== "Play")
        throw new Error("Select the already-running SamaraCity.rbxl Play instance");
    const server = async code => JSON.parse(await invoke("execute_luau", {
        studio_id: studioId, datamodel_type: "Server", code
    }));
    // The MCP command bar runs in a different Luau VM than the game's module cache.
    // This temporary server Script lets the local fixture read the real profile/vehicle.
    await invoke("execute_luau", {studio_id:studioId, datamodel_type:"Server",code:`
        assert(game.RunService:IsStudio() and game.RunService:IsRunning())
        local ss=game.ServerStorage
        if ss:FindFirstChild("V3RoadFixtureAPI") then return "ready" end
        assert(ss:FindFirstChild("CityV3StreetDrive"), "Install the test ModuleScript in ServerStorage during Play")
        local bridge=Instance.new("BindableFunction")
        bridge.Name="V3RoadFixtureAPI" bridge.Parent=ss
        local runner=Instance.new("Script") runner.Name="V3RoadFixtureBridge"
        runner.Source=[==[
            local api=game.ServerStorage.V3RoadFixtureAPI
            local fixture=require(game.ServerStorage.CityV3StreetDrive)
            api.OnInvoke=function(operation,district)
                local player=assert(game.Players:GetPlayers()[1])
                if operation=="prepare" then return fixture.prepare(player,district) end
                if operation=="sample" then return fixture.sample(player) end
                error("Unknown operation")
            end
            api:SetAttribute("Ready",true)
        ]==]
        runner.Parent=game.ServerScriptService
        for _=1,40 do if bridge:GetAttribute("Ready") then return "ready" end task.wait(.05) end
        error("Fixture runner failed")
    `});
    const prelude = "local api=game.ServerStorage.V3RoadFixtureAPI; ";
    const sample = () => server(prelude + 'return game.HttpService:JSONEncode(api:Invoke("sample"))');
    const keys = actions => invoke("user_keyboard_input", {
        studio_id: studioId, datamodel_type: "Client", actions
    });
    const button = key => ({action: "keyPress", key_code: key});
    const wait = ms => ({action: "wait", wait_time_ms: ms});
    const hold = (key, ms) => [{action:"keyDown", key_code:key},wait(ms),{action:"keyUp",key_code:key}];
    const start = await server(prelude + `return game.HttpService:JSONEncode(api:Invoke("prepare","${district}"))`);
    const [x,y,z] = start.approach;
    await invoke("character_navigation", {studio_id:studioId,datamodel_type:"Client",x,y,z});
    const walked = await sample();
    const result = {district, start, walked};
    if (walked.walkDistance < 8) return {...result, outcome:"walking not confirmed"};
    await invoke("execute_luau", {studio_id:studioId, datamodel_type:"Client",code:`
        local p=game.Players.LocalPlayer
        local r=p.Character.HumanoidRootPart
        local seat=workspace.Vehicles["Personal_"..p.UserId.."_volna"].DriverSeat
        local dir=(seat.Position-r.Position)*Vector3.new(1,0,1)
        workspace.CurrentCamera.CFrame=CFrame.lookAt(r.Position+Vector3.yAxis*2-dir.Unit*4.5,seat.Position)
        return "ready"
    `});
    await keys([...hold(start.prompt,200),wait(500)]);
    const entered = await sample();
    result.entered = entered;
    if (!entered.seated) return {...result, outcome:"driver seat not reached; inspect the visible prompt and HUD"};
    // No CFrame, velocity, control remote, seat mutation or target following
    // after the test starts. All vehicle controls go through the real bindings.
    await keys(hold("W",2400));
    result.moving=await sample();
    await keys(hold("S",550));
    result.braking=await sample();
    const end=result.braking;
    const traveled=end.along>=18 && Math.abs(end.lateral)<7 && end.upright>.85;
    const onRoad=[result.moving,end].every(s=>s.seated && s.underbody.endsWith(".Asphalt") && !s.reset);
    if (end.kmh>9) await keys(hold("S",450));
    await keys([button("E"),wait(450)]);
    result.exited=await sample();
    result.outcome=traveled && onRoad && !result.exited.seated ? "observed" : "inspect samples";
    return result;
})
