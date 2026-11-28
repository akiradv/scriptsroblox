local genv = (getgenv and getgenv()) or _G
if genv.FTF_UNLOAD then pcall(genv.FTF_UNLOAD) end

local FTF_Eazy = loadstring(game:HttpGet("https://raw.githubusercontent.com/akiradv/eazyuilib/refs/heads/main/eazyui.lua"))()
local FTF_Version = "1.6.67"
local FTF_UIVersion = FTF_Eazy.Version

local FTF_Players = game:GetService("Players")
local FTF_Workspace = game:GetService("Workspace")
local FTF_Reps = game:GetService("ReplicatedStorage")
local FTF_TpSvc = game:GetService("TeleportService")
local FTF_Runs = game:GetService("RunService")
local FTF_Light = game:GetService("Lighting")
local FTF_Stats = game:GetService("Stats")
local FTF_VUser = game:GetService("VirtualUser")
local FTF_Coll = game:GetService("CollectionService")

local FTF_LocalPlayer = FTF_Players.LocalPlayer
while not FTF_LocalPlayer do
    FTF_Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    FTF_LocalPlayer = FTF_Players.LocalPlayer
end

local FTF_Shared = genv.FTF_SHARED or {}
FTF_Shared.AntiFail = false
FTF_Shared.Remote = nil
genv.FTF_SHARED = FTF_Shared

local FTF_Options = {
    AntiFail = true, FailMethod = "Default", AntiRagdoll = false,
    FastCrawl = false, CrawlSpeed = 26, AutoInteract = false,
    HitAura = false, TieAura = false,
    BeastCam = false, PlayerESP = false, NoFog = false,
    ThirdPerson = false, AntiAFK = true,
    ESP = { Computer = false, FreezePod = false, ExitDoor = false, Closet = false, Vent = false },
}

local Hook = { can = type(hookmetamethod) == "function" and type(getnamecallmethod) == "function", ok = genv.FTF_HOOKED == true, old = nil }
local Legit = { busy = false, start = 0, last = 0, gen = 0, crawling = false }
local Knock = { conns = {}, bound = {}, loop = nil, resets = 0, count = 0 }
local Scan = { map = nil, mapAt = -math.huge, last = -math.huge }
local TP = { last = 0, complete = 0 }
local Saved = { fog = nil, cam = nil }
local Rescue = { busy = false, start = 0 }
local FTF_Metrics = { size = Vector3.new(2, 5, 2), rootHeight = 2.5, radius = 1 }
local FTF_AuraReach = 12

local FTF_SyncAntiFail
local FTF_Lifespan, FTF_Scopes = {}, {}

local function FTF_Notify(title, content, style, duration)
    FTF_Eazy:Notify({ Title = title, Content = content, Style = style or "Info", Duration = duration or 4 })
end

