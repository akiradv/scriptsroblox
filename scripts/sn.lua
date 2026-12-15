local SN_Eazy = loadstring(game:HttpGet("https://raw.githubusercontent.com/akiradv/eazyuilib/refs/heads/main/eazyui.lua"))()
local SN_Version = "1.0.0"
local SN_UIVersion = SN_Eazy.Version

local SN_Collection = game:GetService("CollectionService")
local SN_Players = game:GetService("Players")
local SN_LP = SN_Players.LocalPlayer
local SN_Workspace = game:GetService("Workspace")
local SN_RS = game:GetService("ReplicatedStorage")
local SN_TeleportService = game:GetService("TeleportService")
local SN_VirtualUser = game:GetService("VirtualUser")
local SN_Http = game:GetService("HttpService")

if not game:IsLoaded() then game.Loaded:Wait() end

local SN_Env = _G
pcall(function()
    if type(getgenv) == "function" then
        local g = getgenv()
        if type(g) == "table" then SN_Env = g end
    end
end)

if type(SN_Env.SN_Cleanup) == "function" then pcall(SN_Env.SN_Cleanup) end

local SN_Shared = SN_Env.SN_Shared
if type(SN_Shared) ~= "table" then
    SN_Shared = { Bindings = {}, Drawings = {} }
    SN_Env.SN_Shared = SN_Shared
end
if type(SN_Shared.Bindings) ~= "table" then SN_Shared.Bindings = {} end
if type(SN_Shared.Drawings) ~= "table" then SN_Shared.Drawings = {} end

for _, connection in ipairs(SN_Shared.Bindings) do
    pcall(function() connection:Disconnect() end)
end
SN_Shared.Bindings = {}

if Drawing then
    for _, obj in ipairs(SN_Shared.Drawings) do
        pcall(function() obj:Remove() end)
    end
end
SN_Shared.Drawings = {}

local SN_Running = true
local SN_Connections = {}
local SN_Window

local function SN_Track(connection)
    table.insert(SN_Connections, connection)
    if type(SN_Shared.Bindings) == "table" then table.insert(SN_Shared.Bindings, connection) end
    return connection
end

local function SN_Notify(title, content, style, duration)
    task.defer(function()
        pcall(function()
            SN_Eazy:Notify({ Title = title, Content = content, Style = style or "Info", Duration = duration or 4 })
        end)
    end)
end

local SN_TierList = {
    "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Humanoid", "Secret",
    "Ancient", "Divine", "Ethereal", "Cosmic", "Eternal", "Infinite", "Mystery", "Scaled", "Event",
}

local SN_TierFallback = {
    Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6, Humanoid = 7,
    Secret = 8, Ancient = 9, Divine = 10, Ethereal = 11, Cosmic = 12, Eternal = 13,
    Infinite = 14, Mystery = 15, Scaled = 16, Event = 17,
}

local SN_Config = {
    AutoSnipe = false,
    TargetMode = "Farthest",
    Tiers = {
        "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Humanoid", "Secret",
        "Ancient", "Divine", "Ethereal", "Cosmic", "Eternal", "Infinite", "Mystery", "Scaled", "Event",
    },
    MysteryFirst = false,
    ShotDelay = 1.2,
    MaxScope = true,
    LuckySnipe = false,
    CatchNotify = true,
    RareAlert = false,
    AutoSell = false,
    SellTiers = {},
    SellKeepEquipped = true,
    SellMaxTier = 17,
    SellDelay = 20,
    AutoEquip = false,
    AutoRange = false,
    AutoUpgrade = false,
    AutoFarm = false,
    AutoFarmUpgrade = false,
    AutoGun = false,
    AntiAFK = true,
}

local SN_Remotes = SN_RS:WaitForChild("Remotes", 30)
local SN_HerdShoot = SN_Remotes and SN_Remotes:WaitForChild("HerdShoot", 30)
local SN_EggAction = SN_Remotes and SN_Remotes:WaitForChild("EggAction", 30)
local SN_ScopeUse = SN_Remotes and SN_Remotes:WaitForChild("ScopeUse", 30)
local SN_AfkBoost = SN_Remotes and SN_Remotes:WaitForChild("AfkBoost", 30)
local SN_AfkUpgrade = SN_Remotes and SN_Remotes:WaitForChild("AfkUpgrade", 30)
local SN_AfkLeave = SN_Remotes and SN_Remotes:WaitForChild("AfkLeave", 30)
local SN_FarmUpgrade = SN_Remotes and SN_Remotes:FindFirstChild("FarmUpgrade")
local SN_GunShopBuy = SN_Remotes and SN_Remotes:FindFirstChild("GunShopBuy")
local SN_GunShopEquip = SN_Remotes and SN_Remotes:FindFirstChild("GunShopEquip")

local SN_Eggs
local SN_AfkStation
local SN_ScopeReach
local SN_ScopeApi
local SN_Cutscene
local SN_HerdModule
local SN_FarmModule
local SN_GunShopModule
local SN_Inventory

pcall(function()
    local shared = SN_RS:WaitForChild("Shared", 20)
    if shared then
        local eggs = shared:WaitForChild("Eggs", 20)
        if eggs then SN_Eggs = require(eggs) end
        local station = shared:WaitForChild("AfkStation", 20)
        if station then SN_AfkStation = require(station) end
        local reach = shared:WaitForChild("ScopeReach", 20)
        if reach then SN_ScopeReach = require(reach) end
        local farm = shared:FindFirstChild("Farm")
        if farm then SN_FarmModule = require(farm) end
        local guns = shared:FindFirstChild("GunShop")
        if guns then SN_GunShopModule = require(guns) end
    end
    local client = SN_LP:WaitForChild("PlayerScripts", 20)
    local clientFolder = client and client:WaitForChild("Client", 20)
    local inventory = clientFolder and clientFolder:WaitForChild("Inventory", 20)
    if inventory then SN_Inventory = require(inventory) end
    local scope = clientFolder and clientFolder:FindFirstChild("Scope")
    if scope then SN_ScopeApi = require(scope) end
    local cutscene = clientFolder and clientFolder:FindFirstChild("ShotCutscene")
    if cutscene then SN_Cutscene = require(cutscene) end
end)

local SN_TierSet = {}
local SN_AnyTier = true

local function SN_RebuildTiers()
    SN_TierSet = {}
    for _, tier in ipairs(SN_Config.Tiers) do SN_TierSet[tier] = true end
    SN_AnyTier = next(SN_TierSet) == nil
end

SN_RebuildTiers()

local function SN_TierOf(name)
    if SN_Eggs then
        local ok, tier = pcall(SN_Eggs.tierOf, name)
        if ok and type(tier) == "string" then return tier end
    end
    return "Common"
end

local function SN_FormatMoney(value)
    local number = tonumber(value) or 0
    if number >= 1e12 then
        return string.format("%.2fT", number / 1e12)
    elseif number >= 1e9 then
        return string.format("%.2fB", number / 1e9)
    elseif number >= 1e6 then
        return string.format("%.2fM", number / 1e6)
    elseif number >= 1e3 then
        return string.format("%.1fK", number / 1e3)
    end
    return tostring(math.floor(number))
end

local function SN_RankOf(tier)
    if SN_Eggs and type(SN_Eggs.TierRank) == "table" then
        local rank = SN_Eggs.TierRank[tier]
        if type(rank) == "number" then return rank end
    end
    return SN_TierFallback[tier] or 1
end

local SN_Reject = {}
local SN_Pending = {}
local SN_NextShot = 0
local SN_NextSell = 0
local SN_NextEquip = 0
local SN_NextStation = 0
local SN_NextUpgrade = 0
local SN_NextFarmUpgrade = 0
local SN_NextGun = 0
local SN_TapQueue = {}
local SN_Alerted = {}
local SN_Caught = { count = 0, names = {} }

local function SN_Edge()
    if not SN_ScopeReach then return nil end
    local okZoom, zoom = pcall(SN_ScopeReach.zoomOf, SN_LP)
    if not okZoom or type(zoom) ~= "number" then return nil end
    local okEdge, edge = pcall(SN_ScopeReach.edge, zoom)
    if not okEdge or type(edge) ~= "number" then return nil end
    return edge
end

local function SN_HerdView()
    return SN_Workspace:FindFirstChild("HerdView")
