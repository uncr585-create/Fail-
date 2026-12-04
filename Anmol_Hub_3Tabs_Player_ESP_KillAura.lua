-- Anmol Hub Clean 3 Tabs + Optional Lobby Void Chest
-- New independent script. No hidden farm, crystal, auto-swing, cutscene or Bounty loops.
-- Player / ESP / Kill Aura. Everything OFF until manually enabled.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then Players:GetPropertyChangedSignal("LocalPlayer"):Wait(); LocalPlayer=Players.LocalPlayer end
local env = (type(getgenv)=="function" and getgenv()) or _G
pcall(function() if type(env.ANMOL_CLEAN_UNLOAD)=="function" then env.ANMOL_CLEAN_UNLOAD() end end)
pcall(function() if type(env.MiyuGUI_DTEC_UNLOAD)=="function" then env.MiyuGUI_DTEC_UNLOAD() end end)
pcall(function()
    local old=env.MiyuGUI_OBSIDIAN_LIBRARY
    if old and old.Unloaded~=true and type(old.Unload)=="function" then
        if type(old.UnloadSignals)=="table" then table.clear(old.UnloadSignals) end
        old:Unload()
    end
end)

local S={_unloading=false}
local library, espGui, espLoop=false,nil,false
local connections={}
local state={speed=false,boost=50,mult=2,jump=50,fly=false,flySpeed=1,noclip=false,fullbright=false}
local combat={enabled=false,range=50,autoEquip=false}
local esp={range=2000,names=true,distance=true,tracers=false,
    loot=false,lootFilters={},mobs=false,ores=false,chests=false,
    dungeons=false,mines=false,villages=false,spiderpit=false,goblinring=false}
local lobbyPlace=101906032112547
local chest={enabled=false,lastBuy=0,nextAllowed=0,busy=false,notification="",label=nil}
local markerMap, traceMap={},{}
local flyObjects={}
local savedLight=nil
local UI_FOOTER="Clean build · Player · ESP · Kill Aura"
local function con(name, conn)
    if connections[name] then pcall(function() connections[name]:Disconnect() end) end
    connections[name]=conn
end
local function disconnect(name)
    if connections[name] then pcall(function() connections[name]:Disconnect() end) end
    connections[name]=nil
end
local function hum()
    local c=LocalPlayer.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end
local function root()
    local c=LocalPlayer.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end
function S.getRoot() return root() end
function S.getHumanoid() return hum() end
local function posOf(inst)
    if not inst then return nil end
    if inst:IsA("BasePart") then return inst.Position,inst end
    if inst:IsA("Attachment") then return inst.WorldPosition,inst.Parent end
    if inst:IsA("Model") then
        local p=inst.PrimaryPart or inst:FindFirstChild("HumanoidRootPart") or inst:FindFirstChildWhichIsA("BasePart",true)
        if p then return p.Position,p end
        local ok,cf=pcall(function() return inst:GetPivot() end)
        if ok then return cf.Position,nil end
    end
    local p=inst:FindFirstChildWhichIsA("BasePart",true)
    return p and p.Position or nil,p
end
local function notify(title,msg,t)
    print("[Anmol Clean] "..title..": "..tostring(msg))
    if library and library.Notify then pcall(function() library:Notify(title.." · "..tostring(msg),t or 4) end) end
end
S.notify=notify

-- Player actions (no startup changes).
local function applyMovement()
    local h=hum()
    if not h then return end
    if state.speed then
        h:SetAttribute("SpeedBoost",state.boost)
        h:SetAttribute("SpeedMultiplier",state.mult)
        h:SetAttribute("SpeedPotionMultiplier",1)
        h:SetAttribute("ClassAuraSpeedMultiplier",1)
        h:SetAttribute("MaxSpeed",500)
    end
    h.UseJumpPower=true
    h.JumpPower=state.jump
end
local function setSpeed(on)
    state.speed=on==true
    disconnect("speed")
    if state.speed then
        applyMovement()
        con("speed",RunService.Heartbeat:Connect(function()
            if not state.speed then return end
            local now=os.clock()
            if now-(state._speedAt or 0)>0.25 then state._speedAt=now; applyMovement() end
        end))
    else
        local h=hum()
        if h then
            h:SetAttribute("SpeedBoost",0)
            h:SetAttribute("SpeedMultiplier",1)
            h:SetAttribute("MaxSpeed",math.huge)
        end
    end
end
local function setNoclip(on)
    state.noclip=on==true
    disconnect("noclip")
    if state.noclip then
        con("noclip",RunService.Stepped:Connect(function()
            local c=LocalPlayer.Character
            if c then for _,p in ipairs(c:GetDescendants()) do
                if p:IsA("BasePart") and p.CanCollide then p.CanCollide=false end
            end end
        end))
    end
end
local function clearFly()
    disconnect("fly");disconnect("flyKeysIn");disconnect("flyKeysOut")
    for _,v in ipairs(flyObjects) do if v.Parent then v:Destroy() end end
    flyObjects={}
    local h=hum();if h then h.PlatformStand=false end
end
local function setFly(on)
    state.fly=on==true
    clearFly()
    if not state.fly then return end
    local keys={w=false,s=false,a=false,d=false,e=false,q=false}
    con("flyKeysIn",UserInputService.InputBegan:Connect(function(input,processed)
        if processed then return end
        local k=string.lower(input.KeyCode.Name)
        if keys[k]~=nil then keys[k]=true end
    end))
    con("flyKeysOut",UserInputService.InputEnded:Connect(function(input)
        local k=string.lower(input.KeyCode.Name)
        if keys[k]~=nil then keys[k]=false end
    end))
    con("fly",RunService.Heartbeat:Connect(function()
        if not state.fly then return end
        local h,r,c=hum(),root(),Workspace.CurrentCamera
        if not h or not r or not c or h.Health<=0 then return end
        h.PlatformStand=true
        local bg=r:FindFirstChild("AnmolCleanFlyGyro")
        if not bg then
            bg=Instance.new("BodyGyro");bg.Name="AnmolCleanFlyGyro"
            bg.P=9e4;bg.MaxTorque=Vector3.new(9e9,9e9,9e9);bg.Parent=r;table.insert(flyObjects,bg)
        end
        local bv=r:FindFirstChild("AnmolCleanFlyVelocity")
        if not bv then
            bv=Instance.new("BodyVelocity");bv.Name="AnmolCleanFlyVelocity"
            bv.MaxForce=Vector3.new(9e9,9e9,9e9);bv.Parent=r;table.insert(flyObjects,bv)
        end
        local move=h.MoveDirection
        if keys.w or keys.s or keys.a or keys.d then
            move=(keys.w and c.CFrame.LookVector or Vector3.zero)
                -(keys.s and c.CFrame.LookVector or Vector3.zero)
                +(keys.d and c.CFrame.RightVector or Vector3.zero)
                -(keys.a and c.CFrame.RightVector or Vector3.zero)
        end
        local vertical=(keys.e and 1 or 0)-(keys.q and 1 or 0)
        local dir=move+Vector3.new(0,vertical,0)
        local speed=math.clamp(state.flySpeed,1,10)*40
        bv.Velocity=(dir.Magnitude>0.05 and dir.Unit or Vector3.zero)*speed
        bg.CFrame=c.CFrame
    end))
