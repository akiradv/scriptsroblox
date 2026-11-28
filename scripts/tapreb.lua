local genv = (getgenv and getgenv()) or _G
if genv.TAP_UNLOAD then pcall(genv.TAP_UNLOAD) end

local Tap_EZ = loadstring(game:HttpGet("https://raw.githubusercontent.com/akiradv/eazyuilib/main/eazyui.lua"))()
local Tap_Version = "1.0.1"

local Tap_Players = game:GetService("Players")
local Tap_Runs = game:GetService("RunService")
local Tap_Input = game:GetService("UserInputService")
local Tap_VUser = game:GetService("VirtualUser")
local Tap_Reps = game:GetService("ReplicatedStorage")
local Tap_Workspace = game:GetService("Workspace")
local Tap_TpSvc = game:GetService("TeleportService")
local Tap_LocalPlayer = Tap_Players.LocalPlayer

local Tap_Options = {
    AutoTap = false, AutoHatch = false, AutoRebirth = false, AutoEquip = false,
    AntiAFK = true, WalkSpeed = 16, JumpPower = 50,
    InfJump = false, Noclip = false, Fly = false, FlySpeed = 50,
    TapDelay = 0.11, SelectedEgg = "Basic",
}

local Tap_Remotes = {}
local Tap_Api = nil
local Tap_Seq = { Hatch = 1 }
local Tap_Lifespan = {}
local Tap_Running = true
local Tap_NoclipParts = {}
local Tap_Fly = { bv = nil, bg = nil, hrp = nil }

local function Tap_Hold(c)
    Tap_Lifespan[#Tap_Lifespan + 1] = c
    return c
end

local function Tap_GetHRP()
    local c = Tap_LocalPlayer.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function Tap_GetHum()
    local c = Tap_LocalPlayer.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end

local function Tap_ResolveApi()
    if Tap_Api then return true end
    local ok, api = pcall(function()
        local controllers = Tap_Reps:FindFirstChild("Controllers")
        local gameFolder = controllers and controllers:FindFirstChild("Game")
        local mod = gameFolder and gameFolder:FindFirstChild("TapController")
        if not mod then return nil end
        return require(mod)
    end)
    if ok and type(api) == "table" and type(api.Tap) == "function" then
        Tap_Api = api
        return true
    end
    return false
end

local function Tap_FindRemotes()
    local RS = Tap_Reps:FindFirstChild("RemoteServices")
    if not RS then return false end
    local function get(service, folder, name)
        local svc = RS:FindFirstChild(service)
        local f = svc and svc:FindFirstChild(folder)
        return f and f:FindFirstChild(name)
    end
    Tap_Remotes.Hatch = get("EggService", "RE", "EggHatchRequested")
    Tap_Remotes.Rebirth = get("RebirthService", "RE", "RebirthRequested")
    Tap_Remotes.Equip = get("PetService", "RE", "PetActionRequested")
    return Tap_Remotes.Hatch ~= nil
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
    Movement = Tap_Window:AddTab({ Title = "Movement", Icon = "navigation" }),
    Teleport = Tap_Window:AddTab({ Title = "Teleport", Icon = "map" }),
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
    Content = "Script: v" .. Tap_Version .. "\nUI Library: Eazy UI " .. Tap_EZ.Version .. "\nDeveloper: AkiraDev\nGitHub: github.com/akiradv"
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
    Title = "Auto Tap",
    Description = "Continuously taps the screen to generate coins",
    Flag = "Tap_AutoTap",
    Default = false,
    Callback = function(v)
        if v and not Tap_ResolveApi() then
            Tap_Options.AutoTap = false
            Tap_EZ:Notify({ Title = "Auto Tap", Content = "TapController not available on this executor.", Style = "Warning", Duration = 4 })
            return
        end
        Tap_Options.AutoTap = v
    end
})

Tap_Tabs.Farm:AddSlider({
    Title = "Tap Delay",
    Description = "0.11 is the game's own throttle floor. Lower gets discarded.",
    Min = 0.11, Max = 0.5, Default = 0.11, Step = 0.01,
    Flag = "Tap_Delay",
    Callback = function(v) Tap_Options.TapDelay = v end
})

Tap_Tabs.Farm:AddSection({ Title = "eggs" })

Tap_AddToggle(Tap_Tabs.Farm, {
    Title = "Auto Hatch",
    Description = "Automatically hatches eggs",
    Flag = "Tap_AutoHatch",
    Default = false,
    Callback = function(v) Tap_Options.AutoHatch = v end
})

local Tap_EggDropdown = Tap_Tabs.Farm:AddDropdown({
    Title = "Select Egg",
    Description = "Which egg to hatch",
    Values = { "Basic" },
    Default = "Basic",
    Flag = "Tap_Egg",
    Callback = function(v) Tap_Options.SelectedEgg = v end
})

Tap_Tabs.Farm:AddSection({ Title = "progress" })

Tap_AddToggle(Tap_Tabs.Farm, {
    Title = "Auto Rebirth",
    Description = "Automatically rebirths when possible",
    Flag = "Tap_AutoRebirth",
    Default = false,
    Callback = function(v) Tap_Options.AutoRebirth = v end
})