end

local SN_Character
local SN_SellPad

local function SN_ZonePart()
    for _, part in ipairs(SN_Collection:GetTagged("ScopeZone")) do
        if part:IsA("BasePart") and part:IsDescendantOf(SN_Workspace) then return part end
    end
    return nil
end

local function SN_LinePoint()
    local part = SN_ZonePart()
    if not part then return nil, nil end
    if SN_ScopeReach and type(SN_ScopeReach.lineOf) == "function" then
        local ok, position, facing = pcall(SN_ScopeReach.lineOf, part)
        if ok and position then return position, facing end
    end
    return part.Position + Vector3.new(0, part.Size.Y / 2, 0), part.CFrame.LookVector
end

local function SN_OnLine()
    local part = SN_ZonePart()
    local _, hrp = SN_Character()
    if not part or not hrp then return false end
    local localPos = part.CFrame:PointToObjectSpace(hrp.Position)
    return math.abs(localPos.X) <= part.Size.X / 2 + 1
        and math.abs(localPos.Z) <= part.Size.Z / 2 + 2
        and localPos.Y > -2
end

local function SN_EnsureLine()
    local _, hrp = SN_Character()
    if not hrp then return false end
    if SN_OnLine() then return true end
    local position, facing = SN_LinePoint()
    if not position then return false end
    if facing and facing.Magnitude > 0.01 then
        hrp.CFrame = CFrame.lookAt(position + Vector3.new(0, 3, 0), position + facing + Vector3.new(0, 3, 0))
    else
        hrp.CFrame = CFrame.new(position + Vector3.new(0, 3, 0))
    end
    return true
end

local function SN_ClientModule(name)
    local scripts = SN_LP:FindFirstChild("PlayerScripts")
    local client = scripts and scripts:FindFirstChild("Client")
    local module = client and client:FindFirstChild(name)
    if not module then return nil end
    local ok, value = pcall(require, module)
    return ok and value or nil
end

local function SN_SharedModule(name)
    local shared = SN_RS:FindFirstChild("Shared")
    local module = shared and shared:FindFirstChild(name)
    if not module then return nil end
    local ok, value = pcall(require, module)
    return ok and value or nil
end

local function SN_CutscenePlaying()
    if not SN_Cutscene then SN_Cutscene = SN_ClientModule("ShotCutscene") end
    if not SN_Cutscene then return false end
    local ok, playing = pcall(SN_Cutscene.isPlaying)
    return ok and playing == true
end

local function SN_StandAtLine()
    local _, hrp = SN_Character()
    if not hrp then return false end
    local position, facing = SN_LinePoint()
    if not position then return false end
    if not facing or facing.Magnitude < 0.01 then facing = Vector3.new(0, 0, 1) end
    local spot = position - facing * 12 + Vector3.new(0, 3.5, 0)
    local offset = hrp.Position - spot
    if math.abs(offset.X) > 35 or math.abs(offset.Z) > 3 or math.abs(offset.Y) > 8 then
        if SN_LP:GetAttribute("AfkTraining") and SN_AfkLeave then
            pcall(function() SN_AfkLeave:FireServer() end)
            task.wait(0.5)
        end
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.CFrame = CFrame.lookAt(spot, spot + facing)
        task.wait(0.4)
    end
    return true
end
local function SN_TierAllowed(tier)
    return SN_AnyTier or SN_TierSet[tier] == true
end

local function SN_CanShoot(z)
    if SN_ScopeReach and type(SN_ScopeReach.canShoot) == "function" then
        local ok, result = pcall(SN_ScopeReach.canShoot, SN_LP, z)
        if ok then return result == true end
    end
    local edge = SN_Edge()
    return edge ~= nil and z < edge
end

local function SN_HerdList()
    local list = {}
    local view = SN_HerdView()
    if not view then return list end
    local edge = SN_Edge()
    if not edge then return list end
    local now = os.clock()
    local pending = {}
    for _, shot in ipairs(SN_Pending) do
        pending[shot.id] = true
    end
    for _, model in ipairs(view:GetChildren()) do
        if model:IsA("Model") then
            local id = model:GetAttribute("HerdId")
            local hitbox = model:FindFirstChild("Hitbox")
            if typeof(id) == "number" and hitbox and not pending[id] and not (SN_Reject[id] and SN_Reject[id] > now) then
                local ok, pivot = pcall(function() return model:GetPivot().Position end)
                if ok and pivot then
                    local tier = SN_TierOf(model.Name)
                    if SN_TierAllowed(tier) then
                        table.insert(list, {
                            id = id,
                            name = model.Name,
                            tier = tier,
                            rank = SN_RankOf(tier),
                            z = pivot.Z,
                            inReach = SN_CanShoot(pivot.Z),
                            model = model,
                            hitbox = hitbox,
                        })
                    end
                end
            end
        end
    end
    return list
end