end
local function setFullbright(on)
    state.fullbright=on==true
    disconnect("fullbright")
    if not on then
        if savedLight then
            pcall(function()
                for k,v in pairs(savedLight) do Lighting[k]=v end
            end)
        end
        savedLight=nil
        return
    end
    savedLight={Brightness=Lighting.Brightness,ClockTime=Lighting.ClockTime,
        GlobalShadows=Lighting.GlobalShadows,Ambient=Lighting.Ambient,
        OutdoorAmbient=Lighting.OutdoorAmbient,FogEnd=Lighting.FogEnd}
    con("fullbright",RunService.RenderStepped:Connect(function()
        Lighting.Brightness=2;Lighting.ClockTime=12;Lighting.GlobalShadows=false
        Lighting.Ambient=Color3.new(1,1,1)
        Lighting.OutdoorAmbient=Color3.new(1,1,1);Lighting.FogEnd=100000
    end))
end

-- ESP: highlights and labels exist ONLY while a selected ESP toggle is ON.
local colors={
    loot=Color3.fromRGB(255,220,60),mob=Color3.fromRGB(255,70,70),
    ore=Color3.fromRGB(80,220,255),chest=Color3.fromRGB(255,190,80),
    dungeon=Color3.fromRGB(180,90,255),mine=Color3.fromRGB(255,160,50),
    village=Color3.fromRGB(80,255,120),spiderpit=Color3.fromRGB(255,90,160),
    goblinring=Color3.fromRGB(120,240,140)
}
local function anyEsp()
    return esp.loot or esp.mobs or esp.ores or esp.chests or esp.dungeons
        or esp.mines or esp.villages or esp.spiderpit or esp.goblinring
end
local function destroyMarkers()
    for _,v in pairs(markerMap) do
        if v.bill then v.bill:Destroy() end
        if v.hi then v.hi:Destroy() end
    end
    markerMap={}
    for _,line in pairs(traceMap) do pcall(function()line:Remove()end) end
    traceMap={}
    if espGui then espGui:Destroy();espGui=nil end
end
local function ensureEspGui()
    if espGui and espGui.Parent then return espGui end
    espGui=Instance.new("ScreenGui")
    espGui.Name="AnmolCleanESP";espGui.ResetOnSpawn=false
    espGui.Parent=LocalPlayer:WaitForChild("PlayerGui")
    return espGui
end
local function isLootSelected(name)
    if #esp.lootFilters==0 then return false end
    local n=string.lower(name)
    for _,v in ipairs(esp.lootFilters) do
        if v=="All Items" or n:find(string.lower(v),1,true) then return true end
    end
    return false
end
local function collectTargets()
    local targets, seen={},{}
    local r=root()
    if not r then return targets end
    local function add(obj,display,kind)
        if not obj or not obj.Parent or seen[obj] then return end
        local pos,part=posOf(obj)
        if not pos or not part or not part:IsA("BasePart") then return end
        local dist=(r.Position-pos).Magnitude
        if dist>esp.range then return end
        seen[obj]=true
        table.insert(targets,{obj=obj,part=part,pos=pos,label=display,kind=kind,dist=dist})
    end
    if esp.loot then
        local folder=Workspace:FindFirstChild("Items")
        if folder then for _,obj in ipairs(folder:GetChildren()) do
            if isLootSelected(obj.Name) then add(obj,obj.Name,"loot") end
        end end
        for _,obj in ipairs(CollectionService:GetTagged("DungeonLootHighlightTarget")) do
            if isLootSelected(obj.Name) then add(obj,obj.Name,"loot") end
        end
    end
    if esp.mobs then
        local folder=Workspace:FindFirstChild("Npc") or Workspace:FindFirstChild("NPC")
        local function addMob(obj)
            local model=obj:IsA("Model") and obj or obj:FindFirstAncestorOfClass("Model")
            if not model or Players:GetPlayerFromCharacter(model) then return end
            local h=model:FindFirstChildOfClass("Humanoid")
            if h and h.Health>0 and model:GetAttribute("NpcFaction")~="FriendlyCompanion" then
                add(model,tostring(model:GetAttribute("RealName") or model.Name),"mob")
            end
        end
        if folder then for _,obj in ipairs(folder:GetChildren()) do addMob(obj) end end
        for _,obj in ipairs(CollectionService:GetTagged("NpcManager")) do addMob(obj) end
    end
    if esp.ores then
        local function addOre(obj)
            local oreType=obj:GetAttribute("SessionOreType")
            if type(oreType)=="string" and oreType~="" then add(obj,oreType,"ore") end
        end
        for _,obj in ipairs(CollectionService:GetTagged("Ore")) do addOre(obj) end
        for _,obj in ipairs(Workspace:GetChildren()) do
            if string.lower(obj.Name):find("orenode",1,true) then addOre(obj) end
        end
    end
    if esp.chests then
        local function maybeChest(obj)
            local n=string.lower(obj.Name)
            if n:find("chest",1,true) and (obj:IsA("Model") or obj:IsA("BasePart")) then
                add(obj,obj.Name,"chest")
            end
        end
        for _,obj in ipairs(Workspace:GetChildren()) do maybeChest(obj) end
        for _,name in ipairs({"Chests","ChestNodes"}) do
            local folder=Workspace:FindFirstChild(name)
            if folder then for _,obj in ipairs(folder:GetDescendants()) do maybeChest(obj) end end
        end
    end
    if esp.dungeons or esp.mines or esp.villages or esp.spiderpit or esp.goblinring or esp.chests or esp.ores then
        local function scanModel(obj)
            if not obj:IsA("Model") then return end
            local n=string.lower(obj.Name)
            local flat=n:gsub("[^%w]","")
            if esp.dungeons and obj.Parent==Workspace and obj.Name:find("DungeonGate_",1,true) then
                add(obj,"Dungeon: "..obj.Name,"dungeon")
            elseif esp.mines and (n=="mineshaft" or n=="voidmineshaft") then
                add(obj,"Mine: "..obj.Name,"mine")
            elseif esp.spiderpit and flat:find("spiderpit",1,true) then
                add(obj,"Spider Pit: "..obj.Name,"spiderpit")
            elseif esp.goblinring and flat:find("goblinring",1,true) then
                add(obj,"Goblin Ring: "..obj.Name,"goblinring")
            elseif esp.villages and (n=="bountycamp" or n=="minertown" or n=="tradingcamptutorial" or n:find("camptier",1,true)) then
                add(obj,"Village: "..obj.Name,"village")
            elseif esp.chests and n:find("chest",1,true) then
                add(obj,obj.Name,"chest")
            elseif esp.ores and (n:find("orenode",1,true) or obj:GetAttribute("SessionOreType")) then
                local oreType=obj:GetAttribute("SessionOreType")
                if type(oreType)=="string" and oreType~="" then add(obj,oreType,"ore") end
            end
        end
        for _,obj in ipairs(Workspace:GetChildren()) do scanModel(obj) end
        local chunks=Workspace:FindFirstChild("Chunks")
        if chunks then for _,obj in ipairs(chunks:GetDescendants()) do scanModel(obj) end end
    end
    table.sort(targets,function(a,b) return a.dist<b.dist end)
    return targets
