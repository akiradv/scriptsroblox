local genv = (getgenv and getgenv()) or _G
if genv.ON_UNLOAD then pcall(genv.ON_UNLOAD) end

local ON_Players = game:GetService("Players")
local ON_ReplicatedStorage = game:GetService("ReplicatedStorage")
local ON_RunService = game:GetService("RunService")
local ON_UserInputService = game:GetService("UserInputService")
local ON_HttpService = game:GetService("HttpService")
local ON_TeleportService = game:GetService("TeleportService")
local ON_VirtualUser = game:GetService("VirtualUser")
local ON_Lighting = game:GetService("Lighting")
local ON_Workspace = game:GetService("Workspace")
local ON_StatsService = game:GetService("Stats")

local ON_LocalPlayer = ON_Players.LocalPlayer
while not ON_LocalPlayer do
    ON_Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    ON_LocalPlayer = ON_Players.LocalPlayer
end

local ON_Version = "1.0.0"

local function ON_FallbackNotify(title, text)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", { Title = title, Text = text, Duration = 8 })
    end)
end

local function ON_FindModule(name, waitTime)
    local module = ON_ReplicatedStorage:FindFirstChild(name, true)
    local deadline = os.clock() + (waitTime or 0)
    while not module and os.clock() < deadline do
        task.wait(0.25)
        module = ON_ReplicatedStorage:FindFirstChild(name, true)
    end
    return module
end

local ON_ModCache = {}
local function ON_Require(name, waitTime)
    local cached = ON_ModCache[name]
    if cached ~= nil then return cached or nil end
    local module = ON_FindModule(name, waitTime)
    if not module then return nil end
    local ok, result = pcall(require, module)
    if ok and type(result) == "table" then
        ON_ModCache[name] = result
        return result
    end
    return nil
end

local PersonalRemoteService = ON_Require("PersonalRemoteService", 10)
local PlayerDataService = ON_Require("PlrDataService", 10)

if not (PersonalRemoteService and PlayerDataService and PersonalRemoteService.RemoteEvent) then
    ON_FallbackNotify("OP NINJA Hub", "Game modules not found. Make sure you are in OP NINJA.")
    return
end

local ON_RemoteEvent = PersonalRemoteService.RemoteEvent

local function ON_Data()
    local fresh = PlayerDataService.PlrData
    if type(fresh) == "table" then return fresh end
    return nil
end

if not ON_Data() then
    local deadline = os.clock() + 10
    while not ON_Data() and os.clock() < deadline do task.wait(0.25) end
end
if not ON_Data() then
    ON_FallbackNotify("OP NINJA Hub", "Your save data did not load. Rejoin and try again.")
    return
end

local function ON_Shuriken() return ON_Require("ShurikenService", 1) end
local function ON_Ascension() return ON_Require("AscensionService", 1) end
local function ON_Rules() return ON_Require("UpgradeRules", 1) end
local function ON_Tools() return ON_Require("ToolsService", 1) end
local function ON_Class() return ON_Require("ClassService", 1) end
local function ON_Sword() return ON_Require("SwordService", 1) end
local function ON_Success() return ON_Require("SuccessRate", 1) end
local function ON_Bucks() return ON_Require("BucksConfig", 1) end
local function ON_UI() return ON_Require("UIService", 1) end
local function ON_Format() return ON_Require("UIFormat", 1) end

local function ON_Invoke()
    local ui = ON_UI()
    return ui and ui.InvokePersonalRemote or nil
end

local function ON_UpgradeReady()
    return (ON_Shuriken() and ON_Ascension() and ON_Rules() and ON_Class()
        and ON_Sword() and ON_Success() and ON_Bucks() and ON_Invoke()) ~= nil
end

local ON_Camera = ON_Workspace.CurrentCamera
while not ON_Camera do
    ON_Workspace:GetPropertyChangedSignal("CurrentCamera"):Wait()
    ON_Camera = ON_Workspace.CurrentCamera
