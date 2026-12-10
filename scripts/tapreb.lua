local genv = (getgenv and getgenv()) or _G
if genv.TAP_UNLOAD then pcall(genv.TAP_UNLOAD) end

local Tap_EZ = loadstring(game:HttpGet("https://raw.githubusercontent.com/akiradv/eazyuilib/main/eazyui.lua"))()
local Tap_Version = "1.2.0"

local Tap_Players = game:GetService("Players")
local Tap_Runs = game:GetService("RunService")
local Tap_Input = game:GetService("UserInputService")
local Tap_VUser = game:GetService("VirtualUser")
local Tap_Reps = game:GetService("ReplicatedStorage")
local Tap_Workspace = game:GetService("Workspace")
local Tap_TpSvc = game:GetService("TeleportService")
local Tap_Http = game:GetService("HttpService")
local Tap_LocalPlayer = Tap_Players.LocalPlayer

local Tap_Options = {
    AutoTap = false, AutoHatch = false, AutoRebirth = false, AutoEquip = false,
    AntiAFK = true, WalkSpeed = 16, JumpPower = 50,
    InfJump = false, Noclip = false, Fly = false, FlySpeed = 50,
    TapDelay = 0.11, SelectedEgg = "Basic", HatchMode = "Best egg I can afford",
    HatchTeleport = true, DeleteAbove = 0,
    GoldenAuto = false, GoldenMinChance = 70, GoldenTeleport = true,
    WebhookEnabled = false,
    WebhookURL = type(genv.TAP_WEBHOOK_URL) == "string" and genv.TAP_WEBHOOK_URL or "",
    WebhookInterval = 60, WebhookLabel = "", SecretAnnounce = true,
    DeleteRarity = { Common = true },
    TrashKeepSpecial = true, TrashAuto = false, TrashThreshold = 140,
}