end
local function updateTracers(targets)
    if not esp.tracers or not Drawing or type(Drawing.new)~="function" then
        for _,line in pairs(traceMap) do pcall(function()line:Remove()end) end
        traceMap={}
        return
    end
    local cam=Workspace.CurrentCamera
    if not cam then return end
    local active={}
    for i,item in ipairs(targets) do
        if i>60 then break end
        local v,on=cam:WorldToViewportPoint(item.pos)
        if on and v.Z>0 then
            local ln=traceMap[item.obj]
            if not ln then
                local ok,new=pcall(function() return Drawing.new("Line") end)
                if ok then ln=new;traceMap[item.obj]=ln end
            end
            if ln then
                ln.Visible=true;ln.Thickness=1;ln.Transparency=0.75;ln.Color=colors[item.kind]
                ln.From=Vector2.new(cam.ViewportSize.X/2,cam.ViewportSize.Y)
                ln.To=Vector2.new(v.X,v.Y)
                active[item.obj]=true
            end
        end
    end
    for obj,ln in pairs(traceMap) do
        if not active[obj] then pcall(function()ln:Remove()end);traceMap[obj]=nil end
    end
end
local function refreshEsp()
    if not anyEsp() then destroyMarkers();return end
    local items=collectTargets()
    local active={}
    local gui=ensureEspGui()
    for i,item in ipairs(items) do
        if i>160 then break end
        active[item.obj]=true
        local m=markerMap[item.obj]
        if not m then
            local bill=Instance.new("BillboardGui")
            bill.Size=UDim2.fromOffset(190,42)
            bill.StudsOffsetWorldSpace=Vector3.new(0,2.4,0)
            bill.AlwaysOnTop=true;bill.Name="ESP";bill.Adornee=item.part
            bill.Parent=gui
            local txt=Instance.new("TextLabel")
            txt.Name="Text";txt.Size=UDim2.fromScale(1,1)
            txt.BackgroundTransparency=1
            txt.Font=Enum.Font.GothamBold;txt.TextScaled=true
            txt.TextStrokeTransparency=0.25;txt.Parent=bill
            m={bill=bill};markerMap[item.obj]=m
            if i<=28 then
                local hi=Instance.new("Highlight")
                hi.FillTransparency=0.83;hi.OutlineTransparency=0.1
                hi.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
                hi.Adornee=item.obj;hi.Parent=gui;m.hi=hi
            end
        end
        m.bill.Adornee=item.part
        local display=esp.names and item.label or ""
        if esp.distance then display=display..string.format(" [%d]",math.floor(item.dist)) end
        m.bill.Text.Text=display
        m.bill.Text.TextColor3=colors[item.kind]
        if m.hi then m.hi.FillColor=colors[item.kind];m.hi.OutlineColor=colors[item.kind] end
    end
    for obj,m in pairs(markerMap) do
        if not active[obj] then
            if m.bill then m.bill:Destroy() end
            if m.hi then m.hi:Destroy() end
            markerMap[obj]=nil
        end
    end
    updateTracers(items)
end
local function runEspIfNeeded()
    if not anyEsp() then destroyMarkers();return end
    if espLoop then return end
    espLoop=true
    task.spawn(function()
        while not S._unloading and anyEsp() do
            pcall(refreshEsp)
            task.wait(2)
        end
        destroyMarkers();espLoop=false
    end)
end

-- Kill Aura only starts when its toggle is ON.
local toolService=nil
local function getToolService()
    if toolService then return toolService end
    local packages=ReplicatedStorage:FindFirstChild("Packages")
    local kit=packages and packages:FindFirstChild("Knit")
    if not kit then return nil end
    local ok,knit=pcall(require,kit)
    if not ok then return nil end
    local worked,svc=pcall(function() return knit.GetService("ToolService") end)
    if worked then toolService=svc end
    return toolService
end
local function equipped()
    local c=LocalPlayer.Character
    return c and c:FindFirstChildWhichIsA("Tool")
end
local function combatTool(t)
    if not t or not t:IsA("Tool") then return false end
    local n=string.lower(t.Name)
    local cls=string.lower(tostring(t:GetAttribute("Class") or ""))
    return cls~="consumable" and cls~="itembag" and not n:find("bag",1,true)
        and not n:find("medkit",1,true) and not n:find("potion",1,true)
