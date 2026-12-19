local CF_Eazy = loadstring(game:HttpGet("https://raw.githubusercontent.com/akiradv/eazyuilib/refs/heads/main/eazyui.lua"))()
local CF_Version = "1.0.0"
local CF_UIVersion = CF_Eazy.Version

local CF_Players = game:GetService("Players")
local CF_CollectionService = game:GetService("CollectionService")
local CF_ReplicatedStorage = game:GetService("ReplicatedStorage")
local CF_Workspace = game:GetService("Workspace")
local CF_TeleportService = game:GetService("TeleportService")
local CF_VirtualUser = game:GetService("VirtualUser")
local CF_HttpService = game:GetService("HttpService")
local CF_LocalPlayer = CF_Players.LocalPlayer

if not game:IsLoaded() then game.Loaded:Wait() end

local CF_Env = _G
pcall(function()
    if type(getgenv) == "function" then
        local g = getgenv()
        if type(g) == "table" then CF_Env = g end
    end
end)

if type(CF_Env.CF_HubCleanup) == "function" then pcall(CF_Env.CF_HubCleanup) end

local CF_Shared = CF_Env.CF_HubShared
if type(CF_Shared) ~= "table" then
    CF_Shared = { Bindings = {} }
    CF_Env.CF_HubShared = CF_Shared
end
if type(CF_Shared.Bindings) ~= "table" then CF_Shared.Bindings = {} end

if type(CF_Shared.Bindings) == "table" then
    for _, connection in ipairs(CF_Shared.Bindings) do
        pcall(function() connection:Disconnect() end)
    end
end
CF_Shared.Bindings = {}

local CF_Remotes = CF_ReplicatedStorage:WaitForChild("Remotes", 30)
if not CF_Remotes then
    warn("[Cookie Factory Hub] Remotes folder not found.")
    return
end

local CF_Placed = CF_Remotes:WaitForChild("Placed", 30)
local CF_Buy = CF_Remotes:WaitForChild("Buy", 30)
local CF_Expand = CF_Remotes:WaitForChild("Expand", 30)
local CF_ExpandFinished = CF_Remotes:WaitForChild("ExpandFinished", 30)
local CF_RebirthRemote = CF_Remotes:WaitForChild("Rebirth", 20)
local CF_GetOfflineCash = CF_Remotes:WaitForChild("GetOfflineCash", 20)
local CF_ClaimOfflineCash = CF_Remotes:WaitForChild("ClaimOfflineCash", 20)
local CF_Reward = CF_Remotes:WaitForChild("Reward", 20)

if not (CF_Placed and CF_Buy) then
    warn("[Cookie Factory Hub] Required remotes not found.")
    return
end

local CF_CookieRarity
local CF_General
pcall(function()
    local modules = CF_ReplicatedStorage:WaitForChild("Modules", 20)
    local rarity = modules and modules:WaitForChild("CookieRarity", 20)
    if rarity then CF_CookieRarity = require(rarity) end
    local general = modules and modules:FindFirstChild("General")
    if general then CF_General = require(general) end
end)

local CF_Running = true
local CF_Busy = false
local CF_Connections = {}
local CF_Window

local CF_Tools = CF_CollectionService

local CF_Track = function(connection)
    table.insert(CF_Connections, connection)
    table.insert(CF_Shared.Bindings, connection)
    return connection
end

local function CF_Notify(title, content, style, duration)
    task.defer(function()
        pcall(function()
            CF_Eazy:Notify({ Title = title, Content = content, Style = style or "Info", Duration = duration or 4 })
        end)
    end)
end

local function CF_GetBase()
    local bases = CF_Workspace:FindFirstChild("Bases")
    return bases and bases:FindFirstChild(CF_LocalPlayer.Name)
end

local function CF_AreasFolder()
    local base = CF_GetBase()
    local factory = base and base:FindFirstChild("Factory")
    return factory and factory:FindFirstChild("Areas")
end

local function CF_Money()
    local stats = CF_LocalPlayer:FindFirstChild("stats")
    local money = stats and stats:FindFirstChild("Money")
    return money and money.Value or 0
end

local function CF_Humanoid()
    local character = CF_LocalPlayer.Character
    return character and character:FindFirstChildOfClass("Humanoid")
end

local function CF_HumanoidRoot()
    local character = CF_LocalPlayer.Character
    return character and character:FindFirstChild("HumanoidRootPart")
end

local function CF_CharacterWorking()
    local character = CF_LocalPlayer.Character
    return character ~= nil and character:GetAttribute("Working") == true
end