local function Tap_RarityList()
    local node = Tap_Reps:FindFirstChild("Shared")
    node = node and node:FindFirstChild("Pets")
    node = node and node:FindFirstChild("HatchRulesConfig")
    local okRules, rules = pcall(function() return node and require(node) end)
    local ranks = okRules and type(rules) == "table" and type(rules.RarityRank) == "table" and rules.RarityRank
    local out = {}
    if ranks then
        for name, rank in pairs(ranks) do
            if type(name) == "string" and type(rank) == "number" and not name:find("Secret", 1, true) then
                out[#out + 1] = name
            end
        end
        table.sort(out, function(a, b) return ranks[a] < ranks[b] end)
    end
    if #out == 0 then out = { "Common", "Rare", "Epic", "Legendary", "Mythical", "Godly" } end
    return out
end

local Tap_Tune = {
    RebirthGap = 1.5, EquipGap = 3, IdleGap = 0.2,
    HatchTimeout = 12, StandRange = 9, StreamWait = 8, InvokeTimeout = 8,
    StreamRequest = 10, StreamCap = 4, DeleteGap = 1.05, AFKInterval = 20,
    WebhookMinInterval = 30, WebhookMaxInterval = 600, WebhookFirstDelay = 5,
    WebhookJitter = 6, WebhookRetryFloor = 2, WebhookPostGap = 1.1,
    EmbedColor = 5763719, SecretColor = 10181046,
    StoreDir = "TapSimHub", SpotFile = "TapSimHub/egg-spots.json",
}

local Tap_Mods = {}
local Tap_RemoteCache = {}
local Tap_Remotes = {}
local Tap_Api = nil
local Tap_DataCtl = nil
local Tap_Eggs = {}
local Tap_Spots = {}
local Tap_Lifespan = {}
local Tap_Running = true
local Tap_NoclipParts = {}
local Tap_Fly = { bv = nil, bg = nil, hrp = nil }
local Tap_Stats = { hatches = 0, pets = 0, started = os.clock(), recentHatch = {}, recentPets = {} }
local Tap_Hook = { hooked = false, nextSend = 0, busy = false, retryUntil = 0, gapUntil = 0 }
local Tap_Hatch = { seq = 7000000, waiting = nil, current = nil, refused = {}, tooFar = 0, failCount = 0, active = false, busy = false, note = "Auto hatch is off.", noOctoUntil = 0 }
local Tap_Secrets = { known = {}, queue = {} }
local Tap_Rebirth = { last = 0 }
local Tap_Golden = { busy = false, waiting = nil, seq = 0, failUntil = 0, hooked = false, force = false, warn = nil, want = false, machine = nil, pos = nil, note = "Auto Golden Machine is off." }
local Tap_TapSeq = tonumber(genv.TAP_TAP_SEQUENCE) or 0
local Tap_MinTapGap = 0.1
local Tap_Del = {}
local Tap_TrashConfirm = 0

local function Tap_Hold(c) Tap_Lifespan[#Tap_Lifespan + 1] = c; return c end

local function Tap_GetHRP()
    local c = Tap_LocalPlayer.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function Tap_GetHum()
    local c = Tap_LocalPlayer.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end

local function Tap_Mod(path)
    local cached = Tap_Mods[path]
    if cached ~= nil then return cached or nil end
    local node = Tap_Reps
    for name in string.gmatch(path, "[^%.]+") do
        node = node:FindFirstChild(name)
        if not node then Tap_Mods[path] = false; return nil end
    end
    local ok, module = pcall(require, node)
    Tap_Mods[path] = (ok and type(module) == "table") and module or false
    return Tap_Mods[path] or nil
end

local function Tap_Data()
    if Tap_DataCtl == nil then
        Tap_DataCtl = Tap_Mod("Controllers.Core.DataController") or false
    end
    if not Tap_DataCtl then return nil end
    local ok, replica = pcall(function(): any
        if Tap_DataCtl.GetReplica then return Tap_DataCtl:GetReplica() end
        if Tap_DataCtl.Get then return Tap_DataCtl:Get() end
        return nil
    end)
    if ok and type(replica) == "table" then return replica.Data end
    return nil
end

local function Tap_WorldKey(data)
    local cfg = Tap_Mod("Shared.Progression.WorldConfig")
    if cfg and data and type(cfg.Get) == "function" then
        local ok, world = pcall(cfg.Get, data)
        if ok and type(world) == "table" and type(world.Key) == "string" then return world.Key end
    end
    local prog = data and data.Progression
    return (type(prog) == "table" and type(prog.World) == "string" and prog.World) or "Main"
end

local function Tap_EggWorld(egg)
    local info = Tap_Eggs[egg]
    local cfg = Tap_Mod("Shared.Progression.WorldConfig")
    local launch = Tap_Mod("Shared.Pets.LaunchEggConfig")
    local def = launch and launch[egg]
    if cfg and def and type(cfg.ForEgg) == "function" then
        local ok, world = pcall(cfg.ForEgg, def)
        if ok and type(world) == "table" and type(world.Key) == "string" then return world.Key end
    end
    return info and info.world or "Main"
end

local function Tap_WorldUnlocked(data, world)
    if world == nil or world == "Main" then return true end
    local prog = data and data.Progression
    local worlds = type(prog) == "table" and prog.UnlockedWorlds
    return type(worlds) == "table" and worlds[world] == true
end

local function Tap_IslandUnlocked(data, island)
    if island == nil or island == "" then return true end
    local cfg = Tap_Mod("Shared.Progression.IslandConfig")
    local islands = cfg and type(cfg.Islands) == "table" and cfg.Islands
    if islands and islands[island] == nil then return true end
    local prog = data and data.Progression
    local unlocked = type(prog) == "table" and prog.UnlockedIslands
    return type(unlocked) == "table" and unlocked[island] == true
end

local function Tap_Coins(data, world)
    local cfg = Tap_Mod("Shared.Progression.WorldConfig")
    if cfg and data and type(cfg.GetCoins) == "function" then
        local okWorld, worldObj = pcall(cfg.GetByKey, world or Tap_WorldKey(data))
        if okWorld and type(worldObj) == "table" then
            local ok, coins = pcall(cfg.GetCoins, data, worldObj)
            if ok and type(coins) == "number" then return coins end
        end
    end
    local cur = data and data.Currencies
    if type(cur) ~= "table" then return 0 end
    world = world or Tap_WorldKey(data)
    return tonumber(cur[world == "TimeRift" and "RiftCoins" or "Coins"]) or 0
end

local function Tap_CoinName(world)
    local cfg = Tap_Mod("Shared.Progression.WorldConfig")
    if cfg and type(cfg.GetByKey) == "function" then
        local ok, worldObj = pcall(cfg.GetByKey, world or "Main")
        if ok and type(worldObj) == "table" and type(worldObj.CoinName) == "string" then
            return worldObj.CoinName
        end
    end
    return world == "TimeRift" and "Rift Coins" or "Coins"
end

local function Tap_Remote(service, name)
    local key = service .. "/" .. name
    local cached = Tap_RemoteCache[key]
    if cached and cached.Parent then return cached end
    local services = Tap_Reps:FindFirstChild("RemoteServices")
    local svc = services and services:FindFirstChild(service)
    if not svc then return nil end
    local re, rf = svc:FindFirstChild("RE"), svc:FindFirstChild("RF")
    local node = (re and re:FindFirstChild(name)) or (rf and rf:FindFirstChild(name))
    Tap_RemoteCache[key] = node
    return node
end

local function Tap_Fire(service, name, payload)
    local remote = Tap_Remote(service, name)
    if not remote then return false end
    return pcall(function() remote:FireServer(payload) end)
end

local function Tap_Invoke(service, name, payload)
    local remote = Tap_Remote(service, name)
    if not remote then return false, "no remote" end
    local done, result = false, nil
    task.spawn(function()
        local ok, value = pcall(function() return remote:InvokeServer(payload) end)
        result = ok and value or nil
        done = true
    end)
    local deadline = os.clock() + Tap_Tune.InvokeTimeout
    while not done and os.clock() < deadline do task.wait(0.03) end
    if not done then return false, "timeout" end
    return true, result
end

local function Tap_EnsureWorld(world)
    local data = Tap_Data()
    if Tap_WorldKey(data) == world then return true end
    if not Tap_WorldUnlocked(data, world) then return false end
    local service = world == "TimeRift" and "TimeRiftIslandService" or "IslandService"
    local ok, result = Tap_Invoke(service, "Travel", { Source = "Menu", Island = "Spawn" })
    local success = ok and type(result) == "table" and result.Success == true
    if success then
        local deadline = os.clock() + 3
        while Tap_WorldKey(Tap_Data()) ~= world and os.clock() < deadline do
            task.wait(0.05)
        end
    end
    return success
end

local function Tap_StreamAround(position, seconds)
    if not Tap_Workspace.StreamingEnabled then return end
    local done = false
    task.spawn(function()
        pcall(function()
            Tap_LocalPlayer:RequestStreamAroundAsync(position, seconds or 5)
        end)
        done = true
    end)
    local deadline = os.clock() + math.min(seconds or 5, Tap_Tune.StreamCap)
    while not done and os.clock() < deadline do task.wait(0.05) end
end

local function Tap_ResolveApi()
    if Tap_Api then return true end
    local mod = Tap_Mod("Controllers.Game.TapController")
    if type(mod) == "table" and type(mod.Tap) == "function" then Tap_Api = mod; return true end
    return false
end

local function Tap_FindRemotes()
    Tap_Remotes.Hatch = Tap_Remote("EggService", "EggHatchRequested")
    Tap_Remotes.HatchResult = Tap_Remote("EggService", "EggHatchResult")
    Tap_Remotes.Rebirth = Tap_Remote("RebirthService", "RebirthRequested")
    Tap_Remotes.Equip = Tap_Remote("PetService", "PetActionRequested")
    Tap_Remotes.Tap = Tap_Remote("TapService", "TapRequested")
    Tap_Remotes.Golden = Tap_Remote("MachineService", "MachineCraftRequested")
    Tap_Remotes.GoldenResult = Tap_Remote("MachineService", "MachineCraftResult")
    return Tap_Remotes.Hatch ~= nil
end

local function Tap_LoadTune()
    local cfg = Tap_Mod("Shared.Core.GameConfig")
    local interval = cfg and tonumber(cfg.ManualTapInterval)
    if interval and interval > 0 then Tap_MinTapGap = interval end
end

local function Tap_MakeFolder(path)
    if type(makefolder) ~= "function" or type(isfolder) ~= "function" then return false end
    local built = ""
    for part in string.gmatch(path, "[^/]+") do
        built = built == "" and part or (built .. "/" .. part)
        if not isfolder(built) then pcall(makefolder, built) end
    end
    return true
end

local function Tap_ReadJson(path)
    if type(isfile) ~= "function" or type(readfile) ~= "function" then return nil end
    local ok, data = pcall(function()
        if not isfile(path) then return nil end
        return Tap_Http:JSONDecode(readfile(path))
    end)
    if ok and type(data) == "table" then return data end
    return nil
end

local function Tap_WriteJson(path, data)
    if type(writefile) ~= "function" then return false end
    Tap_MakeFolder(Tap_Tune.StoreDir)
    return pcall(function() writefile(path, Tap_Http:JSONEncode(data)) end)
end

local function Tap_LoadEggs()
    local cfg = Tap_Mod("Shared.Pets.LaunchEggConfig")
    if type(cfg) ~= "table" then return false end
    Tap_Eggs = {}
    for name, def in pairs(cfg) do
        local usable = type(name) == "string"
            and type(def) == "table"
            and def.Retired ~= true
            and type(def.Price) == "number"
            and def.Price > 0
        if usable then
            Tap_Eggs[name] = {
                price = def.Price,
                zone = type(def.Zone) == "string" and def.Zone or nil,
                island = type(def.Island) == "string" and def.Island or nil,
                world = type(def.World) == "string" and def.World or "Main",
                limited = def.Limited == true,
                isolated = def.Isolated == true,
                showcaseOnly = def.ShowcaseOnly == true,
                godlyDisabled = def.GodlyDisabled == true,
                endsAt = tonumber(def.EndsAt),
                pets = type(def.Pets) == "table" and def.Pets or {},
                secrets = type(def.Secrets) == "table" and def.Secrets or {},
            }
        end
    end
    return next(Tap_Eggs) ~= nil
end

local Tap_KnownSpots = {
    Basic = Vector3.new(-0.2, -509.2, -1841.3),
    Spotted = Vector3.new(-13.7, -509.2, -1828.7),
    Spiked = Vector3.new(-22.9, -511.4, -1725.3),
    Sky = Vector3.new(-88.3, -47.5, -1904.1),
    Nimbus = Vector3.new(-96.6, -47.8, -1891.4),
    Pumpkin = Vector3.new(-134.9, 884.7, -1725.6),
    Forest = Vector3.new(-297, 1228, 267),
    Mushroom = Vector3.new(-5.9, 2031.9, -1924.8),
    Mycelium = Vector3.new(-21.2, 2031.8, -1932.0),
    Snowman = Vector3.new(-258, 2547, 345),
    Cactus = Vector3.new(-202.5, 3631.9, -1862.8),
    Crystal = Vector3.new(-52.9, 5438.2, -1991.6),
    Geode = Vector3.new(-67.7, 5438.2, -1986.9),
    Void = Vector3.new(-203.6, 7675.9, -1885.1),
    Heaven = Vector3.new(-8.4, 15351.9, -2108.0),
    Volcanic = Vector3.new(-2.4, 11072.6, -1913.2),
    Draconic = Vector3.new(8.9, 11072.5, -1905.3),
    Grove = Vector3.new(194.9, 507.0, 6987.0),
    Rift = Vector3.new(218.2, 507.1, 6987.0),
    Jurassic = Vector3.new(926.0, 900.2, 6986.0),
    Glacier = Vector3.new(1609.7, 1371.6, 6772.1),
    Permafrost = Vector3.new(1628.6, 1371.5, 6775.5),
    Medieval = Vector3.new(2515.5, 1950.1, 6854.7),
    Royal = Vector3.new(2503.8, 1950.1, 6852.9),
    ["Glitched Egg"] = Vector3.new(2480.7, 1938.3, 7278.9),
}

local function Tap_LoadSpots()
    Tap_Spots = {}
    for name, spot in pairs(Tap_KnownSpots) do Tap_Spots[name] = spot end
    local saved = Tap_ReadJson(Tap_Tune.SpotFile)
    for name, raw in pairs(saved or {}) do
        if type(name) == "string" and type(raw) == "table" then
            local x, y, z = tonumber(raw[1]), tonumber(raw[2]), tonumber(raw[3])
            if x and y and z then Tap_Spots[name] = Vector3.new(x, y, z) end
        end
    end
end

local function Tap_SaveSpots()
    local out = {}
    for name, spot in pairs(Tap_Spots) do
        out[name] = { math.floor(spot.X * 10) / 10, math.floor(spot.Y * 10) / 10, math.floor(spot.Z * 10) / 10 }
    end
    Tap_WriteJson(Tap_Tune.SpotFile, out)
end

local function Tap_EggModel(egg)
    local folder = Tap_Workspace:FindFirstChild("Eggs")
    return folder and folder:FindFirstChild(egg)
end

local function Tap_EggCenter(model)
    local part = model and model:FindFirstChild("Egg")
    if part and part:IsA("BasePart") then return part.Position end
    if model then
        local ok, pivot = pcall(model.GetPivot, model)
        if ok then return pivot.Position end
    end
    return nil
end

local function Tap_EggPosition(egg)
    local model = Tap_EggModel(egg)
    if model then
        local ok, pivot = pcall(model.GetPivot, model)
        if ok then
            local position = pivot.Position
            local known = Tap_Spots[egg]
            if not known or (known - position).Magnitude > 5 then
                Tap_Spots[egg] = position
                Tap_SaveSpots()
            end
            return position
        end
    end
    return Tap_Spots[egg]
end

local function Tap_UnitPrice(data, egg)
    local info = Tap_Eggs[egg]
    if not info then return math.huge end
    local pricing = Tap_Mod("Shared.Pets.EggPricing")
    if pricing and type(pricing.GetUnitPrice) == "function" then
        local ok, value = pcall(pricing.GetUnitPrice, data, egg, info.price)
        if ok and type(value) == "number" then return value end
    end
    return info.price
end

local function Tap_TotalPrice(data, egg, count)
    local info = Tap_Eggs[egg]
    if not info then return math.huge end
    local pricing = Tap_Mod("Shared.Pets.EggPricing")
    if pricing and type(pricing.GetTotal) == "function" then
        local ok, value = pcall(pricing.GetTotal, data, egg, info.price, count)
        if ok and type(value) == "number" then return value end
    end
    return info.price * count
end

local function Tap_CanOcto(data)
    local perks = Tap_Mod("Shared.Monetization.GamepassPerks")
    if perks and type(perks.Has) == "function" then
        local ok, has = pcall(perks.Has, data, "x8Egg")
        if ok and has == true then return true end
    end
    local boosts = Tap_Mod("Shared.Items.BoostFormula")
    if boosts and type(boosts.HasType) == "function" then
        local ok, has = pcall(boosts.HasType, data, "OctoHatch")
        if ok and has == true then return true end
    end
    return false
end

local function Tap_HatchCount(data, egg)
    local info = Tap_Eggs[egg]
    if not info then return nil end
    local world = Tap_EggWorld(egg)
    local coins = Tap_Coins(data, world)
    if Tap_CanOcto(data) and os.clock() >= Tap_Hatch.noOctoUntil and Tap_TotalPrice(data, egg, 8) <= coins then return 8 end
    if Tap_TotalPrice(data, egg, 3) <= coins then return 3 end
    if Tap_UnitPrice(data, egg) <= coins then return 1 end
    return nil
end

local function Tap_Hatchable(data, egg)
    local info = Tap_Eggs[egg]
    if not info or not data then return false end
    if info.showcaseOnly then return false end
    if info.endsAt and info.endsAt > 0 and info.endsAt <= Tap_Workspace:GetServerTimeNow() then return false end
    if not Tap_WorldUnlocked(data, Tap_EggWorld(egg)) then return false end
    if not Tap_IslandUnlocked(data, info.island) then return false end
    if not Tap_EggPosition(egg) then return false end
    local eggs = type(data.Eggs) == "table" and data.Eggs.Unlocked
    return type(eggs) == "table" and eggs[egg] == true
end

local function Tap_EggChoices()
    local data = Tap_Data()
    local names = {}
    for egg in pairs(Tap_Eggs) do
        if not data or Tap_Hatchable(data, egg) then names[#names + 1] = egg end
    end
    table.sort(names, function(a, b)
        local wa, wb = Tap_EggWorld(a) == "TimeRift", Tap_EggWorld(b) == "TimeRift"
        if wa ~= wb then return wa end
        return Tap_Eggs[a].price > Tap_Eggs[b].price
    end)
    return names
end

local function Tap_EggsByPrice(data, world)
    local list = {}
    for egg in pairs(Tap_Eggs) do
        if Tap_Hatchable(data, egg)
            and Tap_EggWorld(egg) == world
            and os.clock() >= (Tap_Hatch.refused[egg] or 0) then
            list[#list + 1] = egg
        end
    end
    table.sort(list, function(a, b) return Tap_Eggs[a].price > Tap_Eggs[b].price end)
    return list
end

local function Tap_ChooseEgg(data)
    if Tap_Options.HatchMode == "Chosen egg" then
        local egg = Tap_Options.SelectedEgg
        if egg and Tap_Eggs[egg] and Tap_Hatchable(data, egg) then return egg end
        return nil
    end
    local world = Tap_WorldKey(data)
    local coins = Tap_Coins(data, world)
    local current = Tap_Hatch.current
    local stay = current and Tap_Eggs[current]
        and Tap_EggWorld(current) == world
        and Tap_Hatchable(data, current) and Tap_HatchCount(data, current) ~= nil
        and os.clock() >= (Tap_Hatch.refused[current] or 0)
    for _, egg in ipairs(Tap_EggsByPrice(data, world)) do
        if stay and egg == current then return current end
        local count = Tap_HatchCount(data, egg)
        if count then
            local better = stay and Tap_Eggs[egg].price > Tap_Eggs[current].price
            if not better or coins >= Tap_TotalPrice(data, egg, count) * 5 then
                return egg
            end
        end
    end
    return stay and current or nil
end

local function Tap_StandRadius(model)
    local center = Tap_EggCenter(model)
    if not center then return 0 end
    local radius = 0
    for _, child in ipairs(model:GetChildren()) do
        if child:IsA("BasePart") then
            local cf, size = child.CFrame, child.Size
            local half = size * 0.5
            local dx = math.abs(cf.XVector.X) * half.X + math.abs(cf.YVector.X) * half.Y + math.abs(cf.ZVector.X) * half.Z
            local dz = math.abs(cf.XVector.Z) * half.X + math.abs(cf.YVector.Z) * half.Y + math.abs(cf.ZVector.Z) * half.Z
            local off = cf.Position - center
            radius = math.max(radius, math.abs(off.X) + dx, math.abs(off.Z) + dz)
        end
    end
    return radius
end

local function Tap_NearEgg(egg)
    local model, hrp = Tap_EggModel(egg), Tap_GetHRP()
    local center = model and Tap_EggCenter(model)
    if not (hrp and center) then return false end
    local dist = (hrp.Position - center).Magnitude
    if dist > 12 then return false end
    return dist <= Tap_StandRadius(model) + 5
end

local function Tap_StandSpot(model, center)
    local radius = Tap_StandRadius(model)
    local ignore = { model }
    for _, player in ipairs(Tap_Players:GetPlayers()) do
        if player.Character then ignore[#ignore + 1] = player.Character end
    end
    for _, name in ipairs({ "GoldPets", "RainbowPets", "Pets", "PlayerPets" }) do
        local folder = Tap_Workspace:FindFirstChild(name)
        if folder then ignore[#ignore + 1] = folder end
    end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = ignore
    local ring = radius + 2
    for step = 0, 7 do
        local angle = step * math.pi / 4
        local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * ring
        local hit = Tap_Workspace:Raycast(center + offset + Vector3.new(0, 6, 0), Vector3.new(0, -30, 0), params)
        if hit and hit.Instance.CanCollide and hit.Normal.Y > 0.6 then
            local spot = hit.Position + Vector3.new(0, 3, 0)
            if (spot - center).Magnitude <= radius + 5 then
                return CFrame.lookAt(spot, Vector3.new(center.X, spot.Y, center.Z))
            end
        end
    end
    return CFrame.new(center + Vector3.new(0, 4, ring))
end

local function Tap_GoToEgg(egg)
    local target, hrp = Tap_EggPosition(egg), Tap_GetHRP()
    if not target or not hrp then return false, "no position" end
    local world = Tap_EggWorld(egg)
    local arrived = false
    local ok = pcall(function()
        if Tap_WorldKey(Tap_Data()) ~= world then
            Tap_EnsureWorld(world)
            task.wait(0.25)
        end
        Tap_StreamAround(target, Tap_Tune.StreamRequest)
        hrp = Tap_GetHRP()
        if not hrp then return end
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.CFrame = CFrame.new(target + Vector3.new(0, 6, 0))
        local model
        local deadline = os.clock() + Tap_Tune.StreamWait
        while Tap_Running and os.clock() < deadline do
            model = Tap_EggModel(egg)
            if model and model:FindFirstChild("Egg") then break end
            task.wait(0.2)
        end
        local center = model and Tap_EggCenter(model)
        hrp = Tap_GetHRP()
        if center and hrp then
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.CFrame = Tap_StandSpot(model, center)
            task.wait(0.3)
            arrived = true
        end
    end)
    if not ok then return false, "move failed" end
    if not arrived then return false, "egg did not load" end
    return true
end

local function Tap_SecretPets(data)
    local out = {}
    local pets = data and type(data.Pets) == "table" and data.Pets.Owned
    for id, pet in pairs(type(pets) == "table" and pets or {}) do
        if type(pet) == "table" and type(pet.Rarity) == "string"
            and string.find(string.lower(pet.Rarity), "secret", 1, true) then
            out[tostring(id)] = pet
        end
    end
    return out
end

local function Tap_PetLabel(pet)
    local parts = {}
    if type(pet.Tier) == "string" and pet.Tier ~= "" and pet.Tier ~= "Normal" then parts[#parts + 1] = pet.Tier end
    parts[#parts + 1] = tostring(pet.Name or "a pet")
    return table.concat(parts, " ")
end

local function Tap_NoteSecrets()
    task.wait(0.5)
    local data = Tap_Data()
    if not data then return end
    local current = Tap_SecretPets(data)
    for id, pet in pairs(current) do
        if not Tap_Secrets.known[id] then
            Tap_Secrets.queue[#Tap_Secrets.queue + 1] = pet
        end
    end
    Tap_Secrets.known = current
end

local function Tap_CountHatch(payload)
    local got = tonumber(payload.Rolls)
    if not got then
        got = type(payload.Pets) == "table" and #payload.Pets or 1
    end
    if got < 1 then got = 1 end
    local now = os.clock()
    Tap_Stats.hatches += 1
    Tap_Stats.recentHatch[#Tap_Stats.recentHatch + 1] = now
    Tap_Stats.pets += got
    for _ = 1, got do
        Tap_Stats.recentPets[#Tap_Stats.recentPets + 1] = now
    end
    return got
end

local function Tap_HookHatchEvents()
    if Tap_Hook.hooked then return end
    local remote = Tap_Remotes.HatchResult
    if not remote then return end
    local ok, connection = pcall(function()
        return remote.OnClientEvent:Connect(function(payload)
            if type(payload) ~= "table" then return end
            local waiting = Tap_Hatch.waiting
            if waiting and (payload.Seq == waiting.seq or (payload.Seq == nil and payload.Egg == waiting.egg)) then
                waiting.result = payload
            end
            if payload.Success then
                local got = Tap_CountHatch(payload)
                Tap_Hatch.note = string.format("Hatched %s x%d.", tostring(payload.Egg or Tap_Hatch.current or "egg"), got)
                task.spawn(Tap_NoteSecrets)
            end
        end)
    end)
    if ok and connection then
        Tap_Hold(connection)
        Tap_Hook.hooked = true
    end
end

local function Tap_DoHatch(egg, count)
    Tap_Hatch.seq += 1
    local slot = { seq = Tap_Hatch.seq, egg = egg, result = nil :: any }
    Tap_Hatch.waiting = slot
    Tap_Fire("EggService", "EggHatchRequested", { Egg = egg, Count = count, Auto = true, Seq = slot.seq })
    local deadline = os.clock() + Tap_Tune.HatchTimeout
    while Tap_Running and not slot.result and os.clock() < deadline do task.wait(0.03) end
    if Tap_Hatch.waiting == slot then Tap_Hatch.waiting = nil end
    Tap_Hatch.active = true
    return slot.result
end

local function Tap_StopHatch()
    if Tap_Hatch.active then
        Tap_Hatch.active = false
        Tap_Fire("EggService", "StopOfflineHatch")
    end
end

local function Tap_ApplyDelete(egg)
    local threshold = tonumber(Tap_Options.DeleteAbove) or 0
    local info = Tap_Eggs[egg]
    if threshold <= 0 or not info or Tap_Del[egg] == threshold then return end
    local rules = Tap_Mod("Shared.Pets.HatchRulesConfig")
    local entries = {}
    local rulesKey = rules and type(rules.AutoDeleteKey) == "function" and rules.AutoDeleteKey
    for name, chance in pairs(info.pets) do
        if tonumber(chance) and chance >= threshold then
            entries[#entries + 1] = rulesKey and rulesKey(name, "Normal") or name
        end
    end
    table.sort(entries)
    Tap_Fire("EggService", "AutoDeleteRequested", { Egg = egg, Entries = entries })
    Tap_Del[egg] = threshold
end

local function Tap_RebirthButtons(data)
    local cfg = Tap_Mod("Shared.Progression.RebirthButtonConfig")
    local world = Tap_WorldKey(data)
    if cfg and type(cfg.GetUnlockedCount) == "function" then
        local upgrades = data and data.Upgrades
        local owned = world == "TimeRift"
            and tonumber(type(upgrades) == "table" and upgrades.RiftRebirthButtons)
            or tonumber(type(upgrades) == "table" and upgrades.RebirthButtons)
        if owned then
            local ok, count = pcall(cfg.GetUnlockedCount, owned, world)
            if ok and type(count) == "number" and count > 0 then return count end
        end
    end
    return 1
end

local function Tap_PackAmount(index)
    local cfg = Tap_Mod("Shared.Progression.RebirthConfig")
    if cfg and type(cfg.GetAmountFromIndex) == "function" then
        local ok, amount = pcall(cfg.GetAmountFromIndex, index)
        if ok and type(amount) == "number" then return amount end
    end
    return 5 ^ (index - 1)
end

local function Tap_PackPrice(data, index)
    local cfg = Tap_Mod("Shared.Progression.RebirthConfig")
    if not (cfg and type(cfg.GetPrice) == "function") then return nil end
    local world = Tap_WorldKey(data)
    local rebirths
    local wc = Tap_Mod("Shared.Progression.WorldConfig")
    if wc and type(wc.GetRebirths) == "function" and type(wc.GetByKey) == "function" then
        local okWorld, worldObj = pcall(wc.GetByKey, world)
        if okWorld and type(worldObj) == "table" then
            local ok, value = pcall(wc.GetRebirths, data, worldObj)
            if ok and type(value) == "number" then rebirths = value end
        end
    end
    if not rebirths then
        local stats = data and data.Statistics
        rebirths = tonumber(type(stats) == "table" and stats.Rebirths) or 0
    end
    local key = world ~= "Main" and world or nil
    local ok, price = pcall(cfg.GetPrice, Tap_PackAmount(index), rebirths, nil, key)
    if ok and type(price) == "number" then return price end
    return nil
end

local function Tap_BestPack(data)
    local coins = Tap_Coins(data)
    for index = Tap_RebirthButtons(data), 1, -1 do
        local price = Tap_PackPrice(data, index)
        if price and price <= coins then return index end
    end
    return nil
end

local function Tap_HasAutoRebirth(data)
    local formula = Tap_Mod("Shared.Progression.SkillTreeFormula")
    if formula and type(formula.HasAutoRebirth) == "function" then
        local ok, has = pcall(formula.HasAutoRebirth, data)
        return ok and has == true
    end
    return false
end

local function Tap_RebirthNow(data)
    local index = Tap_BestPack(data)
    if not index then return false end
    Tap_Rebirth.last = os.clock()
    local payload = Tap_HasAutoRebirth(data) and { Auto = true, Index = index } or { Index = index }
    return Tap_Fire("RebirthService", "RebirthRequested", payload)
end

local function Tap_ApplyMovement()
    local hum = Tap_GetHum()
    if not hum then return end
    if Tap_Options.WalkSpeed ~= 16 then hum.WalkSpeed = Tap_Options.WalkSpeed end
    if Tap_Options.JumpPower ~= 50 then
        hum.UseJumpPower = true
        hum.JumpPower = Tap_Options.JumpPower
    end
end

local function Tap_RestoreNoclip()
    for part in pairs(Tap_NoclipParts) do
        if part.Parent then part.CanCollide = true end
    end
    Tap_NoclipParts = {}
end

local function Tap_StopFly()
    if Tap_Fly.bv then Tap_Fly.bv:Destroy() end
    if Tap_Fly.bg then Tap_Fly.bg:Destroy() end
    Tap_Fly.bv, Tap_Fly.bg, Tap_Fly.hrp = nil, nil, nil
    local hum = Tap_GetHum()
    if hum then hum.PlatformStand = false end
end

local function Tap_ResolveRequest()
    local fn = genv.http_request or genv.request
    if type(fn) == "function" then return fn end
    local syn = genv.syn
    if type(syn) == "table" and type(syn.request) == "function" then return syn.request end
    local http = genv.http
    if type(http) == "table" and type(http.request) == "function" then return http.request end
    return nil
end

local function Tap_ValidWebhook(url)
    if type(url) ~= "string" then return false end
    return string.find(url, "^https://discord%.com/api/webhooks/") ~= nil
        or string.find(url, "^https://discordapp%.com/api/webhooks/") ~= nil
end

local function Tap_Uptime()
    local total = math.floor(os.clock() - Tap_Stats.started)
    local hours = math.floor(total / 3600)
    local minutes = math.floor((total % 3600) / 60)
    local seconds = total % 60
    if hours > 0 then return string.format("%dh %dm", hours, minutes) end
    if minutes > 0 then return string.format("%dm %ds", minutes, seconds) end
    return string.format("%ds", seconds)
end

local function Tap_AccountName()
    local label = Tap_Options.WebhookLabel
    if type(label) == "string" and label ~= "" then
        return label .. " (" .. Tap_LocalPlayer.Name .. ")"
    end
    return Tap_LocalPlayer.Name
end

local function Tap_Rate(list)
    local cutoff = os.clock() - 60
    while list[1] and list[1] < cutoff do
        table.remove(list, 1)
    end
    return #list
end

local function Tap_BuildPayload(hatchRate, petRate)
    local running = Tap_Options.AutoHatch and "On" or "Off"
    return {
        username = "Tap Simulator Hub",
        embeds = { {
            title = Tap_AccountName(),
            color = Tap_Tune.EmbedColor,
            fields = {
                { name = "Hatches/min", value = tostring(hatchRate), inline = true },
                { name = "Pets/min", value = tostring(petRate), inline = true },
                { name = "Total hatches", value = tostring(Tap_Stats.hatches), inline = true },
                { name = "Total pets", value = tostring(Tap_Stats.pets), inline = true },
                { name = "Uptime", value = Tap_Uptime(), inline = true },
            },
            footer = { text = "Egg: " .. tostring(Tap_Hatch.current or Tap_Options.SelectedEgg) .. "  •  Auto Hatch: " .. running .. "  •  Script version: v" .. Tap_Version },
            timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        } },
    }
end

local function Tap_SecretPayload(pet)
    return {
        username = "Tap Simulator Hub",
        embeds = { {
            title = "Secret pet hatched!",
            description = Tap_PetLabel(pet),
            color = Tap_Tune.SecretColor,
            fields = {
                { name = "Egg", value = tostring(Tap_Hatch.current or Tap_Options.SelectedEgg), inline = true },
                { name = "Total hatches", value = tostring(Tap_Stats.hatches), inline = true },
            },
            footer = { text = Tap_AccountName() .. "  •  Script version: v" .. Tap_Version },
            timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        } },
    }
end

local function Tap_Post(body)
    if Tap_Hook.busy then return false, "busy" end
    local url = Tap_Options.WebhookURL
    if not Tap_ValidWebhook(url) then return false, "invalid url" end
    local request = Tap_ResolveRequest()
    if not request then return false, "no http on this executor" end
    Tap_Hook.busy = true
    local ok, response = pcall(request, {
        Url = url, Method = "POST",
        Headers = { ["Content-Type"] = "application/json" },
        Body = Tap_Http:JSONEncode(body),
    })
    Tap_Hook.busy = false
    if not ok or type(response) ~= "table" then return false, "request failed" end
    local status = tonumber(response.StatusCode) or 0
    if status == 429 then
        local wait = Tap_Tune.WebhookRetryFloor
        pcall(function()
            local data = Tap_Http:JSONDecode(response.Body)
            if type(data) == "table" and tonumber(data.retry_after) then
                wait = math.max(wait, tonumber(data.retry_after) or 0)
            end
        end)
        Tap_Hook.retryUntil = os.clock() + wait
        return false, "rate limited"
    end
    if status >= 200 and status < 300 then
        Tap_Hook.gapUntil = os.clock() + Tap_Tune.WebhookPostGap
        return true, "sent"
    end
    return false, "http " .. tostring(status)
end

local function Tap_CanPost()
    local now = os.clock()
    return not Tap_Hook.busy and now >= Tap_Hook.retryUntil and now >= Tap_Hook.gapUntil
end

local function Tap_SendWebhook(hatchRate, petRate)
    return Tap_Post(Tap_BuildPayload(hatchRate, petRate))
end

local function Tap_SendSecret(pet)
    return Tap_Post(Tap_SecretPayload(pet))
end

local function Tap_Pets()
    local data = Tap_Data()
    local pets = data and type(data.Pets) == "table" and data.Pets
    local owned = pets and type(pets.Owned) == "table" and pets.Owned or {}
    return owned, pets
end

local function Tap_CountOwned()
    local owned = Tap_Pets()
    local n = 0
    for _ in pairs(owned) do n += 1 end
    return n
end

local function Tap_EquippedSet(pets)
    local set = {}
    local eq = pets and type(pets.Equipped) == "table" and pets.Equipped
    if type(eq) == "table" then
        for k, v in pairs(eq) do
            if type(v) == "string" then set[v] = true
            elseif type(k) == "string" then set[k] = true end
        end
    end
    return set
end

local function Tap_StorageLimit(pets)
    return tonumber(pets and pets.StorageLimit) or 150
end

local function Tap_IsTrash(pet, id, equipped)
    if type(pet) ~= "table" then return false end
    if pet.Locked == true then return false end
    if equipped[id] then return false end
    local rarity = type(pet.Rarity) == "string" and pet.Rarity or ""
    if rarity:lower():find("secret", 1, true) then return false end
    if not Tap_Options.DeleteRarity[rarity] then return false end
    if Tap_Options.TrashKeepSpecial and type(pet.Tier) == "string" and pet.Tier ~= "Normal" then
        return false
    end
    return true
end

local function Tap_CollectTrash()
    local owned, pets = Tap_Pets()
    local equipped = Tap_EquippedSet(pets)
    local list = {}
    for id, pet in pairs(owned) do
        if Tap_IsTrash(pet, id, equipped) then
            list[#list + 1] = { id = id, pet = pet }
        end
    end
    return list
end

local function Tap_DeleteTrash(list)
    local remote = Tap_Remote("PetService", "PetActionRequested")
    if not remote then return 0, "remote not found" end
    local before = Tap_CountOwned()
    local chunk = {}
    local sent = 0
    local batch = 0
    local function flush()
        if #chunk == 0 then return end
        batch += 1
        local ok = pcall(function()
            remote:FireServer({ Action = "Delete", PetIds = chunk, Batch = batch })
        end)
        if ok then sent += #chunk end
        chunk = {}
    end
    for _, entry in ipairs(list) do
        chunk[#chunk + 1] = entry.id
        if #chunk >= 400 then
            flush()
            task.wait(Tap_Tune.DeleteGap)
        end
    end
    flush()
    local after = Tap_CountOwned()
    local deadline = os.clock() + 4
    while os.clock() < deadline and (before - after) < sent do
        task.wait(0.2)
        after = Tap_CountOwned()
    end
    return math.max(0, before - after)
end

local function Tap_TrashSummary()
    local on = {}
    for _, rarity in ipairs(Tap_RarityList()) do
        if Tap_Options.DeleteRarity[rarity] then on[#on + 1] = rarity end
    end
    return #on > 0 and table.concat(on, ", ") or "nothing selected"
end

local function Tap_GoldenChances()
    local cfg = Tap_Mod("Shared.Pets.MachineConfig")
    local list = cfg and type(cfg.Golden) == "table" and cfg.Golden.Chances
    return type(list) == "table" and list or nil
end

local function Tap_GoldenChance(data, count)
    local list = Tap_GoldenChances()
    local chance = list and tonumber(list[count])
    if not chance then return 0 end
    local mastery = Tap_Mod("Shared.Progression.MasteryFormula")
    if data and mastery and type(mastery.GetBonus) == "function" then
        local ok, bonus = pcall(mastery.GetBonus, data, "MachineGoldenChance")
        if ok and type(bonus) == "number" then
            chance += math.floor(bonus * 100 + 0.5)
        end
    end
    local enchant = Tap_Mod("Shared.Pets.EnchantFormula")
    if data and enchant and type(enchant.ApplyCraftChance) == "function" then
        local ok, result = pcall(enchant.ApplyCraftChance, data, chance)
        if ok and type(result) == "number" then chance = result end
    end
    return math.clamp(math.round(chance), 0, 100)
end

local function Tap_GoldenNeed(threshold)
    local list = Tap_GoldenChances()
    if not list then return nil end
    local data = Tap_Data()
    for count = 1, #list do
        local chance = Tap_GoldenChance(data, count)
        if chance >= threshold then return count, chance end
    end
    return nil
end

local function Tap_GoldenSpare(pet, id, equipped, teams)
    if type(pet) ~= "table" or pet.Tier ~= "Normal" then return false end
    if pet.Locked == true or pet.Equip == true or pet.Frozen ~= nil then return false end
    if equipped[id] or teams[id] then return false end
    if pet.Mutation ~= nil or pet.Enchant ~= nil or pet.Enchant2 ~= nil then return false end
    if pet.Signature ~= nil or pet.LeaderboardSerial ~= nil then return false end
    local rarity = type(pet.Rarity) == "string" and pet.Rarity or ""
    if rarity:match("^Secret") then return false end
    local lock = Tap_Mod("Shared.Pets.CraftLock")
    if lock and type(lock.IsLocked) == "function" then
        local ok, locked = pcall(lock.IsLocked, pet)
        if ok and locked then return false end
    end
    return true
end

local function Tap_GoldenPlan(data, need)
    local pets = data and type(data.Pets) == "table" and data.Pets
    local owned = pets and type(pets.Owned) == "table" and pets.Owned
    if not owned then return nil end
    local equipped = Tap_EquippedSet(pets)
    local teams = {}
    for _, list in pairs(type(data.PetTeams) == "table" and data.PetTeams or {}) do
        if type(list) == "table" then
            for _, id in pairs(list) do
                if type(id) == "string" then teams[id] = true end
            end
        end
    end
    local groups = {}
    for id, pet in pairs(owned) do
        if Tap_GoldenSpare(pet, id, equipped, teams) then
            local key = tostring(pet.Name) .. "\0" .. tostring(pet.Rarity)
            local group = groups[key]
            if not group then
                group = { name = pet.Name, rarity = pet.Rarity, power = 0, pets = {} }
                groups[key] = group
            end
            group.pets[#group.pets + 1] = { id = id, pet = pet }
            group.power = math.max(group.power, tonumber(pet.Power) or 0)
        end
    end
    local best = nil
    for _, group in pairs(groups) do
        if #group.pets >= need and (not best or group.power > best.power) then
            best = group
        end
    end
    if not best then return nil end
    table.sort(best.pets, function(a, b)
        local wa = tonumber(a.pet.Weight) or 0
        local wb = tonumber(b.pet.Weight) or 0
        if wa ~= wb then return wa > wb end
        return tostring(a.id) < tostring(b.id)
    end)
    local ids = { best.pets[1].id }
    for i = #best.pets, 2, -1 do
        if #ids >= need then break end
        ids[#ids + 1] = best.pets[i].id
    end
    if #ids < need then return nil end
    return { ids = ids, name = best.name, rarity = best.rarity, count = need }
end

local function Tap_GoldenMachinePosition()
    local hrp = Tap_GetHRP()
    if not hrp then return nil end
    local model = Tap_Golden.machine
    if model and model:IsDescendantOf(Tap_Workspace) then
        local ok, pivot = pcall(model.GetPivot, model)
        if ok then
            local dist = (pivot.Position - hrp.Position).Magnitude
            if dist <= 500 then return pivot.Position, dist end
        end
    end
    local best, bestDist, bestModel = nil, math.huge, nil
    for _, d in ipairs(Tap_Workspace:GetDescendants()) do
        if d:IsA("Model") and d.Name == "GoldenMachine" then
            local ok, pivot = pcall(d.GetPivot, d)
            if ok then
                local dist = (pivot.Position - hrp.Position).Magnitude
                if dist < bestDist then best, bestDist, bestModel = pivot.Position, dist, d end
            end
        end
    end
    if best then
        Tap_Golden.machine = bestModel
        Tap_Golden.pos = best
    end
    return best, bestDist
end

local function Tap_GoToGolden(force)
    local hrp = Tap_GetHRP()
    if not hrp then return false, "no character" end
    local position, distance = Tap_GoldenMachinePosition()
    if not position then
        position = Tap_Golden.pos
        distance = nil
    end
    if not position then return false, "machine not found" end
    if distance and distance <= 10 and not force then return true end
    Tap_StreamAround(position, 5)
    hrp = Tap_GetHRP()
    if not hrp then return false, "no character" end
    hrp.AssemblyLinearVelocity = Vector3.zero
    hrp.CFrame = CFrame.new(position + Vector3.new(0, 3, 6))
    local deadline = os.clock() + Tap_Tune.StreamWait
    while Tap_Running and os.clock() < deadline do
        local current = Tap_GetHRP()
        if current and (current.Position - position).Magnitude <= 12 then break end
        task.wait(0.1)
    end
    task.wait(0.5)
    Tap_Golden.force = false
    return true
end

local function Tap_GoldenWarn(text)
    if Tap_Golden.warn == text then return end
    Tap_Golden.warn = text
    Tap_EZ:Notify({ Title = "Golden Machine", Content = text, Style = "Info", Duration = 6 })
end

local function Tap_HookGoldenEvents()
    if Tap_Golden.hooked then return end
    local remote = Tap_Remotes.GoldenResult
    if not remote then return end
    local ok, connection = pcall(function()
        return remote.OnClientEvent:Connect(function(payload)
            if type(payload) ~= "table" then return end
            if payload.Machine ~= "Golden" or payload.Action ~= "Craft" then return end
            local waiting = Tap_Golden.waiting
            if waiting then waiting.result = payload end
        end)
    end)
    if ok and connection then
        Tap_Hold(connection)
        Tap_Golden.hooked = true
    end
end

local function Tap_GoldenCraft(ids)
    Tap_Golden.seq += 1
    local slot = { seq = Tap_Golden.seq, result = nil :: any }
    Tap_Golden.waiting = slot
    Tap_Golden.busy = true
    local fired = Tap_Fire("MachineService", "MachineCraftRequested", { Action = "Craft", Machine = "Golden", PetIds = ids })
    if not fired then
        Tap_Golden.waiting = nil
        Tap_Golden.busy = false
        return nil
    end
    local deadline = os.clock() + 25
    while Tap_Running and not slot.result and os.clock() < deadline do task.wait(0.05) end
    if Tap_Golden.waiting == slot then Tap_Golden.waiting = nil end
    Tap_Golden.busy = false
    return slot.result
end

local Tap_Window = Tap_EZ:CreateWindow({
    Name = "Tap Simulator Hub",
    SubTitle = "by AkiraDev",
    Size = UDim2.fromOffset(600, 500),
    MinimizeKey = Enum.KeyCode.RightShift,
    ConfigId = "TapSim_Reborn",
    LoadingTitle = "Tap Simulator Hub",
    LoadingSubtitle = "Loading modules...",
    Discord = { Enabled = true, Invite = "2ksQSAnnW6" },
    AutoLoad = true,
    NotifyPosition = "BottomRight",
})

local Tap_Tabs = {
    Main = Tap_Window:AddTab({ Title = "Main", Icon = "house" }),
    Farm = Tap_Window:AddTab({ Title = "Farm", Icon = "zap" }),
    Trash = Tap_Window:AddTab({ Title = "Trash", Icon = "trash-2" }),
    Movement = Tap_Window:AddTab({ Title = "Movement", Icon = "navigation" }),
    Teleport = Tap_Window:AddTab({ Title = "Teleport", Icon = "map" }),
    Webhook = Tap_Window:AddTab({ Title = "Webhook", Icon = "bell" }),
    Server = Tap_Window:AddTab({ Title = "Server", Icon = "globe" }),
    Settings = Tap_Window:AddTab({ Title = "Settings", Icon = "settings" }),
    Credits = Tap_Window:AddTab({ Title = "Credits", Icon = "info" }),
}

local Tap_Toggles = {}
local function Tap_AddToggle(tab, options)
    local t = tab:AddToggle(options)
    Tap_Toggles[#Tap_Toggles + 1] = t
    return t
end

Tap_Tabs.Main:AddSection({ Title = "about" })
Tap_Tabs.Main:AddParagraph({
    Title = "Objective",
    Content = "Quality of life utility for Tap Simulator Reborn, focused on automation and movement without breaking the game experience."
})
Tap_Tabs.Main:AddParagraph({
    Title = "Local & Security",
    Content = "This script is 100% Open Source and runs locally on your executor. The code is open to ensure total transparency, security, and community trust."
})

Tap_Tabs.Main:AddSection({ Title = "information" })
Tap_Tabs.Main:AddParagraph({
    Title = "Version Info",
    Content = "Script: v" .. Tap_Version .. "\nUI Library: Eazy UI " .. tostring(Tap_EZ.Version) .. "\nDeveloper: AkiraDev\nGitHub: github.com/akiradv"
})

Tap_Tabs.Main:AddSection({ Title = "community" })
Tap_Tabs.Main:AddButton({
    Title = "Join Discord",
    Description = "Copy the invite link to join the server",
    ButtonText = "Copy Link",
    Callback = function()
        local url = "https://discord.gg/2ksQSAnnW6"
        if setclipboard then
            setclipboard(url)
            Tap_EZ:Notify({ Title = "Discord", Content = "Invite link copied to clipboard!", Style = "Success", Duration = 3 })
        else
            Tap_EZ:Notify({ Title = "Discord", Content = "Copy this link: " .. url, Style = "Info", Duration = 10 })
        end
    end
})

Tap_Tabs.Farm:AddSection({ Title = "tapping" })
Tap_AddToggle(Tap_Tabs.Farm, {
    Title = "Auto Tap", Description = "Continuously taps the screen to generate coins",
    Flag = "Tap_AutoTap", Default = false,
    Callback = function(v) Tap_Options.AutoTap = v end
})
Tap_Tabs.Farm:AddSlider({
    Title = "Tap Delay", Description = "0.11 is the game's own throttle floor. Lower gets discarded.",
    Min = 0.11, Max = 0.5, Default = 0.11, Step = 0.01, Flag = "Tap_Delay",
    Callback = function(v) Tap_Options.TapDelay = v end
})

Tap_Tabs.Farm:AddSection({ Title = "eggs" })
Tap_AddToggle(Tap_Tabs.Farm, {
    Title = "Auto Hatch", Description = "Automatically hatches eggs",
    Flag = "Tap_AutoHatch", Default = false,
    Callback = function(v)
        Tap_Options.AutoHatch = v
        if not v then Tap_StopHatch() end
    end
})
Tap_Tabs.Farm:AddDropdown({
    Title = "Egg Mode", Description = "Best affordable picks the most expensive egg you can hatch",
    Values = { "Best egg I can afford", "Chosen egg" }, Default = "Best egg I can afford", Flag = "Tap_HatchMode",
    Callback = function(v) Tap_Options.HatchMode = v; Tap_Hatch.current = nil; Tap_Hatch.failCount = 0 end
})
local Tap_EggDropdown = Tap_Tabs.Farm:AddDropdown({
    Title = "Select Egg", Description = "Which egg to hatch",
    Values = { "Basic" }, Default = "Basic", Flag = "Tap_Egg",
    Callback = function(v) Tap_Options.SelectedEgg = v end
})
Tap_AddToggle(Tap_Tabs.Farm, {
    Title = "Teleport to Egg", Description = "The server only hatches an egg you stand next to",
    Flag = "Tap_HatchTeleport", Default = true,
    Callback = function(v) Tap_Options.HatchTeleport = v end
})
Tap_Tabs.Farm:AddSlider({
    Title = "Auto Delete Above", Description = "0 keeps your in-game auto delete. Otherwise deletes pets at or above this drop chance.",
    Min = 0, Max = 50, Default = 0, Step = 0.5, Flag = "Tap_DeleteAbove",
    Callback = function(v) Tap_Options.DeleteAbove = v; Tap_Del = {} end
})

Tap_Tabs.Farm:AddSection({ Title = "progress" })
Tap_AddToggle(Tap_Tabs.Farm, {
    Title = "Auto Rebirth", Description = "Automatically rebirths when possible",
    Flag = "Tap_AutoRebirth", Default = false,
    Callback = function(v) Tap_Options.AutoRebirth = v end
})
Tap_AddToggle(Tap_Tabs.Farm, {
    Title = "Equip Best Pets", Description = "Automatically equips your strongest pets",
    Flag = "Tap_AutoEquip", Default = false,
    Callback = function(v) Tap_Options.AutoEquip = v end
})

Tap_Tabs.Farm:AddSection({ Title = "golden machine" })
Tap_AddToggle(Tap_Tabs.Farm, {
    Title = "Auto Golden Machine", Description = "Crafts when the computed chance is at or above the slider. Auto Hatch waits while it crafts",
    Flag = "Tap_GoldenAuto", Default = false,
    Callback = function(v)
        Tap_Options.GoldenAuto = v
        Tap_Golden.warn = nil
        if not v then Tap_Golden.waiting = nil end
    end
})
Tap_Tabs.Farm:AddSlider({
    Title = "Golden Min Chance", Description = "How many copies of one pet are used is based on this chance",
    Min = 10, Max = 100, Default = 70, Step = 5, Flag = "Tap_GoldenMinChance",
    Callback = function(v) Tap_Options.GoldenMinChance = v end
})
Tap_AddToggle(Tap_Tabs.Farm, {
    Title = "Teleport to Golden Machine", Description = "The server refuses the craft unless you are next to it",
    Flag = "Tap_GoldenTeleport", Default = true,
    Callback = function(v) Tap_Options.GoldenTeleport = v end
})

Tap_Tabs.Trash:AddSection({ Title = "delete by rarity" })
for _, rarity in ipairs(Tap_RarityList()) do
    Tap_Tabs.Trash:AddToggle({
        Title = "Delete " .. rarity,
        Flag = "Tap_DelRarity_" .. rarity,
        Default = Tap_Options.DeleteRarity[rarity] == true,
        Callback = function(v)
            Tap_Options.DeleteRarity[rarity] = v
            Tap_TrashConfirm = 0
        end
    })
end
Tap_Tabs.Trash:AddToggle({
    Title = "Keep Golden / Diamond / Rainbow / Mutated",
    Description = "Skips upgraded and mutated pets even if the rarity matches",
    Flag = "Tap_TrashKeepSpecial", Default = true,
    Callback = function(v) Tap_Options.TrashKeepSpecial = v; Tap_TrashConfirm = 0 end
})
Tap_Tabs.Trash:AddButton({
    Title = "Preview", Description = "Shows how many would be deleted", ButtonText = "Preview",
    Callback = function()
        local list = Tap_CollectTrash()
        local _, pets = Tap_Pets()
        Tap_EZ:Notify({ Title = "Preview", Content = string.format("%d pets (%s) would go. Storage %d/%d.",
            #list, Tap_TrashSummary(), Tap_CountOwned(), Tap_StorageLimit(pets)), Style = "Info", Duration = 7 })
    end
})
Tap_Tabs.Trash:AddButton({
    Title = "Delete", Description = "Two clicks within 6s to confirm", ButtonText = "Delete",
    Callback = function()
        local now = os.clock()
        if Tap_TrashConfirm > 0 and now - Tap_TrashConfirm <= 6 then
            Tap_TrashConfirm = 0
            local list = Tap_CollectTrash()
            if #list == 0 then
                Tap_EZ:Notify({ Title = "Delete", Content = "Nothing matches the enabled rarities.", Style = "Info", Duration = 4 })
                return
            end
            local deleted = Tap_DeleteTrash(list)
            local _, pets = Tap_Pets()
            Tap_EZ:Notify({ Title = "Delete", Content = string.format("Deleted %d. Storage %d/%d.",
                deleted, Tap_CountOwned(), Tap_StorageLimit(pets)), Style = "Success", Duration = 5 })
        else
            local list = Tap_CollectTrash()
            if #list == 0 then
                Tap_EZ:Notify({ Title = "Delete", Content = "Nothing matches the enabled rarities.", Style = "Info", Duration = 4 })
                Tap_TrashConfirm = 0
                return
            end
            Tap_TrashConfirm = now
            Tap_EZ:Notify({ Title = "Confirm", Content = string.format("Click Delete again within 6s to remove %d pets (%s).",
                #list, Tap_TrashSummary()), Style = "Warning", Duration = 6 })
        end
    end
})
Tap_Tabs.Trash:AddSection({ Title = "automatic" })
Tap_Tabs.Trash:AddToggle({
    Title = "Auto delete when storage is full", Description = "Uses the rarities enabled above",
    Flag = "Tap_TrashAuto", Default = false,
    Callback = function(v) Tap_Options.TrashAuto = v end
})
Tap_Tabs.Trash:AddSlider({
    Title = "Storage Threshold", Description = "Fires at or above this many pets (limit is 150)",
    Min = 50, Max = 150, Default = 140, Step = 5, Flag = "Tap_TrashThreshold",
    Callback = function(v) Tap_Options.TrashThreshold = v end
})

Tap_Tabs.Movement:AddSection({ Title = "character" })
Tap_Tabs.Movement:AddSlider({
    Title = "Walk Speed", Description = "Movement speed",
    Min = 16, Max = 200, Default = 16, Step = 1, Flag = "Tap_WalkSpeed",
    Callback = function(v)
        Tap_Options.WalkSpeed = v
        local hum = Tap_GetHum()
        if hum then hum.WalkSpeed = v end
    end
})
Tap_Tabs.Movement:AddSlider({
    Title = "Jump Power", Description = "Jump height",
    Min = 50, Max = 300, Default = 50, Step = 5, Flag = "Tap_JumpPower",
    Callback = function(v)
        Tap_Options.JumpPower = v
        local hum = Tap_GetHum()
        if hum then hum.UseJumpPower = true; hum.JumpPower = v end
    end
})
Tap_AddToggle(Tap_Tabs.Movement, {
    Title = "Infinite Jump", Description = "Jump multiple times in the air",
    Flag = "Tap_InfJump", Default = false,
    Callback = function(v) Tap_Options.InfJump = v end
})
Tap_AddToggle(Tap_Tabs.Movement, {
    Title = "Noclip", Description = "Walk through walls",
    Flag = "Tap_Noclip", Default = false,
    Callback = function(v) Tap_Options.Noclip = v; if not v then Tap_RestoreNoclip() end end
})
Tap_AddToggle(Tap_Tabs.Movement, {
    Title = "Fly", Description = "Fly using WASD, Space and Shift",
    Flag = "Tap_Fly", Default = false,
    Callback = function(v) Tap_Options.Fly = v; if not v then Tap_StopFly() end end
})
Tap_Tabs.Movement:AddSlider({
    Title = "Fly Speed", Description = "Speed while flying",
    Min = 20, Max = 200, Default = 50, Step = 10, Flag = "Tap_FlySpeed",
    Callback = function(v) Tap_Options.FlySpeed = v end
})

Tap_Tabs.Teleport:AddSection({ Title = "locations" })
Tap_Tabs.Teleport:AddButton({
    Title = "Teleport to Egg", Description = "Teleports to the selected egg", ButtonText = "Go",
    Callback = function()
        task.spawn(function()
            local egg = Tap_Options.SelectedEgg
            if not egg or not Tap_Eggs[egg] then
                Tap_EZ:Notify({ Title = "Teleport", Content = "Pick an egg in Select Egg first.", Style = "Warning", Duration = 3 })
                return
            end
            local ok, why = Tap_GoToEgg(egg)
            if ok then
                Tap_EZ:Notify({ Title = "Teleport", Content = "Arrived at the " .. egg .. " egg.", Style = "Success", Duration = 3 })
            else
                Tap_EZ:Notify({ Title = "Teleport", Content = "Could not reach " .. egg .. ": " .. tostring(why), Style = "Warning", Duration = 5 })
            end
        end)
    end
})
Tap_Tabs.Teleport:AddButton({
    Title = "Teleport to Golden Machine", Description = "Teleports to the golden crafting station", ButtonText = "Go",
    Callback = function()
        task.spawn(function()
            local ok, why = Tap_GoToGolden()
            if ok then
                Tap_EZ:Notify({ Title = "Teleport", Content = "Arrived at the Golden Machine.", Style = "Success", Duration = 3 })
            else
                Tap_EZ:Notify({ Title = "Teleport", Content = "Could not reach the machine: " .. tostring(why), Style = "Warning", Duration = 4 })
            end
        end)
    end
})

Tap_Tabs.Webhook:AddSection({ Title = "discord webhook" })
Tap_Tabs.Webhook:AddParagraph({
    Title = "What it sends",
    Content = "A new message every interval. Hatches/min counts eggs opened; Pets/min counts pets received (x8 with OctoHatch). Secret pets post their own message to this same webhook, as soon as they hatch."
})
if type(Tap_Tabs.Webhook.AddInput) == "function" then
    Tap_Tabs.Webhook:AddInput({
        Title = "Webhook URL", Description = "Discord channel webhook link",
        Default = Tap_Options.WebhookURL, Placeholder = "https://discord.com/api/webhooks/...", Flag = "Tap_WebhookURL",
        Callback = function(v) Tap_Options.WebhookURL = type(v) == "string" and v or "" end
    })
    Tap_Tabs.Webhook:AddInput({
        Title = "Account Label", Description = "Optional name to identify this account in the embed",
        Default = Tap_Options.WebhookLabel, Placeholder = "alt 1", Flag = "Tap_WebhookLabel",
        Callback = function(v) Tap_Options.WebhookLabel = type(v) == "string" and v or "" end
    })
else
    Tap_Tabs.Webhook:AddParagraph({
        Title = "Webhook URL",
        Content = "This UI build has no text box. Set getgenv().TAP_WEBHOOK_URL before running the script."
    })
end
Tap_AddToggle(Tap_Tabs.Webhook, {
    Title = "Enable Stats Report", Description = "Posts this account's stats on a fixed interval",
    Flag = "Tap_WebhookEnabled", Default = false,
    Callback = function(v)
        if v and not Tap_ValidWebhook(Tap_Options.WebhookURL) then
            Tap_Options.WebhookEnabled = false
            Tap_EZ:Notify({ Title = "Webhook", Content = "Paste a valid Discord webhook URL first.", Style = "Warning", Duration = 4 })
            return
        end
        if v and not Tap_ResolveRequest() then
            Tap_Options.WebhookEnabled = false
            Tap_EZ:Notify({ Title = "Webhook", Content = "This executor has no HTTP request support.", Style = "Warning", Duration = 4 })
            return
        end
        Tap_Options.WebhookEnabled = v
        if v then Tap_Hook.nextSend = os.clock() + Tap_Tune.WebhookFirstDelay end
    end
})
Tap_Tabs.Webhook:AddSlider({
    Title = "Post Interval", Description = "Seconds between messages. Higher is safer with many accounts.",
    Min = Tap_Tune.WebhookMinInterval, Max = Tap_Tune.WebhookMaxInterval, Default = 60, Step = 10, Flag = "Tap_WebhookInterval",
    Callback = function(v) Tap_Options.WebhookInterval = v end
})
Tap_AddToggle(Tap_Tabs.Webhook, {
    Title = "Announce Secret Pets", Description = "Posts to the same webhook the moment a Secret pet hatches. Works even with the stats report off",
    Flag = "Tap_SecretAnnounce", Default = true,
    Callback = function(v)
        Tap_Options.SecretAnnounce = v
        if v then
            Tap_Secrets.known = Tap_SecretPets(Tap_Data() or {})
            Tap_Secrets.queue = {}
        else
            Tap_Secrets.queue = {}
        end
    end
})
Tap_Tabs.Webhook:AddButton({
    Title = "Send Test Message", Description = "Posts the current stats right now", ButtonText = "Send",
    Callback = function()
        task.spawn(function()
            local ok, reason = Tap_SendWebhook(Tap_Rate(Tap_Stats.recentHatch), Tap_Rate(Tap_Stats.recentPets))
            if ok then
                Tap_EZ:Notify({ Title = "Webhook", Content = "Test message sent.", Style = "Success", Duration = 3 })
            else
                Tap_EZ:Notify({ Title = "Webhook", Content = "Failed: " .. tostring(reason), Style = "Warning", Duration = 4 })
            end
        end)
    end
})
Tap_Tabs.Webhook:AddParagraph({
    Title = "Privacy",
    Content = "The webhook URL is saved in your local config. Do not share your config file with anyone."
})

Tap_Tabs.Server:AddSection({ Title = "server" })
Tap_Tabs.Server:AddButton({
    Title = "Rejoin Server", Description = "Rejoins the same server you are in", ButtonText = "Rejoin",
    Callback = function()
        Tap_EZ:Notify({ Title = "System", Content = "Reconnecting to the same server...", Style = "Info", Duration = 2 })
        task.spawn(function()
            task.wait(0.5)
            local ok = pcall(function()
                Tap_TpSvc:TeleportToPlaceInstance(game.PlaceId, game.JobId, Tap_LocalPlayer)
            end)
            if not ok then Tap_EZ:Notify({ Title = "System", Content = "Rejoin failed on this executor.", Style = "Warning", Duration = 3 }) end
        end)
    end
})
Tap_Tabs.Server:AddButton({
    Title = "Join Another Server", Description = "Joins a different public server", ButtonText = "Join",
    Callback = function()
        local ok = pcall(function() Tap_TpSvc:Teleport(game.PlaceId, Tap_LocalPlayer) end)
        if not ok then Tap_EZ:Notify({ Title = "System", Content = "Teleport failed on this executor.", Style = "Warning", Duration = 3 }) end
    end
})

Tap_Tabs.Settings:AddSection({ Title = "utility" })
Tap_AddToggle(Tap_Tabs.Settings, {
    Title = "Anti-AFK", Description = "Prevents you from being kicked for idling",
    Flag = "Tap_AntiAFK", Default = true,
    Callback = function(v) Tap_Options.AntiAFK = v end
})
Tap_Tabs.Settings:AddButton({
    Title = "Refresh Game Remotes", Description = "Rescans for game interactions if a feature stops working", ButtonText = "Refresh",
    Callback = function()
        Tap_Api = nil
        Tap_DataCtl = nil
        Tap_Mods = {}
        Tap_RemoteCache = {}
        Tap_Hook.hooked = false
        Tap_Del = {}
        Tap_ResolveApi()
        Tap_FindRemotes()
        Tap_LoadTune()
        local eggsOk = Tap_LoadEggs()
        Tap_LoadSpots()
        Tap_HookHatchEvents()
        local choices = Tap_EggChoices()
        if #choices > 0 and Tap_EggDropdown and Tap_EggDropdown.SetValues then
            pcall(function() Tap_EggDropdown:SetValues(choices) end)
        end
        if eggsOk and Tap_Data() then
            Tap_EZ:Notify({ Title = "System", Content = "Controller and remotes refreshed.", Style = "Success", Duration = 2 })
        else
            Tap_EZ:Notify({ Title = "System", Content = "Some modules were not found yet.", Style = "Warning", Duration = 3 })
        end
    end
})
Tap_Window:BuildConfigSection(Tap_Tabs.Settings)

Tap_Tabs.Credits:AddSection({ Title = "credits" })
Tap_Tabs.Credits:AddParagraph({
    Title = "Development",
    Content = "Developer: AkiraDev\nGitHub: github.com/akiradv\nDiscord: discord.gg/2ksQSAnnW6\n\nUI Library: Eazy UI " .. tostring(Tap_EZ.Version) .. " by AkiraDev"
})

local Tap_AFK = { pulses = 0, lastPulse = 0 }

local function Tap_AFKPulse()
    if not Tap_Options.AntiAFK then return end
    Tap_AFK.pulses += 1
    Tap_AFK.lastPulse = os.clock()
    pcall(function()
        Tap_VUser:CaptureController()
        Tap_VUser:ClickButton2(Vector2.new(0, 0))
    end)
end

Tap_Hold(Tap_LocalPlayer.Idled:Connect(Tap_AFKPulse))

task.spawn(function()
    while Tap_Running do
        if Tap_Options.AntiAFK and os.clock() - Tap_AFK.lastPulse >= Tap_Tune.AFKInterval then
            Tap_AFKPulse()
        end
        task.wait(1)
    end
end)

Tap_Hold(Tap_Input.JumpRequest:Connect(function()
    if Tap_Options.InfJump then
        local hum = Tap_GetHum()
        if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
    end
end))

Tap_Hold(Tap_LocalPlayer.CharacterAdded:Connect(function(char)
    char:WaitForChild("HumanoidRootPart", 10)
    Tap_StopFly()
    Tap_NoclipParts = {}
    task.wait(0.3)
    Tap_ApplyMovement()
end))

Tap_Hold(Tap_Runs.Stepped:Connect(function()
    if not Tap_Options.Noclip then return end
    local char = Tap_LocalPlayer.Character
    if not char then return end
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") and part.CanCollide then
            Tap_NoclipParts[part] = true
            part.CanCollide = false
        end
    end
end))

Tap_LoadTune()
Tap_LoadEggs()
Tap_LoadSpots()
Tap_FindRemotes()

task.spawn(function()
    while Tap_Running and not Tap_Data() do task.wait(1) end
    if not Tap_Running then return end
    Tap_Secrets.known = Tap_SecretPets(Tap_Data() or {})
    local choices = Tap_EggChoices()
    if #choices > 0 and Tap_EggDropdown and Tap_EggDropdown.SetValues then
        pcall(function() Tap_EggDropdown:SetValues(choices) end)
    end
end)

task.spawn(function()
    while Tap_Running and not Tap_FindRemotes() do task.wait(1) end
    if not Tap_Running then return end
    Tap_HookHatchEvents()
    Tap_HookGoldenEvents()
end)

task.spawn(function()
    while Tap_Running and not Tap_ResolveApi() do task.wait(2) end
end)

task.spawn(function()
    local eggSig
    while Tap_Running do
        task.wait(5)
        local choices = Tap_EggChoices()
        local joined = table.concat(choices, "\0")
        if joined ~= eggSig and #choices > 0 then
            eggSig = joined
            if Tap_EggDropdown and Tap_EggDropdown.SetValues then
                pcall(function() Tap_EggDropdown:SetValues(choices) end)
            end
        end
    end
end)

task.spawn(function()
    while Tap_Running do
        if Tap_Options.AutoTap then
            if Tap_Api then
                pcall(function() Tap_Api:Tap() end)
            elseif Tap_Remotes.Tap then
                Tap_TapSeq += 1
                genv.TAP_TAP_SEQUENCE = Tap_TapSeq
                pcall(function()
                    Tap_Remotes.Tap:FireServer({ Auto = false, ClientSequence = Tap_TapSeq, Source = "button" })
                end)
            end
            task.wait(math.max(Tap_Options.TapDelay, Tap_MinTapGap * 1.04))
        else
            task.wait(Tap_Tune.IdleGap)
        end
    end
end)

task.spawn(function()
    while Tap_Running do
        if not Tap_Options.AutoHatch then
            Tap_StopHatch()
            Tap_Hatch.busy = false
            Tap_Hatch.note = "Auto hatch is off."
            task.wait(Tap_Tune.IdleGap)
        elseif Tap_Options.GoldenAuto and Tap_Golden.want then
            Tap_Hatch.busy = false
            Tap_Hatch.note = "Pausing for the Golden Machine."
            task.wait(0.15)
        else
            Tap_Hatch.busy = true
            local data = Tap_Data()
            if not data then
                Tap_Hatch.note = "Waiting for your data..."
                task.wait(0.5)
            else
                local egg = Tap_ChooseEgg(data)
                if not egg then
                    Tap_Hatch.note = "No egg you can afford right now."
                    task.wait(1)
                else
                    if egg ~= Tap_Hatch.current then
                        Tap_Hatch.current = egg
                        Tap_Hatch.tooFar = 0
                        Tap_Hatch.failCount = 0
                    end
                    local count = Tap_HatchCount(data, egg)
                    if not count then
                        Tap_Hatch.note = "Not enough " .. Tap_CoinName(Tap_EggWorld(egg)) .. " for the " .. egg .. " egg."
                        task.wait(0.5)
                    else
                        local info = Tap_Eggs[egg]
                        if Tap_Options.HatchTeleport and (not Tap_NearEgg(egg) or Tap_WorldKey(data) ~= Tap_EggWorld(egg)) then
                            local ok, why = Tap_GoToEgg(egg)
                            if not ok then
                                Tap_Hatch.failCount += 1
                                Tap_Hatch.note = "Could not reach " .. egg .. ": " .. tostring(why)
                                if Tap_Hatch.failCount >= 3 then
                                    Tap_Hatch.refused[egg] = os.clock() + 60
                                    Tap_Hatch.failCount = 0
                                    Tap_Hatch.current = nil
                                end
                                task.wait(1)
                                Tap_Hatch.busy = false
                                continue
                            end
                            Tap_Hatch.failCount = 0
                        end
                        Tap_ApplyDelete(egg)
                        local result = Tap_DoHatch(egg, count)
                        if not result then
                            Tap_Hatch.note = "The server did not answer; retrying."
                            task.wait(0.5)
                        elseif result.Success then
                            Tap_Hatch.tooFar = 0
                        elseif result.Error == "RateLimited" then
                            task.wait(0.4)
                        elseif result.Error == "Cancelled" then
                            task.wait(0.1)
                        elseif result.Error == "NeedsHatch8" then
                            Tap_Hatch.noOctoUntil = os.clock() + 60
                            Tap_Hatch.note = "x8 hatch refused; using x3."
                            task.wait(0.3)
                        elseif result.Error == "TooFar" then
                            Tap_Hatch.tooFar += 1
                            if Tap_Hatch.tooFar >= 3 or not Tap_Options.HatchTeleport then
                                Tap_Hatch.note = "Too far from the " .. egg .. " egg. Stand next to it."
                                task.wait(2)
                            else
                                Tap_GoToEgg(egg)
                            end
                        elseif result.Error == "StorageFull" then
                            Tap_Hatch.note = "Storage full. Auto delete or the Trash tab frees space."
                            task.wait(2)
                        elseif result.Error == "NotEnoughCoins" then
                            Tap_Hatch.refused[egg] = os.clock() + 5
                            task.wait(0.25)
                        elseif result.Error == "IslandLocked" then
                            Tap_Hatch.refused[egg] = os.clock() + 60
                            Tap_Hatch.note = egg .. " is on an island you have not unlocked."
                        else
                            Tap_Hatch.note = "Hatch refused: " .. tostring(result.Error or result.Reason or "unknown")
                            task.wait(1)
                        end
                    end
                end
            end
            Tap_Hatch.busy = false
        end
    end
end)

task.spawn(function()
    while Tap_Running do
        if Tap_Options.AutoRebirth then
            local data = Tap_Data()
            if data and os.clock() - Tap_Rebirth.last >= Tap_Tune.RebirthGap then
                Tap_RebirthNow(data)
            end
            task.wait(0.25)
        else
            task.wait(Tap_Tune.IdleGap)
        end
    end
end)

task.spawn(function()
    while Tap_Running do
        if Tap_Options.AutoEquip and Tap_Remotes.Equip then
            pcall(function() Tap_Remotes.Equip:FireServer({ Action = "EquipBest", Mode = "Clicks" }) end)
            task.wait(Tap_Tune.EquipGap)
        else
            task.wait(Tap_Tune.IdleGap)
        end
    end
end)

task.spawn(function()
    while Tap_Running do
        if not Tap_Options.GoldenAuto then
            Tap_Golden.want = false
            Tap_Golden.note = "Auto Golden Machine is off."
            task.wait(Tap_Tune.IdleGap)
        elseif Tap_Golden.busy then
            task.wait(0.1)
        elseif os.clock() < Tap_Golden.failUntil then
            task.wait(0.3)
        else
            local data = Tap_Data()
            if not data then
                Tap_Golden.note = "Waiting for your data..."
                task.wait(0.5)
            else
                local need, chance = Tap_GoldenNeed(Tap_Options.GoldenMinChance)
                if not need then
                    Tap_Golden.want = false
                    Tap_Golden.note = "No copy count reaches the minimum chance."
                    Tap_GoldenWarn("No copy count reaches the minimum chance.")
                    task.wait(1)
                else
                    local plan = Tap_GoldenPlan(data, need)
                    if not plan then
                        Tap_Golden.want = false
                        Tap_Golden.note = string.format("No pet with %d spare copies.", need)
                        Tap_GoldenWarn(string.format("Waiting for %d spare copies of one pet.", need))
                        task.wait(1)
                    else
                        Tap_Golden.warn = nil
                        Tap_Golden.want = true
                        if Tap_Options.AutoHatch then
                            local holdUntil = os.clock() + 8
                            while Tap_Running and Tap_Hatch.busy and os.clock() < holdUntil do
                                task.wait(0.05)
                            end
                            if Tap_Hatch.busy then
                                Tap_Golden.want = false
                                Tap_Golden.note = "Waiting for Auto Hatch to finish its batch."
                                task.wait(0.2)
                                continue
                            end
                        end
                        if Tap_Options.GoldenTeleport then
                            local ok, why = Tap_GoToGolden(Tap_Golden.force)
                            if not ok then
                                Tap_Golden.want = false
                                Tap_Golden.note = "Could not reach the Golden Machine: " .. tostring(why)
                                Tap_Golden.failUntil = os.clock() + 3
                                task.wait(0.5)
                                continue
                            end
                            data = Tap_Data()
                            plan = data and Tap_GoldenPlan(data, need) or nil
                            if not plan then
                                Tap_Golden.want = false
                                Tap_Golden.note = "The spare pets changed while teleporting; retrying."
                                task.wait(0.4)
                                continue
                            end
                        end
                        Tap_Golden.note = string.format("Crafting %s x%d at %d%%.", tostring(plan.name), plan.count, chance)
                        local result = Tap_GoldenCraft(plan.ids)
                        Tap_Golden.want = false
                        if not result then
                            Tap_Golden.note = "The server did not answer; retrying."
                            task.wait(0.4)
                        elseif result.Success ~= true then
                            local reason = tostring(result.Reason or "unknown")
                            Tap_Golden.note = "Golden Machine refused: " .. reason
                            if string.find(string.lower(reason), "near", 1, true) then
                                Tap_Golden.force = true
                            end
                            Tap_Golden.failUntil = os.clock() + 4
                            task.wait(0.4)
                        elseif result.Crafted == true then
                            local pet = type(result.Pet) == "table" and result.Pet or {}
                            Tap_Golden.note = string.format("Crafted %s at %d%%.", Tap_PetLabel(pet), tonumber(result.Chance) or chance)
                            Tap_EZ:Notify({ Title = "Golden Machine", Content = string.format("Crafted %s!", Tap_PetLabel(pet)), Style = "Success", Duration = 5 })
                            task.wait(0.6)
                        else
                            Tap_Golden.note = string.format("Craft failed; %d pets were consumed.", plan.count)
                            Tap_EZ:Notify({ Title = "Golden Machine", Content = "The roll failed and the pets were consumed.", Style = "Warning", Duration = 5 })
                            task.wait(0.6)
                        end
                    end
                end
            end
        end
    end
end)

task.spawn(function()
    while Tap_Running do
        task.wait(3)
        if Tap_Options.TrashAuto and Tap_CountOwned() >= Tap_Options.TrashThreshold then
            local list = Tap_CollectTrash()
            if #list > 0 then
                local deleted = Tap_DeleteTrash(list)
                if deleted > 0 then
                    local _, pets = Tap_Pets()
                    Tap_EZ:Notify({ Title = "Auto Trash", Content = string.format("Freed %d slots. Storage %d/%d.",
                        deleted, Tap_CountOwned(), Tap_StorageLimit(pets)), Style = "Success", Duration = 4 })
                end
            end
        end
    end
end)

task.spawn(function()
    while Tap_Running do
        task.wait(1)
        if not Tap_Hook.hooked then Tap_HookHatchEvents() end
        if Tap_Options.WebhookEnabled and Tap_CanPost() then
            local now = os.clock()
            if now >= Tap_Hook.nextSend then
                local ok = Tap_SendWebhook(Tap_Rate(Tap_Stats.recentHatch), Tap_Rate(Tap_Stats.recentPets))
                if ok then
                    Tap_Hook.nextSend = os.clock() + Tap_Options.WebhookInterval + math.random() * Tap_Tune.WebhookJitter
                else
                    Tap_Hook.nextSend = os.clock() + math.max(Tap_Tune.WebhookRetryFloor, Tap_Hook.retryUntil - os.clock())
                end
            end
        end
    end
end)

task.spawn(function()
    while Tap_Running do
        if Tap_Options.SecretAnnounce and #Tap_Secrets.queue > 0 then
            if Tap_CanPost() and Tap_ValidWebhook(Tap_Options.WebhookURL) then
                local pet = table.remove(Tap_Secrets.queue, 1)
                local ok = Tap_SendSecret(pet)
                if not ok then
                    table.insert(Tap_Secrets.queue, 1, pet)
                    task.wait(2)
                end
            else
                task.wait(0.4)
            end
        else
            if not Tap_Options.SecretAnnounce and #Tap_Secrets.queue > 0 then
                Tap_Secrets.queue = {}
            end
            task.wait(0.5)
        end
    end
end)

task.spawn(function()
    while Tap_Running do
        Tap_Runs.Heartbeat:Wait()
        if Tap_Options.Fly then
            local hrp = Tap_GetHRP()
            local hum = Tap_GetHum()
            if hrp and hum then
                if Tap_Fly.hrp ~= hrp then Tap_StopFly() end
                if not Tap_Fly.bv then
                    hum.PlatformStand = true
                    local bv = Instance.new("BodyVelocity")
                    bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
                    bv.Velocity = Vector3.zero
                    bv.Parent = hrp
                    local bg = Instance.new("BodyGyro")
                    bg.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
                    bg.P = 1000
                    bg.Parent = hrp
                    Tap_Fly.bv, Tap_Fly.bg, Tap_Fly.hrp = bv, bg, hrp
                end
                local cam = Tap_Workspace.CurrentCamera
                local move = Vector3.zero
                if Tap_Input:IsKeyDown(Enum.KeyCode.W) then move += cam.CFrame.LookVector end
                if Tap_Input:IsKeyDown(Enum.KeyCode.S) then move -= cam.CFrame.LookVector end
                if Tap_Input:IsKeyDown(Enum.KeyCode.A) then move -= cam.CFrame.RightVector end
                if Tap_Input:IsKeyDown(Enum.KeyCode.D) then move += cam.CFrame.RightVector end
                if Tap_Input:IsKeyDown(Enum.KeyCode.Space) then move += Vector3.yAxis end
                if Tap_Input:IsKeyDown(Enum.KeyCode.LeftShift) then move -= Vector3.yAxis end
                Tap_Fly.bv.Velocity = move.Magnitude > 0 and move.Unit * Tap_Options.FlySpeed or Vector3.zero
                Tap_Fly.bg.CFrame = cam.CFrame
            end
        elseif Tap_Fly.bv then
            Tap_StopFly()
        end
    end
end)

local function Tap_Unload()
    Tap_Running = false
    Tap_Options.AutoTap = false
    Tap_Options.AutoHatch = false
    Tap_Options.AutoRebirth = false
    Tap_Options.AutoEquip = false
    Tap_Options.Fly = false
    Tap_Options.Noclip = false
    Tap_Options.InfJump = false
    Tap_Options.AntiAFK = false
    Tap_Options.WebhookEnabled = false
    Tap_Options.SecretAnnounce = false
    Tap_Options.TrashAuto = false
    Tap_Options.GoldenAuto = false
    Tap_Golden.waiting = nil
    Tap_Golden.busy = false
    for _, t in ipairs(Tap_Toggles) do pcall(function() t:Set(false, true) end) end
    Tap_StopHatch()
    Tap_StopFly()
    Tap_RestoreNoclip()
    local hum = Tap_GetHum()
    if hum then
        hum.WalkSpeed = 16
        hum.UseJumpPower = true
        hum.JumpPower = 50
        hum.PlatformStand = false
    end
    for _, c in ipairs(Tap_Lifespan) do pcall(function() c:Disconnect() end) end
    Tap_Lifespan = {}
    genv.TAP_UNLOAD = nil
    pcall(function()
        if Tap_Window.Destroy then Tap_Window:Destroy()
        elseif Tap_EZ.Destroy then Tap_EZ:Destroy() end
    end)
end
genv.TAP_UNLOAD = Tap_Unload

Tap_EZ:Notify({ Title = "Tap Simulator Hub", Content = "v" .. Tap_Version .. " loaded successfully", Style = "Success", Duration = 3 })