end
local ON_DefaultFOV = math.clamp(ON_Camera.FieldOfView, 30, 120)

local ON_Eazy = loadstring(game:HttpGet("https://raw.githubusercontent.com/akiradv/eazyuilib/refs/heads/main/eazyui.lua"))()

local ON_Options = {
    AutoSwing = false, SwingMode = "Legit",
    AutoUpgrade = false, Upgrades = nil,
    UpgradeDelay = 0.5, NotifyUpgrades = true,
    InfiniteJump = false, AntiAFK = true,
    PlayerESP = false, ESPColor = Color3.fromRGB(255, 255, 255),
    Fullbright = false, NoFog = false, FOV = ON_DefaultFOV,
}

local ON_Running = true
local ON_Counters = { Swings = 0, Upgrades = 0 }
local ON_LastSwing = 0
local ON_Char, ON_Hum
local ON_Lifespan = {}
local ON_Toggles = {}
local ON_Saved = { lighting = nil, fog = nil, fov = nil }
local ON_ESPRecords = {}
local ON_LastRanks = {}
local ON_Acc = { upgrade = 0, info = 0, world = 0 }
local ON_FOVSet = false
local ON_InfoParagraph
local ON_Unload
local ON_SwingNote = ""
local ON_UpgradeNote = ""
local ON_LegitFails = 0
local ON_Cooldown = 0.2

local ON_PingItem
pcall(function() ON_PingItem = ON_StatsService.Network.ServerStatsItem["Data Ping"] end)

local function ON_Notify(title, content, style, duration)
    ON_Eazy:Notify({ Title = title, Content = content, Style = style or "Info", Duration = duration or 4 })
end