Tap_AddToggle(Tap_Tabs.Farm, {
    Title = "Equip Best Pets",
    Description = "Automatically equips your strongest pets",
    Flag = "Tap_AutoEquip",
    Default = false,
    Callback = function(v) Tap_Options.AutoEquip = v end
})

Tap_Tabs.Movement:AddSection({ Title = "character" })

Tap_Tabs.Movement:AddSlider({
    Title = "Walk Speed",
    Description = "Movement speed",
    Min = 16, Max = 200, Default = 16, Step = 1,
    Flag = "Tap_WalkSpeed",
    Callback = function(v)
        Tap_Options.WalkSpeed = v
        local hum = Tap_GetHum()
        if hum then hum.WalkSpeed = v end
    end
})

Tap_Tabs.Movement:AddSlider({
    Title = "Jump Power",
    Description = "Jump height",
    Min = 50, Max = 300, Default = 50, Step = 5,
    Flag = "Tap_JumpPower",
    Callback = function(v)
        Tap_Options.JumpPower = v
        local hum = Tap_GetHum()
        if hum then
            hum.UseJumpPower = true
            hum.JumpPower = v
        end
    end
})

Tap_AddToggle(Tap_Tabs.Movement, {
    Title = "Infinite Jump",
    Description = "Jump multiple times in the air",
    Flag = "Tap_InfJump",
    Default = false,
    Callback = function(v) Tap_Options.InfJump = v end
})

Tap_AddToggle(Tap_Tabs.Movement, {
    Title = "Noclip",
    Description = "Walk through walls",
    Flag = "Tap_Noclip",
    Default = false,
    Callback = function(v)
        Tap_Options.Noclip = v
        if not v then Tap_RestoreNoclip() end
    end
})

Tap_AddToggle(Tap_Tabs.Movement, {
    Title = "Fly",
    Description = "Fly using WASD, Space and Shift",
    Flag = "Tap_Fly",
    Default = false,
    Callback = function(v)
        Tap_Options.Fly = v
        if not v then Tap_StopFly() end
    end
})

Tap_Tabs.Movement:AddSlider({
    Title = "Fly Speed",
    Description = "Speed while flying",
    Min = 20, Max = 200, Default = 50, Step = 10,
    Flag = "Tap_FlySpeed",
    Callback = function(v) Tap_Options.FlySpeed = v end
})

Tap_Tabs.Teleport:AddSection({ Title = "locations" })

Tap_Tabs.Teleport:AddButton({
    Title = "Teleport to Egg",
    Description = "Teleports to the selected egg",
    ButtonText = "Go",
    Callback = function()
        local eggs = Tap_Workspace:FindFirstChild("Eggs")
        local egg = eggs and eggs:FindFirstChild(Tap_Options.SelectedEgg)
        local hrp = Tap_GetHRP()
        if egg and hrp then
            local pos = egg:GetPivot().Position
            hrp.CFrame = CFrame.lookAt(pos + Vector3.new(0, 0, 5), pos)
        else
            Tap_EZ:Notify({ Title = "Teleport", Content = "Egg not found.", Style = "Warning", Duration = 2 })
        end
    end
})

Tap_Tabs.Teleport:AddButton({
    Title = "Teleport to Golden Machine",
    Description = "Teleports to the golden crafting station",
    ButtonText = "Go",
    Callback = function()
        local points = Tap_Workspace:FindFirstChild("InteractionPoints")
        local golden = points and points:FindFirstChild("Golden")
        local hrp = Tap_GetHRP()
        if golden and hrp then
            hrp.CFrame = CFrame.new(golden.Position + Vector3.new(0, 3, 5), golden.Position)
        else
            Tap_EZ:Notify({ Title = "Teleport", Content = "Machine not found.", Style = "Warning", Duration = 2 })
        end
    end
})

Tap_Tabs.Server:AddSection({ Title = "server" })

Tap_Tabs.Server:AddButton({
    Title = "Rejoin Server",
    Description = "Rejoins the same server you are in",
    ButtonText = "Rejoin",
    Callback = function()
        Tap_EZ:Notify({ Title = "System", Content = "Reconnecting to the same server...", Style = "Info", Duration = 2 })
        task.spawn(function()
            task.wait(0.5)
            local ok = pcall(function()
                Tap_TpSvc:TeleportToPlaceInstance(game.PlaceId, game.JobId, Tap_LocalPlayer)
            end)
            if not ok then
                Tap_EZ:Notify({ Title = "System", Content = "Rejoin failed on this executor.", Style = "Warning", Duration = 3 })
            end
        end)
    end
})

Tap_Tabs.Server:AddButton({
    Title = "Join Another Server",
    Description = "Joins a different public server",
    ButtonText = "Join",
    Callback = function()
        local ok = pcall(function()
            Tap_TpSvc:Teleport(game.PlaceId, Tap_LocalPlayer)
        end)
        if not ok then
            Tap_EZ:Notify({ Title = "System", Content = "Teleport failed on this executor.", Style = "Warning", Duration = 3 })
        end
    end
})