end
local function gunTool(t)
    local c=string.lower(tostring(t:GetAttribute("Class") or ""))
    local n=string.lower(t.Name)
    return c=="gun" or t:GetAttribute("Ammo")~=nil or n:find("rifle",1,true)
        or n:find("shotgun",1,true) or n:find("revolver",1,true) or n:find("rpg",1,true)
end
local function bestDamageTool()
    local best,score=nil,-1
    local box=LocalPlayer:FindFirstChildOfClass("Backpack")
    for _,holder in ipairs({LocalPlayer.Character,box}) do
        if holder then for _,t in ipairs(holder:GetChildren()) do
            if combatTool(t) then
                local dmg=tonumber(t:GetAttribute("Damage")) or 0
                if dmg>score then best=t;score=dmg end
            end
        end end
    end
    return best
end
local function findHostiles(limit)
    local r=root()
    if not r then return {} end
    local result,seen={},{}
    local function check(obj)
        local m=obj:IsA("Model") and obj or obj:FindFirstAncestorOfClass("Model")
        if not m or seen[m] or Players:GetPlayerFromCharacter(m) then return end
        seen[m]=true
        local h=m:FindFirstChildOfClass("Humanoid")
        local p=posOf(m)
        if h and h.Health>0 and m:GetAttribute("NpcFaction")~="FriendlyCompanion" and p and (r.Position-p).Magnitude<=limit then
            table.insert(result,m)
        end
    end
    local folder=Workspace:FindFirstChild("Npc") or Workspace:FindFirstChild("NPC")
    if folder then for _,obj in ipairs(folder:GetChildren()) do check(obj) end end
    for _,obj in ipairs(CollectionService:GetTagged("NpcManager")) do check(obj) end
    return result