local function ON_Hold(c)
    ON_Lifespan[#ON_Lifespan + 1] = c
    return c
end

local function ON_Format_Value(value)
    local format = ON_Format()
    if format and format.ToScientificNotation then
        local ok, s = pcall(format.ToScientificNotation, value)
        if ok then return tostring(s) end
    end
    return tostring(value)
end

local function ON_AscensionName()
    local service, data = ON_Ascension(), ON_Data()
    if not (service and data) then return "?" end
    local ok, name = pcall(function() return service:GetCurrent(data.Ascension).Name end)
    return ok and tostring(name) or "?"
end

local function ON_ClassName()
    local service, data = ON_Class(), ON_Data()
    if not (service and data) then return "?" end
    local ok, name = pcall(function() return service:GetCurrent(data.Class).Name end)
    return ok and tostring(name) or "?"
end

local function ON_SwordName()
    local service, data = ON_Sword(), ON_Data()
    if not (service and data) then return "?" end
    local ok, name = pcall(function() return service:GetSwordByNumber(data.Sword).Name end)
    return ok and tostring(name) or "?"
end

local function ON_SnapshotRanks()
    local data = ON_Data()
    if not data then return {} end
    return {
        Sword = data.Sword,
        Shuriken = data.Shuriken,
        Class = data.Class,
        Ascension = data.Ascension,
    }
end
ON_LastRanks = ON_SnapshotRanks()

local function ON_ResolveCharacter(char)
    ON_Char = char
    ON_Hum = char:WaitForChild("Humanoid", 5)
end

if ON_LocalPlayer.Character then ON_ResolveCharacter(ON_LocalPlayer.Character) end
ON_Hold(ON_LocalPlayer.CharacterAdded:Connect(function(char)
    task.wait(0.2)
    ON_ResolveCharacter(char)
    ON_LegitFails = 0
    ON_SwingNote = ""
end))

local function ON_SelectedUpgrades()
    local order = { "Sword", "Shuriken", "Class", "Realm" }
    local picked = ON_Options.Upgrades
    if picked == nil then return order end
    local set = {}
    if type(picked) == "string" then
        set[picked] = true
    elseif type(picked) == "table" then
        for key, value in pairs(picked) do
            if type(key) == "string" and value == true then
                set[key] = true
            elseif type(value) == "string" then
                set[value] = true
            elseif type(key) == "number" and type(value) == "string" then
                set[value] = true
            end
        end
    end
    local out = {}
    for _, kind in ipairs(order) do
        if set[kind] then out[#out + 1] = kind end
    end
    return out
end

local function ON_EquippedTool()
    if not ON_Char then return nil end
    return ON_Char:FindFirstChildOfClass("Tool")
end

local function ON_EnsureSwordEquipped()
    if ON_EquippedTool() then return true end
    if not ON_Hum then return false end
    local backpack = ON_LocalPlayer:FindFirstChildOfClass("Backpack")
    if not backpack then return false end
    local tool = backpack:FindFirstChildOfClass("Tool")
    if not tool then return false end
    local ok = pcall(function() ON_Hum:EquipTool(tool) end)
    if ok then
        task.wait(0.05)
        return ON_EquippedTool() ~= nil
    end
    return false
end

local function ON_SwingCooldown()
    local data = ON_Data()
    local value = data and tonumber(data.SlashCooldown)
    if value and value > 0 then
        ON_Cooldown = math.max(value, 0.05)
    end
    return ON_Cooldown
end

local function ON_Swing(now)
    if now - ON_LastSwing < ON_SwingCooldown() then return end
    local tools = ON_Tools()
    local sword = tools and tools.Sword
    if ON_Options.SwingMode == "Blatant" then
        ON_LastSwing = now
        pcall(function() ON_RemoteEvent:FireServer("SwordSlash", 1) end)
        ON_Counters.Swings += 1
        ON_SwingNote = ""
        return
    end
    if sword and type(sword.Activated) == "function" then
        if ON_EnsureSwordEquipped() then
            local ok = pcall(function() sword:Activated() end)
            if ok then
                ON_LastSwing = now
                ON_Counters.Swings += 1
                ON_LegitFails = 0
                ON_SwingNote = ""
                return
            end
        end
        ON_LegitFails += 1
        ON_SwingNote = "Legit: sword not ready, using the remote for now."
    else
        ON_LegitFails += 1
        ON_SwingNote = "Legit: sword tool missing, using the remote for now."
    end
    ON_LastSwing = now
    pcall(function() ON_RemoteEvent:FireServer("SwordSlash", 1) end)
    ON_Counters.Swings += 1
    if ON_LegitFails == 15 then
        ON_Notify("Auto Swing", "Legit mode could not use the sword. Falling back to the remote until it comes back.", "Warning", 6)
    end
end

local function ON_Rate(baseRate, pity)
    local success, bucks, data = ON_Success(), ON_Bucks(), ON_Data()
    if not (success and bucks and data) then return nil end
    local ok, value = pcall(function()
        return success.GetFinalSuccessRate(
            success.GetSuccessRate(baseRate, bucks.HasGamepassBenefit(data, "x2Luck"))
            + (tonumber(pity) or 0)
        )
    end)
    if ok then return value end
    return nil
end

local function ON_TryUpgrade(kind)
    local data = ON_Data()
    local rules = ON_Rules()
    local invoke = ON_Invoke()
    if not (data and rules and invoke) then
        ON_UpgradeNote = "Waiting on game modules."
        return
    end
    local ok, err = pcall(function()
        if kind == "Sword" then
            local service = ON_Sword()
            if not service then error("SwordService missing") end
            local nextData = service:GetNextSword()
            if not nextData then return end
            if not rules.CanUpgrade(data, nextData.Requirements) then return end
            invoke("Max sword upgrade", "อัพเกรดดาบแม็กซ์")
        elseif kind == "Shuriken" then
            local service = ON_Shuriken()
            if not service then error("ShurikenService missing") end
            local nextData = service:GetNext()
            if not nextData then return end
            if not rules.CanUpgrade(data, nextData.Requirements) then return end
            local rate = ON_Rate(nextData.SuccessRate, data.ShPityRate)
            if rate == nil then return end
            invoke("Shuriken upgrade", "อัพเกรดดาวกระจาย", rate)
        elseif kind == "Class" then
            local service = ON_Class()
            if not service then error("ClassService missing") end
            local nextData = service:GetNext(data.Class, data.ClassSubTier)
            if not nextData then return end
            if not rules.CanUpgrade(data, nextData.Requirements) then return end
            local rate = ON_Rate(nextData.SuccessRate, data.CPityRate)
            if rate == nil then return end
            invoke("Class upgrade", "อัพเกรดคลาส", rate)
        elseif kind == "Realm" then
            local service = ON_Ascension()
            if not service then error("AscensionService missing") end
            local nextData = service:GetNext(data.Ascension, data.AscensionSubTier)
            if not nextData then return end
            if not rules.CanUpgrade(data, nextData.Requirements) then return end
            local rate = ON_Rate(nextData.SuccessRate, data.APityRate)
            if rate == nil then return end
            invoke("Ascension upgrade", "อัพเกรดแอสเซนต์", rate)
        end
    end)
    if not ok then
        ON_UpgradeNote = kind .. ": " .. tostring(err)
    end
end

local function ON_ESPDrop(p)
    local rec = ON_ESPRecords[p]
    if rec then
        if rec.hl then rec.hl:Destroy() end
        ON_ESPRecords[p] = nil
    end
end

local function ON_ESPApply(p)
    if p == ON_LocalPlayer then return end
    local char = p.Character
    if not ON_Options.PlayerESP or not char or not char:FindFirstChild("HumanoidRootPart") then
        ON_ESPDrop(p)
        return
    end
    local rec = ON_ESPRecords[p]
    if rec and (rec.char ~= char or not rec.hl.Parent) then
        ON_ESPDrop(p)
        rec = nil
    end
    if not rec then
        local hl = Instance.new("Highlight")
        hl.Name = "ON_ESP_HL"
        hl.Adornee = char
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.FillTransparency = 0.5
        hl.Parent = char
        rec = { char = char, hl = hl }
        ON_ESPRecords[p] = rec
    end
    rec.hl.FillColor = ON_Options.ESPColor
    rec.hl.OutlineColor = ON_Options.ESPColor
end

local function ON_ESPUpdate()
    for _, p in ipairs(ON_Players:GetPlayers()) do ON_ESPApply(p) end
end

local function ON_ESPClear()
    for p in pairs(ON_ESPRecords) do ON_ESPDrop(p) end
    for _, inst in ipairs(ON_Workspace:GetDescendants()) do
        if inst:IsA("Highlight") and inst.Name == "ON_ESP_HL" then inst:Destroy() end
    end
end

ON_Hold(ON_Players.PlayerRemoving:Connect(ON_ESPDrop))

local function ON_ApplyFullbright()
    if not ON_Saved.lighting then
        ON_Saved.lighting = {
            Brightness = ON_Lighting.Brightness,
            ClockTime = ON_Lighting.ClockTime,
            Ambient = ON_Lighting.Ambient,
            OutdoorAmbient = ON_Lighting.OutdoorAmbient,
            GlobalShadows = ON_Lighting.GlobalShadows,
        }
    end
    ON_Lighting.Brightness = 2
    ON_Lighting.ClockTime = 14
    ON_Lighting.Ambient = Color3.new(1, 1, 1)
    ON_Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
    ON_Lighting.GlobalShadows = false
end

local function ON_RestoreFullbright()
    if not ON_Saved.lighting then return end
    for prop, value in pairs(ON_Saved.lighting) do
        pcall(function() ON_Lighting[prop] = value end)
    end
    ON_Saved.lighting = nil
end

local function ON_ApplyNoFog()
    local atm = ON_Lighting:FindFirstChildOfClass("Atmosphere")
    if not ON_Saved.fog then
        ON_Saved.fog = { FogEnd = ON_Lighting.FogEnd, FogStart = ON_Lighting.FogStart, Density = atm and atm.Density }
    end
    ON_Lighting.FogEnd = 1e9
    ON_Lighting.FogStart = 1e9
    if atm then atm.Density = 0 end
end

local function ON_RestoreFog()
    if not ON_Saved.fog then return end
    ON_Lighting.FogEnd = ON_Saved.fog.FogEnd
    ON_Lighting.FogStart = ON_Saved.fog.FogStart
    local atm = ON_Lighting:FindFirstChildOfClass("Atmosphere")
    if atm and ON_Saved.fog.Density then atm.Density = ON_Saved.fog.Density end
    ON_Saved.fog = nil
end

local function ON_ApplyFOV()
    local cam = ON_Workspace.CurrentCamera
    if not cam then return end
    if ON_Saved.fov == nil then ON_Saved.fov = cam.FieldOfView end
    cam.FieldOfView = ON_Options.FOV
end

local function ON_RestoreFOV()
    if ON_Saved.fov == nil then return end
    local cam = ON_Workspace.CurrentCamera
    if cam then cam.FieldOfView = ON_Saved.fov end
    ON_Saved.fov = nil
end

local function ON_ServerHop()
    ON_Notify("Server", "Searching for another server...", "Info", 3)
    task.spawn(function()
        local ok, body = pcall(function()
            return game:HttpGet("https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100")
        end)
        if not ok then ON_Notify("Server", "Failed to list servers.", "Error") return end
        local ok2, data = pcall(function() return ON_HttpService:JSONDecode(body) end)
        if not ok2 or not data or not data.data then ON_Notify("Server", "Invalid response.", "Error") return end
        local candidates = {}
        for _, server in ipairs(data.data) do
            if server.playing < server.maxPlayers and server.id ~= game.JobId then
                candidates[#candidates + 1] = server.id
            end
        end
        if #candidates == 0 then ON_Notify("Server", "No available server found.", "Warning") return end
        pcall(function()
            ON_TeleportService:TeleportToPlaceInstance(game.PlaceId, candidates[math.random(1, #candidates)], ON_LocalPlayer)
        end)
    end)
end

local ON_RankNames = { Sword = ON_SwordName, Class = ON_ClassName, Ascension = ON_AscensionName }

local function ON_UpdateInfo()
    local current = ON_SnapshotRanks()
    for key, value in pairs(current) do
        local last = ON_LastRanks[key]
        if last ~= nil and value ~= nil and value ~= last then
            ON_Counters.Upgrades += 1
            ON_UpgradeNote = ""
            if ON_Options.NotifyUpgrades then
                local newName = ON_RankNames[key] and ON_RankNames[key]() or tostring(value)
                ON_Notify("Upgrade!", key .. ": " .. newName, "Success", 3)
            end
        end
        ON_LastRanks[key] = value
    end
    if not ON_InfoParagraph then return end
    local data = ON_Data()
    local ping = 0
    if ON_PingItem then pcall(function() ping = ON_PingItem:GetValue() end) end
    local bucks = data and data.Bucks and data.Bucks.Balance
    local status = {}
    if ON_SwingNote ~= "" then status[#status + 1] = ON_SwingNote end
    if ON_UpgradeNote ~= "" then status[#status + 1] = ON_UpgradeNote end
    ON_InfoParagraph:Set(string.format(
        "Realm: %s\nClass: %s\nSword: %s\nBucks: %s | Power: %s\nNinjutsu: %s | Soul Force: %s\nSwings: %d | Upgrades: %d\nPing: %d ms%s",
        ON_AscensionName(), ON_ClassName(), ON_SwordName(),
        ON_Format_Value(bucks), ON_Format_Value(data and data.Power),
        ON_Format_Value(data and data.Ninjutsu), ON_Format_Value(data and data["Soul Force"]),
        ON_Counters.Swings, ON_Counters.Upgrades, math.floor(ping or 0),
        #status > 0 and ("\n" .. table.concat(status, "\n")) or ""
    ))
end

local ON_Window = ON_Eazy:CreateWindow({
    Name = "OP NINJA Hub",
    SubTitle = "v" .. ON_Version,
    Size = UDim2.fromOffset(580, 460),
    MinimizeKey = Enum.KeyCode.RightShift,
    ConfigId = "OpNinjaHub",
    LoadingTitle = "OP NINJA Hub",
    LoadingSubtitle = "Loading...",
    AutoLoad = true,
    NotifyPosition = "BottomRight",
})
if not ON_Window then return end

local ON_Tabs = {
    Main = ON_Window:AddTab({ Title = "Main", Icon = "house" }),
    Farm = ON_Window:AddTab({ Title = "Farm", Icon = "zap" }),
    Visual = ON_Window:AddTab({ Title = "Visual", Icon = "eye" }),
    Player = ON_Window:AddTab({ Title = "Player", Icon = "user" }),
    Server = ON_Window:AddTab({ Title = "Server", Icon = "globe" }),
    Settings = ON_Window:AddTab({ Title = "Settings", Icon = "settings" }),
}

local function ON_AddToggle(tab, options)
    local t = tab:AddToggle(options)
    ON_Toggles[#ON_Toggles + 1] = t
    return t
end

ON_Tabs.Main:AddBanner({ Height = 90, Title = "OP NINJA Hub", SubTitle = "Lightweight automation for OP NINJA" })
ON_Tabs.Main:AddSection({ Title = "about" })
ON_Tabs.Main:AddParagraph({
    Title = "Objective",
    Content = "Auto swing, auto upgrade, visual tools and server utilities. Everything runs locally on your executor and can be unloaded at any time.",
})
ON_Tabs.Main:AddSection({ Title = "live stats" })
ON_InfoParagraph = ON_Tabs.Main:AddParagraph({ Title = "Your stats", Content = "Collecting data..." })

ON_Tabs.Farm:AddSection({ Title = "combat" })
ON_AddToggle(ON_Tabs.Farm, {
    Title = "Auto Swing",
    Description = "Swings automatically at the game's own cooldown",
    Flag = "ON_AutoSwing",
    Default = false,
    Callback = function(v) ON_Options.AutoSwing = v end,
})
ON_Tabs.Farm:AddDropdown({
    Title = "Swing Mode",
    Description = "Legit swings the real tool and re-equips it if needed. Blatant fires the remote directly (no animation, cannot hit players).",
    Values = { "Legit", "Blatant" },
    Default = "Legit",
    Flag = "ON_SwingMode",
    Callback = function(v)
        ON_Options.SwingMode = v
        ON_LegitFails = 0
        ON_SwingNote = ""
    end,
})
ON_Tabs.Farm:AddSection({ Title = "upgrades" })
ON_AddToggle(ON_Tabs.Farm, {
    Title = "Auto Upgrade",
    Description = "Buys upgrades as soon as requirements are met",
    Flag = "ON_AutoUpgrade",
    Default = false,
    Callback = function(v)
        ON_Options.AutoUpgrade = v
        ON_UpgradeNote = ""
    end,
})
ON_Tabs.Farm:AddDropdown({
    Title = "Selected Upgrades",
    Description = "Which upgrades to buy automatically",
    Values = { "Sword", "Shuriken", "Class", "Realm" },
    Default = { "Sword", "Shuriken", "Class", "Realm" },
    Multi = true,
    Flag = "ON_Upgrades",
    Callback = function(list) ON_Options.Upgrades = list end,
})
ON_Tabs.Farm:AddSlider({
    Title = "Upgrade Interval (s)",
    Description = "Time between purchase attempts",
    Min = 0.1, Max = 5, Default = 0.5, Step = 0.1,
    Flag = "ON_UpgradeDelay",
    Callback = function(v) ON_Options.UpgradeDelay = v end,
})
ON_AddToggle(ON_Tabs.Farm, {
    Title = "Notify Upgrades",
    Description = "Notifies when a rank actually goes up",
    Flag = "ON_NotifyUpgrades",
    Default = true,
    Callback = function(v) ON_Options.NotifyUpgrades = v end,
})

ON_Tabs.Visual:AddSection({ Title = "players" })
ON_AddToggle(ON_Tabs.Visual, {
    Title = "Player ESP",
    Description = "Highlights other players through walls",
    Flag = "ON_PlayerESP",
    Default = false,
    Callback = function(v)
        ON_Options.PlayerESP = v
        if v then ON_ESPUpdate() else ON_ESPClear() end
    end,
})
ON_Tabs.Visual:AddColorPicker({
    Title = "ESP Color",
    Default = Color3.fromRGB(255, 255, 255),
    Flag = "ON_ESPColor",
    Callback = function(c)
        ON_Options.ESPColor = c
        if ON_Options.PlayerESP then ON_ESPUpdate() end
    end,
})
ON_Tabs.Visual:AddSection({ Title = "world" })
ON_AddToggle(ON_Tabs.Visual, {
    Title = "Fullbright",
    Description = "Keeps the map fully lit even when the game resets lighting",
    Flag = "ON_Fullbright",
    Default = false,
    Callback = function(v)
        ON_Options.Fullbright = v
        if v then ON_ApplyFullbright() else ON_RestoreFullbright() end
    end,
})
ON_AddToggle(ON_Tabs.Visual, {
    Title = "No Fog",
    Description = "Removes map fog and keeps it removed",
    Flag = "ON_NoFog",
    Default = false,
    Callback = function(v)
        ON_Options.NoFog = v
        if v then ON_ApplyNoFog() else ON_RestoreFog() end
    end,
})
ON_Tabs.Visual:AddSlider({
    Title = "Field of View",
    Description = "Camera field of view",
    Min = 30, Max = 120, Default = ON_DefaultFOV, Step = 1,
    Flag = "ON_FOV",
    Callback = function(v)
        ON_Options.FOV = v
        ON_FOVSet = true
        ON_ApplyFOV()
    end,
})

ON_Tabs.Player:AddSection({ Title = "movement" })
ON_AddToggle(ON_Tabs.Player, {
    Title = "Infinite Jump",
    Description = "Jump endlessly in midair",
    Flag = "ON_InfiniteJump",
    Default = false,
    Callback = function(v) ON_Options.InfiniteJump = v end,
})
ON_Tabs.Player:AddSection({ Title = "utility" })
ON_AddToggle(ON_Tabs.Player, {
    Title = "Anti-AFK",
    Description = "Prevents the idle kick",
    Flag = "ON_AntiAFK",
    Default = true,
    Callback = function(v) ON_Options.AntiAFK = v end,
})

ON_Tabs.Server:AddSection({ Title = "connection" })
ON_Tabs.Server:AddButton({
    Title = "Rejoin",
    Description = "Reconnects to the same server",
    ButtonText = "Rejoin",
    Callback = function()
        ON_Notify("Server", "Reconnecting...", "Info", 2)
        task.spawn(function()
            task.wait(0.5)
            pcall(function() ON_TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, ON_LocalPlayer) end)
        end)
    end,
})
ON_Tabs.Server:AddButton({
    Title = "Server Hop",
    Description = "Joins another public server with an open slot",
    ButtonText = "Hop",
    Callback = ON_ServerHop,
})
ON_Tabs.Server:AddSection({ Title = "character" })
ON_Tabs.Server:AddButton({
    Title = "Respawn",
    Description = "Forces your character to respawn",
    ButtonText = "Respawn",
    Callback = function()
        pcall(function() ON_LocalPlayer:LoadCharacter() end)
    end,
})

ON_Tabs.Settings:AddSection({ Title = "script" })
ON_Tabs.Settings:AddLabel("RightShift: minimize/restore the window")
ON_Tabs.Settings:AddButton({
    Title = "Reload Game Modules",
    Description = "Re-reads the game's modules if a feature stopped after an update",
    ButtonText = "Reload",
    Callback = function()
        ON_ModCache = {}
        PlayerDataService = ON_Require("PlrDataService", 5) or PlayerDataService
        ON_LastRanks = ON_SnapshotRanks()
        ON_UpgradeNote = ""
        ON_SwingNote = ""
        ON_LegitFails = 0
        if ON_UpgradeReady() and ON_Data() then
            ON_Notify("System", "Modules and data reloaded.", "Success", 3)
        else
            ON_Notify("System", "Some modules are still missing.", "Warning", 4)
        end
    end,
})
ON_Tabs.Settings:AddButton({
    Title = "Unload Script",
    Description = "Turns everything off, restores the game and closes the UI",
    ButtonText = "Unload",
    Callback = function()
        if ON_Unload then ON_Unload() end
    end,
})
ON_Window:BuildConfigSection(ON_Tabs.Settings)

ON_Hold(ON_RunService.Heartbeat:Connect(function(dt)
    if not ON_Running then return end
    local now = os.clock()

    if ON_Options.AutoSwing then pcall(ON_Swing, now) end

    ON_Acc.upgrade += dt
    if ON_Acc.upgrade >= math.max(ON_Options.UpgradeDelay, 0.1) then
        ON_Acc.upgrade = 0
        if ON_Options.AutoUpgrade then
            if ON_UpgradeReady() then
                local picked = ON_SelectedUpgrades()
                if #picked == 0 then
                    ON_UpgradeNote = "No upgrade selected."
                else
                    for _, kind in ipairs(picked) do
                        ON_TryUpgrade(kind)
                    end
                end
            else
                ON_UpgradeNote = "Upgrade modules not loaded yet."
            end
        end
    end

    ON_Acc.info += dt
    if ON_Acc.info >= 0.5 then
        ON_Acc.info = 0
        pcall(ON_UpdateInfo)
    end

    ON_Acc.world += dt
    if ON_Acc.world >= 1 then
        ON_Acc.world = 0
        if ON_Options.PlayerESP then ON_ESPUpdate() end
        if ON_FOVSet then ON_ApplyFOV() end
    end
end))

ON_Hold(ON_RunService.RenderStepped:Connect(function()
    if not ON_Running then return end
    if ON_Options.Fullbright then ON_ApplyFullbright() end
    if ON_Options.NoFog then ON_ApplyNoFog() end
end))

ON_Hold(ON_UserInputService.JumpRequest:Connect(function()
    if ON_Options.InfiniteJump and ON_Hum then
        ON_Hum:ChangeState(Enum.HumanoidStateType.Jumping)
    end
end))

ON_Hold(ON_LocalPlayer.Idled:Connect(function()
    if ON_Options.AntiAFK then
        pcall(function()
            ON_VirtualUser:CaptureController()
            ON_VirtualUser:ClickButton2(Vector2.new())
        end)
    end
end))

ON_Unload = function()
    ON_Running = false
    for key, value in pairs(ON_Options) do
        if type(value) == "boolean" then ON_Options[key] = false end
    end
    for _, t in ipairs(ON_Toggles) do pcall(function() t:Set(false, true) end) end
    for _, c in ipairs(ON_Lifespan) do pcall(function() c:Disconnect() end) end
    ON_Lifespan = {}
    ON_ESPClear()
    ON_RestoreFullbright()
    ON_RestoreFog()
    ON_RestoreFOV()
    genv.ON_UNLOAD = nil
    pcall(function() ON_Eazy:Destroy() end)
end
genv.ON_UNLOAD = ON_Unload

ON_Notify("OP NINJA Hub", "v" .. ON_Version .. " loaded.", "Success", 3)