local function FTF_Hold(c)
    FTF_Lifespan[#FTF_Lifespan + 1] = c
    return c
end

local function FTF_Bind(scope, signal, fn)
    local bag = FTF_Scopes[scope]
    if not bag then bag = {}; FTF_Scopes[scope] = bag end
    local c = signal:Connect(fn)
    bag[#bag + 1] = c
    return c
end

local function FTF_Unbind(scope)
    local bag = FTF_Scopes[scope]
    if not bag then return end
    for _, c in ipairs(bag) do c:Disconnect() end
    FTF_Scopes[scope] = nil
end

local FTF_Char, FTF_Hrp, FTF_Hum
local FTF_CrawlTrack

local function FTF_ResolveCharacter(c)
    FTF_Char = c
    FTF_Hrp = c:WaitForChild("HumanoidRootPart", 5)
    FTF_Hum = c:WaitForChild("Humanoid", 5)
end

FTF_ResolveCharacter(FTF_LocalPlayer.Character or FTF_LocalPlayer.CharacterAdded:Wait())

local function FTF_GetHRP()
    local c = FTF_LocalPlayer.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function FTF_MeasureCharacter()
    local c = FTF_LocalPlayer.Character
    if not c then return end
    local ok, cf, size = pcall(function() return c:GetBoundingBox() end)
    if not ok or not cf or not size then return end
    local hrp = c:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    FTF_Metrics.size = size
    FTF_Metrics.rootHeight = math.max(hrp.Position.Y - (cf.Position.Y - size.Y * 0.5), size.Y * 0.4)
    FTF_Metrics.radius = math.max(size.X, size.Z) * 0.5
end

FTF_MeasureCharacter()

local function FTF_RayParams()
    local p = RaycastParams.new()
    p.FilterType = Enum.RaycastFilterType.Exclude
    p.IgnoreWater = true
    p.FilterDescendantsInstances = FTF_LocalPlayer.Character and { FTF_LocalPlayer.Character } or {}
    return p
end

local function FTF_Cast(origin, dir, params)
    local ok, res = pcall(function() return FTF_Workspace:Raycast(origin, dir, params) end)
    return ok and res or nil
end

local function FTF_Flat(v, fallback)
    local f = Vector3.new(v.X, 0, v.Z)
    return f.Magnitude > 0.01 and f.Unit or fallback
end

local FTF_TempStats = FTF_LocalPlayer:WaitForChild("TempPlayerStatsModule", 10)
local FTF_Ragdoll = FTF_TempStats and FTF_TempStats:WaitForChild("Ragdoll", 5)
local FTF_Action = FTF_TempStats and FTF_TempStats:WaitForChild("ActionEvent", 5)
local FTF_CurrentAnim = FTF_TempStats and FTF_TempStats:WaitForChild("CurrentAnimation", 5)
local FTF_Crawling = FTF_TempStats and FTF_TempStats:WaitForChild("IsCrawling", 5)
local FTF_Remote = FTF_Reps:WaitForChild("RemoteEvent", 10)
FTF_Shared.Remote = FTF_Remote

local FTF_CurrentMap = FTF_Reps:FindFirstChild("CurrentMap")
local FTF_CurrentPower = FTF_Reps:FindFirstChild("CurrentPower")
local FTF_Anims = FTF_Reps:FindFirstChild("Animations")
local FTF_CrawlAnim = FTF_Anims and FTF_Anims:FindFirstChild("AnimCrawl")
local FTF_ActionBox

local FTF_PingItem
pcall(function() FTF_PingItem = FTF_Stats.Network.ServerStatsItem["Data Ping"] end)

local function FTF_InstallHook()
    if Hook.old then Hook.ok = true; return true end
    if not Hook.can then return false end
    local ok = pcall(function()
        Hook.old = hookmetamethod(game, "__namecall", function(self, ...)
            local args = {...}
            local s = genv.FTF_SHARED
            if s and s.AntiFail and s.Remote and self == s.Remote
                and getnamecallmethod() == "FireServer"
                and args[1] == "SetPlayerMinigameResult" and args[2] ~= true then
                args[2] = true
                return self.FireServer(self, table.unpack(args))
            end
            return Hook.old(self, ...)
        end)
    end)
    Hook.ok = ok and Hook.old ~= nil
    genv.FTF_HOOKED = Hook.ok
    return Hook.ok
end

local function FTF_EffectiveMethod()
    if FTF_Options.FailMethod == "Legit" then return "Legit" end
    return Hook.ok and "Hook" or "Pulse"
end

local function FTF_Fire(...)
    if FTF_Remote then FTF_Remote:FireServer(...) end
end

local function FTF_StatsOf(t)
    if t == nil then return nil end
    if not t:IsA("Player") then return nil end
    return t:FindFirstChild("TempPlayerStatsModule")
end

local function FTF_IsBeast(t)
    if t == nil then return false end
    if not t:IsA("Player") then return false end
    local s = FTF_StatsOf(t)
    local v = s and s:FindFirstChild("IsBeast")
    if v then return v.Value == true end
    local c = t.Character
    return c ~= nil and c:FindFirstChild("BeastPowers") ~= nil
end

local function FTF_CurrentBeast()
    for _, p in ipairs(FTF_Players:GetPlayers()) do
        if FTF_IsBeast(p) then return p end
    end
    return nil
end

local function FTF_CapturedValue(t)
    local s = FTF_StatsOf(t)
    local v = s and s:FindFirstChild("Captured")
    return (v and v:IsA("BoolValue")) and v or nil
end

local function FTF_TriggerOf(obj)
    if not obj then return nil end
    if obj:IsA("BasePart") and obj:FindFirstChild("Event") then return obj end
    for _, d in ipairs(obj:GetDescendants()) do
        if d:IsA("BasePart") and d:FindFirstChild("Event") then return d end
    end
    return nil
end

local function FTF_RootOf(obj)
    if not obj or not obj.Parent then return nil end
    return FTF_TriggerOf(obj)
        or (obj:IsA("BasePart") and obj)
        or (obj:IsA("Model") and obj.PrimaryPart)
        or obj:FindFirstChildWhichIsA("BasePart", true)
end

local function FTF_MapHasObjects(m)
    if not m or not m.Parent then return false end
    return m:FindFirstChild("ComputerTable", true) ~= nil or m:FindFirstChild("FreezePod", true) ~= nil
end

local function FTF_ActiveMap()
    if FTF_CurrentMap then
        local ok, v = pcall(function() return FTF_CurrentMap.Value end)
        if ok and v ~= nil then
            if typeof(v) == "Instance" then
                if FTF_MapHasObjects(v) then return v end
            else
                local m = FTF_Workspace:FindFirstChild(tostring(v))
                if FTF_MapHasObjects(m) then return m end
            end
        end
    end
    for _, inst in ipairs(FTF_Workspace:GetChildren()) do
        if (inst:IsA("Model") or inst:IsA("Folder")) and FTF_MapHasObjects(inst) then return inst end
    end
    return nil
end

local function FTF_ActiveMapCached()
    local now = os.clock()
    if now - Scan.mapAt < 1 then return Scan.map end
    Scan.mapAt = now
    Scan.map = FTF_ActiveMap()
    return Scan.map
end

local FTF_Categories = { "Computer", "FreezePod", "ExitDoor", "Closet", "Vent" }
local FTF_Reg = {}
for _, c in ipairs(FTF_Categories) do FTF_Reg[c] = {} end
local FTF_ClosetList = {}

local function FTF_ClassOf(inst)
    local n = inst.Name
    if n == "ComputerTable" then return "Computer" end
    if n == "FreezePod" then return "FreezePod" end
    if n == "ExitDoor" then return "ExitDoor" end
    if n == "AirVent" or n == "Vent" then return "Vent" end
    return nil
end

local function FTF_InMap(obj, map)
    return not map or obj:IsDescendantOf(map)
end

local function FTF_LockerModel(inst)
    if inst:IsA("Model") then return inst end
    local cur = inst.Parent
    for _ = 1, 4 do
        if not cur or cur == FTF_Workspace then break end
        if cur:IsA("Model") then return cur end
        cur = cur.Parent
    end
    return inst
end

local function FTF_LockerGeometry(inst)
    local parts = {}
    if inst:IsA("BasePart") then parts[1] = inst end
    for _, d in ipairs(inst:GetDescendants()) do
        if d:IsA("BasePart") then parts[#parts + 1] = d end
    end
    if #parts == 0 then return nil end
    local anchor, bestVol
    for _, p in ipairs(parts) do
        local v = p.Size.X * p.Size.Y * p.Size.Z
        if not bestVol or v > bestVol then anchor, bestVol = p, v end
    end
    if not anchor then return nil end
    local limit = FTF_Metrics.size.Y * 4
    local pivot = anchor.CFrame
    local minX, minY, minZ = math.huge, math.huge, math.huge
    local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
    local kept = 0
    for _, p in ipairs(parts) do
        if (p.Position - anchor.Position).Magnitude <= limit then
            kept += 1
            local lp = pivot:PointToObjectSpace(p.Position)
            local hs = p.Size * 0.5
            minX = math.min(minX, lp.X - hs.X); maxX = math.max(maxX, lp.X + hs.X)
            minY = math.min(minY, lp.Y - hs.Y); maxY = math.max(maxY, lp.Y + hs.Y)
            minZ = math.min(minZ, lp.Z - hs.Z); maxZ = math.max(maxZ, lp.Z + hs.Z)
        end
    end
    if kept == 0 then return nil end
    return { pivot = pivot, low = Vector3.new(minX, minY, minZ), high = Vector3.new(maxX, maxY, maxZ) }
end

local function FTF_LockerDoorCenter(inst)
    local sum, count, seen = Vector3.zero, 0, {}
    local function add(p)
        if p and not seen[p] and p:IsA("BasePart") then
            seen[p] = true; sum += p.Position; count += 1
        end
    end
    local function consider(obj)
        if not string.find(string.lower(obj.Name), "door", 1, true) then return end
        if obj:IsA("BasePart") then add(obj); return end
        for _, d in ipairs(obj:GetDescendants()) do
            if d:IsA("BasePart") then add(d) end
        end
    end
    consider(inst)
    for _, d in ipairs(inst:GetDescendants()) do consider(d) end
    return count > 0 and sum / count or nil
end

local function FTF_RegisterLocker(inst)
    if typeof(inst) ~= "Instance" or not inst.Parent then return false end
    local map = FTF_ActiveMapCached()
    if map and not inst:IsDescendantOf(map) then return false end
    local targets = {}
    if inst:IsA("BasePart") or inst:IsA("Model") then
        targets[1] = inst
    else
        for _, ch in ipairs(inst:GetChildren()) do
            if ch:IsA("Model") or ch:IsA("BasePart") then targets[#targets + 1] = ch end
        end
    end
    local added = false
    for _, t in ipairs(targets) do
        local dupe = false
        for _, e in ipairs(FTF_ClosetList) do
            if e.tagged == t then dupe = true; break end
        end
        if not dupe then
            local geo = FTF_LockerGeometry(t)
            if geo then
                local model = FTF_LockerModel(t)
                FTF_ClosetList[#FTF_ClosetList + 1] = {
                    tagged = t, model = model, geo = geo, doorCenter = FTF_LockerDoorCenter(t),
                }
                FTF_Reg.Closet[#FTF_Reg.Closet + 1] = model
                added = true
            end
        end
    end
    return added
end

local function FTF_GetClosetCFrame(entry)
    local inst = entry.tagged
    if not inst or not inst.Parent then return nil end
    local geo = entry.geo
    if not geo then return nil end
    local pivot = geo.pivot
    local centerLocal = (geo.low + geo.high) * 0.5
    local centerWorld = pivot:PointToWorldSpace(centerLocal)
    local floorY = pivot:PointToWorldSpace(Vector3.new(centerLocal.X, geo.low.Y, centerLocal.Z)).Y
    local right = FTF_Flat(pivot.RightVector, Vector3.new(1, 0, 0))
    local look = FTF_Flat(pivot.LookVector, Vector3.new(0, 0, 1))

    if entry.doorCenter == nil then entry.doorCenter = FTF_LockerDoorCenter(inst) end
    local frontDir
    if entry.doorCenter then
        local toDoor = Vector3.new(entry.doorCenter.X - centerWorld.X, 0, entry.doorCenter.Z - centerWorld.Z)
        if toDoor.Magnitude > 0.01 then
            toDoor = toDoor.Unit
            local bestDot = -math.huge
            for _, a in ipairs({ right, -right, look, -look }) do
                local d = a:Dot(toDoor)
                if d > bestDot then bestDot, frontDir = d, a end
            end
        end
    end

    if not frontDir then
        local ext = geo.high - geo.low
        local alongZ = ext.Z <= ext.X
        local axisWorld = alongZ and look or right
        local depth = alongZ and ext.Z or ext.X
        local params = FTF_RayParams()
        local probe = Vector3.new(centerWorld.X, floorY + FTF_Metrics.size.Y * 0.5, centerWorld.Z)
        local reach = depth * 0.5 + FTF_Metrics.radius
        local function blocked(dir)
            local res = FTF_Cast(probe, dir * reach, params)
            return res ~= nil and res.Instance:IsDescendantOf(entry.model)
        end
        local hp, hn = blocked(axisWorld), blocked(-axisWorld)
        frontDir = (hp and not hn) and -axisWorld or axisWorld
    end

    local minProj, maxProj = math.huge, -math.huge
    for _, sx in ipairs({ geo.low.X, geo.high.X }) do
        for _, sy in ipairs({ geo.low.Y, geo.high.Y }) do
            for _, sz in ipairs({ geo.low.Z, geo.high.Z }) do
                local proj = (pivot:PointToWorldSpace(Vector3.new(sx, sy, sz)) - centerWorld):Dot(frontDir)
                if proj < minProj then minProj = proj end
                if proj > maxProj then maxProj = proj end
            end
        end
    end

    local r = FTF_Metrics.radius
    local mid = (minProj + maxProj) * 0.5
    local targetProj = mid
    if maxProj - minProj >= 2.5 * r then
        targetProj = math.max(math.min(mid, maxProj - 1.5 * r), minProj + r)
    end
    local pos = centerWorld + frontDir * targetProj
    pos = Vector3.new(pos.X, floorY + FTF_Metrics.rootHeight, pos.Z)
    return CFrame.lookAt(pos, pos + frontDir)
end

local function FTF_ScanLockers()
    FTF_ClosetList = {}
    FTF_Reg.Closet = {}
    for _, inst in ipairs(FTF_Coll:GetTagged("LOCKER")) do FTF_RegisterLocker(inst) end
end

local function FTF_ScanMap(force)
    if not force and os.clock() - Scan.last < 8 then return end
    Scan.last = os.clock()
    FTF_MeasureCharacter()
    for _, cat in ipairs(FTF_Categories) do FTF_Reg[cat] = {} end
    Scan.mapAt = -math.huge
    local map = FTF_ActiveMapCached()
    for _, inst in ipairs((map or FTF_Workspace):GetDescendants()) do
        local cat = FTF_ClassOf(inst)
        if cat and FTF_InMap(inst, map) then FTF_Reg[cat][#FTF_Reg[cat] + 1] = inst end
    end
    FTF_ScanLockers()
end

local FTF_ActiveHighlights = { Computer = {}, FreezePod = {}, ExitDoor = {}, Closet = {}, Vent = {} }
local FTF_PCBound = {}

local function FTF_ClearHighlights(cat)
    for _, hl in ipairs(FTF_ActiveHighlights[cat]) do
        if hl then hl:Destroy() end
    end
    FTF_ActiveHighlights[cat] = {}
    FTF_Unbind("esp_" .. cat)
    if cat == "Computer" then FTF_PCBound = {} end
end

local function FTF_ApplyHighlight(obj, cat, color)
    local prefix = "FTF_" .. cat .. "_HL"
    local existing = obj:FindFirstChild(prefix)
    if existing then existing.FillColor = color; return existing end
    local hl = Instance.new("Highlight")
    hl.Name = prefix
    hl.Adornee = obj
    hl.FillColor = color
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Parent = obj
    table.insert(FTF_ActiveHighlights[cat], hl)
    return hl
end

local function FTF_SweepHighlights(prefix)
    for _, inst in ipairs(FTF_Workspace:GetDescendants()) do
        if inst:IsA("Highlight") and string.find(inst.Name, prefix, 1, true) == 1 then inst:Destroy() end
    end
end

local Brick = { blue = BrickColor.new("Bright blue"), green = BrickColor.new("Dark green") }

local FTF_Colors = {
    ComputerOpen = Color3.fromRGB(0, 150, 255),
    ComputerDone = Color3.fromRGB(0, 255, 0),
    FreezePod = Color3.fromRGB(0, 200, 255),
    ExitDoor = Color3.fromRGB(255, 255, 0),
    Closet = Color3.fromRGB(139, 69, 19),
    Vent = Color3.fromRGB(128, 128, 128),
    Beast = Color3.fromRGB(255, 0, 0),
    Survivor = Color3.fromRGB(255, 255, 255),
}

local function FTF_ScreenOf(obj)
    local s = obj:FindFirstChild("Screen") or obj:FindFirstChild("Screen", true)
    return (s and s:IsA("BasePart")) and s or nil
end

local function FTF_GetComputerColor(obj)
    local s = FTF_ScreenOf(obj)
    if not s then return FTF_Colors.ComputerOpen end
    if s.BrickColor == Brick.blue then return FTF_Colors.ComputerOpen end
    if s.BrickColor == Brick.green then return FTF_Colors.ComputerDone end
    local c = s.Color
    local mx = math.max(c.R, c.G, c.B)
    if mx <= 0.001 then return FTF_Colors.ComputerOpen end
    return Color3.new(c.R / mx, c.G / mx, c.B / mx)
end

local function FTF_IsComputerComplete(obj)
    local s = FTF_ScreenOf(obj)
    return s ~= nil and s.BrickColor == Brick.green
end

local function FTF_IsComputerFailed(obj)
    local s = FTF_ScreenOf(obj)
    if not s then return false end
    local c = s.Color
    return c.R > c.G + 0.15 and c.R > c.B + 0.15
end

local function FTF_BindComputerColor(obj)
    if FTF_PCBound[obj] then return end
    local s = FTF_ScreenOf(obj)
    if not s then return end
    FTF_PCBound[obj] = true
    FTF_Bind("esp_Computer", s:GetPropertyChangedSignal("Color"), function()
        if not FTF_Options.ESP.Computer then return end
        local hl = obj:FindFirstChild("FTF_Computer_HL")
        if hl then hl.FillColor = FTF_GetComputerColor(obj) end
    end)
end

local function FTF_CategoryColor(cat, obj)
    return cat == "Computer" and FTF_GetComputerColor(obj) or FTF_Colors[cat]
end

local function FTF_ScanCategoryESP(cat)
    FTF_ClearHighlights(cat)
    for _, obj in ipairs(FTF_Reg[cat]) do
        if obj.Parent then
            FTF_ApplyHighlight(obj, cat, FTF_CategoryColor(cat, obj))
            if cat == "Computer" then FTF_BindComputerColor(obj) end
        end
    end
end

local function FTF_ScanClosetsESP()
    FTF_ClearHighlights("Closet")
    for _, e in ipairs(FTF_ClosetList) do
        if e.model.Parent then FTF_ApplyHighlight(e.model, "Closet", FTF_Colors.Closet) end
    end
end

local function FTF_EnableESP(cat, on)
    FTF_Options.ESP[cat] = on
    if not on then
        FTF_ClearHighlights(cat)
        FTF_SweepHighlights("FTF_" .. cat .. "_HL")
        return
    end
    FTF_ScanMap(true)
    if cat == "Closet" then FTF_ScanClosetsESP() else FTF_ScanCategoryESP(cat) end
end

local function FTF_RefreshESP()
    for _, cat in ipairs(FTF_Categories) do
        if FTF_Options.ESP[cat] then FTF_EnableESP(cat, true) end
    end
end

local function FTF_CountPCs()
    local total, done = 0, 0
    for _, obj in ipairs(FTF_Reg.Computer) do
        if obj.Parent then
            total += 1
            if FTF_IsComputerComplete(obj) then done += 1 end
        end
    end
    return total, done
end

FTF_SweepHighlights("FTF_")
FTF_ScanMap(true)

FTF_Hold(FTF_Coll:GetInstanceAddedSignal("LOCKER"):Connect(function(inst)
    task.defer(function()
        if FTF_RegisterLocker(inst) and FTF_Options.ESP.Closet then FTF_ScanClosetsESP() end
    end)
end))

FTF_Hold(FTF_Coll:GetInstanceRemovedSignal("LOCKER"):Connect(function(inst)
    for i = #FTF_ClosetList, 1, -1 do
        if FTF_ClosetList[i].tagged == inst then table.remove(FTF_ClosetList, i) end
    end
    for i = #FTF_Reg.Closet, 1, -1 do
        if not FTF_Reg.Closet[i].Parent then table.remove(FTF_Reg.Closet, i) end
    end
end))

FTF_Hold(FTF_Workspace.DescendantAdded:Connect(function(inst)
    local map = FTF_ActiveMapCached()
    local cat = FTF_ClassOf(inst)
    if cat and FTF_InMap(inst, map) then
        FTF_Reg[cat][#FTF_Reg[cat] + 1] = inst
        if FTF_Options.ESP[cat] then
            FTF_ApplyHighlight(inst, cat, FTF_CategoryColor(cat, inst))
            if cat == "Computer" then FTF_BindComputerColor(inst) end
        end
    end
    if inst.Name == "Screen" and inst.Parent and FTF_Options.ESP.Computer then
        for _, obj in ipairs(FTF_Reg.Computer) do
            if obj == inst.Parent then
                FTF_ApplyHighlight(obj, "Computer", FTF_GetComputerColor(obj))
                FTF_BindComputerColor(obj)
                break
            end
        end
    end
end))

FTF_Hold(FTF_Workspace.DescendantRemoving:Connect(function(obj)
    for _, cat in ipairs(FTF_Categories) do
        local list = FTF_ActiveHighlights[cat]
        for i = #list, 1, -1 do
            local hl = list[i]
            if not hl.Parent or hl.Adornee == obj or (hl.Adornee and not hl.Adornee.Parent) then
                table.remove(list, i)
            end
        end
    end
end))

local function FTF_ApplyNoFog()
    local atm = FTF_Light:FindFirstChildOfClass("Atmosphere")
    if not atm then return end
    if Saved.fog == nil then Saved.fog = atm.Density end
    atm.Density = 0
end

local function FTF_RestoreFog()
    if Saved.fog == nil then return end
    local atm = FTF_Light:FindFirstChildOfClass("Atmosphere")
    if atm then atm.Density = Saved.fog end
    Saved.fog = nil
end

local function FTF_ApplyThirdPerson()
    if not Saved.cam then
        Saved.cam = {
            mode = FTF_LocalPlayer.CameraMode,
            min = FTF_LocalPlayer.CameraMinZoomDistance,
            max = FTF_LocalPlayer.CameraMaxZoomDistance,
        }
    end
    if FTF_LocalPlayer.CameraMode ~= Enum.CameraMode.Classic then
        FTF_LocalPlayer.CameraMode = Enum.CameraMode.Classic
    end
    if FTF_LocalPlayer.CameraMinZoomDistance ~= 0.5 then FTF_LocalPlayer.CameraMinZoomDistance = 0.5 end
    if FTF_LocalPlayer.CameraMaxZoomDistance ~= 128 then FTF_LocalPlayer.CameraMaxZoomDistance = 128 end
end

local function FTF_RestoreThirdPerson()
    if not Saved.cam then return end
    FTF_LocalPlayer.CameraMinZoomDistance = Saved.cam.min
    FTF_LocalPlayer.CameraMaxZoomDistance = Saved.cam.max
    FTF_LocalPlayer.CameraMode = FTF_IsBeast(FTF_LocalPlayer) and Enum.CameraMode.LockFirstPerson or Saved.cam.mode
    Saved.cam = nil
end

for _, prop in ipairs({ "CameraMode", "CameraMinZoomDistance", "CameraMaxZoomDistance" }) do
    FTF_Hold(FTF_LocalPlayer:GetPropertyChangedSignal(prop):Connect(function()
        if FTF_Options.ThirdPerson then FTF_ApplyThirdPerson() end
    end))
end

if FTF_CurrentMap then
    FTF_Hold(FTF_CurrentMap.Changed:Connect(function()
        task.wait(1)
        FTF_ScanMap(true)
        FTF_RefreshESP()
        if FTF_Options.NoFog then FTF_ApplyNoFog() end
    end))
end

local FTF_UpdateCam = function() end
local FTF_Records = {}

local function FTF_DropRecord(t)
    if t == nil then return end
    if not t:IsA("Player") then return end
    local rec = FTF_Records[t]
    if rec then
        if rec.hl then rec.hl:Destroy() end
        FTF_Records[t] = nil
    end
end

local function FTF_ApplyPlayerHighlight(t)
    if t == nil then return end
    if not t:IsA("Player") then return end
    if t == FTF_LocalPlayer then return end
    local char = t.Character
    if not FTF_Options.PlayerESP or not char or not char:FindFirstChild("HumanoidRootPart") then
        FTF_DropRecord(t)
        return
    end
    local rec = FTF_Records[t]
    if rec and (rec.char ~= char or not rec.hl.Parent) then
        FTF_DropRecord(t)
        rec = nil
    end
    if not rec then
        local hl = Instance.new("Highlight")
        hl.Name = "FTF_HL"
        hl.Adornee = char
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.Parent = char
        rec = { char = char, hl = hl }
        FTF_Records[t] = rec
    end
    local color = FTF_IsBeast(t) and FTF_Colors.Beast or FTF_Colors.Survivor
    rec.hl.FillColor = color
    rec.hl.OutlineColor = color
end

local function FTF_UpdatePlayerESP()
    for _, p in ipairs(FTF_Players:GetPlayers()) do FTF_ApplyPlayerHighlight(p) end
end

local function FTF_ClearPlayerESP()
    for t in pairs(FTF_Records) do FTF_DropRecord(t) end
    FTF_SweepHighlights("FTF_HL")
end

local function FTF_RefreshBeast()
    FTF_UpdatePlayerESP()
    FTF_UpdateCam()
end

local FTF_LastHit, FTF_TieState = {}, {}

local function FTF_SetupPlayer(t)
    if t == nil then return end
    if not t:IsA("Player") then return end
    if t == FTF_LocalPlayer then return end
    local uid = t.UserId
    local scope, charScope = "p" .. uid, "pc" .. uid
    local function watchStats(folder)
        local v = folder:FindFirstChild("IsBeast")
        if v then
            FTF_Bind(scope, v:GetPropertyChangedSignal("Value"), FTF_RefreshBeast)
        else
            FTF_Bind(scope, folder.ChildAdded, function(ch)
                if ch.Name == "IsBeast" then
                    FTF_Bind(scope, ch:GetPropertyChangedSignal("Value"), FTF_RefreshBeast)
                end
            end)
        end
    end
    local folder = FTF_StatsOf(t)
    if folder then watchStats(folder) end
    FTF_Bind(scope, t.ChildAdded, function(ch)
        if ch.Name == "TempPlayerStatsModule" then watchStats(ch) end
    end)
    local function watchChar(char)
        FTF_Unbind(charScope)
        FTF_Bind(charScope, char.DescendantAdded, function(d)
            if d.Name == "BeastPowers" then FTF_RefreshBeast() end
        end)
        task.spawn(function()
            char:WaitForChild("HumanoidRootPart", 10)
            FTF_ApplyPlayerHighlight(t)
            FTF_UpdateCam()
        end)
    end
    FTF_Bind(scope, t.CharacterAdded, watchChar)
    if t.Character then watchChar(t.Character) end
    FTF_ApplyPlayerHighlight(t)
end

for _, p in ipairs(FTF_Players:GetPlayers()) do FTF_SetupPlayer(p) end
FTF_Hold(FTF_Players.PlayerAdded:Connect(FTF_SetupPlayer))
FTF_Hold(FTF_Players.PlayerRemoving:Connect(function(p)
    FTF_DropRecord(p)
    FTF_LastHit[p] = nil
    FTF_TieState[p] = nil
    local uid = p.UserId
    FTF_Unbind("p" .. uid)
    FTF_Unbind("pc" .. uid)
end))

local function FTF_ApplyCrawlSpeed()
    if not FTF_Hum or not FTF_Options.FastCrawl then return end
    local ws = FTF_Hum.WalkSpeed
    if ((FTF_Crawling and FTF_Crawling.Value) or (ws > 0 and ws <= 12)) and ws ~= FTF_Options.CrawlSpeed then
        FTF_Hum.WalkSpeed = FTF_Options.CrawlSpeed
    end
end

if FTF_Crawling then
    FTF_Hold(FTF_Crawling:GetPropertyChangedSignal("Value"):Connect(function()
        if not FTF_Hum then return end
        if not FTF_Crawling.Value then
            if not FTF_IsBeast(FTF_LocalPlayer) then FTF_Hum.WalkSpeed = 16 end
            return
        end
        FTF_Hum.WalkSpeed = FTF_Options.FastCrawl and FTF_Options.CrawlSpeed or 8
    end))
end

local function FTF_RestoreMovement()
    if not FTF_Hum or not FTF_Options.AntiRagdoll or Legit.crawling then return end
    if FTF_IsBeast(FTF_LocalPlayer) then return end
    local cap = FTF_CapturedValue(FTF_LocalPlayer)
    if cap and cap.Value then return end
    local target = (FTF_Crawling and FTF_Crawling.Value) and (FTF_Options.FastCrawl and FTF_Options.CrawlSpeed or 8) or 16
    if FTF_Hum.WalkSpeed < target then FTF_Hum.WalkSpeed = target end
    if FTF_Hum.PlatformStand then FTF_Hum.PlatformStand = false end
end

local function FTF_ResetRagdoll(rag)
    if rag.Value ~= true then return end
    rag.Value = false
    Knock.resets += 1
    if not Legit.crawling then
        FTF_Fire("Input", "Crawl", false)
        task.delay(0.05, FTF_RestoreMovement)
        task.delay(0.2, FTF_RestoreMovement)
    end
end

local function FTF_BindKnock()
    local seen, list = {}, {}
    local function add(v)
        if v and v:IsA("BoolValue") and not seen[v] then seen[v] = true; list[#list + 1] = v end
    end
    local f1 = FTF_LocalPlayer:FindFirstChild("TempPlayerStatsModule")
    add(f1 and f1:FindFirstChild("Ragdoll"))
    local c = FTF_LocalPlayer.Character
    if c then
        local f2 = c:FindFirstChild("TempPlayerStatsModule")
        add(f2 and f2:FindFirstChild("Ragdoll"))
        add(c:FindFirstChild("Ragdoll"))
    end
    for _, rag in ipairs(list) do
        if not Knock.bound[rag] then
            Knock.bound[rag] = true
            Knock.count += 1
            FTF_Ragdoll = rag
            Knock.conns[#Knock.conns + 1] = rag.Changed:Connect(function() FTF_ResetRagdoll(rag) end)
            FTF_ResetRagdoll(rag)
        end
    end
end

local function FTF_StopKnock()
    for _, c in ipairs(Knock.conns) do c:Disconnect() end
    Knock.conns, Knock.bound, Knock.count = {}, {}, 0
end

local function FTF_StartKnock()
    FTF_BindKnock()
    if Knock.loop then return end
    Knock.loop = task.spawn(function()
        while FTF_Options.AntiRagdoll do
            FTF_BindKnock()
            for rag in pairs(Knock.bound) do
                if rag.Parent then FTF_ResetRagdoll(rag) end
            end
            FTF_RestoreMovement()
            task.wait(0.1)
        end
        Knock.loop = nil
    end)
end

local function FTF_Teleport(cf)
    local hrp = FTF_GetHRP()
    if not hrp then return false end
    hrp.CFrame = cf
    hrp.AssemblyLinearVelocity = Vector3.zero
    hrp.AssemblyAngularVelocity = Vector3.zero
    return true
end

local function FTF_Nearest(cat, pos, filter)
    FTF_ScanMap()
    local map = FTF_ActiveMapCached()
    local best, bestRoot, bestDist
    for _, obj in ipairs(FTF_Reg[cat]) do
        if obj.Parent and FTF_InMap(obj, map) then
            local root = FTF_RootOf(obj)
            if root and (not filter or filter(obj)) then
                local d = (root.Position - pos).Magnitude
                if not bestDist or d < bestDist then best, bestRoot, bestDist = obj, root, d end
            end
        end
    end
    return best, bestRoot, bestDist
end

local function FTF_PodFor(t)
    FTF_ScanMap()
    local char = t.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local occupied, nearPod, nearDist
    for _, pod in ipairs(FTF_Reg.FreezePod) do
        if pod.Parent then
            local trig = FTF_TriggerOf(pod)
            local ev = trig and trig:FindFirstChild("Event")
            local torso
            for _, d in ipairs(pod:GetDescendants()) do
                if d.Name == "CapturedTorso" then torso = d; break end
            end
            if ev and torso and torso:IsA("ObjectValue") and torso.Value then
                if char and torso.Value:IsDescendantOf(char) then return pod, ev end
                occupied = occupied or { pod, ev }
            end
            if root then
                local pr = FTF_RootOf(pod)
                if pr then
                    local d = (pr.Position - root.Position).Magnitude
                    if not nearDist or d < nearDist then nearPod, nearDist = { pod, ev }, d end
                end
            end
        end
    end
    if occupied then return occupied[1], occupied[2] end
    if nearPod then return nearPod[1], nearPod[2] end
    return nil, nil
end

local function FTF_DoRescue(t)
    if Rescue.busy then
        if os.clock() - Rescue.start < 8 then
            FTF_Notify("Rescue", "Already rescuing someone.", "Warning", 2)
            return
        end
        Rescue.busy = false
    end
    local cap = FTF_CapturedValue(t)
    if not cap then return end
    Rescue.busy = true
    Rescue.start = os.clock()
    local _, ev = FTF_PodFor(t)
    local char = t.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hrp = FTF_GetHRP()
    local back = hrp and hrp.CFrame
    local myCap = FTF_CapturedValue(FTF_LocalPlayer)
    local deadline = os.clock() + 5
    while os.clock() < deadline and cap.Value do
        if not FTF_Hrp or not FTF_Hum or FTF_Hum.Health <= 0 then break end
        if FTF_Ragdoll and FTF_Ragdoll.Value then break end
        if myCap and myCap.Value then break end
        if root and root.Parent and FTF_Hrp then
            FTF_Hrp.CFrame = root.CFrame * CFrame.new(0, -FTF_Metrics.rootHeight * 1.5, 0) * CFrame.Angles(math.rad(90), 0, 0)
            FTF_Hrp.AssemblyLinearVelocity = Vector3.zero
            FTF_Hrp.AssemblyAngularVelocity = Vector3.zero
        end
        if ev then FTF_Fire("Input", "Trigger", true, ev) end
        FTF_Fire("Input", "Action", true)
        task.wait(0.05)
    end
    if back then FTF_Teleport(back) end
    Rescue.busy = false
    if cap.Value then
        FTF_Notify("Rescue", "Could not free " .. t.Name .. ".", "Warning", 3)
    else
        FTF_Notify("Rescue", "Rescued " .. t.Name .. ".", "Success", 3)
    end
end

local function FTF_LoadCrawlTrack()
    FTF_CrawlTrack = nil
    if not (FTF_CrawlAnim and FTF_Hum) then return end
    local animator = FTF_Hum:FindFirstChildOfClass("Animator") or FTF_Hum:WaitForChild("Animator", 5)
    if animator then
        pcall(function()
            FTF_CrawlTrack = animator:LoadAnimation(FTF_CrawlAnim)
            FTF_CrawlTrack.Priority = Enum.AnimationPriority.Movement
        end)
    end
end

local function FTF_FaceAt(computer, side)
    if not FTF_Hrp then return end
    local trig = FTF_Action and FTF_Action.Value and FTF_Action.Value.Parent
    local s = computer and FTF_ScreenOf(computer)
    local dir
    if side then
        if trig and trig:IsA("BasePart") then
            dir = -trig.CFrame.RightVector
        elseif s then
            local d = s.Position - FTF_Hrp.Position
            dir = Vector3.new(-d.Z, 0, d.X)
        end
    else
        local aim = s or (trig and trig:IsA("BasePart") and trig)
        if aim then dir = aim.Position - FTF_Hrp.Position end
    end
    if not dir then return end
    dir = Vector3.new(dir.X, 0, dir.Z)
    if dir.Magnitude < 0.01 then return end
    FTF_Hrp.CFrame = CFrame.lookAt(FTF_Hrp.Position, FTF_Hrp.Position + dir.Unit)
end

local function FTF_ComputerOf(v)
    local cur = v
    for _ = 1, 5 do
        if not cur then return nil end
        if cur.Name == "ComputerTable" then return cur end
        cur = cur.Parent
    end
    return nil
end

local function FTF_CoopCount(computer)
    local n = 0
    for _, p in ipairs(FTF_Players:GetPlayers()) do
        if p ~= FTF_LocalPlayer and not FTF_IsBeast(p) then
            local s = FTF_StatsOf(p)
            local ae = s and s:FindFirstChild("ActionEvent")
            if ae and ae.Value and FTF_ComputerOf(ae.Value) == computer then n += 1 end
        end
    end
    return n
end

local function FTF_LegitActive()
    return FTF_Options.AntiFail and FTF_EffectiveMethod() == "Legit"
end

local function FTF_CoopPulse(computer)
    while FTF_LegitActive() and FTF_CurrentAnim and not FTF_IsBeast(FTF_LocalPlayer)
        and FTF_CurrentAnim.Value == "Typing" and not FTF_IsComputerComplete(computer) do
        FTF_Fire("SetPlayerMinigameResult", true)
        task.wait(0.4)
    end
end

local function FTF_LegitCycle(computer, target)
    if Legit.busy then
        if os.clock() - Legit.start > 3 then Legit.busy = false else return end
    end
    if os.clock() - Legit.last < 1.5 then return end
    if not FTF_Hum or not FTF_Hrp then return end
    Legit.busy = true
    Legit.start = os.clock()
    Legit.last = os.clock()
    Legit.crawling = true
    pcall(function()
        task.wait(0.15)
        FTF_FaceAt(computer, true)
        FTF_Fire("Input", "Crawl", true)
        FTF_Hum.HipHeight = -2
        if FTF_CrawlTrack then FTF_CrawlTrack:Play(0.1, 1, 0) end
        task.wait(0.3)
        FTF_Fire("Input", "Crawl", false)
        FTF_Hum.HipHeight = 0
        if FTF_CrawlTrack then FTF_CrawlTrack:Stop() end
        task.wait(0.2)
        FTF_FaceAt(computer, false)
        FTF_Fire("Input", "Trigger", true, target)
        FTF_Fire("Input", "Action", true)
    end)
    Legit.crawling = false
    Legit.busy = false
end

local function FTF_LegitSequence(computer, target, gen)
    local function alive()
        return FTF_LegitActive() and gen == Legit.gen and FTF_CurrentAnim and FTF_Action and not FTF_IsBeast(FTF_LocalPlayer)
    end
    local function typing() return FTF_CurrentAnim.Value == "Typing" end
    local startWait = os.clock() + 2
    while alive() and not typing() and os.clock() < startWait do task.wait(0.05) end
    if not alive() or not typing() then return end
    if FTF_CoopCount(computer) > 0 then FTF_CoopPulse(computer); return end
    task.wait(0.15)
    if not alive() then return end
    if FTF_CoopCount(computer) > 0 then FTF_CoopPulse(computer); return end
    FTF_LegitCycle(computer, target)
    local nextCycle = os.clock() + 2.2
    local deadline = os.clock() + 25
    while alive() and os.clock() < deadline do
        if FTF_IsComputerComplete(computer) then return end
        if FTF_CoopCount(computer) > 0 then FTF_CoopPulse(computer); return end
        local doCycle = false
        if not typing() then
            local hrp, root = FTF_GetHRP(), FTF_RootOf(computer)
            if not hrp or not root or (hrp.Position - root.Position).Magnitude > FTF_Metrics.radius * 8 then return end
            FTF_Fire("Input", "Trigger", true, target)
            FTF_Fire("Input", "Action", true)
            local r = os.clock() + 1.5
            while alive() and not typing() and os.clock() < r do task.wait(0.05) end
            nextCycle = os.clock() + 2.2
        elseif FTF_IsComputerFailed(computer) then
            doCycle = true
            local c = os.clock() + 1
            while alive() and FTF_IsComputerFailed(computer) and os.clock() < c do task.wait(0.05) end
        elseif os.clock() >= nextCycle then
            doCycle = true
        end
        if doCycle then
            FTF_LegitCycle(computer, target)
            nextCycle = os.clock() + 2.2
        end
        task.wait(0.05)
    end
end

local function FTF_LegitWatch()
    if not FTF_LegitActive() then return end
    if not FTF_Action or not FTF_CurrentAnim then return end
    if FTF_IsBeast(FTF_LocalPlayer) then return end
    local value = FTF_Action.Value
    local computer = FTF_ComputerOf(value)
    if not computer then return end
    Legit.gen += 1
    local gen = Legit.gen
    task.spawn(function() pcall(FTF_LegitSequence, computer, value, gen) end)
end

local FTF_LastEff = nil

FTF_SyncAntiFail = function()
    local eff = FTF_EffectiveMethod()
    FTF_Shared.AntiFail = FTF_Options.AntiFail and eff == "Hook"
    Legit.gen += 1
    Legit.busy = false
    Legit.crawling = false
    Legit.last = 0
    if FTF_Options.AntiFail and eff == "Legit" and FTF_Action and FTF_CurrentAnim then
        FTF_Unbind("legit")
        FTF_Bind("legit", FTF_Action:GetPropertyChangedSignal("Value"), FTF_LegitWatch)
        if FTF_CurrentAnim.Value == "Typing" and FTF_Action.Value then task.spawn(FTF_LegitWatch) end
    else
        FTF_Unbind("legit")
        if FTF_CrawlTrack then pcall(function() FTF_CrawlTrack:Stop() end) end
        if FTF_Hum then FTF_Hum.HipHeight = 0 end
    end
    if FTF_LastEff == "Legit" and eff ~= "Legit" then FTF_Fire("Input", "Crawl", false) end
    FTF_LastEff = eff
end

if FTF_CurrentAnim then
    local previous = FTF_CurrentAnim.Value
    FTF_Hold(FTF_CurrentAnim:GetPropertyChangedSignal("Value"):Connect(function()
        local now = FTF_CurrentAnim.Value
        if previous == "Typing" and now ~= "Typing" then TP.complete = os.clock() end
        previous = now
        if now == "Typing" and FTF_LegitActive() then FTF_LegitWatch() end
    end))
end

local function FTF_BindActionBox()
    FTF_Unbind("actionbox")
    if not FTF_Options.AutoInteract then return end
    local ab = FTF_ActionBox
    if not ab or not ab.Parent then return end
    FTF_Bind("actionbox", ab:GetPropertyChangedSignal("Visible"), function()
        FTF_Fire("Input", "Action", true)
    end)
    if ab.Visible then FTF_Fire("Input", "Action", true) end
end

local function FTF_BindActionEvent()
    FTF_Unbind("actionevent")
    if not FTF_Options.AutoInteract or not FTF_Action then return end
    FTF_Bind("actionevent", FTF_Action:GetPropertyChangedSignal("Value"), function()
        if FTF_Options.AutoInteract and FTF_Action and FTF_Action.Value then
            FTF_Fire("Input", "Action", true)
        end
    end)
end

local function FTF_EnsureActionBox()
    FTF_BindActionEvent()
    if FTF_ActionBox and FTF_ActionBox.Parent then
        FTF_BindActionBox()
        return
    end
    task.spawn(function()
        local pg = FTF_LocalPlayer:WaitForChild("PlayerGui", 10)
        if not pg then return end
        local sg = pg:WaitForChild("ScreenGui", 10)
        if not sg then return end
        local ab = sg:WaitForChild("ActionBox", 10)
        if not ab then return end
        FTF_ActionBox = ab
        FTF_BindActionBox()
    end)
end

FTF_EnsureActionBox()

FTF_Hold(FTF_LocalPlayer.ChildAdded:Connect(function(ch)
    if ch.Name == "TempPlayerStatsModule" then
        FTF_TempStats = ch
        FTF_Ragdoll = ch:WaitForChild("Ragdoll", 5)
        FTF_Action = ch:WaitForChild("ActionEvent", 5)
        FTF_CurrentAnim = ch:WaitForChild("CurrentAnimation", 5)
        FTF_Crawling = ch:WaitForChild("IsCrawling", 5)
        FTF_BindActionEvent()
        if FTF_SyncAntiFail then FTF_SyncAntiFail() end
    elseif ch.Name == "PlayerGui" then
        FTF_ActionBox = nil
        FTF_EnsureActionBox()
    end
end))

local FTF_AuraOn = false

local function FTF_HammerEvent()
    if not FTF_Char then return nil end
    local hammer = FTF_Char:FindFirstChild("Hammer")
    return (hammer and hammer:FindFirstChild("HammerEvent")) or FTF_Char:FindFirstChild("HammerEvent", true)
end

local function FTF_EnsureAuraLoop()
    if FTF_AuraOn then return end
    FTF_AuraOn = true
    task.spawn(function()
        while FTF_Options.HitAura or FTF_Options.TieAura do
            task.wait(0.1)
            if FTF_IsBeast(FTF_LocalPlayer) and FTF_Hrp and FTF_Hum and FTF_Hum.Health > 0 then
                local ev = FTF_HammerEvent()
                if ev then
                    local now = os.clock()
                    for _, p in ipairs(FTF_Players:GetPlayers()) do
                        if p ~= FTF_LocalPlayer and not FTF_IsBeast(p) then
                            local char = p.Character
                            local thrp = char and char:FindFirstChild("HumanoidRootPart")
                            local head = char and char:FindFirstChild("Head")
                            local thum = char and char:FindFirstChildOfClass("Humanoid")
                            local charRag = char and char:FindFirstChild("Ragdoll")
                            local cap = FTF_CapturedValue(p)
                            local s = FTF_StatsOf(p)
                            local ragStat = s and s:FindFirstChild("Ragdoll")
                            local isDown = ragStat ~= nil and ragStat.Value == true
                            if thrp and head and thum and thum.Health > 0 and not (cap and cap.Value) then
                                local inRange = (FTF_Hrp.Position - thrp.Position).Magnitude <= FTF_AuraReach
                                local st = FTF_TieState[p]
                                if not st then st = {}; FTF_TieState[p] = st end
                                if not isDown then
                                    st.last = nil
                                elseif FTF_Options.TieAura and inRange then
                                    if not char:FindFirstChildWhichIsA("RopeConstraint", true)
                                        and (not st.last or now - st.last >= 1) then
                                        st.last = now
                                        local body = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or thrp
                                        pcall(function() ev:FireServer("HammerTieUp", thrp, body.Position) end)
                                    end
                                end
                                if FTF_Options.HitAura and inRange and not isDown
                                    and not (charRag and charRag.Value)
                                    and now - (FTF_LastHit[p] or 0) >= 0.4 then
                                    FTF_LastHit[p] = now
                                    pcall(function() ev:FireServer("HammerHit", head) end)
                                end
                            end
                        end
                    end
                end
            end
        end
        FTF_AuraOn = false
    end)
end

FTF_UpdateCam = function()
    local cam = FTF_Workspace.CurrentCamera
    if not cam then return end
    if FTF_Options.BeastCam then
        local beast = FTF_CurrentBeast()
        local hum = beast and beast.Character and beast.Character:FindFirstChildOfClass("Humanoid")
        if hum then
            cam.CameraSubject = hum
            cam.CameraType = Enum.CameraType.Custom
            return
        end
    end
    if FTF_Hum then
        cam.CameraSubject = FTF_Hum
        cam.CameraType = Enum.CameraType.Custom
    end
end

local function FTF_OnCharacter(char)
    FTF_ResolveCharacter(char)
    FTF_Unbind("char")
    FTF_MeasureCharacter()
    FTF_LoadCrawlTrack()
    if FTF_Hum then
        FTF_Bind("char", FTF_Hum:GetPropertyChangedSignal("WalkSpeed"), function()
            FTF_ApplyCrawlSpeed()
            if FTF_Options.AntiRagdoll and FTF_Hum and FTF_Hum.WalkSpeed <= 0 then FTF_RestoreMovement() end
        end)
        FTF_Bind("char", FTF_Hum:GetPropertyChangedSignal("PlatformStand"), function()
            if not FTF_Options.AntiRagdoll or Legit.crawling then return end
            if FTF_Hum and FTF_Hum.PlatformStand then
                local cap = FTF_CapturedValue(FTF_LocalPlayer)
                if not (cap and cap.Value) then FTF_Hum.PlatformStand = false end
            end
        end)
    end
    if FTF_Options.AntiRagdoll then
        FTF_StopKnock()
        FTF_BindKnock()
    end
    FTF_EnsureActionBox()
    FTF_ApplyCrawlSpeed()
    FTF_UpdateCam()
    if FTF_Options.ThirdPerson then FTF_ApplyThirdPerson() end
end

FTF_Hold(FTF_LocalPlayer.CharacterAdded:Connect(function(char)
    task.wait(0.2)
    FTF_OnCharacter(char)
end))

FTF_OnCharacter(FTF_Char)
FTF_InstallHook()
FTF_SyncAntiFail()
FTF_Notify("Anti-Fail", Hook.can and "Hook supported." or "Hook not supported. Fallback activated.", Hook.can and "Info" or "Warning", 6)

FTF_Hold(FTF_LocalPlayer.Idled:Connect(function()
    if FTF_Options.AntiAFK then
        pcall(function()
            FTF_VUser:CaptureController()
            FTF_VUser:ClickButton2(Vector2.new())
        end)
    end
end))

local FTF_Window = FTF_Eazy:CreateWindow({
    Name = "FTF Hub",
    SubTitle = "by AkiraDev + Modded",
    Size = UDim2.fromOffset(580, 460),
    MinimizeKey = Enum.KeyCode.RightShift,
    ConfigId = "FTF_Premium",
    LoadingTitle = "FTF Hub",
    LoadingSubtitle = "Loading FTF Hub...",
    Discord = { Enabled = true, Invite = "9VE4PXFDSg" },
    AutoLoad = true,
    NotifyPosition = "BottomRight",
})

local FTF_Tabs = {
    Main = FTF_Window:AddTab({ Title = "Main", Icon = "house" }),
    Visual = FTF_Window:AddTab({ Title = "Visual", Icon = "eye" }),
    Combat = FTF_Window:AddTab({ Title = "Combat", Icon = "target" }),
    Teleport = FTF_Window:AddTab({ Title = "Teleport", Icon = "navigation" }),
    Player = FTF_Window:AddTab({ Title = "Player", Icon = "user" }),
    Settings = FTF_Window:AddTab({ Title = "Settings", Icon = "settings" }),
    Credits = FTF_Window:AddTab({ Title = "Credits", Icon = "info" }),
}

local FTF_Toggles = {}
local function FTF_AddToggle(tab, options)
    local t = tab:AddToggle(options)
    FTF_Toggles[#FTF_Toggles + 1] = t
    return t
end

FTF_Tabs.Main:AddSection({ Title = "about" })
FTF_Tabs.Main:AddParagraph({
    Title = "Objective",
    Content = "Provide a casual, lightweight, and undetectable utility for Flee the Facility, focused on quality of life without breaking the game experience."
})
FTF_Tabs.Main:AddParagraph({
    Title = "Local & Security",
    Content = "This script is 100% Open Source and runs locally on your executor. The code is open to ensure total transparency, security, and community trust."
})
FTF_Tabs.Main:AddSection({ Title = "information" })
FTF_Tabs.Main:AddParagraph({
    Title = "Version Info",
    Content = "Script: v" .. FTF_Version .. "\nUI Library: Eazy UI " .. FTF_UIVersion .. "\nDevelopers: AkiraDev + Modded\nGitHub: github.com/akiradv"
})
local FTF_InfoParagraph = FTF_Tabs.Main:AddParagraph({ Title = "Live Server Info", Content = "Collecting data..." })
FTF_Tabs.Main:AddSection({ Title = "community" })
FTF_Tabs.Main:AddButton({
    Title = "Join Discord",
    Description = "Copy the invite link to join the server",
    ButtonText = "Copy Link",
    Callback = function()
        local url = "https://discord.gg/9VE4PXFDSg"
        if setclipboard then
            setclipboard(url)
            FTF_Notify("Discord", "Invite link copied to clipboard!", "Success", 3)
        else
            FTF_Notify("Discord", "Copy this link: " .. url, "Info", 10)
        end
    end
})

FTF_Tabs.Visual:AddSection({ Title = "player esp" })
FTF_AddToggle(FTF_Tabs.Visual, {
    Title = "Player ESP",
    Description = "Highlights players (Red = Beast, White = Survivor)",
    Flag = "FTF_PlayerESP",
    Default = false,
    Callback = function(v)
        FTF_Options.PlayerESP = v
        if v then FTF_UpdatePlayerESP() else FTF_ClearPlayerESP() end
    end
})
FTF_Tabs.Visual:AddSection({ Title = "map esp" })
for _, def in ipairs({
    { cat = "Computer", title = "Computer ESP", desc = "Highlights computers (Blue = Incomplete, Green = Complete, Red = Failed)", flag = "FTF_ComputerESP" },
    { cat = "Closet", title = "Hiding Spot ESP", desc = "Highlights hiding spots in brown", flag = "FTF_ClosetESP" },
    { cat = "FreezePod", title = "Freeze Pod ESP", desc = "Highlights freeze pods in cyan", flag = "FTF_FreezePodESP" },
    { cat = "ExitDoor", title = "Exit Door ESP", desc = "Highlights exit doors in yellow", flag = "FTF_ExitESP" },
    { cat = "Vent", title = "Air Vent ESP", desc = "Highlights air vents in gray", flag = "FTF_VentESP" },
}) do
    FTF_AddToggle(FTF_Tabs.Visual, {
        Title = def.title, Description = def.desc, Flag = def.flag, Default = false,
        Callback = function(v) FTF_EnableESP(def.cat, v) end
    })
end
FTF_Tabs.Visual:AddSection({ Title = "world" })
FTF_AddToggle(FTF_Tabs.Visual, {
    Title = "No Fog",
    Description = "Removes the map fog. Restores when turned off.",
    Flag = "FTF_NoFog",
    Default = false,
    Callback = function(v)
        FTF_Options.NoFog = v
        if v then FTF_ApplyNoFog() else FTF_RestoreFog() end
    end
})

FTF_Tabs.Combat:AddSection({ Title = "minigame" })
FTF_AddToggle(FTF_Tabs.Combat, {
    Title = "Anti-Fail / Auto Hack",
    Description = "Automatically completes minigames and prevents failures",
    Flag = "FTF_AutoHack",
    Default = true,
    Callback = function(v)
        FTF_Options.AntiFail = v
        FTF_SyncAntiFail()
    end
})
FTF_Tabs.Combat:AddDropdown({
    Title = "Anti-Fail Method",
    Description = "Default uses the hook when supported, otherwise sends success packets. Legit crouch-cancels like players do.",
    Values = { "Default", "Legit" },
    Default = "Default",
    Flag = "FTF_Method",
    Callback = function(opt)
        FTF_Options.FailMethod = opt
        if opt == "Default" then FTF_InstallHook() end
        FTF_SyncAntiFail()
    end
})
FTF_Tabs.Combat:AddSection({ Title = "protection" })
FTF_AddToggle(FTF_Tabs.Combat, {
    Title = "Fast Crawl",
    Description = "Move faster while knocked down and removes slow walking states.",
    Flag = "FTF_FastCrawl",
    Default = false,
    Callback = function(v)
        FTF_Options.FastCrawl = v
        if v then
            FTF_ApplyCrawlSpeed()
        elseif FTF_Crawling and FTF_Crawling.Value and FTF_Hum then
            FTF_Hum.WalkSpeed = 8
        end
    end
})
FTF_Tabs.Combat:AddSlider({
    Title = "Crawl Speed", Description = "WalkSpeed while crawling",
    Min = 10, Max = 60, Default = 26, Step = 1, Flag = "FTF_CrawlSpeed",
    Callback = function(v)
        FTF_Options.CrawlSpeed = v
        FTF_ApplyCrawlSpeed()
    end
})
FTF_AddToggle(FTF_Tabs.Combat, {
    Title = "Anti Knockdown / Anti-Rope",
    Description = "Prevents you from being knocked down and keeps you moving.",
    Flag = "FTF_AntiRope",
    Default = false,
    Callback = function(v)
        FTF_Options.AntiRagdoll = v
        if v then FTF_StartKnock(); FTF_RestoreMovement() else FTF_StopKnock() end
    end
})
FTF_Tabs.Combat:AddSection({ Title = "interaction" })
FTF_AddToggle(FTF_Tabs.Combat, {
    Title = "Auto Interact",
    Description = "Instantly interacts with anything.",
    Flag = "FTF_AutoInteract",
    Default = false,
    Callback = function(v)
        FTF_Options.AutoInteract = v
        if v then
            FTF_EnsureActionBox()
        else
            FTF_Unbind("actionbox")
            FTF_Unbind("actionevent")
        end
    end
})
FTF_Tabs.Combat:AddSection({ Title = "rescue" })
FTF_Tabs.Combat:AddButton({
    Title = "Save Random Captured Player",
    Description = "Teleports to a random frozen player and rescues them",
    ButtonText = "Rescue",
    Callback = function()
        task.spawn(function()
            if Rescue.busy then
                FTF_Notify("Rescue", "Already rescuing someone.", "Warning", 2)
                return
            end
            if FTF_IsBeast(FTF_LocalPlayer) then
                FTF_Notify("Rescue", "You are the beast.", "Warning", 3)
                return
            end
            local list = {}
            for _, p in ipairs(FTF_Players:GetPlayers()) do
                if p ~= FTF_LocalPlayer and not FTF_IsBeast(p) then
                    local cap = FTF_CapturedValue(p)
                    if cap and cap.Value then list[#list + 1] = p end
                end
            end
            if #list == 0 then
                FTF_Notify("Rescue", "No captured player found.", "Warning", 3)
                return
            end
            FTF_DoRescue(list[math.random(1, #list)])
        end)
    end
})
FTF_Tabs.Combat:AddSection({ Title = "beast" })
FTF_AddToggle(FTF_Tabs.Combat, {
    Title = "Hit Aura", Description = "Swings at standing survivors in range. Beast only.",
    Flag = "FTF_HitAura", Default = false,
    Callback = function(v)
        FTF_Options.HitAura = v
        if v then FTF_EnsureAuraLoop() end
    end
})
FTF_AddToggle(FTF_Tabs.Combat, {
    Title = "Tie Aura", Description = "Ties downed survivors in range. Beast only.",
    Flag = "FTF_TieAura", Default = false,
    Callback = function(v)
        FTF_Options.TieAura = v
        if v then FTF_EnsureAuraLoop() end
    end
})
FTF_AddToggle(FTF_Tabs.Combat, {
    Title = "Beast Camera", Description = "See what the beast sees. Updates when the beast changes.",
    Flag = "FTF_BeastCam", Default = false,
    Callback = function(v)
        FTF_Options.BeastCam = v
        FTF_UpdateCam()
    end
})

FTF_Tabs.Teleport:AddSection({ Title = "quick teleport" })
FTF_Tabs.Teleport:AddButton({
    Title = "Teleport to Available Computer",
    Description = "Teleports you to the nearest incomplete computer",
    ButtonText = "Teleport",
    Callback = function()
        task.spawn(function()
            local hrp = FTF_GetHRP()
            if not hrp then return end
            FTF_ScanMap(true)
            local total = FTF_CountPCs()
            if total == 0 then
                FTF_Notify("Teleport", "No computers found on this map.", "Warning", 3)
                return
            end
            local obj, screen = FTF_Nearest("Computer", hrp.Position, function(o)
                return FTF_ScreenOf(o) ~= nil and not FTF_IsComputerComplete(o)
            end)
            if not obj then
                FTF_Notify("Teleport", "All " .. total .. " computers are complete.", "Warning", 3)
                return
            end
            local now = os.clock()
            if now - TP.complete < 1.9 then
                FTF_Notify("Cooldown", string.format("Wait %.1fs after completing a PC.", 1.9 - (now - TP.complete)), "Warning", 2)
                return
            end
            if now - TP.last < 2.5 then
                FTF_Notify("Cooldown", string.format("Wait %.1fs before teleporting to another computer.", 2.5 - (now - TP.last)), "Warning", 2)
                return
            end
            task.wait(0.8)
            local cf = CFrame.new(screen.Position + Vector3.new(0, FTF_Metrics.rootHeight * 0.7, FTF_Metrics.radius * 2.5))
            FTF_Teleport(cf)
            task.wait(0.3)
            FTF_Teleport(cf)
            TP.last = os.clock()
            FTF_Notify("Teleport", "Teleported to computer.", "Success", 2)
        end)
    end
})
FTF_Tabs.Teleport:AddButton({
    Title = "Teleport to Hiding Spot",
    Description = "Teleports you inside the closest hiding spot",
    ButtonText = "Teleport",
    Callback = function()
        task.spawn(function()
            local hrp = FTF_GetHRP()
            if not hrp then return end
            FTF_ScanMap(true)
            local bestCF, bestDist
            for _, e in ipairs(FTF_ClosetList) do
                if e.tagged.Parent then
                    local cf = FTF_GetClosetCFrame(e)
                    if cf then
                        local d = (hrp.Position - cf.Position).Magnitude
                        if not bestDist or d < bestDist then bestCF, bestDist = cf, d end
                    end
                end
            end
            if not bestCF then
                FTF_Notify("Teleport", "No hiding spot found!", "Warning", 2)
                return
            end
            FTF_Teleport(bestCF)
            task.wait(0.15)
            FTF_Teleport(bestCF)
            task.wait(0.1)
            FTF_Teleport(bestCF)
            FTF_Notify("Teleport", "Teleported inside the hiding spot.", "Success", 2)
        end)
    end
})
FTF_Tabs.Teleport:AddButton({
    Title = "Teleport to Exit",
    Description = "Teleports you to the closest exit door",
    ButtonText = "Teleport",
    Callback = function()
        task.spawn(function()
            local hrp = FTF_GetHRP()
            if not hrp then return end
            FTF_ScanMap(true)
            local _, root = FTF_Nearest("ExitDoor", hrp.Position)
            if not root then
                FTF_Notify("Warning", "No exit door found!", "Warning", 2)
                return
            end
            local cf = CFrame.new(root.Position + Vector3.new(0, FTF_Metrics.rootHeight, 0))
            FTF_Teleport(cf)
            task.wait(0.15)
            FTF_Teleport(cf)
            FTF_Notify("Teleport", "Teleported to exit.", "Success", 2)
        end)
    end
})
FTF_Tabs.Teleport:AddButton({
    Title = "Teleport to Freeze Pod",
    Description = "Teleports you to the closest freezer",
    ButtonText = "Teleport",
    Callback = function()
        task.spawn(function()
            local hrp = FTF_GetHRP()
            if not hrp then return end
            FTF_ScanMap(true)
            local _, root = FTF_Nearest("FreezePod", hrp.Position)
            if not root then
                FTF_Notify("Warning", "No freeze pod found!", "Warning", 2)
                return
            end
            local cf = CFrame.new(root.Position + Vector3.new(0, FTF_Metrics.rootHeight, 0))
            FTF_Teleport(cf)
            task.wait(0.15)
            FTF_Teleport(cf)
            FTF_Notify("Teleport", "Teleported to freeze pod.", "Success", 2)
        end)
    end
})
FTF_Tabs.Teleport:AddButton({
    Title = "Teleport to Beast",
    Description = "Teleports you to the current beast",
    ButtonText = "Teleport",
    Callback = function()
        task.spawn(function()
            local hrp = FTF_GetHRP()
            if not hrp then return end
            local beast = FTF_CurrentBeast()
            local bhrp = beast and beast.Character and beast.Character:FindFirstChild("HumanoidRootPart")
            if not bhrp then
                FTF_Notify("Warning", "No beast found!", "Warning", 2)
                return
            end
            local look = hrp.Position - bhrp.Position
            look = Vector3.new(look.X, 0, look.Z)
            look = look.Magnitude > 0.1 and look.Unit or Vector3.new(0, 0, 1)
            local up = Vector3.new(0, FTF_Metrics.rootHeight * 0.7, 0)
            local cf = CFrame.lookAt(bhrp.Position + look * (FTF_Metrics.radius * 5) + up, bhrp.Position + up)
            FTF_Teleport(cf)
            task.wait(0.12)
            FTF_Teleport(cf)
            FTF_Notify("Teleport", "Teleported to " .. beast.Name .. ".", "Success", 2)
        end)
    end
})

FTF_Tabs.Player:AddSection({ Title = "utility" })
FTF_AddToggle(FTF_Tabs.Player, {
    Title = "Anti-AFK", Description = "Prevents you from being kicked for being AFK",
    Flag = "FTF_AntiAFK", Default = true,
    Callback = function(v) FTF_Options.AntiAFK = v end
})
FTF_AddToggle(FTF_Tabs.Player, {
    Title = "Force Third Person",
    Description = "Allows third person as the beast. Turn off to go back to first person.",
    Flag = "FTF_ThirdPerson", Default = false,
    Callback = function(v)
        FTF_Options.ThirdPerson = v
        if v then FTF_ApplyThirdPerson() else FTF_RestoreThirdPerson() end
    end
})
FTF_Tabs.Player:AddButton({
    Title = "Force Respawn",
    Description = "Can free you from a freezer. If everyone is frozen you lose the round.",
    ButtonText = "Respawn",
    Callback = function()
        pcall(function()
            if FTF_Hum then FTF_Hum.Health = 0 end
            FTF_LocalPlayer:LoadCharacter()
        end)
    end
})
FTF_Tabs.Player:AddSection({ Title = "server" })
FTF_Tabs.Player:AddButton({
    Title = "Rejoin Server", Description = "Rejoins the same server you are in", ButtonText = "Rejoin",
    Callback = function()
        FTF_Notify("System", "Reconnecting to the same server...", "Info", 2)
        task.spawn(function()
            task.wait(0.5)
            pcall(function() FTF_TpSvc:TeleportToPlaceInstance(game.PlaceId, game.JobId, FTF_LocalPlayer) end)
        end)
    end
})
FTF_Tabs.Player:AddButton({
    Title = "Join Another Server", Description = "Joins a different public server", ButtonText = "Join",
    Callback = function()
        pcall(function() FTF_TpSvc:Teleport(game.PlaceId, FTF_LocalPlayer) end)
    end
})

FTF_Tabs.Credits:AddSection({ Title = "credits" })
FTF_Tabs.Credits:AddParagraph({
    Title = "Development",
    Content = "Developers: AkiraDev + Modded\nGitHub: github.com/akiradv\nDiscord: discord.gg/9VE4PXFDSg\n\nUI Library: Eazy UI " .. FTF_UIVersion .. " by AkiraDev"
})

FTF_Window:BuildConfigSection(FTF_Tabs.Settings)

local acc = { info = 0, pc = 0, esp = 0, pulse = 0 }
FTF_Hold(FTF_Runs.Heartbeat:Connect(function(dt)
    acc.info += dt
    acc.pc += dt
    acc.esp += dt
    acc.pulse += dt

    if acc.pulse >= 0.4 then
        acc.pulse = 0
        if FTF_Options.AntiFail and FTF_EffectiveMethod() == "Pulse"
            and FTF_CurrentAnim and FTF_CurrentAnim.Value == "Typing"
            and not FTF_IsBeast(FTF_LocalPlayer) then
            FTF_Fire("SetPlayerMinigameResult", true)
        end
    end

    if acc.pc >= 1 then
        acc.pc = 0
        if FTF_Options.ESP.Computer then
            for _, obj in ipairs(FTF_Reg.Computer) do
                if obj.Parent then
                    FTF_BindComputerColor(obj)
                    local hl = obj:FindFirstChild("FTF_Computer_HL")
                    if hl then hl.FillColor = FTF_GetComputerColor(obj) end
                end
            end
        end
    end

    if acc.esp >= 1 then
        acc.esp = 0
        if FTF_Options.PlayerESP then
            for _, p in ipairs(FTF_Players:GetPlayers()) do
                if p ~= FTF_LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
                    local rec = FTF_Records[p]
                    if not rec or not rec.hl or not rec.hl.Parent or rec.char ~= p.Character then
                        FTF_ApplyPlayerHighlight(p)
                    end
                end
            end
        end
    end

    if acc.info >= 0.5 then
        acc.info = 0
        if FTF_InfoParagraph then
            local ping = 0
            if FTF_PingItem then pcall(function() ping = FTF_PingItem:GetValue() end) end
            local beast = FTF_CurrentBeast()
            local eff = FTF_EffectiveMethod()
            local map = FTF_ActiveMapCached()
            local total, done = FTF_CountPCs()
            FTF_InfoParagraph:Set(string.format(
                "Ping: %d ms | Players: %d/%d\nMap: %s\nBeast: %s | Power: %s\nAnti-Fail: %s (%s)\nPCs: %d/%d complete",
                math.floor(ping or 0), #FTF_Players:GetPlayers(), FTF_Players.MaxPlayers,
                map and map.Name or "?", beast and beast.Name or "none",
                FTF_CurrentPower and tostring(FTF_CurrentPower.Value) or "?",
                FTF_Options.AntiFail and "on" or "off",
                eff == "Pulse" and "Pulse (no hook)" or eff,
                done, total
            ))
        end
    end
end))

local function FTF_Unload()
    FTF_Options.AntiRagdoll = false
    FTF_Options.HitAura = false
    FTF_Options.TieAura = false
    FTF_Options.BeastCam = false
    FTF_Options.NoFog = false
    FTF_Options.ThirdPerson = false
    FTF_Options.PlayerESP = false
    FTF_Options.AntiFail = false
    FTF_Options.AutoInteract = false
    FTF_Options.FastCrawl = false
    Rescue.busy = false
    for _, cat in ipairs(FTF_Categories) do FTF_Options.ESP[cat] = false end
    FTF_Shared.AntiFail = false
    for _, t in ipairs(FTF_Toggles) do pcall(function() t:Set(false, true) end) end
    FTF_StopKnock()
    for scope in pairs(FTF_Scopes) do FTF_Unbind(scope) end
    for _, c in ipairs(FTF_Lifespan) do c:Disconnect() end
    FTF_Lifespan = {}
    for _, cat in ipairs(FTF_Categories) do FTF_ClearHighlights(cat) end
    FTF_ClearPlayerESP()
    FTF_SweepHighlights("FTF_")
    FTF_RestoreFog()
    FTF_RestoreThirdPerson()
    if FTF_Hum then
        FTF_Hum.WalkSpeed = 16
        FTF_Hum.HipHeight = 0
    end
    if FTF_CrawlTrack then pcall(function() FTF_CrawlTrack:Stop() end) end
    local cam = FTF_Workspace.CurrentCamera
    if cam and FTF_Hum then
        cam.CameraSubject = FTF_Hum
        cam.CameraType = Enum.CameraType.Custom
    end
    genv.FTF_UNLOAD = nil
    pcall(function()
        if FTF_Window.Destroy then FTF_Window:Destroy()
        elseif FTF_Eazy.Destroy then FTF_Eazy:Destroy() end
    end)
end
genv.FTF_UNLOAD = FTF_Unload

FTF_Notify("FTF Hub", "v" .. FTF_Version .. " loaded successfully", "Success", 3)