local function SN_Pick(list)
    if #list == 0 then return nil end
    if SN_Config.MysteryFirst then
        local mystery = {}
        for _, herd in ipairs(list) do
            if herd.tier == "Mystery" then table.insert(mystery, herd) end
        end
        if #mystery > 0 then list = mystery end
    end
    local best = list[1]
    if SN_Config.TargetMode == "Nearest" then
        for _, herd in ipairs(list) do
            if herd.z < best.z then best = herd end
        end
    elseif SN_Config.TargetMode == "Rarest" then
        for _, herd in ipairs(list) do
            if herd.rank > best.rank or (herd.rank == best.rank and herd.z > best.z) then best = herd end
        end
    elseif SN_Config.TargetMode == "Random" then
        best = list[math.random(1, #list)]
    else
        for _, herd in ipairs(list) do
            if herd.z > best.z then best = herd end
        end
    end
    return best
end

local function SN_Lucky()
    if not SN_Config.LuckySnipe then return false end
    local owned = SN_LP:GetAttribute("LuckySnipes")
    return type(owned) == "number" and owned > 0
end

local function SN_KillCooldown(scale, mutation, mystery, dice, lucky)
    if not SN_HerdModule then SN_HerdModule = SN_SharedModule("Herd") end
    if SN_HerdModule and type(SN_HerdModule.killLockFor) == "function" then
        local ok, seconds = pcall(SN_HerdModule.killLockFor, false, dice, lucky, scale, mutation, mystery)
        if ok and type(seconds) == "number" and seconds == seconds and seconds > 0 and seconds < 60 then
            return seconds + 0.3
        end
    end
    if SN_HerdModule and type(SN_HerdModule.KillLock) == "number" then
        return SN_HerdModule.KillLock + 4
    end
    return 6
end

local function SN_Shot()
    if not SN_HerdShoot or not SN_Config.AutoSnipe then return false end
    local reachable = {}
    for _, herd in ipairs(SN_HerdList()) do
        if herd.inReach then table.insert(reachable, herd) end
    end
    local herd = SN_Pick(reachable)
    if not herd then return false end
    if not SN_StandAtLine() then return false end
    local ok = pcall(function() SN_HerdShoot:FireServer(herd.id, SN_Lucky()) end)
    if ok then
        table.insert(SN_Pending, { id = herd.id, model = herd.model, name = herd.name, tier = herd.tier, at = os.clock() })
    end
    return ok
end

local function SN_CheckReject()
    local now = os.clock()
    for index = #SN_Pending, 1, -1 do
        local shot = SN_Pending[index]
        if now - shot.at >= 1 then
            if shot.model and shot.model.Parent then
                SN_Reject[shot.id] = now + 15
            end
            table.remove(SN_Pending, index)
        end
    end
    for id, expiry in pairs(SN_Reject) do
        if expiry <= now then SN_Reject[id] = nil end
    end
end

local SN_GoneRun = 0
local SN_FarRun = 0
local SN_Paused = false
local SN_PauseUntil = 0

local function SN_DropPending(id)
    for index = #SN_Pending, 1, -1 do
        if SN_Pending[index].id == id then
            table.remove(SN_Pending, index)
        end
    end
end

local SN_HerdKill = SN_Remotes and SN_Remotes:FindFirstChild("HerdKill")
if SN_HerdKill then
    SN_Track(SN_HerdKill.OnClientEvent:Connect(function(id, userId, animal, scale, mutation, mystery, _, dice, lucky)
        if not SN_Running then return end
        if tonumber(userId) ~= SN_LP.UserId and userId ~= SN_LP.UserId then return end
        SN_DropPending(id)
        SN_GoneRun = 0
        SN_FarRun = 0
        SN_Caught.count = SN_Caught.count + 1
        table.insert(SN_Caught.names, tostring(animal or "Animal"))
        if #SN_Caught.names > 3 then table.remove(SN_Caught.names, 1) end
        local diceCount = type(dice) == "table" and #dice or (tonumber(dice) or 0)
        SN_NextShot = os.clock() + math.max(SN_KillCooldown(tonumber(scale) or 1, mutation, mystery == true, diceCount, lucky == true), SN_Config.ShotDelay)
        SN_NextEquip = 0
    end))
end

local SN_HerdRefused = SN_Remotes and SN_Remotes:FindFirstChild("HerdRefused")
if SN_HerdRefused then
    SN_Track(SN_HerdRefused.OnClientEvent:Connect(function(id, reason)
        if not SN_Running then return end
        if typeof(id) == "number" then SN_DropPending(id) end
        if reason == "Line" then
            SN_GoneRun = 0
            SN_FarRun = 0
            SN_EnsureLine()
        elseif reason == "Yours" then
            SN_GoneRun = 0
            if typeof(id) == "number" then SN_Reject[id] = os.clock() + 15 end
        elseif reason == "Far" then
            if typeof(id) == "number" then SN_Reject[id] = os.clock() + 15 end
            SN_FarRun = SN_FarRun + 1
            SN_GoneRun = 0
            SN_EnsureLine()
            if SN_FarRun >= 5 and not SN_Paused then
                SN_Paused = true
                SN_Pending = {}
                SN_PauseUntil = os.clock() + 60
                SN_Notify("Auto Snipe", "Shots kept landing out of range. Paused for 60s and re-aligned on the line.", "Warning", 8)
            end
        elseif reason == "Gone" then
            if typeof(id) == "number" then SN_Reject[id] = os.clock() + 15 end
            SN_GoneRun = SN_GoneRun + 1
            SN_FarRun = 0
            if SN_GoneRun >= 15 and not SN_Paused then
                SN_Paused = true
                SN_Pending = {}
                SN_PauseUntil = os.clock() + 30
                SN_Notify("Auto Snipe", "Other players kept taking the animals first. Pausing for 30s.", "Info", 6)
            end
        else
            SN_GoneRun = 0
            SN_FarRun = 0
        end
    end))
end

local SN_NextSellWarn = 0

local function SN_SellAll()
    if not SN_EggAction then return false end
    return pcall(function() SN_EggAction:FireServer("SellAll") end)
end

local function SN_PetWorth(pet)
    local worth = tonumber(pet.Sell) or 0
    if worth <= 0 then worth = tonumber(pet.Cash) or 0 end
    return worth
end

local function SN_InventoryPets()
    if SN_Inventory and type(SN_Inventory.state) == "table" and type(SN_Inventory.state.Pets) == "table" then
        return SN_Inventory.state.Pets
    end
    return nil
end

local function SN_SellPets(list)
    local sold = 0
    local value = 0
    for _, pet in ipairs(list) do
        if not SN_Running then break end
        local ok = pcall(function() SN_EggAction:FireServer("Sell", pet.Id) end)
        if ok then
            sold = sold + 1
            value = value + SN_PetWorth(pet)
        end
        task.wait(0.15)
    end
    return sold, value
end

local function SN_IsEquipped(pet)
    if pet.Equipped == true then return true end
    local equipped = SN_Inventory and type(SN_Inventory.state) == "table" and SN_Inventory.state.Equipped
    if type(equipped) == "table" then
        for _, entry in pairs(equipped) do
            if type(entry) == "table" then
                if entry.Id == pet.Id then return true end
            elseif entry == pet.Id then
                return true
            end
        end
    end
    return false
end

local function SN_SellByTier(tiers)
    if not SN_EggAction then return 0, 0 end
    local pets = SN_InventoryPets()
    if not pets then
        if os.clock() >= SN_NextSellWarn then
            SN_NextSellWarn = os.clock() + 15
            SN_Notify("Sell", "Inventory is not synced yet, try again in a moment.", "Warning", 4)
        end
        return 0, 0
    end
    local chosen = {}
    for _, pet in pairs(pets) do
        if type(pet.Id) == "number" and not pet.Limited then
            local keep = SN_Config.SellKeepEquipped and SN_IsEquipped(pet)
            local tier = SN_TierOf(pet.Animal)
            local rank = SN_RankOf(tier)
            if not keep and rank <= SN_Config.SellMaxTier and tiers[tier] then
                table.insert(chosen, pet)
            end
        end
    end
    if #chosen == 0 then return 0, 0 end
    table.sort(chosen, function(a, b)
        return SN_PetWorth(a) < SN_PetWorth(b)
    end)
    local sold, value = SN_SellPets(chosen)
    return sold, value
end

local function SN_EquipBest()
    if not SN_EggAction then return false end
    local pets = SN_InventoryPets()
    local limit = SN_Inventory and SN_Inventory.state and tonumber(SN_Inventory.state.MaxEquipped) or 0
    if not pets or limit <= 0 then
        return pcall(function() SN_EggAction:FireServer("EquipBest") end)
    end
    local ranked = {}
    for _, pet in ipairs(pets) do
        if pet.Id then ranked[#ranked + 1] = pet end
    end
    table.sort(ranked, function(a, b)
        local ac = tonumber(a.Cash) or 0
        local bc = tonumber(b.Cash) or 0
        if ac ~= bc then return ac > bc end
        return tostring(a.Id) < tostring(b.Id)
    end)
    local keep = {}
    for index = 1, math.min(limit, #ranked) do
        keep[ranked[index].Id] = true
    end
    local changed = false
    for index = #ranked, 1, -1 do
        local pet = ranked[index]
        if pet.Equipped == true and not keep[pet.Id] then
            pcall(function() SN_EggAction:FireServer("Unequip", pet.Id) end)
            changed = true
            task.wait(0.15)
        end
    end
    for _, pet in ipairs(ranked) do
        if keep[pet.Id] and pet.Equipped ~= true then
            pcall(function() SN_EggAction:FireServer("Equip", pet.Id) end)
            changed = true
            task.wait(0.15)
        end
    end
    return changed
end

SN_Character = function()
    local character = SN_LP.Character
    if not character then return nil end
    local hrp = character:FindFirstChild("HumanoidRootPart")
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if hrp and humanoid and humanoid.Health > 0 then return character, hrp, humanoid end
    return nil
end

local function SN_Teleport(position)
    local _, hrp = SN_Character()
    if not hrp then return false end
    hrp.CFrame = CFrame.new(position)
    return true
end


local function SN_SpawnPart(name)
    local spawn = SN_Workspace:FindFirstChild("Spawn")
    return spawn and spawn:FindFirstChild(name)
end

SN_SellPad = function()
    local shop = SN_SpawnPart("SellShop")
    return shop and shop:FindFirstChild("SellPad")
end

local function SN_GunShopModel()
    return SN_SpawnPart("GunShop")
end

local function SN_ScopeLinePos()
    local position = SN_LinePoint()
    if position then return position + Vector3.new(0, 3, 0) end
    local line = SN_SpawnPart("ScopeLine")
    if line then return line:GetPivot().Position + Vector3.new(0, 4, 0) end
    return nil
end

local function SN_Station()
    local stations = SN_Workspace:FindFirstChild("AfkStations")
    return stations and stations:FindFirstChild(tostring(SN_LP.UserId))
end

local function SN_StationZone()
    local station = SN_Station()
    return station and station:FindFirstChild("Zone")
end

local function SN_StationFace()
    local station = SN_Station()
    if not station then return nil end
    local mannequin = station:FindFirstChild("Mannequin")
    local dummy = mannequin and mannequin:FindFirstChild("Dummy")
    return dummy
end

local function SN_StationSpot()
    local zone = SN_StationZone()
    if not zone then return nil end
    local base = zone:GetPivot()
    local face = SN_StationFace()
    if face then
        local target = face:GetPivot().Position
        local flat = Vector3.new(target.X, base.Position.Y, target.Z)
        local offset = flat - base.Position
        if offset.Magnitude > 0.05 then
            return CFrame.lookAt(base.Position, flat)
        end
    end
    return base
end

local function SN_EnterZone(spot)
    if not spot then return false end
    local character, hrp, humanoid = SN_Character()
    if not character or not hrp then return false end
    if SN_LP:GetAttribute("AfkTraining") then return true end
    local lift = Vector3.new(0, humanoid.HipHeight + hrp.Size.Y / 2, 0)
    local back = spot * CFrame.new(0, 0, 9) + lift
    character:PivotTo(back)
    hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
    local start = os.clock()
    while os.clock() - start < 4 do
        if SN_LP:GetAttribute("AfkTraining") then return true end
        local delta = spot.Position - hrp.Position
        delta = Vector3.new(delta.X, 0, delta.Z)
        if delta.Magnitude > 0.6 then
            hrp.AssemblyLinearVelocity = delta.Unit * 16
        end
        task.wait()
    end
    return SN_LP:GetAttribute("AfkTraining") and true or false
end

local function SN_GoStation(faceDummy)
    local spot = SN_StationSpot()
    if not spot then
        SN_Notify("Training", "Your training station is not spawned yet.", "Error", 4)
        return false
    end
    if SN_EnterZone(spot) then return true end
    local character, hrp, humanoid = SN_Character()
    if not character or not hrp then return false end
    local lift = Vector3.new(0, humanoid.HipHeight + hrp.Size.Y / 2, 0)
    character:PivotTo(CFrame.lookAt(spot.Position, spot.Position + spot.LookVector) + lift)
    hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
    return true
end

local function SN_GoSell()
    local pad = SN_SellPad()
    if not pad then
        SN_Notify("Teleport", "Sell pad not found.", "Error", 4)
        return
    end
    SN_Teleport(pad.Position + Vector3.new(0, 3, 0))
end

local function SN_GoGun()
    local shop = SN_GunShopModel()
    if not shop then
        SN_Notify("Teleport", "Gun shop not found.", "Error", 4)
        return
    end
    SN_Teleport(shop:GetPivot().Position + Vector3.new(0, 5, 0))
end

local function SN_GoLine()
    if SN_EnsureLine() then return end
    local position = SN_ScopeLinePos()
    if position then
        SN_Teleport(position)
        return
    end
    SN_Notify("Teleport", "Shooting line not found.", "Error", 4)
end

local function SN_GoSpawn()
    local spawn = SN_Workspace:FindFirstChild("Spawn")
    local part = spawn and spawn:FindFirstChild("SpawnLocation")
    if not part then
        SN_Notify("Teleport", "Spawn not found.", "Error", 4)
        return
    end
    SN_Teleport(part.Position + Vector3.new(0, 4, 0))
end

local function SN_StationLevel()
    if SN_AfkStation and type(SN_AfkStation.level) == "function" then
        local ok, level = pcall(SN_AfkStation.level, SN_LP)
        if ok and type(level) == "number" then return level end
    end
    local attr = SN_LP:GetAttribute("AfkTargetLevel")
    return type(attr) == "number" and attr or 1
end

local function SN_StationNext()
    if not SN_AfkStation then return nil end
    local ok, nextLevel = pcall(SN_AfkStation.after, SN_StationLevel())
    if ok and type(nextLevel) == "table" then return nextLevel end
    return nil
end

local function SN_UpgradeStation(quiet)
    if not SN_AfkUpgrade then
        if not quiet then SN_Notify("Training", "Upgrade remote not found.", "Error", 4) end
        return false
    end
    local nextLevel = SN_StationNext()
    local money = SN_LP:GetAttribute("Money")
    if nextLevel and type(money) == "number" and money < (nextLevel.Price or 0) then
        if not quiet then SN_Notify("Training", "Not enough money for " .. tostring(nextLevel.Name) .. ".", "Warning", 3) end
        return false
    end
    local ok = pcall(function() SN_AfkUpgrade:FireServer() end)
    if ok and not quiet and nextLevel then
        SN_Notify("Training", "Upgrading to " .. tostring(nextLevel.Name) .. ".", "Success", 3)
    end
    return ok
end

local function SN_LeaveTraining(waitFor)
    if SN_AfkLeave then pcall(function() SN_AfkLeave:FireServer() end) end
    SN_TapQueue = {}
    if waitFor then
        local start = os.clock()
        while SN_LP:GetAttribute("AfkTraining") and os.clock() - start < 2 do
            task.wait()
        end
    end
end

local function SN_StationGui()
    local gui = SN_LP:FindFirstChild("PlayerGui")
    local stationGui = gui and gui:FindFirstChild("AfkStation")
    if stationGui and stationGui:IsA("ScreenGui") then return stationGui end
    return nil
end

local function SN_TapButtons(list)
    local found = {}
    for _, child in ipairs(list) do
        if child.Name == "Tap" then
            local button = child:FindFirstChild("Button")
            if button and button:IsA("TextButton") and button.Active ~= false then
                table.insert(found, button)
            end
        end
    end
    return found
end

local function SN_TapCenter(button)
    local inset = 0
    pcall(function()
        local guiService = game:GetService("GuiService")
        local topLeft = guiService:GetGuiInset()
        inset = topLeft and topLeft.Y or 0
    end)
    local position = button.AbsolutePosition + button.AbsoluteSize / 2
    return math.floor(position.X + 0.5), math.floor(position.Y + inset + 0.5)
end

local function SN_CollectTaps()
    local gui = SN_StationGui()
    if not gui then return end
    for _, button in ipairs(SN_TapButtons(gui:GetChildren())) do
        local known = false
        for _, queued in ipairs(SN_TapQueue) do
            if queued.button == button then
                known = true
                break
            end
        end
        if not known then
            table.insert(SN_TapQueue, { button = button, at = os.clock() })
        end
    end
end

local function SN_PressTap(button)
    local fired = false
    local activated = button.Activated
    pcall(function()
        if type(firesignal) == "function" then
            firesignal(activated)
            fired = true
        end
    end)
    if not fired then
        pcall(function()
            local connections = type(getconnections) == "function" and getconnections(activated)
            if connections then
                for _, connection in ipairs(connections) do
                    if connection.Enabled and type(connection.Fire) == "function" then
                        connection:Fire()
                        fired = true
                    end
                end
            end
        end)
    end
    if not fired and type(mousemoveabs) == "function" and type(mouse1click) == "function" then
        local x, y = SN_TapCenter(button)
        pcall(mousemoveabs, x, y)
        task.wait()
        pcall(mouse1click)
        fired = true
    end
    if not fired and SN_AfkBoost then
        pcall(function() SN_AfkBoost:FireServer() end)
    end
    return fired
end

local function SN_ProcessTaps()
    if #SN_TapQueue == 0 then return end
    local remaining = {}
    for _, item in ipairs(SN_TapQueue) do
        local button = item.button
        if button.Parent and button.Visible and os.clock() - item.at < 1.5 then
            if not item.pressed then
                item.pressed = true
                SN_PressTap(button)
            end
            table.insert(remaining, item)
        end
    end
    SN_TapQueue = remaining
end

local function SN_TapStep()
    SN_CollectTaps()
    SN_ProcessTaps()
end

local function SN_MyFarm()
    local farms = SN_Workspace:FindFirstChild("Farms")
    if not farms then return nil end
    for _, fence in ipairs(farms:GetChildren()) do
        if fence:GetAttribute("Owner") == SN_LP.UserId then return fence end
    end
    return nil
end

local function SN_FarmPoint()
    local farm = SN_MyFarm()
    if not farm then return nil end
    local areaSize = farm:GetAttribute("AreaSize")
    local height = type(areaSize) == "Vector3" and areaSize.Y or 4
    return farm:GetPivot().Position + Vector3.new(0, height + 3, 0)
end

local function SN_GoFarm()
    local point = SN_FarmPoint()
    if not point then
        SN_Notify("Farm", "Your fence is not spawned yet.", "Error", 4)
        return
    end
    SN_Teleport(point)
end

local function SN_FarmLevel()
    local farm = SN_MyFarm()
    if not farm then return nil, nil end
    return farm:GetAttribute("Level") or 1, farm:GetAttribute("MaxLevel") or 1
end

local function SN_FarmPrice(level)
    if SN_FarmModule and type(SN_FarmModule.Prices) == "table" then
        local price = SN_FarmModule.Prices[level + 1]
        if type(price) == "number" then return price end
    end
    return nil
end

local function SN_UpgradeFarm(quiet)
    if not SN_FarmUpgrade then
        if not quiet then SN_Notify("Farm", "Farm upgrade remote not found.", "Error", 4) end
        return false
    end
    local farm = SN_MyFarm()
    if not farm then
        if not quiet then SN_Notify("Farm", "Your fence is not spawned yet.", "Error", 4) end
        return false
    end
    local level, maxLevel = SN_FarmLevel()
    if level >= maxLevel then
        if not quiet then SN_Notify("Farm", "Your fence is already at max level.", "Info", 3) end
        return false
    end
    local price = SN_FarmPrice(level)
    local money = SN_LP:GetAttribute("Money")
    if price and type(money) == "number" and money < price then
        if not quiet then SN_Notify("Farm", "Not enough money for the next fence level.", "Warning", 3) end
        return false
    end
    local ok = pcall(function() SN_FarmUpgrade:FireServer() end)
    if ok and not quiet then
        SN_Notify("Farm", "Fence upgrade sent.", "Success", 3)
    end
    return ok
end

local function SN_Guns()
    if not SN_GunShopModule then return nil end
    local source = SN_GunShopModule.ById
    if type(source) ~= "table" then source = SN_GunShopModule.Guns end
    if type(source) ~= "table" then return nil end
    local list = {}
    for _, gun in pairs(source) do
        if type(gun) == "table" and type(gun.Id) == "number" and type(gun.Order) == "number" then
            table.insert(list, gun)
        end
    end
    table.sort(list, function(a, b) return a.Order < b.Order end)
    return list
end

local function SN_GunById(id)
    if not SN_GunShopModule or type(SN_GunShopModule.ById) ~= "table" then return nil end
    local gun = SN_GunShopModule.ById[id]
    if type(gun) == "table" and type(gun.Order) == "number" then return gun end
    return nil
end

local function SN_GunPrice(gun)
    if not gun then return nil end
    if type(gun.Price) == "number" then return gun.Price end
    if SN_GunShopModule and type(SN_GunShopModule.price) == "function" then
        local ok, price = pcall(SN_GunShopModule.price, SN_LP, gun)
        if ok and type(price) == "number" then return price end
    end
    return nil
end

local function SN_OwnedGuns()
    local owned = {}
    local raw = SN_LP:GetAttribute("OwnedGuns")
    if type(raw) == "string" then
        for piece in string.gmatch(raw, "%d+") do
            owned[tonumber(piece)] = true
        end
    elseif type(SN_GunShopModule) == "table" and type(SN_GunShopModule.owned) == "function" then
        local ok, list = pcall(SN_GunShopModule.owned, SN_LP)
        if ok and type(list) == "table" then
            for key, value in pairs(list) do
                if type(key) == "number" then owned[key] = true end
                if type(value) == "number" then owned[value] = true end
            end
        end
    end
    return owned
end

local function SN_BestOwnedGun()
    local owned = SN_OwnedGuns()
    local best = nil
    for _, gun in ipairs(SN_Guns() or {}) do
        if owned[gun.Id] and (not best or gun.Order > best.Order) then best = gun end
    end
    return best
end

local function SN_NextGunItem()
    local owned = SN_OwnedGuns()
    local current = SN_GunById(SN_LP:GetAttribute("GunId"))
    local bestOwned = SN_BestOwnedGun()
    local baseline = math.max(current and current.Order or 0, bestOwned and bestOwned.Order or 0)
    for _, gun in ipairs(SN_Guns() or {}) do
        if gun.Order > baseline and not owned[gun.Id] then return gun end
    end
    return nil
end

local function SN_GunPad()
    if not SN_GunShopModule then return nil end
    local tag = SN_GunShopModule.PadTag
    if type(tag) ~= "string" then return nil end
    for _, part in ipairs(SN_Collection:GetTagged(tag)) do
        if part:IsA("BasePart") and part:IsDescendantOf(SN_Workspace) then return part end
    end
    return nil
end

local function SN_GoGunPad()
    local pad = SN_GunPad()
    if not pad then
        SN_Notify("Gun", "Gun shop pad not found.", "Error", 4)
        return false
    end
    local character, hrp, humanoid = SN_Character()
    if not character or not hrp then return false end
    local reach = tonumber(SN_GunShopModule and SN_GunShopModule.ServerReach) or 20
    if (hrp.Position - pad.Position).Magnitude > reach - 3 then
        local spot = pad.CFrame + Vector3.new(0, pad.Size.Y / 2, 0)
        character:PivotTo(spot + Vector3.new(0, humanoid.HipHeight + hrp.Size.Y / 2, 0))
        hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
        task.wait(0.4)
    end
    return true
end

local function SN_BuyNextGun(quiet)
    if not SN_GunShopBuy then
        if not quiet then SN_Notify("Gun", "Gun shop remote not found.", "Error", 4) end
        return false
    end
    local gun = SN_NextGunItem()
    if not gun then
        if not quiet then SN_Notify("Gun", "No higher gun left in the shop.", "Info", 3) end
        return false
    end
    local price = SN_GunPrice(gun) or 0
    local money = SN_LP:GetAttribute("Money") or 0
    if money < price then
        if not quiet then
            local missing = price - money
            SN_Notify(
                "Not enough money",
                "You need $" .. SN_FormatMoney(missing) .. " more to buy " .. tostring(gun.Name) .. ".",
                "Warning",
                5
            )
        end
        return false
    end
    SN_GoGunPad()
    local ok = pcall(function() SN_GunShopBuy:FireServer(gun.Id) end)
    if not ok then
        if not quiet then SN_Notify("Gun", "Gun purchase failed.", "Error", 4) end
        return false
    end
    if not quiet then
        SN_Notify("Gun", "Bought " .. tostring(gun.Name) .. " for $" .. SN_FormatMoney(price) .. ".", "Success", 4)
    end
    task.wait(1)
    if SN_GunShopEquip then
        pcall(function() SN_GunShopEquip:FireServer(gun.Id) end)
        if not quiet then SN_Notify("Gun", "Equipped " .. tostring(gun.Name) .. ".", "Success", 3) end
    end
    return true
end

local function SN_EquipBestGun(quiet)
    if not SN_GunShopEquip then
        if not quiet then SN_Notify("Gun", "Gun equip remote not found.", "Error", 4) end
        return false
    end
    local best = SN_BestOwnedGun()
    if not best then
        if not quiet then SN_Notify("Gun", "You do not own a gun yet.", "Info", 3) end
        return false
    end
    if best.Id == SN_LP:GetAttribute("GunId") then
        if not quiet then SN_Notify("Gun", tostring(best.Name) .. " is already equipped.", "Info", 3) end
        return false
    end
    SN_GoGunPad()
    local ok = pcall(function() SN_GunShopEquip:FireServer(best.Id) end)
    if ok and not quiet then SN_Notify("Gun", "Equipped " .. tostring(best.Name) .. ".", "Success", 3) end
    return ok
end

local function SN_ReportCatches()
    if not SN_Config.CatchNotify or SN_Caught.count == 0 then
        SN_Caught.count = 0
        SN_Caught.names = {}
        return
    end
    local names = table.concat(SN_Caught.names, ", ")
    local count = SN_Caught.count
    SN_Caught.count = 0
    SN_Caught.names = {}
    SN_Notify("Catch", count .. " caught: " .. names, "Success", 3)
end

local function SN_RareAlert(list, edge)
    if not SN_Config.RareAlert then return end
    local now = os.clock()
    for _, herd in ipairs(list) do
        if herd.rank >= 5 and (edge == nil or herd.z < edge) then
            local expiry = SN_Alerted[herd.id]
            if not expiry or expiry <= now then
                SN_Alerted[herd.id] = now + 30
                SN_Notify("Rare Animal", herd.name .. " (" .. herd.tier .. ") is in reach.", "Info", 4)
            end
        end
    end
    for id, expiry in pairs(SN_Alerted) do
        if expiry <= now then SN_Alerted[id] = nil end
    end
end

local function SN_ServerHop()
    local placeId = game.PlaceId
    local jobId = game.JobId
    local ok, result = pcall(function()
        local url = "https://games.roblox.com/v1/games/" .. placeId .. "/servers/Public?sortOrder=Asc&limit=100"
        return SN_Http:JSONDecode(game:HttpGet(url))
    end)
    if ok and type(result) == "table" and type(result.data) == "table" then
        for _, server in ipairs(result.data) do
            if type(server) == "table" and type(server.id) == "string" and server.id ~= jobId then
                local playing = tonumber(server.playing) or 0
                local capacity = tonumber(server.maxPlayers) or math.huge
                if playing < capacity then
                    SN_Notify("Server", "Joining the smallest server...", "Info", 2)
                    pcall(function()
                        SN_TeleportService:TeleportToPlaceInstance(placeId, server.id, SN_LP)
                    end)
                    return
                end
            end
        end
    end
    SN_Notify("Server", "No public server found, rejoining this one.", "Warning", 3)
    pcall(function() SN_TeleportService:TeleportToPlaceInstance(placeId, jobId, SN_LP) end)
end

local function SN_Unload()
    if not SN_Running then return end
    SN_Running = false
    SN_Config.AutoSnipe = false
    SN_Config.AutoSell = false
    SN_Config.AutoRange = false
    SN_Config.AutoFarm = false
    SN_Config.AutoGun = false
    SN_TapQueue = {}
    for _, connection in ipairs(SN_Connections) do
        pcall(function() connection:Disconnect() end)
    end
    SN_Connections = {}
    SN_Shared.Bindings = {}
    if Drawing then
        for _, obj in ipairs(SN_Shared.Drawings) do
            pcall(function() obj:Remove() end)
        end
    end
    SN_Shared.Drawings = {}
    SN_Env.SN_Cleanup = nil
    SN_Env.SN_Unload = nil
    SN_Notify("Snipe For Animals", "Unloaded.", "Success", 3)
    if SN_Window then
        task.delay(0.4, function() pcall(function() SN_Window:Destroy() end) end)
    end
end

local SN_SnipeGeneration = 0
local SN_SnipeHeartbeat = 0

local function SN_SnipeStep()
    if SN_Config.AutoSnipe and not SN_Config.AutoRange and SN_HerdShoot then
        SN_CheckReject()
        local now = os.clock()
        if SN_Paused and now >= SN_PauseUntil then SN_Paused = false end
        if now >= SN_NextShot and not SN_Paused then
            SN_NextShot = now + math.max(1, SN_Config.ShotDelay) + math.random() * 0.4
            pcall(SN_Shot)
        end
    else
        SN_Pending = {}
        SN_NextShot = 0
    end
end

local function SN_StartSnipeLoop()
    SN_SnipeGeneration = SN_SnipeGeneration + 1
    local generation = SN_SnipeGeneration
    task.spawn(function()
        while SN_Running and generation == SN_SnipeGeneration do
            SN_SnipeHeartbeat = os.clock()
            pcall(SN_SnipeStep)
            task.wait(0.05)
        end
    end)
end

SN_StartSnipeLoop()

task.spawn(function()
    while SN_Running do
        task.wait(5)
        if SN_Config.AutoSnipe and os.clock() - SN_SnipeHeartbeat > 15 then
            SN_StartSnipeLoop()
        end
    end
end)

task.spawn(function()
    while SN_Running do
        if SN_Config.AutoSnipe and SN_CutscenePlaying() and SN_Cutscene then
            pcall(SN_Cutscene.cancel)
            task.wait(0.15)
        else
            task.wait(0.25)
        end
    end
end)

task.spawn(function()
    while SN_Running do
        if SN_Config.AutoSnipe and not SN_Config.AutoRange and SN_Config.RareAlert then
            local edge = SN_Edge()
            SN_RareAlert(SN_HerdList(), edge)
        end
        task.wait(1)
    end
end)

task.spawn(function()
    while SN_Running do
        if SN_Config.AutoSell and SN_EggAction then
            local now = os.clock()
            if now >= SN_NextSell and not SN_LP:GetAttribute("AfkTraining") then
                SN_NextSell = now + SN_Config.SellDelay
                local set = {}
                for _, tier in ipairs(SN_Config.SellTiers or {}) do set[tier] = true end
                if next(set) ~= nil then
                    local sold, value = SN_SellByTier(set)
                    if sold > 0 then
                        SN_Notify("Sell", "Sold " .. sold .. " animals for $" .. SN_FormatMoney(value) .. ".", "Success", 3)
                    end
                else
                    SN_SellAll()
                end
            end
        else
            SN_NextSell = 0
        end
        if SN_Config.AutoEquip and SN_EggAction then
            local now = os.clock()
            if now >= SN_NextEquip then
                SN_NextEquip = now + 5
                pcall(SN_EquipBest)
            end
        else
            SN_NextEquip = 0
        end
        task.wait(0.5)
    end
end)

task.spawn(function()
    while SN_Running do
        if SN_Config.CatchNotify then SN_ReportCatches() end
        task.wait(2.5)
    end
end)

task.spawn(function()
    while SN_Running do
        if SN_Config.AutoRange then
            local now = os.clock()
            local training = SN_LP:GetAttribute("AfkTraining")
            local spot = SN_StationSpot()
            if spot and not training and now >= SN_NextStation then
                SN_NextStation = now + 2.5
                SN_EnterZone(spot)
            end
            pcall(SN_TapStep)
            if SN_Config.AutoUpgrade and now >= SN_NextUpgrade then
                SN_NextUpgrade = now + 3
                SN_UpgradeStation(true)
            end
        else
            SN_TapQueue = {}
            SN_NextStation = 0
        end
        task.wait(0.1)
    end
end)

task.spawn(function()
    while SN_Running do
        if SN_Config.AutoFarm then
            local point = SN_FarmPoint()
            if point then
                local _, hrp = SN_Character()
                if hrp and (hrp.Position - point).Magnitude > 40 then
                    SN_Teleport(point)
                end
            end
        end
        task.wait(2)
    end
end)

task.spawn(function()
    while SN_Running do
        if SN_Config.AutoFarmUpgrade and SN_FarmUpgrade then
            local now = os.clock()
            if now >= SN_NextFarmUpgrade then
                SN_NextFarmUpgrade = now + 3
                SN_UpgradeFarm(true)
            end
        else
            SN_NextFarmUpgrade = 0
        end
        task.wait(1)
    end
end)

task.spawn(function()
    while SN_Running do
        if SN_Config.AutoGun and SN_GunShopBuy then
            local now = os.clock()
            if now >= SN_NextGun then
                SN_NextGun = now + 4
                local best = SN_BestOwnedGun()
                local current = SN_GunById(SN_LP:GetAttribute("GunId"))
                if best and (not current or best.Order > current.Order) then
                    SN_EquipBestGun(true)
                else
                    SN_BuyNextGun(true)
                end
            end
        else
            SN_NextGun = 0
        end
        task.wait(1)
    end
end)

SN_Track(SN_LP.Idled:Connect(function()
    if not SN_Running or not SN_Config.AntiAFK then return end
    pcall(function()
        SN_VirtualUser:CaptureController()
        SN_VirtualUser:ClickButton2(Vector2.new())
    end)
end))

SN_Window = SN_Eazy:CreateWindow({
    Name = "Snipe For Animals Hub",
    SubTitle = "by AkiraDev",
    Size = UDim2.fromOffset(580, 460),
    MinimizeKey = Enum.KeyCode.RightShift,
    ConfigId = "SN_Hub_v1",
    AutoLoad = true,
    NotifyPosition = "BottomRight",
    LoadingTitle = "Snipe For Animals Hub",
    LoadingSubtitle = "Loading Snipe For Animals Hub...",
    LoadingDuration = 1.2,
    Discord = { Enabled = true, Invite = "2ksQSAnnW6" },
})

if type(SN_Window) ~= "table" or type(SN_Window.AddTab) ~= "function" then
    SN_Notify("Snipe For Animals Hub", "UI failed to open.", "Error", 8)
    return
end

SN_Tabs = {
    Main = SN_Window:AddTab({ Title = "Main", Icon = "house" }),
    Hunt = SN_Window:AddTab({ Title = "Hunt", Icon = "target" }),
    Range = SN_Window:AddTab({ Title = "Range", Icon = "crosshair" }),
    Farm = SN_Window:AddTab({ Title = "Farm", Icon = "warehouse" }),
    World = SN_Window:AddTab({ Title = "World", Icon = "navigation" }),
    Server = SN_Window:AddTab({ Title = "Server", Icon = "globe" }),
    Settings = SN_Window:AddTab({ Title = "Settings", Icon = "settings" }),
    Credits = SN_Window:AddTab({ Title = "Credits", Icon = "info" }),
}

local SN_AutoSnipeToggle
local SN_AutoRangeToggle

SN_Tabs.Main:AddSection({ Title = "information" })
SN_Tabs.Main:AddParagraph({
    Title = "Version Info",
    Content = "Script: v" .. SN_Version .. "\nUI Library: Eazy UI " .. tostring(SN_UIVersion) .. "\nDeveloper: AkiraDev\nGitHub: github.com/akiradv",
})

SN_Tabs.Main:AddSection({ Title = "community" })
SN_Tabs.Main:AddButton({
    Title = "Join Discord",
    Description = "Copy the invite link to join the server",
    ButtonText = "Copy Link",
    Callback = function()
        local link = "https://discord.gg/9VE4PXFDSg"
        local ok = pcall(function() setclipboard(link) end)
        if ok then
            SN_Notify("Community", "Copied: discord.gg/9VE4PXFDSg", "Success", 5)
        else
            SN_Notify("Community", "Could not copy. Join: discord.gg/9VE4PXFDSg", "Warning", 6)
        end
    end,
})

SN_Tabs.Main:AddSection({ Title = "quick actions" })
SN_Tabs.Main:AddButton({
    Title = "Sell Animals",
    Description = "Sells every sellable animal in your backpack",
    ButtonText = "Sell",
    Callback = function()
        if SN_SellAll() then
            SN_Notify("Sell", "Sell All sent.", "Success", 3)
        else
            SN_Notify("Sell", "Sell remote not found.", "Error", 4)
        end
    end,
})
SN_Tabs.Main:AddButton({
    Title = "Go To Shooting Line",
    Description = "Puts you back on the scope pad",
    ButtonText = "Go",
    Callback = SN_GoLine,
})
SN_Tabs.Main:AddButton({
    Title = "Go To Training Station",
    Description = "Teleports to your scarecrow",
    ButtonText = "Go",
    Callback = SN_GoStation,
})
SN_Tabs.Main:AddButton({
    Title = "Go To My Fence",
    Description = "Teleports to your fence",
    ButtonText = "Go",
    Callback = SN_GoFarm,
})

SN_Tabs.Hunt:AddSection({ Title = "auto snipe" })
SN_AutoSnipeToggle = SN_Tabs.Hunt:AddToggle({
    Title = "Auto Snipe",
    Description = "Shoots every chosen animal inside your scope reach",
    Flag = "SN_AutoSnipe",
    Default = SN_Config.AutoSnipe,
    Callback = function(state)
        SN_Config.AutoSnipe = state
        SN_NextShot = 0
        SN_Pending = {}
        SN_GoneRun = 0
        SN_FarRun = 0
        if state then
            if SN_AutoRangeToggle and SN_AutoRangeToggle.Value then
                SN_AutoRangeToggle:Set(false)
                SN_Notify("Auto Snipe", "Auto Range turned off so Auto Snipe can run.", "Info", 4)
                local leaveStart = os.clock()
                while SN_LP:GetAttribute("AfkTraining") and os.clock() - leaveStart < 2 do
                    task.wait()
                end
            end
            SN_Paused = false
            SN_PauseUntil = 0
            SN_EnsureLine()
        elseif SN_CutscenePlaying() then
            task.spawn(function()
                local deadline = os.clock() + 2
                while SN_Running and os.clock() < deadline do
                    if SN_CutscenePlaying() and SN_Cutscene then pcall(SN_Cutscene.cancel) end
                    task.wait(0.15)
                end
            end)
        end
    end,
})
SN_Tabs.Hunt:AddDropdown({
    Title = "Target Priority",
    Description = "Which animal to shoot first",
    Values = { "Farthest", "Nearest", "Rarest", "Random" },
    Default = SN_Config.TargetMode,
    Flag = "SN_TargetMode",
    Callback = function(value)
        SN_Config.TargetMode = value
    end,
})
SN_Tabs.Hunt:AddDropdown({
    Title = "Only Tiers",
    Description = "Animals that Auto Snipe is allowed to shoot",
    Multi = true,
    Values = SN_TierList,
    Default = SN_Config.Tiers,
    Flag = "SN_Tiers",
    Callback = function(list)
        SN_Config.Tiers = list
        SN_RebuildTiers()
    end,
})
SN_Tabs.Hunt:AddToggle({
    Title = "Mystery First",
    Description = "Always tries Mystery animals before anything else",
    Flag = "SN_MysteryFirst",
    Default = SN_Config.MysteryFirst,
    Callback = function(state)
        SN_Config.MysteryFirst = state
    end,
})
SN_Tabs.Hunt:AddSlider({
    Title = "Shot Delay",
    Description = "Seconds between shots. Keep it slow to avoid the server rate limit",
    Min = 1,
    Max = 4,
    Default = SN_Config.ShotDelay,
    Step = 0.05,
    Flag = "SN_ShotDelay",
    Callback = function(value)
        SN_Config.ShotDelay = math.max(1, value)
    end,
})
SN_Tabs.Hunt:AddToggle({
    Title = "Catch Notify",
    Description = "Reports animals that were successfully caught",
    Flag = "SN_CatchNotify",
    Default = SN_Config.CatchNotify,
    Callback = function(state)
        SN_Config.CatchNotify = state
    end,
})
SN_Tabs.Hunt:AddToggle({
    Title = "Rare Alert",
    Description = "Warns you when a Legendary or better animal is in reach",
    Flag = "SN_RareAlert",
    Default = SN_Config.RareAlert,
    Callback = function(state)
        SN_Config.RareAlert = state
        SN_Alerted = {}
    end,
})

SN_Tabs.Hunt:AddSection({ Title = "sniping" })
SN_Tabs.Hunt:AddToggle({
    Title = "Use Lucky Snipes",
    Description = "Spends owned Lucky Snipes on each shot",
    Flag = "SN_LuckySnipe",
    Default = SN_Config.LuckySnipe,
    Callback = function(state)
        SN_Config.LuckySnipe = state
    end,
})
SN_Tabs.Hunt:AddToggle({
    Title = "Max Scope Power",
    Description = "Sets the scope power slider to max when enabled so shots reach the full band",
    Flag = "SN_MaxScope",
    Default = SN_Config.MaxScope,
    Callback = function(state)
        SN_Config.MaxScope = state
        if state and SN_ScopeUse then
            pcall(function() SN_ScopeUse:FireServer(1) end)
        end
    end,
})
SN_Tabs.Hunt:AddSection({ Title = "economy" })
SN_Tabs.Hunt:AddToggle({
    Title = "Auto Equip Best",
    Description = "Equips your best pets every few seconds",
    Flag = "SN_AutoEquip",
    Default = SN_Config.AutoEquip,
    Callback = function(state)
        SN_Config.AutoEquip = state
        SN_NextEquip = 0
    end,
})
SN_Tabs.Hunt:AddToggle({
    Title = "Auto Sell",
    Description = "Sells your animals on a timer",
    Flag = "SN_AutoSell",
    Default = SN_Config.AutoSell,
    Callback = function(state)
        SN_Config.AutoSell = state
        SN_NextSell = 0
    end,
})
SN_Tabs.Hunt:AddSlider({
    Title = "Sell Delay",
    Description = "Seconds between automatic sells",
    Min = 5,
    Max = 120,
    Default = SN_Config.SellDelay,
    Step = 5,
    Flag = "SN_SellDelay",
    Callback = function(value)
        SN_Config.SellDelay = value
    end,
})
SN_Tabs.Hunt:AddDropdown({
    Title = "Sell These Tiers",
    Description = "Only these tiers get sold, empty means everything",
    Multi = true,
    Values = SN_TierList,
    Default = SN_Config.SellTiers,
    Flag = "SN_SellTiers",
    Callback = function(list)
        SN_Config.SellTiers = list or {}
    end,
})
SN_Tabs.Hunt:AddToggle({
    Title = "Keep Equipped",
    Description = "Never sells a pet you have equipped, turn off to sell equipped ones too",
    Flag = "SN_SellKeepEquipped",
    Default = SN_Config.SellKeepEquipped,
    Callback = function(state)
        SN_Config.SellKeepEquipped = state
    end,
})
SN_Tabs.Hunt:AddDropdown({
    Title = "Sell Up To Tier",
    Description = "Anything rarer than this is always kept",
    Values = SN_TierList,
    Default = "Event",
    Flag = "SN_SellMaxTier",
    Callback = function(value)
        SN_Config.SellMaxTier = SN_RankOf(value)
    end,
})
SN_Tabs.Hunt:AddButton({
    Title = "Sell Chosen Tiers Now",
    Description = "Sells the selected tiers straight from your backpack",
    ButtonText = "Sell",
    Callback = function()
        local set = {}
        for _, tier in ipairs(SN_Config.SellTiers or {}) do set[tier] = true end
        if next(set) == nil then
            SN_Notify("Sell", "Pick the tiers you want to sell first.", "Warning", 3)
            return
        end
        local sold, value = SN_SellByTier(set)
        if sold > 0 then
            SN_Notify("Sell", "Sold " .. sold .. " animals for $" .. SN_FormatMoney(value) .. ".", "Success", 4)
        else
            SN_Notify("Sell", "Nothing to sell for those tiers.", "Info", 3)
        end
    end,
})

SN_Tabs.Range:AddSection({ Title = "training" })
SN_AutoRangeToggle = SN_Tabs.Range:AddToggle({
    Title = "Auto Range",
    Description = "Stays at your scarecrow and taps the x2 prompts to raise your reach",
    Flag = "SN_AutoRange",
    Default = SN_Config.AutoRange,
    Callback = function(state)
        SN_Config.AutoRange = state
        SN_TapQueue = {}
        SN_NextStation = 0
        if state then
            if SN_AutoSnipeToggle and SN_AutoSnipeToggle.Value then
                SN_AutoSnipeToggle:Set(false)
                SN_Notify("Auto Range", "Auto Snipe turned off while Auto Range is active.", "Info", 4)
            end
            if SN_LP:GetAttribute("AfkTraining") then
                SN_LeaveTraining(true)
                task.wait(0.1)
            end
            SN_GoStation(true)
        else
            SN_LeaveTraining(false)
        end
    end,
})
SN_Tabs.Range:AddToggle({
    Title = "Auto Upgrade Station",
    Description = "Buys the next training level whenever you can afford it",
    Flag = "SN_AutoUpgrade",
    Default = SN_Config.AutoUpgrade,
    Callback = function(state)
        SN_Config.AutoUpgrade = state
        SN_NextUpgrade = 0
    end,
})
SN_Tabs.Range:AddButton({
    Title = "Upgrade Station",
    Description = "Buys the next training level once",
    ButtonText = "Upgrade",
    Callback = function()
        SN_UpgradeStation(false)
    end,
})
SN_Tabs.Range:AddButton({
    Title = "Leave Training",
    Description = "Stops training and returns you to the spawn",
    ButtonText = "Leave",
    Callback = function()
        SN_LeaveTraining()
        SN_NextStation = 0
        SN_GoSpawn()
    end,
})

SN_Tabs.Farm:AddSection({ Title = "fence" })
SN_Tabs.Farm:AddToggle({
    Title = "Auto Upgrade Fence",
    Description = "Buys the next fence level whenever you can afford it, like the station upgrade",
    Flag = "SN_AutoFarmUpgrade",
    Default = SN_Config.AutoFarmUpgrade,
    Callback = function(state)
        SN_Config.AutoFarmUpgrade = state
        SN_NextFarmUpgrade = 0
    end,
})
SN_Tabs.Farm:AddButton({
    Title = "Upgrade Fence",
    Description = "Buys the next fence level once",
    ButtonText = "Upgrade",
    Callback = function()
        SN_UpgradeFarm(false)
    end,
})
SN_Tabs.Farm:AddButton({
    Title = "Go To My Fence",
    Description = "Teleports to your fence",
    ButtonText = "Go",
    Callback = SN_GoFarm,
})

SN_Tabs.Farm:AddSection({ Title = "gun" })
SN_Tabs.Farm:AddToggle({
    Title = "Auto Buy Gun",
    Description = "Buys the next gun after the one you have, then equips it",
    Flag = "SN_AutoGun",
    Default = SN_Config.AutoGun,
    Callback = function(state)
        SN_Config.AutoGun = state
        SN_NextGun = 0
    end,
})
SN_Tabs.Farm:AddButton({
    Title = "Buy Next Gun",
    Description = "Buys the next gun once",
    ButtonText = "Buy",
    Callback = function()
        SN_BuyNextGun(false)
    end,
})
SN_Tabs.Farm:AddButton({
    Title = "Equip Best Gun",
    Description = "Equips the strongest gun you already own",
    ButtonText = "Equip",
    Callback = function()
        SN_EquipBestGun(false)
    end,
})

SN_Tabs.World:AddSection({ Title = "teleports" })
SN_Tabs.World:AddButton({
    Title = "Sell Shop",
    Description = "Teleports to the sell pad",
    ButtonText = "Go",
    Callback = SN_GoSell,
})
SN_Tabs.World:AddButton({
    Title = "Gun Shop",
    Description = "Teleports to the gun shop",
    ButtonText = "Go",
    Callback = SN_GoGun,
})
SN_Tabs.World:AddButton({
    Title = "Training Station",
    Description = "Teleports to your scarecrow",
    ButtonText = "Go",
    Callback = SN_GoStation,
})
SN_Tabs.World:AddButton({
    Title = "My Fence",
    Description = "Teleports to your fence",
    ButtonText = "Go",
    Callback = SN_GoFarm,
})
SN_Tabs.World:AddButton({
    Title = "Shooting Line",
    Description = "Teleports to the scope line",
    ButtonText = "Go",
    Callback = SN_GoLine,
})
SN_Tabs.World:AddButton({
    Title = "Spawn",
    Description = "Teleports back to spawn",
    ButtonText = "Go",
    Callback = SN_GoSpawn,
})

SN_Tabs.Server:AddSection({ Title = "utility" })
SN_Tabs.Server:AddToggle({
    Title = "Anti-AFK",
    Description = "Prevents you from being kicked for being AFK",
    Flag = "SN_AntiAFK",
    Default = SN_Config.AntiAFK,
    Callback = function(state)
        SN_Config.AntiAFK = state
    end,
})

SN_Tabs.Server:AddSection({ Title = "server" })
SN_Tabs.Server:AddButton({
    Title = "Rejoin Server",
    Description = "Reconnects to this server",
    ButtonText = "Rejoin",
    Callback = function()
        SN_Notify("Server", "Reconnecting to the same server...", "Info", 2)
        task.delay(0.4, function()
            pcall(function()
                SN_TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, SN_LP)
            end)
        end)
    end,
})
SN_Tabs.Server:AddButton({
    Title = "Server Hop",
    Description = "Joins the smallest available server",
    ButtonText = "Hop",
    Callback = SN_ServerHop,
})

SN_Tabs.Settings:AddSection({ Title = "misc" })
SN_Tabs.Settings:AddButton({
    Title = "Unload",
    Description = "Stops every feature and closes the hub",
    ButtonText = "Unload",
    Callback = SN_Unload,
})
SN_Window:BuildConfigSection(SN_Tabs.Settings)

SN_Tabs.Credits:AddSection({ Title = "credits" })
SN_Tabs.Credits:AddParagraph({
    Title = "Development",
    Content = "Developer: AkiraDev\nGitHub: github.com/akiradv\nDiscord: discord.gg/2ksQSAnnW6\n\nUI Library: Eazy UI " .. tostring(SN_UIVersion) .. " by AkiraDev",
})

SN_Env.SN_Cleanup = SN_Unload
SN_Env.SN_Unload = SN_Unload

if SN_Config.MaxScope and SN_ScopeUse then
    task.defer(function()
        pcall(function() SN_ScopeUse:FireServer(1) end)
    end)
end

SN_Notify("Snipe For Animals Hub", "v" .. SN_Version .. " loaded successfully", "Success", 3)