end
local function attack()
    local svc=getToolService()
    if not svc or not svc.Update then return end
    local targets=findHostiles(combat.range)
    if #targets==0 then return end
    if combat.autoEquip then
        local best=bestDamageTool()
        if best and best~=equipped() then pcall(function() svc:EquipTool(best) end) end
    end
    local tool=equipped()
    if not combatTool(tool) then return end
    pcall(function() tool:SetAttribute("Range",combat.range) end)
    pcall(function()
        if gunTool(tool) then
            local part=targets[1]:FindFirstChild("HumanoidRootPart") or targets[1]:FindFirstChildWhichIsA("BasePart",true)
            local r=root()
            if not part or not r then return end
            local start=r.Position+Vector3.new(0,1.5,0)
            local finish=part.Position+Vector3.new(0,1,0)
            if string.lower(tool.Name):find("shotgun",1,true) then
                local shots={}
                for i=1,math.min(4,#targets) do
                    local p=targets[i]:FindFirstChild("HumanoidRootPart") or targets[i]:FindFirstChildWhichIsA("BasePart",true)
                    if p then table.insert(shots,{Start=start,EndPos=p.Position+Vector3.new(0,1,0),HeadShot=false}) end
                end
                svc.Update:Fire({"Shoot",shots})
            else
                svc.Update:Fire({"Shoot",part,false,start,finish,(finish-start).Magnitude})
            end
        else
            svc.Update:Fire({"Swing",targets})
        end
    end)
end
local function setAura(on)
    combat.enabled=on==true
    disconnect("aura")
    if combat.enabled then
        con("aura",RunService.Heartbeat:Connect(function()
            local now=os.clock()
            if combat.enabled and now-(combat.lastTick or 0)>0.45 then
                combat.lastTick=now
                pcall(attack)
            end
        end))
    end
end

-- Lobby Void Chest only: exact shop key, one chest per valid purchase.
local function findChestService()
    local packages=ReplicatedStorage:FindFirstChild("Packages")
    if not packages then return nil end
    local idx=packages:FindFirstChild("_Index")
    if idx then
        for _,pkg in ipairs(idx:GetChildren()) do
            if string.lower(pkg.Name):find("knit",1,true) then
                local k=pkg:FindFirstChild("knit") or pkg:FindFirstChild("Knit")
                local s=k and k:FindFirstChild("Services")
                local found=s and s:FindFirstChild("ArmoryChestService")
                if found and found:FindFirstChild("RF") then return found end
            end
        end
    end
    for _,desc in ipairs(packages:GetDescendants()) do
        if desc.Name=="ArmoryChestService" and desc:FindFirstChild("RF") then return desc end
    end
end
local function setChestStatus(msg)
    if chest.notification==msg then return end
    chest.notification=msg
    if chest.label then
        pcall(function()
            if chest.label.SetText then chest.label:SetText("Void Chest: "..msg) end
        end)
    end
end
local function checkChest()
    if S._unloading or not chest.enabled or game.PlaceId~=lobbyPlace or chest.busy then return end
    chest.busy=true
    local ok,err=pcall(function()
        local srv=findChestService()
        local rf=srv and srv:FindFirstChild("RF")
        local get=rf and rf:FindFirstChild("GetShopState")
        local buy=rf and rf:FindFirstChild("Purchase")
        if not get or not buy or not get:IsA("RemoteFunction") or not buy:IsA("RemoteFunction") then
            setChestStatus("Shop service not ready");return
        end
        local state0=get:InvokeServer()
        if type(state0)~="table" or type(state0.Stock)~="table" then
            setChestStatus("Waiting for shop stock");return
        end
        local stock=tonumber(state0.Stock.VoidChest) or 0
        if stock<1 then
            setChestStatus("Out of stock · watching restock");return
        end
        setChestStatus(tostring(stock).." in stock")
        if os.clock()<chest.nextAllowed then return end
        chest.lastBuy=os.clock()
        chest.nextAllowed=chest.lastBuy+4
        local result=buy:InvokeServer("VoidChest",1)
        local failed=(result==false) or (type(result)=="table" and (result.Success==false or result.success==false))
        if failed then
            chest.nextAllowed=os.clock()+30
            setChestStatus("Buy failed · retry in 30s")
        else
            setChestStatus("Purchase attempted · checking stock")
            notify("Void Chest","Requested 1 Void Chest",3)
        end
    end)
    if not ok then
        setChestStatus("Shop error · retry later")
        chest.nextAllowed=os.clock()+15
        warn("[Anmol Clean] Void chest: "..tostring(err))
    end
    chest.busy=false
end
local function setAutoChest(on)
    chest.enabled=on==true
    if not chest.enabled then setChestStatus("OFF");return end
    if game.PlaceId~=lobbyPlace then
        setChestStatus("Only works in lobby");return
    end
    setChestStatus("Checking stock")
    if chest.thread then return end
    chest.thread=true
    task.spawn(function()
        while not S._unloading and chest.enabled and game.PlaceId==lobbyPlace do
            checkChest()
            task.wait(3)
        end
        chest.thread=false
    end)
end

local function unload()
    if S._unloading then return end
    S._unloading=true
    chest.enabled=false
    setAura(false)
    setSpeed(false)
    state.fly=false;clearFly()
    setNoclip(false)
    setFullbright(false)
    if S.GodMode then pcall(S.GodMode.set,false) end
    for name in pairs(connections) do disconnect(name) end
    destroyMarkers()
    if library and library.Unloaded~=true and type(library.Unload)=="function" then
        local lib=library;library=nil
        pcall(function() if type(lib.UnloadSignals)=="table" then table.clear(lib.UnloadSignals) end;lib:Unload() end)
    end
    if env.ANMOL_CLEAN_UNLOAD==unload then env.ANMOL_CLEAN_UNLOAD=nil end
end
env.ANMOL_CLEAN_UNLOAD=unload

do
    local EP = S.EPick
    if EP.deliverToDrill == nil then EP.deliverToDrill = true end
    EP.drillWait = EP.drillWait or 2
    EP._delivering = false

    function EP.goToDrill()
        local cf = S.getDrillReturnCFrame and S.getDrillReturnCFrame()
        local root = S.getRoot()
        if not cf or not root then
            return false
        end
        local prevPin, prevY = Autofarm._mineHoldPos, Autofarm._gatePinY
        Autofarm._mineHoldPos = cf.Position
        Autofarm._gatePinY = cf.Position.Y
        root.Anchored = false
        root.CFrame = cf
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
        task.wait(EP.drillWait)
        Autofarm._mineHoldPos, Autofarm._gatePinY = prevPin, prevY
        return true
    end

    local origBeginStore = S.mineRunBeginStore
    function S.mineRunBeginStore()
        local MR = S.MineRun
        if EP._delivering then
            return
        end
        if not (EP.deliverToDrill and EP.enabled and MR and MR.active) then
            return origBeginStore()
        end
        EP._delivering = true
        Autofarm.openChests = false
        MR._lapLock = os.clock()
        task.spawn(function()
            S.shardPauseBegin()
            local ok, at = pcall(EP.goToDrill)
            pcall(S.shardPauseEnd)
            if ok and at then
                S.notify("Gear", "Back at the drill - heading to the church", 4)
            end
            EP._delivering = false
            if MR.active and not S._unloading then
                MR._phaseSince = os.clock()
                origBeginStore()
            end
        end)
    end
end


-- ===================================================================
-- MiyuGUI patch: Save Gear CHỈ ở nhà thờ (Workspace.Church), không vào
-- "SaveGear" / rương gear ở đầu game. Nhà thờ chưa load -> bay về vị trí đã nhớ.
-- ===================================================================
function S.mineRunFindSaveGear()
    local MR = S.MineRun
    local now = os.clock()
    if now - (MR._saveScanAt or 0) < 2.5 then
        return nil
    end
    MR._saveScanAt = now
    pcall(S.mineRunCacheChurch)
    local church = workspace:FindFirstChild("Church")
    if church then
        for _, d in ipairs(church:GetDescendants()) do
            if d.Name == "SaveGear" and d:IsA("BasePart") and not MR._saved[S.mineRunWellKey(d.Position)] then
                return d
            end
        end
    end
    local pos = MR._churchPos
    if pos and not MR._saved[S.mineRunWellKey(pos)] then
        return S.mineRunGoToChurch(pos)
    end
    return nil
end




-- UI Settings / Instant Save: go to Church and trigger the game's own
-- Return to Lobby -> Teleport confirmation. Does NOT do laps or select gear.
function S.instantChurchTeleport()
    if S._instantSaveBusy then
        S.notify("Instant Save", "Already in progress", 3)
        return false
    end
    S._instantSaveBusy = true
    local ok, result = pcall(function()
        local root = S.getRoot()
        if not root then
            S.notify("Instant Save", "Character not ready", 5)
            return false
        end
        -- Stop movement loops from pulling the player away from Church.
        if Autofarm.enabled and type(S.setAutofarm) == "function" then
            pcall(S.setAutofarm, false, { skipReturn = true })
        end
        local depthNow = tonumber(S.computeDepthMetersDump(root.Position))
        if not depthNow then
            S.notify("Instant Save", "Unable to read current depth", 6)
            return false
        end

        -- At 51,000m or deeper, do not move unless Church is already loaded.
        local ring = S.mineRunFindChurchRing()
        if depthNow >= 51000 then
            if not ring then
                S.notify("Instant Save", "Church is not available", 6)
                return false
            end
        elseif not ring then
            -- Travel only as far as 51,000m, looking for the streamed Church.
            if not S.getWorldPositionAtDepthMeters(51000) then
                S.notify("Instant Save", "Depth route not available", 6)
                return false
            end
            S.notify("Instant Save", "Flying toward 51,000m to load Church", 5)
            pcall(S.cancelAutofarmTween)
            local firstStep = math.max(0, math.floor(depthNow / 1000) * 1000)
            for depth = firstStep, 51000, 1000 do
                if S._unloading or not root.Parent then return false end
                local target = S.getWorldPositionAtDepthMeters(depth)
                if target then
                    root.Anchored = false
                    root.CFrame = CFrame.new(target + Vector3.new(0, 10, 0))
                    root.AssemblyLinearVelocity = Vector3.zero
                    root.AssemblyAngularVelocity = Vector3.zero
                    if depth % 5000 == 0 or depth >= 49000 then
                        pcall(S.requestStreamAround, target, 0.5)
                    end
                end
                ring = S.mineRunFindChurchRing()
                if ring then break end
                task.wait(depth >= 49000 and 0.18 or 0.06)
            end
            if not ring then
                local target = S.getWorldPositionAtDepthMeters(51000)
                if target then
                    for _ = 1, 12 do
                        if S._unloading or not root.Parent then return false end
                        pcall(S.requestStreamAround, target, 0.4)
                        task.wait(0.25)
                        ring = S.mineRunFindChurchRing()
                        if ring then break end
                    end
                end
            end
            if not ring then
                S.notify("Instant Save", "Church is not available", 6)
                return false
            end
        end
        local pos = ring.Position
        local stand = pos + Vector3.new(0, 3, 0)
        root.Anchored = false
        root.CFrame = CFrame.new(stand)
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
        pcall(S.requestStreamAround, pos, 1)
        task.wait(0.25)
        -- The Teleport dialog appears only after the Church SaveGear prompt.
        -- No inventory selection is performed; the game handles saving.
        local prompts = S.mineRunWellPrompts(ring)
        local savePrompts = {}
        for _, p in ipairs(prompts) do
            local label = string.lower(tostring(p.ActionText) .. " " .. tostring(p.ObjectText))
            if label:find("save", 1, true) or label:find("gear", 1, true)
                or label:find("altar", 1, true) then
                savePrompts[#savePrompts+1] = p
            end
        end
        local chosen = #savePrompts > 0 and savePrompts or prompts
        local held = S.preparePromptsForHold(chosen)
        local vim = game:GetService("VirtualInputManager")
        local holdFor = 3.5
        for _, p in ipairs(chosen) do
            holdFor = math.max(holdFor, (tonumber(p.HoldDuration) or 0) + 0.5)
            pcall(function() p:InputHoldBegin() end)
        end
        pcall(function() vim:SendKeyEvent(true, Enum.KeyCode.E, false, game) end)
        local untilAt = os.clock() + holdFor
        while os.clock() < untilAt do
            if not root.Parent then break end
            root.CFrame = CFrame.new(stand)
            if S.mineRunFindTeleportButton() then break end
            task.wait(0.15)
        end
        pcall(function() vim:SendKeyEvent(false, Enum.KeyCode.E, false, game) end)
        for _, p in ipairs(chosen) do pcall(function() p:InputHoldEnd() end) end
        S.restorePromptsAfterHold(held)
        if not S.mineRunFindTeleportButton() then
            for _, p in ipairs(savePrompts) do
                pcall(S.tryFireProximityPrompt, p)
            end
        end
        if S.mineRunConfirmReturnLobby(7) then
            S.notify("Instant Save", "Teleport pressed at Church", 5)
            return true
        end
        S.notify("Instant Save", "Church reached, but Teleport dialog was not confirmed", 6)
        return false
    end)
    S._instantSaveBusy = false
    if not ok then
        S.notify("Instant Save", "Failed: " .. tostring(result), 6)
        return false
    end
    return result
end

-- ===================================================================
-- MiyuGUI patch: God Mode (hitbox follows the body at a fixed depth)
-- Your real body does all the physics on the real floor (walking, jumping, no invisible ceiling).
-- Only the position that gets SENT to the server is moved: right after each physics step the whole
-- character is shifted GM.depth studs under the floor, and just before the next frame is rendered /
-- simulated it is moved back. So the hitbox always stays the same distance below your body,
-- also while you jump. Works the same on R6 and R15.
-- Settings: S.GodMode.depth (5 - 25 studs under the floor), S.GodMode.noclip (default on)
-- ===================================================================
do
    local GM = S.GodMode or {}
    S.GodMode = GM
    GM.enabled = false
    GM.depth = math.clamp(tonumber(GM.depth) or 10, 5, 25)
    if GM.noclip == nil then
        GM.noclip = true
    end
    GM._lowered, GM._loweredRoot, GM._lowerAmount = false, nil, 0
    GM._stand, GM._standAt = 3, 0
    GM._conns = {}
    GM._parts, GM._orig, GM._charRef = {}, {}, nil
    local BIND_NAME = "MiyuGUI_GodRestore"

    local function groundY(origin)
        local ignore = {}
        if LocalPlayer.Character then
            ignore[#ignore + 1] = LocalPlayer.Character
        end
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LocalPlayer and plr.Character then
                ignore[#ignore + 1] = plr.Character
            end
        end
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = ignore
        pcall(function()
            params.RespectCanCollide = true
        end)
        local res = Workspace:Raycast(origin, Vector3.new(0, -50, 0), params)
        return res and res.Position.Y or nil
    end

    -- Bring the character back to its real position (what physics and the camera must see).
    local function restore()
        if GM._lowered then
            GM._lowered = false
            local r = GM._loweredRoot
            if r and r.Parent then
                r.CFrame = r.CFrame + Vector3.new(0, GM._lowerAmount, 0)
            end
        end
    end

    -- Move the character under the floor right before it is replicated to the server.
    local function lower()
        if S._unloading then
            GM.set(false)
            return
        end
        restore() -- safety: never stack two shifts
        if not GM.enabled then
            return
        end
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not (hum and root) or hum.Health <= 0 then
            return
        end
        -- Seated (drill / vehicle): the seat weld would drag the whole vehicle down, so skip.
        if hum.SeatPart ~= nil or hum.Sit then
            return
        end
        -- Height of the root part above the floor (R6 ~3, R15 ~3): measured while standing.
        if hum.FloorMaterial ~= Enum.Material.Air and os.clock() - GM._standAt > 0.3 then
            GM._standAt = os.clock()
            local g = groundY(root.Position)
            if g then
                GM._stand = math.clamp(root.Position.Y - g, 1, 6)
            end
        end
        local amount = GM.depth + GM._stand -- hitbox rests `depth` studs under the floor
        GM._lowered = true
        GM._loweredRoot = root
        GM._lowerAmount = amount
        root.CFrame = root.CFrame - Vector3.new(0, amount, 0)
    end

    local function refreshParts()
        local char = LocalPlayer.Character
        if GM._charRef == char then
            return
        end
        GM._charRef = char
        GM._parts, GM._orig = {}, {}
        if char then
            for _, d in ipairs(char:GetDescendants()) do
                if d:IsA("BasePart") then
                    GM._parts[d] = true
                end
            end
            table.insert(GM._conns, char.DescendantAdded:Connect(function(d)
                if d:IsA("BasePart") then
                    GM._parts[d] = true
                end
            end))
        end
    end

    local function noclipStep()
        refreshParts()
        for part in pairs(GM._parts) do
            if part.Parent then
                if part.CanCollide then
                    if GM._orig[part] == nil then
                        GM._orig[part] = true
                    end
                    part.CanCollide = false
                end
            else
                GM._parts[part] = nil
            end
        end
    end

    local function restoreCollision()
        for part, was in pairs(GM._orig) do
            if part.Parent then
                pcall(function()
                    part.CanCollide = was
                end)
            end
        end
        GM._orig = {}
    end

    -- Forces the server to take the new hitbox position right now (no need to jump):
    -- a tiny hop wakes the physics assembly, then a few frames of micro movement keep it replicating.
    function GM.refresh()
        task.spawn(function()
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if not (hum and root) or hum.Health <= 0 then
                return
            end
            if hum.SeatPart ~= nil or hum.Sit then
                return
            end
            local v = root.AssemblyLinearVelocity
            root.AssemblyLinearVelocity = Vector3.new(v.X, math.max(v.Y, 0) + 16, v.Z)
            for i = 1, 8 do
                RunService.Heartbeat:Wait()
                local r = char:FindFirstChild("HumanoidRootPart")
                if not r then
                    break
                end
                r.CFrame = r.CFrame + Vector3.new(0, (i % 2 == 0) and 0.02 or -0.02, 0)
            end
        end)
    end

    function GM.set(value)
        value = value == true
        if value == GM.enabled then
            return
        end
        if value then
            GM.enabled = true
            GM._charRef = nil
            pcall(function()
                RunService:BindToRenderStep(BIND_NAME, Enum.RenderPriority.First.Value, restore)
            end)
            table.insert(GM._conns, RunService.Stepped:Connect(function()
                restore() -- physics always runs at the real position
                if GM.noclip then
                    noclipStep()
                end
            end))
            table.insert(GM._conns, RunService.Heartbeat:Connect(lower))
            GM.refresh()
            pcall(S.notify, "God Mode", "ON - hitbox " .. GM.depth .. " studs under the floor", 4)
        else
            GM.enabled = false
            pcall(function()
                RunService:UnbindFromRenderStep(BIND_NAME)
            end)
            for _, c in ipairs(GM._conns) do
                pcall(function()
                    c:Disconnect()
                end)
            end
            GM._conns = {}
            restore()
            restoreCollision()
            GM._parts, GM._charRef = {}, nil
            GM.refresh()
            pcall(S.notify, "God Mode", "OFF", 3)
        end
    end

    function GM.setDepth(value)
        GM.depth = math.clamp(math.floor((tonumber(value) or 10) + 0.5), 5, 25)
    end

    function GM.setNoclip(value)
        GM.noclip = value == true
        if not GM.noclip then
            restoreCollision()
        end
    end
end

-- UI only; no auto-start except optional loops started by user toggles.
local function bootUI()
    local url="https://raw.githubusercontent.com/deividcomsono/Obsidian/main/Library.lua"
    local okDownload,src=pcall(function() return game:HttpGet(url,true) end)
    if not okDownload or type(src)~="string" or #src<1000 then
        okDownload,src=pcall(function() return game:HttpGet(url) end)
    end
    if not okDownload or type(src)~="string" or #src<1000 then
        error("Obsidian library download failed: "..tostring(src))
    end
    local loadErrors={}
    local lib
    -- Same compiler preference as the earlier working Anmol Hub.
    if type(compile)=="function" then
        local ok,value=pcall(function() return compile(src,"ObsidianUI")() end)
        if ok and type(value)=="table" then lib=value
        elseif not ok then table.insert(loadErrors,"compile: "..tostring(value)) end
    end
    if not lib then
        local fn,compileError=loadstring(src,"ObsidianUI")
        if not fn then error("UI compile failed: "..tostring(compileError)) end
        if setfenv and type(getgenv)=="function" then pcall(setfenv,fn,getgenv()) end
        local ok,value=pcall(fn)
        if not ok then error("UI run failed: "..tostring(value)) end
        lib=value
    end
    if type(lib)~="table" or type(lib.CreateWindow)~="function" then
        error("Obsidian library did not return a valid window API")
    end
    library=lib
local camera=Workspace.CurrentCamera
local size=camera and camera.ViewportSize or Vector2.new(390,800)
local win=library:CreateWindow({
    Title="Anmol Hub",Footer=UI_FOOTER,Center=true,AutoShow=true,
    Resizable=true,MobileButtonsSide="Left",ShowCustomCursor=false,
    NotifySide="Right",Icon="sparkles",DisableSearch=true,
    Size=UDim2.fromOffset(math.min(580,math.max(300,size.X-10)),
       math.min(380,math.max(210,size.Y-44))),CornerRadius=12
})
library:OnUnload(function()
    if not S._unloading then
        library=nil;unload()
    end
end)
local player=win:AddTab("Player","user")
local move=player:AddLeftGroupbox("Movement","zap")
local visual=player:AddRightGroupbox("Visual","eye")
local acts=player:AddRightGroupbox("Actions","settings")
local lobby=player:AddLeftGroupbox("Lobby Chest Shop","shopping-cart")
move:AddToggle("ac_speed",{Text="Speed Hack",Default=false,Callback=setSpeed})
move:AddSlider("ac_speedboost",{Text="Speed Boost",Default=state.boost,Min=0,Max=200,Rounding=0,
    Callback=function(v) state.boost=v;if state.speed then applyMovement() end end})
move:AddSlider("ac_speedmult",{Text="Speed Multiplier",Default=state.mult,Min=1,Max=10,Rounding=1,
    Callback=function(v) state.mult=v;if state.speed then applyMovement() end end})
move:AddSlider("ac_jump",{Text="Jump Power",Default=state.jump,Min=50,Max=200,Rounding=0,
    Callback=function(v) state.jump=v;applyMovement() end})
move:AddToggle("ac_fly",{Text="Fly",Default=false,Callback=setFly})
move:AddSlider("ac_flyspeed",{Text="Fly Speed (IY)",Default=state.flySpeed,Min=1,Max=10,Rounding=1,
    Callback=function(v) state.flySpeed=v end})
move:AddToggle("ac_noclip",{Text="Noclip",Default=false,Callback=setNoclip})
move:AddToggle("ac_god",{Text="God Mode (hitbox below floor)",Default=false,
    Callback=function(v)S.GodMode.set(v)end})
move:AddSlider("ac_goddepth",{Text="God Mode Depth",Default=10,Min=5,Max=25,Rounding=0,
    Callback=function(v)S.GodMode.setDepth(v)end})
move:AddToggle("ac_godclip",{Text="God Mode Noclip",Default=true,
    Callback=function(v)S.GodMode.setNoclip(v)end})
visual:AddToggle("ac_fullbright",{Text="Fullbright",Default=false,Callback=setFullbright})
acts:AddButton("Self Revive (ReviveKit)",function()
    local kit=(LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("ReviveKit"))
        or (LocalPlayer:FindFirstChildOfClass("Backpack") and LocalPlayer.Backpack:FindFirstChild("ReviveKit"))
    if not kit then notify("Revive","ReviveKit required; no Robux purchase",4);return end
    local packages=ReplicatedStorage:FindFirstChild("Packages")
    local kitMod=packages and packages:FindFirstChild("Knit")
    if not kitMod then notify("Revive","Service unavailable",3);return end
    local ok,k=pcall(require,kitMod)
    if ok then pcall(function()
        local p=k.GetService("PlayerService")
        p:SelfRevive()
    end) end
end)
acts:AddButton("Exit Spectate",function()
    local packages=ReplicatedStorage:FindFirstChild("Packages")
    local kitMod=packages and packages:FindFirstChild("Knit")
    if kitMod then pcall(function()require(kitMod).GetService("SpectateService"):ExitSpectate()end) end
end)
lobby:AddToggle("ac_voidchest",{Text="Auto Buy Void Chest (Lobby Only)",Default=false,Callback=setAutoChest})
chest.label=lobby:AddLabel("Void Chest: OFF")
lobby:AddLabel("Buys only VoidChest when stocked; uses game currency (not Robux).")
local etab=win:AddTab("ESP","eye")
local general=etab:AddLeftGroupbox("General","eye")
local lootesp=etab:AddRightGroupbox("Loot","package")
local entities=etab:AddLeftGroupbox("Entities","users")
local locations=etab:AddRightGroupbox("Locations","map-pin")
local function toggleEsp(key)
    return function(v) esp[key]=v==true;runEspIfNeeded() end
end
general:AddSlider("ac_esprange",{Text="Max Range (studs)",Default=esp.range,Min=100,Max=5000,Rounding=0,
    Callback=function(v)esp.range=v end})
general:AddToggle("ac_espnames",{Text="Show Names",Default=true,
    Callback=function(v)esp.names=v end})
general:AddToggle("ac_espdist",{Text="Show Distance",Default=true,
    Callback=function(v)esp.distance=v end})
general:AddToggle("ac_esptracers",{Text="Tracers",Default=false,
    Callback=function(v)esp.tracers=v end})
lootesp:AddToggle("ac_esploot",{Text="Loot ESP",Default=false,Callback=toggleEsp("loot")})
lootesp:AddDropdown("ac_lootfilter",{Text="Loot Categories (selected)",Values={
    "All Items","Scrap","Fuel","Ore","Bar","Corpse","Consumable","Armor",
    "Primary Weapon","Secondary Weapon","Pickaxe","Sword","Medkit","Tool"},
    Default={},Multi=true,AllowNull=true,Callback=function(v)
        local opts={}
        if type(v)=="table" then
            for key,val in pairs(v) do
                if type(key)=="string" and val==true then table.insert(opts,key)
                elseif type(val)=="string" then table.insert(opts,val) end
            end
        end
        esp.lootFilters=opts
    end})
entities:AddToggle("ac_mobs",{Text="Mobs",Default=false,Callback=toggleEsp("mobs")})
entities:AddToggle("ac_ores",{Text="Ores",Default=false,Callback=toggleEsp("ores")})
entities:AddToggle("ac_chests",{Text="Chests",Default=false,Callback=toggleEsp("chests")})
locations:AddToggle("ac_dungeon",{Text="Dungeons",Default=false,Callback=toggleEsp("dungeons")})
locations:AddToggle("ac_spiderpit",{Text="Spider Pit",Default=false,Callback=toggleEsp("spiderpit")})
locations:AddToggle("ac_goblinring",{Text="Goblin Ring",Default=false,Callback=toggleEsp("goblinring")})
locations:AddToggle("ac_mines",{Text="Mines",Default=false,Callback=toggleEsp("mines")})
locations:AddToggle("ac_villages",{Text="Villages / Trade Post",Default=false,Callback=toggleEsp("villages")})
local combatTab=win:AddTab("Kill Aura","swords")
local aura=combatTab:AddLeftGroupbox("Kill Aura","swords")
aura:AddToggle("ac_killaura",{Text="Kill Aura",Default=false,Callback=setAura})
aura:AddSlider("ac_aurarange",{Text="Aura Range (studs)",Default=combat.range,Min=15,Max=200,Rounding=0,
    Callback=function(v)combat.range=v end})
aura:AddToggle("ac_autoEquip",{Text="Auto Equip Best Damage Tool",Default=false,
    Callback=function(v)combat.autoEquip=v==true end})
notify("Anmol Hub","3 tabs ready. All gameplay automations OFF.",4)
end

local bootOk,bootErr=pcall(bootUI)
if not bootOk then
    warn("[Anmol Clean startup] "..tostring(bootErr))
    env.ANMOL_CLEAN_LAST_ERROR=tostring(bootErr)
    -- Tiny emergency error display; does not start any gameplay functions.
    pcall(function()
        local parent=LocalPlayer:WaitForChild("PlayerGui",5)
        if not parent then return end
        local previous=parent:FindFirstChild("AnmolCleanBootError")
        if previous then previous:Destroy() end
        local gui=Instance.new("ScreenGui")
        gui.Name="AnmolCleanBootError"
        gui.ResetOnSpawn=false
        gui.DisplayOrder=25000
        gui.Parent=parent
        local msg=Instance.new("TextLabel")
        msg.Size=UDim2.new(0.92,0,0,100)
        msg.Position=UDim2.fromScale(0.04,0.12)
        msg.TextWrapped=true
        msg.BackgroundColor3=Color3.fromRGB(25,25,30)
        msg.BackgroundTransparency=0.08
        msg.TextColor3=Color3.fromRGB(255,210,210)
        msg.TextSize=15
        msg.Font=Enum.Font.Gotham
        msg.Text="Anmol Hub startup error: "..tostring(bootErr):sub(1,260)
        msg.Parent=gui
    end)
else
    env.ANMOL_CLEAN_LAST_ERROR=nil
end