local function CF_AreaNumbers()
    local list = {}
    local areas = CF_AreasFolder()
    if not areas then return list end
    for _, area in ipairs(areas:GetChildren()) do
        local number = tonumber(area.Name)
        if number and area:FindFirstChild("Conveyor") then list[#list + 1] = number end
    end
    table.sort(list)
    return list
end

local function CF_LastArea()
    local list = CF_AreaNumbers()
    return list[#list]
end

local function CF_CumMoney()
    local stats = CF_LocalPlayer:FindFirstChild("stats")
    local value = stats and stats:FindFirstChild("CumMoney")
    return value and value.Value or 0
end

local function CF_Investors()
    local stats = CF_LocalPlayer:FindFirstChild("stats")
    local value = stats and stats:FindFirstChild("Investors")
    return value and value.Value or 0
end

local function CF_InvestorsGain()
    local investors = CF_Investors()
    local multiplier = CF_LocalPlayer:GetAttribute("RebirthMaster") and 2 or 1
    return math.max(0, math.round(multiplier * CF_CumMoney() / (150000000 * (investors / 5 + 1))))
end

local CF_Activity = "Idle"
local function CF_SetActivity(text)
    CF_Activity = text
end

local CF_CPMCache = { Value = 0, At = 0 }
local function CF_CPM()
    local now = os.clock()
    if now - CF_CPMCache.At < 2 then return CF_CPMCache.Value end
    CF_CPMCache.At = now
    if CF_General and type(CF_General.CalculateCPM) == "function" then
        local ok, value = pcall(function() return CF_General.CalculateCPM(CF_LocalPlayer) end)
        if ok and type(value) == "number" then CF_CPMCache.Value = value end
    end
    return CF_CPMCache.Value
end

local function CF_TableSpeed()
    local base = CF_GetBase()
    local factory = base and base:FindFirstChild("Factory")
    local tableFolder = factory and factory:FindFirstChild("Table")
    return tableFolder and tonumber(tableFolder:GetAttribute("CustomerSpeed")) or 1
end

local function CF_CashMulti()
    if CF_General and type(CF_General.GetCashMulti) == "function" then
        local ok, value = pcall(function() return CF_General.GetCashMulti(CF_LocalPlayer) end)
        if ok and type(value) == "number" then return value end
    end
    return 1
end

local function CF_ConveyorForArea(areaNumber)
    if not areaNumber then return nil end
    local areas = CF_AreasFolder()
    local area = areas and areas:FindFirstChild(tostring(areaNumber))
    return area and area:FindFirstChild("Conveyor")
end

local function CF_StageModelCount(conveyor)
    local stages = conveyor and conveyor:FindFirstChild("Stages")
    if not stages then return 0 end
    local count = 0
    for _, stage in ipairs(stages:GetChildren()) do
        if stage:FindFirstChildOfClass("Model") then count = count + 1 end
    end
    return count
end

local function CF_AreaCPM(areaNumber, tableSpeed, cashMulti)
    local conveyor = CF_ConveyorForArea(areaNumber)
    if not conveyor then return 0, 0 end
    local baseValue = tonumber(conveyor:GetAttribute("BaseValue")) or 0
    local valueMulti = tonumber(conveyor:GetAttribute("ValueMulti")) or 1
    local speedMulti = tonumber(conveyor:GetAttribute("SpeedMulti")) or 1
    local restocker = tonumber(conveyor:GetAttribute("RestockerSpeed")) or 1
    local stageFactor = 1 + 0.5 * CF_StageModelCount(conveyor)
    local speedFactor = math.max(0.1, speedMulti / 2 + restocker / 2)
    local customerFactor = 1 + (tableSpeed or 1) / 2
    local cpm = baseValue * valueMulti * stageFactor * customerFactor * speedFactor * 0.5 * (cashMulti or 1)
    return cpm, speedFactor
end

local CF_Config = {
    AutoFarm = true,
    AutoDough = true,
    AutoCounter = true,
    AutoUpgrades = true,
    AutoPurchase = true,
    AutoExpand = true,
    AutoStages = false,
    AutoRebirth = false,
    AutoOffline = true,
    AutoIndex = true,
    AntiAFK = true,
    AutoMove = true,
    FarmDelay = 0.05,
    PlaceDelay = 0.05,
    DoughDelay = 2,
    UpgradeDelay = 0.2,
    PurchaseDelay = 1,
    ExpandDelay = 3,
    RebirthDelay = 10,
    RebirthGain = 1,
    UpgradeStrategy = "Smart",
    UpgradeReserve = 0,
    ExpandSave = 60,
    ScopeFarm = "All",
    ScopeDough = "All",
    ScopeBuy = "All",
    ScopePurchase = "All",
    AreaFarm = 1,
    AreaDough = 1,
    AreaBuy = 1,
    AreaPurchase = 1,
    UpgradeEnabled = {},
    UpgradeLimit = {},
}

local CF_UpgradeKeys = { "Value", "Speed", "RestockerSpeed", "CookieLimit", "CustomerSpeed" }
for _, key in ipairs(CF_UpgradeKeys) do
    if type(CF_Config.UpgradeEnabled[key]) ~= "boolean" then CF_Config.UpgradeEnabled[key] = true end
    if type(CF_Config.UpgradeLimit[key]) ~= "number" then CF_Config.UpgradeLimit[key] = 0 end
end

local CF_Saved = CF_Env.CF_Config
if type(CF_Saved) == "table" then
    for key, value in pairs(CF_Saved) do
        if key == "UpgradeEnabled" or key == "UpgradeLimit" then
            if type(value) == "table" then
                for subKey, subValue in pairs(value) do CF_Config[key][subKey] = subValue end
            end
        elseif CF_Config[key] ~= nil then
            CF_Config[key] = value
        end
    end
end
if CF_Config.UpgradeStrategy ~= "Smart" and CF_Config.UpgradeStrategy ~= "Cheapest" then
    CF_Config.UpgradeStrategy = "Smart"
end
CF_Config.UpgradeReserve = math.clamp(tonumber(CF_Config.UpgradeReserve) or 0, 0, 90)
CF_Config.ExpandSave = math.clamp(tonumber(CF_Config.ExpandSave) or 60, 0, 100)
CF_Config.RebirthGain = math.max(1, math.floor(tonumber(CF_Config.RebirthGain) or 1))
CF_Env.CF_Config = CF_Config

local CF_StatsData = {
    Collected = 0,
    Placed = 0,
    Upgrades = 0,
    Purchases = 0,
    Expansions = 0,
    Rebirths = 0,
    IndexRewards = 0,
    Earned = 0,
    Started = os.clock(),
    StartMoney = CF_Money(),
    LastMoney = CF_Money(),
}

local CF_Bought = {}
local CF_ToolFailures = setmetatable({}, { __mode = "k" })
local CF_CollectCooldown = setmetatable({}, { __mode = "k" })
local CF_DoughCooldown = setmetatable({}, { __mode = "k" })
local CF_LowDoughSince = setmetatable({}, { __mode = "k" })
local CF_StageCooldown = setmetatable({}, { __mode = "k" })
local CF_PurchaseCooldown = setmetatable({}, { __mode = "k" })

local function CF_ToolBlocked(tool)
    local failure = CF_ToolFailures[tool]
    if not failure then return false end
    if os.clock() - failure.Time > 5 then
        CF_ToolFailures[tool] = nil
        return false
    end
    return failure.Count >= 3
end

local function CF_RegisterToolFailure(tool)
    local failure = CF_ToolFailures[tool]
    if failure and os.clock() - failure.Time <= 5 then
        failure.Count = failure.Count + 1
    else
        CF_ToolFailures[tool] = { Count = 1, Time = os.clock() }
    end
end

local function CF_Scope(feature)
    local value = CF_Config["Scope" .. feature]
    if value ~= "All" and value ~= "Last" and value ~= "Specific" then value = "All" end
    return value
end

local function CF_SpecificArea(feature)
    return math.max(1, math.floor(tonumber(CF_Config["Area" .. feature]) or 1))
end

local function CF_ScopeAllows(areaNumber, feature)
    if areaNumber == nil then return true end
    local scope = CF_Scope(feature)
    if scope == "All" then return true end
    if scope == "Last" then return areaNumber == CF_LastArea() end
    return areaNumber == CF_SpecificArea(feature)
end

local function CF_AreaOf(instance)
    local areas = CF_AreasFolder()
    if not areas then return nil end
    local current = instance
    while current and current.Parent do
        if current.Parent == areas then return tonumber(current.Name) end
        current = current.Parent
    end
    return nil
end

local function CF_Conveyors(feature)
    local list = {}
    local areas = CF_AreasFolder()
    if not areas then return list end
    for _, area in ipairs(areas:GetChildren()) do
        local number = tonumber(area.Name)
        if number then
            local conveyor = area:FindFirstChild("Conveyor")
            if conveyor and CF_ScopeAllows(number, feature) then
                list[#list + 1] = conveyor
            end
        end
    end
    table.sort(list, function(a, b)
        return (tonumber(a.Parent and a.Parent.Name) or 0) < (tonumber(b.Parent and b.Parent.Name) or 0)
    end)
    return list
end

local function CF_FormatNumber(value)
    local suffixes = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }
    local number = tonumber(value) or 0
    local negative = number < 0
    number = math.abs(number)
    local suffix = 1
    while number >= 1000 and suffix < #suffixes do
        number = number / 1000
        suffix = suffix + 1
    end
    local formatted
    if suffix == 1 then
        formatted = string.format("%d", math.floor(number))
    elseif number >= 100 then
        formatted = string.format("%.0f", number)
    elseif number >= 10 then
        formatted = string.format("%.1f", number)
    else
        formatted = string.format("%.2f", number)
    end
    return (negative and "-" or "") .. formatted .. suffixes[suffix]
end

local function CF_MoveTo(part, height)
    if not CF_Config.AutoMove or not part or CF_CharacterWorking() then return false end
    local character = CF_LocalPlayer.Character
    local humanoid = CF_Humanoid()
    local root = CF_HumanoidRoot()
    if not (humanoid and root and humanoid.Health > 0) then return false end
    local target = part.Position + Vector3.new(0, height or 5, 0)
    if (root.Position - target).Magnitude < 6 then return false end
    pcall(function()
        if character then
            character:PivotTo(CFrame.new(target))
        else
            root.CFrame = CFrame.new(target)
        end
        root.AssemblyLinearVelocity = Vector3.new()
        root.AssemblyAngularVelocity = Vector3.new()
    end)
    task.wait(0.12)
    return true
end

local function CF_TriggerPrompt(prompt, approachPart, settle)
    if not prompt or not prompt.Parent or not prompt.Enabled then return false end
    if CF_CharacterWorking() then return false end
    local character = CF_LocalPlayer.Character
    local root = CF_HumanoidRoot()

    if approachPart and root and CF_Config.AutoMove then
        local target = approachPart.Position + Vector3.new(0, 3.5, 0)
        if (root.Position - target).Magnitude > 9 then
            pcall(function()
                if character then
                    character:PivotTo(CFrame.new(target))
                else
                    root.CFrame = CFrame.new(target)
                end
                root.AssemblyLinearVelocity = Vector3.new()
                root.AssemblyAngularVelocity = Vector3.new()
            end)
            task.wait(settle or 0.12)
        end
    end

    pcall(function() prompt.HoldDuration = 0 end)
    return (pcall(fireproximityprompt, prompt))
end

local function CF_FindTool(name)
    local character = CF_LocalPlayer.Character
    local tool = character and character:FindFirstChild(name)
    if tool and tool:IsA("Tool") then return tool, true end
    tool = CF_LocalPlayer.Backpack:FindFirstChild(name)
    if tool then return tool, false end
    return nil, false
end

local function CF_IsCookieTool(instance)
    return instance and instance:IsA("Tool") and CF_Tools:HasTag(instance, "Cookies")
end

local function CF_CookieTools()
    local list = {}
    local character = CF_LocalPlayer.Character
    if character then
        for _, child in ipairs(character:GetChildren()) do
            if CF_IsCookieTool(child) then list[#list + 1] = child end
        end
    end
    for _, child in ipairs(CF_LocalPlayer.Backpack:GetChildren()) do
        if CF_IsCookieTool(child) then list[#list + 1] = child end
    end
    return list
end

local function CF_BuildRarities(tool)
    local result = {}
    if not tool then return result end
    local entries = {}
    for _, child in ipairs(tool:GetChildren()) do
        local number = tonumber(child.Name)
        if number then entries[#entries + 1] = { Index = number, Part = child } end
    end
    table.sort(entries, function(a, b) return a.Index < b.Index end)
    for _, entry in ipairs(entries) do
        local value = false
        if CF_CookieRarity and type(CF_CookieRarity.Get) == "function" then
            local ok, rarity = pcall(function() return CF_CookieRarity.Get(entry.Part) end)
            if ok then value = rarity or false end
        end
        result[entry.Index] = value
    end
    return result
end

local function CF_TableTop()
    local base = CF_GetBase()
    local factory = base and base:FindFirstChild("Factory")
    local tableFolder = factory and factory:FindFirstChild("Table")
    local tableModel = tableFolder and tableFolder:FindFirstChild("TableModel")
    local top = tableModel and tableModel:FindFirstChild("Top")
    if top and top:IsA("BasePart") then return top end
    return nil
end

local CF_PlaceCursor = 0
local function CF_PlacementPosition(top)
    local columns, rows = 5, 3
    local slots = {}
    for row = 0, rows - 1 do
        for column = 0, columns - 1 do
            local x = (column / (columns - 1) - 0.5) * (top.Size.X * 0.72)
            local z = (row / (rows - 1) - 0.5) * (top.Size.Z * 0.66)
            local jitter = Vector3.new(math.random(-8, 8) / 100, 0, math.random(-8, 8) / 100)
            slots[#slots + 1] = (top.CFrame * CFrame.new(x, top.Size.Y / 2 + 0.2, z)).Position + jitter
        end
    end
    CF_PlaceCursor = (CF_PlaceCursor % #slots) + 1
    return slots[CF_PlaceCursor]
end

local function CF_EquipTool(humanoid, tool)
    if not tool or not tool.Parent then return false end
    if tool.Parent == CF_LocalPlayer.Character then return true end
    pcall(function() humanoid:EquipTool(tool) end)
    for _ = 1, 20 do
        if tool.Parent == CF_LocalPlayer.Character or not CF_Running then break end
        task.wait(0.03)
    end
    return tool.Parent == CF_LocalPlayer.Character
end

local function CF_ToolCookieCount(tool)
    if not tool then return 0 end
    local count = 0
    for _, child in ipairs(tool:GetChildren()) do
        if tonumber(child.Name) then count = count + 1 end
    end
    return count
end

local function CF_WaitPlaced(tool, beforeCount, timeout)
    local deadline = os.clock() + timeout
    while os.clock() < deadline do
        if not tool.Parent then return true end
        if tool.Parent == CF_LocalPlayer.Backpack then return true end
        if CF_ToolCookieCount(tool) < beforeCount then return true end
        if not CF_Running then return false end
        task.wait(0.02)
    end
    return not tool.Parent or tool.Parent == CF_LocalPlayer.Backpack or CF_ToolCookieCount(tool) < beforeCount
end

local function CF_PlaceCookie(tool)
    local humanoid = CF_Humanoid()
    local top = CF_TableTop()
    if not (humanoid and top and tool and tool.Parent) then return false end
    if CF_ToolBlocked(tool) then return false end

    if not CF_EquipTool(humanoid, tool) then
        CF_RegisterToolFailure(tool)
        return false
    end

    local rarities = CF_BuildRarities(tool)
    if next(rarities) == nil then
        CF_RegisterToolFailure(tool)
        return false
    end

    local beforeCount = CF_ToolCookieCount(tool)
    if beforeCount <= 0 then return false end

    CF_Placed:FireServer(top, CF_PlacementPosition(top), rarities)
    if CF_WaitPlaced(tool, beforeCount, 0.8) then
        CF_StatsData.Placed = CF_StatsData.Placed + 1
        return true
    end

    if tool.Parent then
        CF_Placed:FireServer(top, CF_PlacementPosition(top), rarities)
        if CF_WaitPlaced(tool, beforeCount, 1) then
            CF_StatsData.Placed = CF_StatsData.Placed + 1
            return true
        end
    end

    CF_RegisterToolFailure(tool)
    return false
end

local function CF_PlacePass()
    if CF_CharacterWorking() then return 0 end
    local placed = 0
    for _ = 1, 8 do
        if not CF_Running then break end
        local target
        for _, tool in ipairs(CF_CookieTools()) do
            if not CF_ToolBlocked(tool) then
                target = tool
                break
            end
        end
        if not target then break end
        CF_SetActivity("Placing cookies")
        if CF_PlaceCookie(target) then
            placed = placed + 1
        else
            task.wait(0.2)
        end
        task.wait(CF_Config.PlaceDelay)
    end
    return placed
end

local function CF_FinishedStackTotal(finished)
    local holder = finished and finished:FindFirstChild("StackHolder")
    if not holder then return 0, 0 end
    local total, stacks = 0, 0
    for _, stack in ipairs(holder:GetChildren()) do
        local amount = tonumber(stack:GetAttribute("Amount")) or 0
        if amount > 0 then
            total = total + amount
            stacks = stacks + 1
        end
    end
    return total, stacks
end

local function CF_CollectConveyor(conveyor)
    if CF_CharacterWorking() then return 0 end
    local finished = conveyor:FindFirstChild("Finished")
    if not finished then return 0 end
    local prompt = finished:FindFirstChild("ProximityPrompt")
    if not prompt or not prompt.Enabled then return 0 end
    local total = CF_FinishedStackTotal(finished)
    if total <= 0 then return 0 end
    local now = os.clock()
    if now - (CF_CollectCooldown[conveyor] or 0) < 0.4 then return 0 end
    CF_CollectCooldown[conveyor] = now
    CF_SetActivity("Collecting cookies (area " .. tostring(conveyor.Parent and conveyor.Parent.Name) .. ")")

    for attempt = 1, 2 do
        if not CF_Running then return 0 end
        if attempt == 1 then
            CF_TriggerPrompt(prompt, finished)
        else
            local root = CF_HumanoidRoot()
            if root then
                pcall(function()
                    root.CFrame = CFrame.new(finished.Position + Vector3.new(0, 3, 0))
                    root.AssemblyLinearVelocity = Vector3.new()
                    root.AssemblyAngularVelocity = Vector3.new()
                end)
            end
            task.wait(0.3)
            pcall(function() prompt.HoldDuration = 0 end)
            pcall(fireproximityprompt, prompt)
        end

        local deadline = os.clock() + (attempt == 1 and 0.9 or 1.4)
        while os.clock() < deadline do
            local remaining = CF_FinishedStackTotal(finished)
            if remaining < total then return total - remaining end
            if not CF_Running then return 0 end
            task.wait(0.05)
        end
    end
    return 0
end

local function CF_StageTimer(stage)
    local timer = stage:FindFirstChild("Timer")
    if not timer then return nil end
    local bar = timer:FindFirstChild("Frame") and timer.Frame:FindFirstChild("Frame")
    local label = timer:FindFirstChild("TextLabel")
    local elapsed = 0
    if label and type(label.Text) == "string" then
        elapsed = tonumber(string.match(label.Text, "([%d%.]+)")) or 0
    end
    local scale = bar and bar.Size and bar.Size.X.Scale or 0
    local remaining
    if timer.Enabled and scale > 0.02 and scale < 0.999 then
        local duration = elapsed / (1 - scale)
        remaining = math.max(0, duration - elapsed)
    end
    return timer, elapsed, remaining
end

local function CF_StageBusy(stage)
    local timer, _, remaining = CF_StageTimer(stage)
    if timer and timer.Enabled then return true, remaining end
    if stage:GetAttribute("Working") == true then return true, remaining end
    local worker = stage:FindFirstChild("Worker")
    if worker and worker:GetAttribute("Working") == true then return true end
    return false
end

local function CF_StageNeedsPlayer(stage)
    if stage:GetAttribute("Auto") == true then return false end
    if CF_StageBusy(stage) then return false end
    local prompt = stage:FindFirstChild("ProximityPrompt")
    if not prompt or not prompt.Enabled then return false end
    local cookie = stage:FindFirstChild("Cookie")
    if not cookie or #cookie:GetChildren() == 0 then return false end
    if os.clock() - (CF_StageCooldown[stage] or 0) < 0.4 then return false end
    return true, prompt
end

local function CF_WaitStageWork(stage, prompt, timeout)
    local timer = stage:FindFirstChild("Timer")
    local startDeadline = os.clock() + 0.9
    local started = false
    while os.clock() < startDeadline and CF_Running do
        if CF_CharacterWorking() or stage:GetAttribute("Working") == true
            or (timer and timer.Enabled) or prompt.Enabled == false then
            started = true
            break
        end
        task.wait(0.03)
    end
    if not started then return false end
    local deadline = os.clock() + (timeout or 10)
    while os.clock() < deadline and CF_Running do
        if not CF_CharacterWorking() and stage:GetAttribute("Working") ~= true
            and not (timer and timer.Enabled) then
            return true
        end
        task.wait(0.05)
    end
    return false
end

local function CF_BowlState(conveyor)
    local bowl = conveyor:FindFirstChild("Bowl")
    if not bowl then return nil end
    local fullness = tonumber(bowl:GetAttribute("Fullness")) or 0
    local limit = tonumber(bowl:GetAttribute("DoughLimit")) or 5
    return bowl, fullness, limit
end

local function CF_StagesPass()
    if CF_CharacterWorking() then return 0 end
    local started = 0
    for _, conveyor in ipairs(CF_Conveyors("Farm")) do
        if not CF_Running then break end
        local stages = conveyor:FindFirstChild("Stages")
        if stages then
            local list = stages:GetChildren()
            table.sort(list, function(a, b)
                return (tonumber(a.Name) or 0) < (tonumber(b.Name) or 0)
            end)

            for _, stage in ipairs(list) do
                if not CF_Running then break end
                if CF_CharacterWorking() then
                    local idleDeadline = os.clock() + 10
                    while CF_CharacterWorking() and os.clock() < idleDeadline and CF_Running do
                        task.wait(0.05)
                    end
                end
                if not CF_CharacterWorking() then
                    local needs, prompt = CF_StageNeedsPlayer(stage)
                    if needs then
                        CF_StageCooldown[stage] = os.clock()
                        CF_SetActivity("Stage " .. stage.Name .. " (area " .. tostring(conveyor.Parent and conveyor.Parent.Name) .. ")")
                        task.wait(0.04)
                        if CF_TriggerPrompt(prompt, stage) then
                            started = started + 1
                            CF_WaitStageWork(stage, prompt, 10)
                        end
                    end
                end
            end
        end
    end
    return started
end

local function CF_ActiveStageRemaining()
    local best
    for _, conveyor in ipairs(CF_Conveyors("Farm")) do
        local stages = conveyor:FindFirstChild("Stages")
        if stages then
            for _, stage in ipairs(stages:GetChildren()) do
                local timer, _, remaining = CF_StageTimer(stage)
                if timer and timer.Enabled then
                    local value = remaining or 0
                    if not best or value > best then best = value end
                elseif stage:GetAttribute("Working") == true and not best then
                    best = 0
                end
            end
        end
    end
    return best
end

local function CF_DoughPass()
    if CF_CharacterWorking() then return false end
    local humanoid = CF_Humanoid()
    if not humanoid then return false end
    local now = os.clock()
    local target, current, limit
    local retry = math.max(1, tonumber(CF_Config.DoughDelay) or 2)

    for _, conveyor in ipairs(CF_Conveyors("Dough")) do
        local bowl, fullness, max = CF_BowlState(conveyor)
        if bowl and fullness < max then
            CF_LowDoughSince[conveyor] = CF_LowDoughSince[conveyor] or now
            local dryFor = now - CF_LowDoughSince[conveyor]
            local restocker = conveyor:FindFirstChild("Restocker")
            local eligible
            if restocker then
                eligible = (fullness <= 0 and dryFor >= 2)
                    or (fullness <= 1 and dryFor >= 6)
                    or (fullness < max and dryFor >= 14)
            else
                eligible = true
            end
            if eligible and now - (CF_DoughCooldown[conveyor] or 0) >= retry then
                target, current, limit = conveyor, fullness, max
                break
            end
        else
            CF_LowDoughSince[conveyor] = nil
        end
    end
    if not target then return false end
    CF_DoughCooldown[target] = now
    CF_SetActivity("Filling dough (area " .. tostring(target.Parent and target.Parent.Name) .. ")")

    local bowl = target:FindFirstChild("Bowl")
    local bowlPart = bowl and bowl:FindFirstChild("BillboardPart")
    local bowlPrompt = bowlPart and bowlPart:FindFirstChild("ProximityPrompt")
    local crate = target:FindFirstChild("TakeDough")
    local takePrompt = crate and crate:FindFirstChild("ProximityPrompt")
    if not (bowl and bowlPart and bowlPrompt and takePrompt) then return false end

    local root = CF_HumanoidRoot()
    if CF_Config.AutoMove and root then
        local middle = (crate.Position + bowlPart.Position) / 2 + Vector3.new(0, 4, 0)
        if (root.Position - middle).Magnitude > 6 then
            pcall(function()
                root.CFrame = CFrame.new(middle)
                root.AssemblyLinearVelocity = Vector3.new()
                root.AssemblyAngularVelocity = Vector3.new()
            end)
            task.wait(0.18)
        end
    end

    local added = 0
    local needed = math.max(1, limit - current)
    local attempts = 0
    local maxAttempts = needed + 2

    while added < needed and attempts < maxAttempts do
        attempts = attempts + 1
        if not CF_Running then break end

        local dough = CF_FindTool("Dough")
        local amount = dough and tonumber(dough:GetAttribute("Amount"))
        if not dough or (amount and amount <= 0) then
            CF_TriggerPrompt(takePrompt, nil)
            local deadline = os.clock() + 0.6
            while os.clock() < deadline do
                dough = CF_FindTool("Dough")
                if dough or not CF_Running then break end
                task.wait(0.04)
            end
            if not dough then
                CF_TriggerPrompt(takePrompt, crate)
                deadline = os.clock() + 0.8
                while os.clock() < deadline do
                    dough = CF_FindTool("Dough")
                    if dough or not CF_Running then break end
                    task.wait(0.04)
                end
            end
        end
        if not dough then break end
        if dough.Parent ~= CF_LocalPlayer.Character and not CF_EquipTool(humanoid, dough) then break end

        local before = tonumber(bowl:GetAttribute("Fullness")) or 0
        if before >= limit then break end
        CF_TriggerPrompt(bowlPrompt, nil)
        local deadline = os.clock() + 0.85
        local increased = false
        while os.clock() < deadline do
            local value = tonumber(bowl:GetAttribute("Fullness")) or 0
            if value > before then
                increased = true
                break
            end
            if not CF_Running then break end
            task.wait(0.04)
        end
        if not increased then
            CF_TriggerPrompt(bowlPrompt, bowlPart)
            deadline = os.clock() + 0.85
            while os.clock() < deadline do
                if (tonumber(bowl:GetAttribute("Fullness")) or 0) > before then
                    increased = true
                    break
                end
                if not CF_Running then break end
                task.wait(0.04)
            end
        end
        if not increased then break end
        added = added + 1
        if (tonumber(bowl:GetAttribute("Fullness")) or 0) >= limit then break end
    end

    if added > 0 then
        CF_DoughCooldown[target] = os.clock()
        CF_LowDoughSince[target] = nil
    else
        CF_DoughCooldown[target] = os.clock() - 0.6
    end
    return added > 0
end

local function CF_FarmCycle()
    if CF_CharacterWorking() then return false end
    local worked = false
    if CF_Config.AutoFarm then
        for _, conveyor in ipairs(CF_Conveyors("Farm")) do
            if not CF_Running then break end
            local amount = CF_CollectConveyor(conveyor)
            if amount > 0 then
                CF_StatsData.Collected = CF_StatsData.Collected + amount
                worked = true
            end
        end
    end
    if CF_Config.AutoCounter then
        if CF_PlacePass() > 0 then worked = true end
    end
    if CF_Config.AutoDough then
        if CF_DoughPass() then worked = true end
    end
    if CF_Config.AutoStages then
        if CF_StagesPass() > 0 then worked = true end
    end
    if not worked then CF_SetActivity("Idle") end
    return worked
end

local function CF_UpgradeState()
    return {
        TableSpeed = CF_TableSpeed(),
        CashMulti = CF_CashMulti(),
        TotalCPM = CF_CPM(),
    }
end

local function CF_UpgradeValue(entry, state)
    local key = entry.Key
    local areaCPM, speedFactor = CF_AreaCPM(entry.Area, state.TableSpeed, state.CashMulti)
    local delta = 0
    if key == "CustomerSpeed" then
        local customerFactor = 1 + state.TableSpeed / 2
        delta = state.TotalCPM * (0.25 / customerFactor)
    elseif entry.Area then
        if key == "Value" then
            delta = areaCPM * 0.27
        elseif key == "Speed" or key == "RestockerSpeed" then
            delta = areaCPM * (0.25 / math.max(0.25, speedFactor))
        elseif key == "CookieLimit" then
            delta = areaCPM * 0.03
        else
            delta = areaCPM * 0.01
        end
    else
        delta = state.TotalCPM * 0.005
    end
    return delta
end

local function CF_UpgradeCandidates()
    local base = CF_GetBase()
    local entries = {}
    if not base then return entries end
    for _, button in ipairs(CF_Tools:GetTagged("Button")) do
        if button:IsDescendantOf(base) then
            local isUpgrade = button:FindFirstAncestor("UpgradeBoard") or button:FindFirstAncestor("TableUpgradeSign")
            local holder = button.Parent
            local key = holder and holder.Parent and holder.Parent.Name
            local cost = tonumber(button:GetAttribute("Cost"))
            local area = CF_AreaOf(button)
            if isUpgrade and holder and holder.Name ~= "Robux" and key and cost
                and not button:GetAttribute("Max")
                and CF_ScopeAllows(area, "Buy") then
                entries[#entries + 1] = { Button = button, Key = key, Cost = cost, Area = area }
            end
        end
    end

    local state = CF_UpgradeState()
    for _, entry in ipairs(entries) do
        entry.Value = CF_UpgradeValue(entry, state)
        entry.Score = entry.Cost > 0 and entry.Value / entry.Cost or 1e9
    end

    if CF_Config.UpgradeStrategy == "Cheapest" then
        table.sort(entries, function(a, b)
            if a.Cost ~= b.Cost then return a.Cost < b.Cost end
            return tostring(a.Key) < tostring(b.Key)
        end)
    else
        table.sort(entries, function(a, b)
            if a.Score ~= b.Score then return a.Score > b.Score end
            return a.Cost < b.Cost
        end)
    end
    return entries
end

local function CF_UpgradeEntryAllowed(entry)
    local enabled = CF_Config.UpgradeEnabled[entry.Key] ~= false
    local limit = tonumber(CF_Config.UpgradeLimit[entry.Key]) or 0
    local count = CF_Bought[entry.Key] or 0
    return enabled and (limit <= 0 or count < limit)
end

local function CF_NextExpansionCost()
    local base = CF_GetBase()
    if not base then return nil end
    local areas = CF_AreasFolder()
    if not areas then return nil end
    local best = nil
    for _, sign in ipairs(CF_Tools:GetTagged("ExpandSign")) do
        if sign:IsDescendantOf(base) and sign.Name == "ClickPart" then
            local model = sign.Parent
            local cost = tonumber(sign:GetAttribute("Cost"))
            local numeric = model and tonumber(model.Name)
            if cost and numeric and model.Name ~= "Rebirth" then
                local frontier = areas:FindFirstChild(tostring(numeric - 1)) ~= nil
                    and areas:FindFirstChild(tostring(numeric)) == nil
                if frontier and (not best or cost < best.Cost) then
                    best = { Cost = cost, Name = model.Name }
                end
            end
        end
    end
    return best
end

local function CF_UpgradeFloor(money)
    local reserve = math.clamp(tonumber(CF_Config.UpgradeReserve) or 0, 0, 90) / 100
    local floor = money * reserve
    if CF_Config.AutoExpand then
        local nextArea = CF_NextExpansionCost()
        if nextArea and money < nextArea.Cost and nextArea.Cost <= money * 3 then
            local keep = math.clamp(tonumber(CF_Config.ExpandSave) or 60, 0, 100) / 100
            floor = math.max(floor, math.min(nextArea.Cost * keep, money * 0.5))
        end
    end
    return floor
end

local function CF_UpgradePass()
    local base = CF_GetBase()
    if not base then return 0 end
    CF_SetActivity("Buying upgrades")
    local money = CF_Money()
    local entries = CF_UpgradeCandidates()
    local bought = 0
    local floor = CF_UpgradeFloor(money)

    for _, entry in ipairs(entries) do
        if not CF_Running or bought >= 25 then break end
        local button, key, cost = entry.Button, entry.Key, entry.Cost
        if button.Parent and button:IsDescendantOf(base) and CF_UpgradeEntryAllowed(entry)
            and money >= cost and (money - cost) >= floor then
            local ok, result = pcall(function() return CF_Buy:InvokeServer(button) end)
            if ok and result then
                local confirmed = false
                local deadline = os.clock() + 0.5
                while os.clock() < deadline do
                    local newCost = tonumber(button:GetAttribute("Cost"))
                    local newMoney = CF_Money()
                    if not button.Parent or button:GetAttribute("Max") == true
                        or (newCost and newCost ~= cost)
                        or newMoney <= money - cost * 0.9 then
                        confirmed = true
                        break
                    end
                    task.wait(0.05)
                end
                if confirmed then
                    CF_Bought[key] = (CF_Bought[key] or 0) + 1
                    CF_StatsData.Upgrades = CF_StatsData.Upgrades + 1
                    bought = bought + 1
                end
                money = CF_Money()
                task.wait(0.12)
            end
        end
    end
    return bought
end

local function CF_PurchasePass()
    local base = CF_GetBase()
    if not base then return 0 end
    CF_SetActivity("Buying factory items")
    local humanoid = CF_Humanoid()
    if not humanoid then return 0 end
    local root = CF_HumanoidRoot()
    local origin = root and root.CFrame
    local candidates = {}

    for _, part in ipairs(CF_Tools:GetTagged("FloorButton")) do
        if part:IsA("BasePart") and part:IsDescendantOf(base) then
            local model = part.Parent
            local cost = model and tonumber(model:GetAttribute("Cost"))
            local areaNumber = CF_AreaOf(part)
            if cost and CF_ScopeAllows(areaNumber, "Purchase")
                and part.CanTouch and part.Transparency < 0.9
                and os.clock() - (CF_PurchaseCooldown[model] or 0) >= 2
                and CF_Money() >= cost then
                candidates[#candidates + 1] = { Part = part, Model = model, Cost = cost, Area = areaNumber }
            end
        end
    end

    table.sort(candidates, function(a, b)
        if a.Cost ~= b.Cost then return a.Cost < b.Cost end
        if a.Area ~= b.Area then return (a.Area or 0) < (b.Area or 0) end
        return a.Model.Name < b.Model.Name
    end)

    local purchased = 0
    for _, entry in ipairs(candidates) do
        if not CF_Running then break end
        local part, model, areaNumber = entry.Part, entry.Model, entry.Area
        if part.Parent and part:IsDescendantOf(base) and part.CanTouch
            and CF_ScopeAllows(areaNumber, "Purchase") and CF_Money() >= entry.Cost then
            CF_MoveTo(part, 2)
            if root then
                pcall(function()
                    firetouchinterest(root, part, 0)
                    task.wait(0.05)
                    firetouchinterest(root, part, 1)
                end)

                local bought = false
                local before = entry.Cost
                local deadline = os.clock() + 0.45
                while os.clock() < deadline do
                    local newCost = model and tonumber(model:GetAttribute("Cost"))
                    if not part.Parent or not part.CanTouch or part.Transparency >= 0.9
                        or (newCost and newCost ~= before) then
                        bought = true
                        break
                    end
                    task.wait(0.05)
                end

                if bought then
                    purchased = purchased + 1
                    CF_StatsData.Purchases = CF_StatsData.Purchases + 1
                    task.wait(0.2)
                else
                    CF_PurchaseCooldown[model] = os.clock()
                end
            end
        end
    end

    if root and root.Parent and origin then
        pcall(function()
            root.CFrame = origin
            root.AssemblyLinearVelocity = Vector3.new()
            root.AssemblyAngularVelocity = Vector3.new()
        end)
    end
    return purchased
end

local function CF_ReplicateExpansion(sign, childName)
    local signModel = sign.Parent
    local signsFolder = signModel and signModel.Parent
    local areaModel = signsFolder and signsFolder.Parent
    local areas = areaModel and areaModel.Parent
    local positions = areaModel and areaModel:FindFirstChild("Positions")
    local position = positions and positions:FindFirstChild(childName)
    local templates = CF_ReplicatedStorage:FindFirstChild("Areas")
    local template = templates and templates:FindFirstChild(childName)
    if not (areas and position and template) then return false end

    local clone = template:Clone()
    clone.Name = "CF_ClientExpansion_" .. childName
    clone.Parent = areas
    clone:PivotTo(position.CFrame)

    local conveyor = clone:FindFirstChild("Conveyor")
    if conveyor then conveyor:Destroy() end
    local buttons = clone:FindFirstChild("PurchaseButtons")
    if buttons then buttons:Destroy() end

    local structure = clone:FindFirstChild("Structure")
    if structure then
        local sent = 0
        for _, part in ipairs(structure:GetDescendants()) do
            if part:IsA("BasePart") then
                CF_ExpandFinished:FireServer(childName, part.Name, part.CFrame)
                sent = sent + 1
                if sent % 25 == 0 then task.wait(0.05) end
            end
        end
    end
    CF_ExpandFinished:FireServer(childName, "Finished")
    task.delay(0.2, function() pcall(function() clone:Destroy() end) end)
    return true
end

local function CF_ExpandPass()
    local base = CF_GetBase()
    if not base then return false end
    local money = CF_Money()
    local areas = CF_AreasFolder()
    local candidates = {}

    for _, sign in ipairs(CF_Tools:GetTagged("ExpandSign")) do
        if sign:IsDescendantOf(base) and sign.Name == "ClickPart" then
            local model = sign.Parent
            local cost = tonumber(sign:GetAttribute("Cost"))
            local numeric = model and tonumber(model.Name)
            local frontier = true
            if numeric and areas then
                frontier = areas:FindFirstChild(tostring(numeric - 1)) ~= nil
                    and areas:FindFirstChild(tostring(numeric)) == nil
            end
            if model and model.Name ~= "Rebirth" and cost and money >= cost and frontier then
                candidates[#candidates + 1] = { Sign = sign, Model = model, Cost = cost }
            end
        end
    end

    table.sort(candidates, function(a, b) return a.Cost < b.Cost end)

    for _, entry in ipairs(candidates) do
        if not CF_Running then break end
        local sign, model = entry.Sign, entry.Model
        if sign.Parent and sign:IsDescendantOf(base) then
            CF_SetActivity("Expanding to area " .. tostring(model.Name))
            local ok, success, childName = pcall(function() return CF_Expand:InvokeServer(sign) end)
            if ok and success and type(childName) == "string" then
                CF_ReplicateExpansion(sign, childName)
                CF_StatsData.Expansions = CF_StatsData.Expansions + 1
                return true
            end
        end
    end
    return false
end

local function CF_RebirthPass()
    if not CF_RebirthRemote then return false end
    local required = math.max(1, math.floor(tonumber(CF_Config.RebirthGain) or 1))
    local gain = CF_InvestorsGain()
    if gain < required then return false end

    CF_SetActivity("Rebirthing (+" .. CF_FormatNumber(gain) .. " investors)")
    local before = CF_Investors()
    local ok, result = pcall(function() return CF_RebirthRemote:InvokeServer() end)
    if not ok or not result then return false end

    local deadline = os.clock() + 5
    while os.clock() < deadline do
        if CF_Investors() > before then break end
        task.wait(0.1)
    end
    CF_StatsData.Rebirths = CF_StatsData.Rebirths + 1
    CF_Bought = {}
    CF_ToolFailures = setmetatable({}, { __mode = "k" })
    CF_SetActivity("Rebirth complete")
    task.wait(1.5)
    return true
end

local CF_OfflineClaimed = false
local function CF_ClaimOffline()
    if CF_OfflineClaimed or not CF_GetOfflineCash or not CF_ClaimOfflineCash then return end
    CF_OfflineClaimed = true
    local ok, minutes, amount = pcall(function() return CF_GetOfflineCash:InvokeServer() end)
    if ok and type(amount) == "number" and amount > 0 then
        pcall(function() CF_ClaimOfflineCash:FireServer("Claim") end)
        CF_Notify("Offline Cash", string.format(
            "Claimed $%s from %s minutes offline.",
            CF_FormatNumber(amount), tostring(math.floor(tonumber(minutes) or 0))
        ), "Success", 6)
    end
end

local CF_IndexClaiming = false
local CF_IndexKnown = {}
local function CF_ClaimIndexRewards()
    if CF_IndexClaiming or not CF_Reward then return 0 end
    local unlocked = CF_LocalPlayer:FindFirstChild("UnlockedCookies")
    if not unlocked then return 0 end
    CF_IndexClaiming = true
    local claimed = 0
    for _, entry in ipairs(unlocked:GetChildren()) do
        local number = tonumber(entry.Name)
        if number and not entry:GetAttribute("Claimed") and not CF_IndexKnown[number] then
            local ok, result = pcall(function() return CF_Reward:InvokeServer(number) end)
            if ok and result then
                claimed = claimed + 1
                CF_IndexKnown[number] = true
                CF_StatsData.IndexRewards = CF_StatsData.IndexRewards + 1
            elseif ok and not result then
                CF_IndexKnown[number] = true
            end
            task.wait(0.05)
        end
    end
    CF_IndexClaiming = false
    return claimed
end

task.spawn(function()
    while CF_Running do
        local money = CF_Money()
        local delta = money - CF_StatsData.LastMoney
        if delta > 0 then
            CF_StatsData.Earned = CF_StatsData.Earned + delta
        end
        CF_StatsData.LastMoney = money
        task.wait(0.5)
    end
end)

task.spawn(function()
    while CF_Running do
        local worked = false
        if not CF_Busy and (CF_Config.AutoFarm or CF_Config.AutoDough or CF_Config.AutoCounter or CF_Config.AutoStages) then
            CF_Busy = true
            local ok, result = pcall(CF_FarmCycle)
            CF_Busy = false
            worked = ok and result == true
        end
        task.wait(worked and CF_Config.FarmDelay or 0.25)
    end
end)

task.spawn(function()
    local since
    while CF_Running do
        if CF_Config.AutoStages and CF_CharacterWorking() then
            since = since or os.clock()
            if os.clock() - since > 20 then
                since = nil
                local humanoid = CF_Humanoid()
                if humanoid and humanoid.Health > 0 then
                    CF_SetActivity("Clearing a stuck stage lock")
                    pcall(function() humanoid.Health = 0 end)
                    task.wait(6)
                end
            end
        else
            since = nil
        end
        task.wait(0.5)
    end
end)

task.spawn(function()
    while CF_Running do
        if CF_Config.AutoUpgrades and not CF_Busy then
            CF_Busy = true
            pcall(CF_UpgradePass)
            CF_Busy = false
            task.wait(CF_Config.UpgradeDelay)
        else
            task.wait(0.2)
        end
    end
end)

task.spawn(function()
    while CF_Running do
        if CF_Config.AutoPurchase and not CF_Busy then
            CF_Busy = true
            pcall(CF_PurchasePass)
            CF_Busy = false
            task.wait(CF_Config.PurchaseDelay)
        else
            task.wait(0.2)
        end
    end
end)

task.spawn(function()
    while CF_Running do
        if CF_Config.AutoExpand and not CF_Busy then
            CF_Busy = true
            local ok, expanded = pcall(CF_ExpandPass)
            CF_Busy = false
            if ok and expanded then
                CF_Notify("Expansion", "A new factory area was purchased.", "Success", 3)
                task.wait(math.max(1, CF_Config.ExpandDelay))
            else
                task.wait(1)
            end
        else
            task.wait(1)
        end
    end
end)

task.spawn(function()
    while CF_Running do
        if CF_Config.AutoRebirth and not CF_Busy then
            local gain = CF_InvestorsGain()
            if gain >= math.max(1, math.floor(tonumber(CF_Config.RebirthGain) or 1)) then
                CF_Busy = true
                local ok, reborn = pcall(CF_RebirthPass)
                CF_Busy = false
                if ok and reborn then
                    CF_Notify("Rebirth", "Rebirthed for about " .. CF_FormatNumber(gain) .. " investors.", "Success", 6)
                    task.wait(math.max(3, tonumber(CF_Config.RebirthDelay) or 10))
                else
                    task.wait(5)
                end
            else
                task.wait(5)
            end
        else
            task.wait(1)
        end
    end
end)

local function CF_ServerHop()
    local placeId = game.PlaceId
    local jobId = game.JobId
    local ok, payload = pcall(function()
        local body = game:HttpGet(string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100", placeId))
        return CF_HttpService:JSONDecode(body)
    end)
    if ok and type(payload) == "table" and type(payload.data) == "table" then
        local options = {}
        for _, server in ipairs(payload.data) do
            if type(server) == "table" and type(server.id) == "string" and server.id ~= jobId then
                local playing = tonumber(server.playing) or 0
                local capacity = tonumber(server.maxPlayers) or math.huge
                if playing < capacity then options[#options + 1] = server.id end
            end
        end
        if #options > 0 then
            CF_Notify("Server", "Joining a different server...", "Info", 2)
            task.delay(0.5, function()
                pcall(function()
                    CF_TeleportService:TeleportToPlaceInstance(placeId, options[math.random(1, #options)], CF_LocalPlayer)
                end)
            end)
            return
        end
    end
    CF_Notify("Server", "No server list available, rejoining this one.", "Warning", 4)
    task.delay(0.5, function()
        pcall(function() CF_TeleportService:TeleportToPlaceInstance(placeId, jobId, CF_LocalPlayer) end)
    end)
end

local function CF_Unload()
    if not CF_Running then return end
    CF_Running = false
    CF_Config.AutoFarm = false
    CF_Config.AutoDough = false
    CF_Config.AutoCounter = false
    CF_Config.AutoUpgrades = false
    CF_Config.AutoPurchase = false
    CF_Config.AutoExpand = false
    CF_Config.AutoStages = false
    for _, connection in ipairs(CF_Connections) do
        pcall(function() connection:Disconnect() end)
    end
    CF_Connections = {}
    CF_Shared.Bindings = {}
    CF_Env.CF_HubCleanup = nil
    CF_Env.CF_Unload = nil
    CF_Notify("Cookie Factory Hub", "Unloaded.", "Success", 3)
    task.delay(0.4, function() pcall(function() CF_Window:Destroy() end) end)
end

CF_Track(CF_LocalPlayer.Idled:Connect(function()
    if not CF_Running or not CF_Config.AntiAFK then return end
    pcall(function()
        CF_VirtualUser:CaptureController()
        CF_VirtualUser:ClickButton2(Vector2.new())
    end)
end))

CF_Window = CF_Eazy:CreateWindow({
    Name = "Cookie Factory Hub",
    SubTitle = "by AkiraDev",
    Size = UDim2.fromOffset(580, 460),
    MinimizeKey = Enum.KeyCode.RightShift,
    ConfigId = "CF_Hub_v2",
    AutoLoad = true,
    NotifyPosition = "BottomRight",
    LoadingTitle = "Cookie Factory Hub",
    LoadingSubtitle = "Loading Cookie Factory Hub...",
    LoadingDuration = 1.2,
    Discord = { Enabled = true, Invite = "2ksQSAnnW6" },
})

if type(CF_Window) ~= "table" or type(CF_Window.AddTab) ~= "function" then
    CF_Notify("Cookie Factory Hub", "UI failed to open.", "Error", 8)
    return
end

local CF_Tabs = {
    Main = CF_Window:AddTab({ Title = "Main", Icon = "house" }),
    Farm = CF_Window:AddTab({ Title = "Farm", Icon = "factory" }),
    Upgrades = CF_Window:AddTab({ Title = "Upgrades", Icon = "arrow-up" }),
    Factory = CF_Window:AddTab({ Title = "Factory", Icon = "building" }),
    Server = CF_Window:AddTab({ Title = "Server", Icon = "globe" }),
    Settings = CF_Window:AddTab({ Title = "Settings", Icon = "settings" }),
    Credits = CF_Window:AddTab({ Title = "Credits", Icon = "info" }),
}

CF_Tabs.Main:AddSection({ Title = "about" })
CF_Tabs.Main:AddParagraph({
    Title = "Version Info",
    Content = "Script: v" .. CF_Version .. "\nUI Library: Eazy UI " .. tostring(CF_UIVersion) .. "\nDeveloper: AkiraDev\nGitHub: github.com/akiradv",
})

CF_Tabs.Main:AddSection({ Title = "session" })
local CF_StatsParagraph = CF_Tabs.Main:AddParagraph({ Title = "Live Stats", Content = "Starting..." })
CF_Tabs.Main:AddToggle({
    Title = "Auto Claim Offline Cash",
    Description = "Claims the offline earnings once when the script loads",
    Flag = "CF_AutoOffline",
    Default = CF_Config.AutoOffline,
    Callback = function(state) CF_Config.AutoOffline = state == true end,
})
CF_Tabs.Main:AddToggle({
    Title = "Auto Collect Index",
    Description = "Claims the money reward of every discovered cookie in the Index, including ones discovered while the script runs",
    Flag = "CF_AutoIndex",
    Default = CF_Config.AutoIndex,
    Callback = function(state) CF_Config.AutoIndex = state == true end,
})

CF_Tabs.Farm:AddSection({ Title = "automatic farm" })
CF_Tabs.Farm:AddToggle({
    Title = "Auto Collect",
    Description = "Takes finished cookies from the conveyor as soon as they are ready",
    Flag = "CF_AutoFarm",
    Default = CF_Config.AutoFarm,
    Callback = function(state) CF_Config.AutoFarm = state == true end,
})
CF_Tabs.Farm:AddToggle({
    Title = "Auto Counter",
    Description = "Carries the cookies in your backpack to the table so customers can buy them",
    Flag = "CF_AutoCounter",
    Default = CF_Config.AutoCounter,
    Callback = function(state) CF_Config.AutoCounter = state == true end,
})
CF_Tabs.Farm:AddToggle({
    Title = "Auto Dough",
    Description = "Fills a bowl that is running low; skips it while a hired restocker is doing the job",
    Flag = "CF_AutoDough",
    Default = CF_Config.AutoDough,
    Callback = function(state) CF_Config.AutoDough = state == true end,
})
CF_Tabs.Farm:AddToggle({
    Title = "Auto Stages",
    Description = "Walks the stages in order, starts each one and waits for its timer instead of clicking every stage at once",
    Flag = "CF_AutoStages",
    Default = CF_Config.AutoStages,
    Callback = function(state) CF_Config.AutoStages = state == true end,
})

CF_Tabs.Farm:AddSection({ Title = "delays" })
CF_Tabs.Farm:AddSlider({
    Title = "Farm Delay",
    Description = "Seconds between farm cycles",
    Min = 0.02, Max = 0.5, Default = CF_Config.FarmDelay, Step = 0.01,
    Flag = "CF_FarmDelay",
    Callback = function(value) CF_Config.FarmDelay = value end,
})
CF_Tabs.Farm:AddSlider({
    Title = "Place Delay",
    Description = "Seconds between each cookie stack placed on the table",
    Min = 0.02, Max = 0.5, Default = CF_Config.PlaceDelay, Step = 0.01,
    Flag = "CF_PlaceDelay",
    Callback = function(value) CF_Config.PlaceDelay = value end,
})
CF_Tabs.Farm:AddSlider({
    Title = "Dough Retry",
    Description = "Seconds before the script tries to refill the same bowl again",
    Min = 2, Max = 30, Default = CF_Config.DoughDelay, Step = 1,
    Flag = "CF_DoughDelay",
    Callback = function(value) CF_Config.DoughDelay = math.floor(value) end,
})

CF_Tabs.Farm:AddSection({ Title = "collect scope" })
CF_Tabs.Farm:AddDropdown({
    Title = "Collect Areas",
    Description = "All = every unlocked area, Last = the newest area, Specific = the number below",
    Values = { "All", "Last", "Specific" },
    Default = CF_Config.ScopeFarm,
    Flag = "CF_ScopeFarm",
    Callback = function(value) CF_Config.ScopeFarm = value end,
})
CF_Tabs.Farm:AddSlider({
    Title = "Collect Area Number",
    Description = "Used when Collect Areas is Specific",
    Min = 1, Max = 50, Default = CF_Config.AreaFarm, Step = 1,
    Flag = "CF_AreaFarm",
    Callback = function(value) CF_Config.AreaFarm = math.floor(value) end,
})
CF_Tabs.Farm:AddDropdown({
    Title = "Dough Areas",
    Description = "Which conveyors the dough refill is allowed to touch",
    Values = { "All", "Last", "Specific" },
    Default = CF_Config.ScopeDough,
    Flag = "CF_ScopeDough",
    Callback = function(value) CF_Config.ScopeDough = value end,
})
CF_Tabs.Farm:AddSlider({
    Title = "Dough Area Number",
    Description = "Used when Dough Areas is Specific",
    Min = 1, Max = 50, Default = CF_Config.AreaDough, Step = 1,
    Flag = "CF_AreaDough",
    Callback = function(value) CF_Config.AreaDough = math.floor(value) end,
})

CF_Tabs.Upgrades:AddSection({ Title = "auto upgrades" })
CF_Tabs.Upgrades:AddToggle({
    Title = "Auto Upgrades",
    Description = "Buys money upgrades, skipping Robux products and Rebirth",
    Flag = "CF_AutoUpgrades",
    Default = CF_Config.AutoUpgrades,
    Callback = function(state) CF_Config.AutoUpgrades = state == true end,
})
CF_Tabs.Upgrades:AddDropdown({
    Title = "Strategy",
    Description = "Smart = buy the upgrade with the best estimated cash/min per dollar, Cheapest = lowest price first",
    Values = { "Smart", "Cheapest" },
    Default = CF_Config.UpgradeStrategy,
    Flag = "CF_UpgradeStrategy",
    Callback = function(value)
        CF_Config.UpgradeStrategy = (value == "Cheapest") and "Cheapest" or "Smart"
    end,
})
CF_Tabs.Upgrades:AddSlider({
    Title = "Money Reserve",
    Description = "Percent of your money the upgrade loop must leave untouched (0 = spend everything)",
    Min = 0, Max = 90, Default = CF_Config.UpgradeReserve, Step = 5,
    Flag = "CF_UpgradeReserve",
    Callback = function(value) CF_Config.UpgradeReserve = math.floor(value) end,
})
CF_Tabs.Upgrades:AddDropdown({
    Title = "Upgrade Areas",
    Description = "All = every unlocked area, Last = the newest area, Specific = the number below",
    Values = { "All", "Last", "Specific" },
    Default = CF_Config.ScopeBuy,
    Flag = "CF_ScopeBuy",
    Callback = function(value) CF_Config.ScopeBuy = value end,
})
CF_Tabs.Upgrades:AddSlider({
    Title = "Upgrade Area Number",
    Description = "Used when Upgrade Areas is Specific",
    Min = 1, Max = 50, Default = CF_Config.AreaBuy, Step = 1,
    Flag = "CF_AreaBuy",
    Callback = function(value) CF_Config.AreaBuy = math.floor(value) end,
})
CF_Tabs.Upgrades:AddSlider({
    Title = "Upgrade Delay",
    Description = "Seconds between upgrade passes",
    Min = 0.05, Max = 1, Default = CF_Config.UpgradeDelay, Step = 0.05,
    Flag = "CF_UpgradeDelay",
    Callback = function(value) CF_Config.UpgradeDelay = value end,
})

CF_Tabs.Upgrades:AddSection({ Title = "upgrade limits" })
CF_Tabs.Upgrades:AddParagraph({
    Title = "How limits work",
    Content = "Each upgrade can be disabled or capped for this session. A limit of 0 keeps buying for as long as the game accepts it.",
})
for _, key in ipairs(CF_UpgradeKeys) do
    CF_Tabs.Upgrades:AddToggle({
        Title = key,
        Description = "Allow the auto upgrade loop to buy " .. key,
        Flag = "CF_Up_" .. key,
        Default = CF_Config.UpgradeEnabled[key],
        Callback = function(state) CF_Config.UpgradeEnabled[key] = state == true end,
    })
    CF_Tabs.Upgrades:AddSlider({
        Title = key .. " Limit",
        Description = "Maximum purchases this session for " .. key .. " (0 = unlimited)",
        Min = 0, Max = 200, Default = CF_Config.UpgradeLimit[key], Step = 1,
        Flag = "CF_UpLimit_" .. key,
        Callback = function(value) CF_Config.UpgradeLimit[key] = math.floor(value) end,
    })
end

CF_Tabs.Factory:AddSection({ Title = "workers and restockers" })
CF_Tabs.Factory:AddToggle({
    Title = "Auto Purchase",
    Description = "Buys workers, restockers and conveyor upgrades by touching their purchase pads",
    Flag = "CF_AutoPurchase",
    Default = CF_Config.AutoPurchase,
    Callback = function(state) CF_Config.AutoPurchase = state == true end,
})
CF_Tabs.Factory:AddDropdown({
    Title = "Purchase Areas",
    Description = "Which areas the purchase loop is allowed to buy from",
    Values = { "All", "Last", "Specific" },
    Default = CF_Config.ScopePurchase,
    Flag = "CF_ScopePurchase",
    Callback = function(value) CF_Config.ScopePurchase = value end,
})
CF_Tabs.Factory:AddSlider({
    Title = "Purchase Area Number",
    Description = "Used when Purchase Areas is Specific",
    Min = 1, Max = 50, Default = CF_Config.AreaPurchase, Step = 1,
    Flag = "CF_AreaPurchase",
    Callback = function(value) CF_Config.AreaPurchase = math.floor(value) end,
})
CF_Tabs.Factory:AddSlider({
    Title = "Purchase Delay",
    Description = "Seconds between purchase passes",
    Min = 0.5, Max = 10, Default = CF_Config.PurchaseDelay, Step = 0.5,
    Flag = "CF_PurchaseDelay",
    Callback = function(value) CF_Config.PurchaseDelay = value end,
})

CF_Tabs.Factory:AddSection({ Title = "expansion" })
CF_Tabs.Factory:AddToggle({
    Title = "Auto Expand",
    Description = "Buys the next affordable factory area, skipping the Rebirth sign",
    Flag = "CF_AutoExpand",
    Default = CF_Config.AutoExpand,
    Callback = function(state) CF_Config.AutoExpand = state == true end,
})
CF_Tabs.Factory:AddSlider({
    Title = "Expand Delay",
    Description = "Seconds between expansion attempts",
    Min = 1, Max = 15, Default = CF_Config.ExpandDelay, Step = 1,
    Flag = "CF_ExpandDelay",
    Callback = function(value) CF_Config.ExpandDelay = math.floor(value) end,
})
CF_Tabs.Factory:AddSlider({
    Title = "Expansion Savings",
    Description = "Percent of the next area's price the upgrade loop leaves untouched (only while Auto Expand is on)",
    Min = 0, Max = 100, Default = CF_Config.ExpandSave, Step = 5,
    Flag = "CF_ExpandSave",
    Callback = function(value) CF_Config.ExpandSave = math.floor(value) end,
})

CF_Tabs.Factory:AddSection({ Title = "prestige" })
CF_Tabs.Factory:AddToggle({
    Title = "Auto Rebirth",
    Description = "Uses the game's rebirth exactly like the menu does. This WIPES your base and areas, so it is off by default",
    Flag = "CF_AutoRebirth",
    Default = CF_Config.AutoRebirth,
    Callback = function(state) CF_Config.AutoRebirth = state == true end,
})
CF_Tabs.Factory:AddSlider({
    Title = "Minimum Investors",
    Description = "Only rebirth when the menu preview would give at least this many investors",
    Min = 1, Max = 1000, Default = CF_Config.RebirthGain, Step = 1,
    Flag = "CF_RebirthGain",
    Callback = function(value) CF_Config.RebirthGain = math.max(1, math.floor(value)) end,
})
CF_Tabs.Factory:AddSlider({
    Title = "Rebirth Delay",
    Description = "Seconds to wait after a rebirth before farming again",
    Min = 3, Max = 120, Default = CF_Config.RebirthDelay, Step = 1,
    Flag = "CF_RebirthDelay",
    Callback = function(value) CF_Config.RebirthDelay = math.floor(value) end,
})
local CF_RebirthParagraph = CF_Tabs.Factory:AddParagraph({ Title = "Rebirth Preview", Content = "" })

CF_Tabs.Server:AddSection({ Title = "utility" })
CF_Tabs.Server:AddToggle({
    Title = "Anti-AFK",
    Description = "Prevents you from being kicked for being AFK",
    Flag = "CF_AntiAFK",
    Default = CF_Config.AntiAFK,
    Callback = function(state) CF_Config.AntiAFK = state == true end,
})

CF_Tabs.Server:AddSection({ Title = "server" })
CF_Tabs.Server:AddButton({
    Title = "Rejoin",
    Description = "Rejoins the same server you are in",
    ButtonText = "Rejoin",
    Callback = function()
        CF_Notify("Server", "Reconnecting to the same server...", "Info", 2)
        task.delay(0.5, function()
            pcall(function() CF_TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, CF_LocalPlayer) end)
        end)
    end,
})
CF_Tabs.Server:AddButton({
    Title = "Server Hop",
    Description = "Joins a different public server",
    ButtonText = "Join",
    Callback = CF_ServerHop,
})

CF_Tabs.Settings:AddSection({ Title = "movement" })
CF_Tabs.Settings:AddToggle({
    Title = "Auto Move",
    Description = "Teleports you to the conveyor or table when it is out of reach",
    Flag = "CF_AutoMove",
    Default = CF_Config.AutoMove,
    Callback = function(state) CF_Config.AutoMove = state == true end,
})
CF_Tabs.Settings:AddSection({ Title = "misc" })
CF_Tabs.Settings:AddButton({
    Title = "Unload",
    Description = "Stops every feature and closes the hub",
    ButtonText = "Unload",
    Callback = CF_Unload,
})
CF_Window:BuildConfigSection(CF_Tabs.Settings)

CF_Tabs.Credits:AddSection({ Title = "credits" })
CF_Tabs.Credits:AddParagraph({
    Title = "Development",
    Content = "Developer: AkiraDev\nGitHub: github.com/akiradv\nDiscord: discord.gg/2ksQSAnnW6\n\nUI Library: Eazy UI " .. tostring(CF_UIVersion) .. " by AkiraDev",
})

local function CF_SetParagraph(paragraph, text)
    if not paragraph then return end
    local row = paragraph._row
    if row then
        for _, child in ipairs(row:GetChildren()) do
            if child:IsA("TextLabel") and child.LayoutOrder == 2 then
                child.Text = text
                return
            end
        end
    end
    pcall(function() paragraph:Set(text) end)
end

local function CF_RefreshUI()
    pcall(function()
        if CF_StatsParagraph then
            local elapsed = math.max(1, os.clock() - CF_StatsData.Started)
            local perMinute = CF_StatsData.Collected / elapsed * 60
            local stageLeft = CF_ActiveStageRemaining()
            local stageText = stageLeft and string.format("  |  Stage: ~%.1fs left", stageLeft) or ""
            local cpm = CF_CPM()
            local cpmText = cpm > 0 and string.format("  |  Est. CPM: $%s", CF_FormatNumber(cpm)) or ""
            CF_SetParagraph(CF_StatsParagraph, string.format(
                "Money: $%s  |  Earned: $%s this session\nCollected: %s cookies  |  Placed: %s stacks  |  Index rewards: %s\nUpgrades: %s  |  Purchases: %s  |  Expansions: %s  |  Rebirths: %s\nRate: %s cookies/min%s\nAreas: %s  |  Investors: %s%s\nActivity: %s",
                CF_FormatNumber(CF_Money()),
                CF_FormatNumber(CF_StatsData.Earned),
                CF_FormatNumber(CF_StatsData.Collected),
                CF_FormatNumber(CF_StatsData.Placed),
                CF_FormatNumber(CF_StatsData.IndexRewards),
                CF_FormatNumber(CF_StatsData.Upgrades),
                CF_FormatNumber(CF_StatsData.Purchases),
                CF_FormatNumber(CF_StatsData.Expansions),
                CF_FormatNumber(CF_StatsData.Rebirths),
                CF_FormatNumber(perMinute),
                cpmText,
                tostring(#CF_AreaNumbers()),
                CF_FormatNumber(CF_Investors()),
                stageText,
                CF_Activity
            ))
        end

        if CF_RebirthParagraph then
            local gain = CF_InvestorsGain()
            local required = math.max(1, math.floor(tonumber(CF_Config.RebirthGain) or 1))
            CF_SetParagraph(CF_RebirthParagraph, string.format(
                "Investors now: %s\nRebirth would give: +%s\nThreshold: %s  |  %s",
                CF_FormatNumber(CF_Investors()),
                CF_FormatNumber(gain),
                CF_FormatNumber(required),
                gain >= required and "ready" or "not enough progress yet"
            ))
        end
    end)
end
CF_RefreshUI()
task.spawn(function()
    while CF_Running do
        CF_RefreshUI()
        task.wait(0.75)
    end
end)

task.spawn(function()
    while CF_Running do
        if CF_Config.AutoIndex then
            local claimed = CF_ClaimIndexRewards()
            if claimed > 0 then
                CF_Notify("Index", claimed .. " index reward(s) collected.", "Success", 3)
            end
        end
        task.wait(6)
    end
end)

CF_Env.CF_HubCleanup = CF_Unload
CF_Env.CF_Unload = CF_Unload

if CF_Config.AutoOffline then
    task.delay(2, function()
        pcall(CF_ClaimOffline)
    end)
end

if CF_Config.AutoIndex then
    task.delay(3, function()
        if CF_Running then
            local claimed = CF_ClaimIndexRewards()
            if claimed > 0 then
                CF_Notify("Index", claimed .. " index reward(s) collected.", "Success", 3)
            end
        end
    end)
end

CF_Notify("Cookie Factory Hub", "v" .. CF_Version .. " loaded successfully", "Success", 3)