Tap_Tabs.Settings:AddSection({ Title = "utility" })

Tap_AddToggle(Tap_Tabs.Settings, {
    Title = "Anti-AFK",
    Description = "Prevents you from being kicked for idling",
    Flag = "Tap_AntiAFK",
    Default = true,
    Callback = function(v) Tap_Options.AntiAFK = v end
})

Tap_Tabs.Settings:AddButton({
    Title = "Refresh Game Remotes",
    Description = "Rescans for game interactions if a feature stops working",
    ButtonText = "Refresh",
    Callback = function()
        Tap_Api = nil
        local apiOk = Tap_ResolveApi()
        local remOk = Tap_FindRemotes()
        if apiOk and remOk then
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
    Content = "Developer: AkiraDev\nGitHub: github.com/akiradv\nDiscord: discord.gg/2ksQSAnnW6\n\nUI Library: Eazy UI " .. Tap_EZ.Version .. " by AkiraDev"
})

Tap_Hold(Tap_LocalPlayer.Idled:Connect(function()
    if Tap_Options.AntiAFK then
        pcall(function()
            Tap_VUser:CaptureController()
            Tap_VUser:ClickButton2(Vector2.new())
        end)
    end
end))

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

local Tap_EggList = {}

local function Tap_RefreshEggs()
    local eggs = Tap_Workspace:FindFirstChild("Eggs")
    if not eggs then return end
    local names = {}
    for _, egg in ipairs(eggs:GetChildren()) do
        if egg:IsA("Model") then names[#names + 1] = egg.Name end
    end
    if #names == 0 then return end
    table.sort(names)
    local changed = #names ~= #Tap_EggList
    if not changed then
        for i, n in ipairs(names) do
            if n ~= Tap_EggList[i] then changed = true; break end
        end
    end
    if not changed then return end
    Tap_EggList = names
    if Tap_EggDropdown and Tap_EggDropdown.SetValues then
        pcall(function() Tap_EggDropdown:SetValues(names) end)
    end
    local found = false
    for _, n in ipairs(names) do
        if n == Tap_Options.SelectedEgg then found = true; break end
    end
    if not found then Tap_Options.SelectedEgg = names[1] end
end

Tap_Hold(Tap_Workspace.ChildAdded:Connect(function(obj)
    if obj.Name == "Eggs" then
        task.wait(1)
        Tap_RefreshEggs()
    end
end))

task.spawn(function()
    while Tap_Running and not Tap_FindRemotes() do task.wait(1) end
    Tap_RefreshEggs()
end)

task.spawn(function()
    while Tap_Running and not Tap_ResolveApi() do task.wait(1) end
    if Tap_Running then
        Tap_EZ:Notify({ Title = "Tap Simulator Hub", Content = "TapController loaded.", Style = "Info", Duration = 3 })
    end
end)

task.spawn(function()
    while Tap_Running do
        if Tap_Options.AutoTap and Tap_Api then
            pcall(function() Tap_Api:Tap() end)
            task.wait(Tap_Options.TapDelay)
        else
            task.wait(0.11)
        end
    end
end)

task.spawn(function()
    while Tap_Running do
        if Tap_Options.AutoHatch and Tap_Remotes.Hatch then
            pcall(function()
                Tap_Remotes.Hatch:FireServer({
                    Egg = Tap_Options.SelectedEgg,
                    Auto = false,
                    Count = 1,
                    Seq = Tap_Seq.Hatch,
                })
            end)
            Tap_Seq.Hatch += 1
            task.wait(0.5)
        else
            task.wait(0.2)
        end
    end
end)

task.spawn(function()
    while Tap_Running do
        if Tap_Options.AutoRebirth and Tap_Remotes.Rebirth then
            pcall(function() Tap_Remotes.Rebirth:FireServer({ Index = 1 }) end)
        end
        task.wait(0.2)
    end
end)

task.spawn(function()
    while Tap_Running do
        if Tap_Options.AutoEquip and Tap_Remotes.Equip then
            pcall(function() Tap_Remotes.Equip:FireServer({ Action = "EquipBest", Mode = "Clicks" }) end)
            task.wait(3)
        else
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
    for _, t in ipairs(Tap_Toggles) do pcall(function() t:Set(false, true) end) end
    Tap_StopFly()
    Tap_RestoreNoclip()
    local hum = Tap_GetHum()
    if hum then
        hum.WalkSpeed = 16
        hum.UseJumpPower = true
        hum.JumpPower = 50
        hum.PlatformStand = false
    end
    for _, c in ipairs(Tap_Lifespan) do c:Disconnect() end
    Tap_Lifespan = {}
    genv.TAP_UNLOAD = nil
    pcall(function()
        if Tap_Window.Destroy then Tap_Window:Destroy()
        elseif Tap_EZ.Destroy then Tap_EZ:Destroy() end
    end)
end
genv.TAP_UNLOAD = Tap_Unload

Tap_EZ:Notify({ Title = "Tap Simulator Hub", Content = "v" .. Tap_Version .. " loaded successfully", Style = "Success", Duration = 3 })