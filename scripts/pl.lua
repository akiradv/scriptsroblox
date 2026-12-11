local PL_Eazy = loadstring(game:HttpGet("https://raw.githubusercontent.com/akiradv/eazyuilib/refs/heads/main/eazyui.lua"))()
local PL_Version = "1.0.1"
local PL_UIVersion = PL_Eazy.Version

local PL_Players = game:GetService("Players")
local PL_LocalPlayer = PL_Players.LocalPlayer
local PL_Workspace = game:GetService("Workspace")
local PL_ReplicatedStorage = game:GetService("ReplicatedStorage")
local PL_RunService = game:GetService("RunService")
local PL_UserInput = game:GetService("UserInputService")
local PL_CoreGui = game:GetService("CoreGui")
local PL_Teams = game:GetService("Teams")
local PL_CollectionService = game:GetService("CollectionService")
local PL_TeleportService = game:GetService("TeleportService")
local PL_VirtualUser = game:GetService("VirtualUser")
local PL_VirtualInput = game:GetService("VirtualInputManager")
local PL_Lighting = game:GetService("Lighting")

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local PL_Env = _G
pcall(function()
    if type(getgenv) == "function" then
        local shared = getgenv()
        if type(shared) == "table" then
            PL_Env = shared
        end
    end
end)

if type(PL_Env.PL_Cleanup) == "function" then
    pcall(PL_Env.PL_Cleanup)
end

local PL_Config = PL_Env.PL_Config
if type(PL_Config) ~= "table" then
    PL_Config = {}
    PL_Env.PL_Config = PL_Config
end

local PL_Defaults = {
    Hitbox = false,
    HitboxSize = 8,
    HitboxTransparency = 0.85,
    HitboxTeamCheck = true,
    HitboxSkipGuards = false,
    HitboxSkipInmates = false,
    HitboxSkipCriminals = false,
    HitboxSkipForceField = false,
    HitboxSkipFriends = true,
    SilentAim = false,
    SilentFOV = 200,
    SilentChance = 90,
    Silent360 = false,
    TargetPart = "Head",
    TargetMode = "Distance",
    TeamCheck = true,
    WallCheck = false,
    Priority = "Auto",
    OnlyPriority = false,
    PreferArmed = true,
    Predict = false,
    PredictAmount = 0.08,
    ShowFOV = false,
    AutoSort = false,
    FirstWeapon = "Auto",
    SortOpenInventory = true,
    ESP = false,
    ESPPanel = true,
    ESPName = true,
    ESPHealthText = true,
    ESPTool = true,
    ESPDistance = true,
    VehicleESP = false,
    Day = false,
    Night = false,
    ColorGuard = "#4696F0",
    ColorInmate = "#F0963C",
    ColorCriminal = "#EB4646",
    ColorNeutral = "#B4B4B4",
    ColorVehicle = "#F0D23C",
    WalkSpeed = 16,
    JumpHeight = 5.5,
    InfJump = false,
    Noclip = false,
    Fly = false,
    FlySpeed = 60,
    AntiAFK = true,
}
for key, value in pairs(PL_Defaults) do
    if PL_Config[key] == nil then
        PL_Config[key] = value
    end
end
PL_Config.ArrestAura = nil
PL_Config.NoJumpCooldown = nil
PL_Config.ESPRange = nil
PL_Config.SilentBullet = nil
PL_Config.AntiArrest = nil
PL_Config.AntiArrestRange = nil
PL_Config.SortReverse = nil
PL_Config.StreamAssist = nil

local PL_Tune = {
    ScanInterval = 0.04,
    HitboxInterval = 0.05,
    SlowInterval = 0.2,
    SortInterval = 3,
    StreamInterval = 2,
    StreamTargets = 6,
    SortTimeout = 30,
    SortOpenWait = 0.3,
    SortEquipWait = 0.25,
    SortClearWait = 1,
    SortInsertWait = 0.2,
    SortSettleWait = 0.4,
    SortRefreshWait = 0.35,
    SortCloseWait = 0.2,
    RenderFrames = 2,
    RespawnWait = 0.6,
    RespawnSettle = 2,
    TargetResetWait = 0.25,
    KeyWait = 0.05,
    ServerDelay = 0.5,
    UnloadDelay = 0.4,
    FlyForce = 1e5,
    FlyGyroPower = 1e4,
    TeleportLift = 3,
    GiverPlaceWait = 0.2,
    GiverFireWait = 0.25,
    GiverRetryWait = 0.1,
    GiverReturnWait = 0.1,
    GiverSpawnTimeout = 15,
    GiverSpawnPoll = 0.25,
    GiverAllGap = 0.15,
    LockFovScale = 1.2,
    PriorityBonus = 0.4,
    PriorityPenalty = 0.5,
    ArmedBonus = 0.25,
    VisibleBonus = 0.2,
    ChanceRoll = 100,
    RankTaser = 100,
    RankUtility = 110,
    RankGun = 200,
    RankPistol = 300,
    RankMelee = 400,
    RankOther = 500,
    DayTime = "12:00:00",
    NightTime = "00:00:00",
}

local PL_Look = {
    PlayerFill = 0.6,
    VehicleFill = 0.7,
    LabelWidth = 240,
    LabelHeight = 44,
    NameHeight = 20,
    InfoHeight = 18,
    InfoOffset = 21,
    NameSize = 15,
    InfoSize = 13,
    LabelLift = 3,
    LabelRange = 100000,
    FovStroke = 1.5,
    FovStrokeAlpha = 0.25,
    DayBrightness = 2,
    NightBrightness = 1,
    DayAmbient = Color3.fromRGB(140, 140, 140),
    NightAmbient = Color3.fromRGB(60, 60, 80),
    ClearFog = 100000,
}

local PL_Running = true
local PL_Connections = {}
local PL_Window
local PL_HitboxSaved = {}
local PL_CollideSaved = {}
local PL_DisabledScripts = {}
local PL_FriendCache = {}
local PL_ESPFolder = nil
local PL_ESP = {}
local PL_VESP = {}
local PL_Givers = {}
local PL_GettingGun = false
local PL_Sorting = false
local PL_SortStarted = 0
local PL_AppliedOrder = ""
local PL_RespawnAt = 0
local PL_Locations = {}
local PL_NextSlow = 0
local PL_NextHitbox = 0
local PL_NextScan = 0
local PL_NextSort = 0
local PL_NextStream = 0
local PL_BackpackSig = ""
local PL_FOVGui = nil
local PL_FOVCircle = nil
local PL_Target = nil
local PL_SilentHooked = false
local PL_SilentHits = 0
local PL_FlyToggle = nil
local PL_FlyBV = nil
local PL_FlyBG = nil
local PL_FlyConn = nil
local PL_FlyUpUntil = nil
local PL_LightSaved = nil
local PL_CollisionScripts = nil

local PL_RayParams = RaycastParams.new()
PL_RayParams.FilterType = Enum.RaycastFilterType.Exclude
PL_RayParams.IgnoreWater = true

if type(PL_Env.PL_Silent) ~= "table" then
    PL_Env.PL_Silent = { position = nil, origin = nil }
end
local PL_Silent = PL_Env.PL_Silent

local PL_Interact = nil
local PL_GiverPressed = nil
local PL_TeamRemote = nil
pcall(function()
    local folder = PL_ReplicatedStorage:WaitForChild("Remotes", 5)
    if folder then
        PL_Interact = folder:FindFirstChild("InteractWithItem")
        PL_GiverPressed = folder:FindFirstChild("GiverPressed")
        PL_TeamRemote = folder:FindFirstChild("RequestTeamChange")
    end
end)

local PL_GunSet = {}
local PL_GunNames = {}
local PL_MeleeSet = {}
pcall(function()
    local tools = PL_ReplicatedStorage:WaitForChild("Tools", 5)
    local guns = tools:WaitForChild("Guns", 5)
    for _, gun in ipairs(guns:GetChildren()) do
        PL_GunNames[#PL_GunNames + 1] = gun.Name
        PL_GunSet[gun.Name] = true
    end
    table.sort(PL_GunNames)
    local melees = tools:FindFirstChild("Melees")
    if melees then
        for _, melee in ipairs(melees:GetChildren()) do
            PL_GunSet[melee.Name] = true
            PL_MeleeSet[melee.Name] = true
        end
    end
    PL_GunSet["Taser"] = true
end)

local PL_Pistols = { M9 = true, Revolver = true }
local PL_WeaponPriority = { "AK-47", "Remington 870", "MP5", "M4A1", "FAL", "EBR" }
local PL_PriorityIndex = {}
for index, name in ipairs(PL_WeaponPriority) do
    PL_PriorityIndex[name] = index
end

local function PL_Rank(name)
    if PL_Config.FirstWeapon ~= "Auto" and name == PL_Config.FirstWeapon then
        return 0
    end
    local preset = PL_PriorityIndex[name]
    if preset then
        return preset
    end
    if name == "Taser" then
        return PL_Tune.RankTaser
    end
    if name == "Handcuffs" or name == "Riot Shield" then
        return PL_Tune.RankUtility
    end
    if PL_Pistols[name] then
        return PL_Tune.RankPistol
    end
    if PL_MeleeSet[name] then
        return PL_Tune.RankMelee
    end
    if PL_GunSet[name] then
        return PL_Tune.RankGun
    end
    return PL_Tune.RankOther
end

local function PL_Track(connection)
    table.insert(PL_Connections, connection)
    return connection
end

local function PL_Notify(title, content, style, duration)
    task.defer(function()
        pcall(function()
            PL_Eazy:Notify({
                Title = title,
                Content = content,
                Style = style or "Info",
                Duration = duration or 4,
            })
        end)
    end)
end

local function PL_Character()
    return PL_LocalPlayer.Character
end

local function PL_Humanoid()
    local char = PL_Character()
    return char and char:FindFirstChildOfClass("Humanoid")
end

local function PL_Root()
    local char = PL_Character()
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function PL_Backpack()
    return PL_LocalPlayer:FindFirstChild("Backpack")
end

local function PL_Camera()
    return PL_Workspace.CurrentCamera
end

local function PL_FromHex(text)
    if type(text) ~= "string" or #text < 7 then
        return Color3.new(1, 1, 1)
    end
    local r = tonumber(string.sub(text, 2, 3), 16)
    local g = tonumber(string.sub(text, 4, 5), 16)
    local b = tonumber(string.sub(text, 6, 7), 16)
    if not (r and g and b) then
        return Color3.new(1, 1, 1)
    end
    return Color3.fromRGB(r, g, b)
end

local function PL_ToHex(color)
    return string.format("#%02X%02X%02X",
        math.floor(color.R * 255 + 0.5),
        math.floor(color.G * 255 + 0.5),
        math.floor(color.B * 255 + 0.5))
end

local function PL_IsFriend(player)
    local cached = PL_FriendCache[player.UserId]
    if cached ~= nil then
        return cached
    end
    local ok, result = pcall(function()
        return PL_LocalPlayer:IsFriendsWith(player.UserId)
    end)
    local value = ok and result == true
    PL_FriendCache[player.UserId] = value
    return value
end

local function PL_DisableScript(obj)
    if not obj then
        return
    end
    if obj:IsA("LocalScript") or obj:IsA("Script") then
        if PL_DisabledScripts[obj] == nil then
            PL_DisabledScripts[obj] = obj.Disabled
        end
        obj.Disabled = true
    end
end

local function PL_RestoreScript(obj)
    if not obj then
        return
    end
    local saved = PL_DisabledScripts[obj]
    if saved ~= nil then
        if obj.Parent then
            pcall(function()
                obj.Disabled = saved
            end)
        end
        PL_DisabledScripts[obj] = nil
    end
end

local function PL_RestoreScripts()
    for obj, saved in pairs(PL_DisabledScripts) do
        if obj.Parent then
            pcall(function()
                obj.Disabled = saved
            end)
        end
        PL_DisabledScripts[obj] = nil
    end
end

local function PL_ApplyCollisionBypass()
    if not PL_CollisionScripts then
        local folder = PL_ReplicatedStorage:FindFirstChild("Scripts")
        PL_CollisionScripts = folder and folder:FindFirstChild("CharacterCollision")
    end
    PL_DisableScript(PL_CollisionScripts)
    local char = PL_Character()
    if char then
        PL_DisableScript(char:FindFirstChild("CharacterCollision"))
    end
end

local function PL_SetInfJump(state)
    PL_Config.InfJump = state == true
    local char = PL_Character()
    local antiJump = char and char:FindFirstChild("AntiJump")
    if PL_Config.InfJump then
        PL_DisableScript(antiJump)
    else
        PL_RestoreScript(antiJump)
    end
end

local function PL_HitboxRestore(part)
    local saved = PL_HitboxSaved[part]
    if not saved then
        return
    end
    if part.Parent then
        part.Size = saved.size
        part.Transparency = saved.transparency
        part.CanCollide = saved.collide
    end
    PL_HitboxSaved[part] = nil
end

local function PL_ShouldExpand(player)
    if player == PL_LocalPlayer then
        return false, "self"
    end
    local char = player.Character
    if not char then
        return false, "no char"
    end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then
        return false, "no humanoid"
    end
    if hum.Health <= 0 then
        return false, "dead"
    end
    local teamName = player.Team and player.Team.Name
    if PL_Config.HitboxTeamCheck and player.Team and player.Team == PL_LocalPlayer.Team then
        return false, "same team"
    end
    if PL_Config.HitboxSkipGuards and teamName == "Guards" then
        return false, "guards"
    end
    if PL_Config.HitboxSkipInmates and teamName == "Inmates" then
        return false, "inmates"
    end
    if PL_Config.HitboxSkipCriminals and teamName == "Criminals" then
        return false, "criminals"
    end
    if PL_Config.HitboxSkipForceField and char:FindFirstChildOfClass("ForceField") then
        return false, "forcefield"
    end
    if PL_Config.HitboxSkipFriends and PL_IsFriend(player) then
        return false, "friend"
    end
    return true, nil
end

local function PL_UpdateHitboxes()
    local wanted = {}
    if PL_Config.Hitbox then
        local size = PL_Config.HitboxSize
        local box = Vector3.new(size, size, size)
        for _, player in ipairs(PL_Players:GetPlayers()) do
            if PL_ShouldExpand(player) then
                local hrp = player.Character:FindFirstChild("HumanoidRootPart")
                if hrp and hrp:IsA("BasePart") then
                    if PL_HitboxSaved[hrp] == nil then
                        PL_HitboxSaved[hrp] = {
                            size = hrp.Size,
                            transparency = hrp.Transparency,
                            collide = hrp.CanCollide,
                        }
                    end
                    hrp.Size = box
                    hrp.Transparency = PL_Config.HitboxTransparency
                    hrp.CanCollide = false
                    wanted[hrp] = true
                end
            end
        end
    end
    for part in pairs(PL_HitboxSaved) do
        if not wanted[part] then
            PL_HitboxRestore(part)
        end
    end
end

local function PL_HitboxReport()
    local expanded = 0
    local skipped = {}
    for _ in pairs(PL_HitboxSaved) do
        expanded += 1
    end
    for _, player in ipairs(PL_Players:GetPlayers()) do
        local ok, reason = PL_ShouldExpand(player)
        if not ok and reason ~= "self" then
            skipped[#skipped + 1] = player.Name .. "(" .. reason .. ")"
        end
    end
    local text = "expanded " .. expanded .. " players"
    if #skipped > 0 then
        text = text .. " | skipped: " .. table.concat(skipped, ", ")
    end
    PL_Notify("Hitbox", text, "Info", 8)
end

local function PL_SetPartCollide(char, state)
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            if state == false then
                if PL_CollideSaved[part] == nil then
                    PL_CollideSaved[part] = part.CanCollide
                end
                part.CanCollide = false
            else
                local saved = PL_CollideSaved[part]
                if saved ~= nil then
                    part.CanCollide = saved
                    PL_CollideSaved[part] = nil
                end
            end
        end
    end
end

local function PL_ApplyNoclip()
    local char = PL_Character()
    if char then
        PL_SetPartCollide(char, false)
    end
end

local function PL_RestoreNoclip()
    for part, saved in pairs(PL_CollideSaved) do
        if part.Parent then
            part.CanCollide = saved
        end
        PL_CollideSaved[part] = nil
    end
end

local function PL_ApplyStats()
    local hum = PL_Humanoid()
    if not hum then
        return
    end
    local speed = PL_Config.WalkSpeed
    local jump = PL_Config.JumpHeight
    if speed > PL_Defaults.WalkSpeed and hum.WalkSpeed ~= speed then
        hum.WalkSpeed = speed
    end
    if jump > PL_Defaults.JumpHeight then
        if hum.UseJumpPower then
            hum.UseJumpPower = false
        end
        if hum.JumpHeight ~= jump then
            hum.JumpHeight = jump
        end
    end
end

local PL_FlyControls
local PL_FlyControlsTried = false
local function PL_GetFlyControls()
    if PL_FlyControls then
        return PL_FlyControls
    end
    if PL_FlyControlsTried then
        return nil
    end
    local ok, module = pcall(function()
        local scripts = PL_LocalPlayer:FindFirstChild("PlayerScripts")
        if not scripts then
            return nil
        end
        PL_FlyControlsTried = true
        local req = require
        return req(scripts:WaitForChild("PlayerModule", 3))
    end)
    if ok and type(module) == "table" then
        local okGet, controls = pcall(function()
            return module:GetControls()
        end)
        if okGet and controls then
            PL_FlyControls = controls
        end
    end
    return PL_FlyControls
end

local function PL_FlyMoveVector()
    local cam = PL_Camera()
    if not cam then
        return Vector3.zero
    end
    local move = Vector3.zero
    local controls = PL_GetFlyControls()
    if controls then
        local ok, v = pcall(function()
            return controls:GetMoveVector()
        end)
        if ok and typeof(v) == "Vector3" and v.Magnitude > 0.01 then
            move = cam.CFrame:VectorToWorldSpace(v)
        end
    end
    if move.Magnitude <= 0.01 then
        if PL_UserInput:IsKeyDown(Enum.KeyCode.W) then
            move += cam.CFrame.LookVector
        end
        if PL_UserInput:IsKeyDown(Enum.KeyCode.S) then
            move -= cam.CFrame.LookVector
        end
        if PL_UserInput:IsKeyDown(Enum.KeyCode.A) then
            move -= cam.CFrame.RightVector
        end
        if PL_UserInput:IsKeyDown(Enum.KeyCode.D) then
            move += cam.CFrame.RightVector
        end
    end
    if move.Magnitude <= 0.01 then
        local hum = PL_Humanoid()
        if hum and hum.MoveDirection.Magnitude > 0.05 then
            move = hum.MoveDirection
        end
    end
    if PL_UserInput:IsKeyDown(Enum.KeyCode.Space)
        or PL_UserInput:IsKeyDown(Enum.KeyCode.ButtonA)
        or (PL_FlyUpUntil and tick() < PL_FlyUpUntil) then
        move += Vector3.yAxis
    end
    if PL_UserInput:IsKeyDown(Enum.KeyCode.LeftControl) or PL_UserInput:IsKeyDown(Enum.KeyCode.ButtonB) then
        move -= Vector3.yAxis
    end
    return move
end

local function PL_FlyStop()
    if PL_FlyConn then
        PL_FlyConn:Disconnect()
        PL_FlyConn = nil
    end
    if PL_FlyBV then
        PL_FlyBV:Destroy()
        PL_FlyBV = nil
    end
    if PL_FlyBG then
        PL_FlyBG:Destroy()
        PL_FlyBG = nil
    end
    local hum = PL_Humanoid()
    if hum then
        hum.PlatformStand = false
    end
end

local function PL_FlyStart()
    PL_FlyStop()
    local hrp = PL_Root()
    local hum = PL_Humanoid()
    if not (hrp and hum) then
        return
    end

    hum.PlatformStand = true

    local force = Vector3.new(PL_Tune.FlyForce, PL_Tune.FlyForce, PL_Tune.FlyForce)
    local bv = Instance.new("BodyVelocity")
    bv.Name = "PL_FlyVelocity"
    bv.MaxForce = force
    bv.Velocity = Vector3.zero
    bv.Parent = hrp

    local bg = Instance.new("BodyGyro")
    bg.Name = "PL_FlyGyro"
    bg.MaxTorque = force
    bg.P = PL_Tune.FlyGyroPower
    bg.CFrame = hrp.CFrame
    bg.Parent = hrp

    PL_FlyBV = bv
    PL_FlyBG = bg

    PL_FlyConn = PL_RunService.Heartbeat:Connect(function()
        if not PL_Running or not PL_Config.Fly then
            return
        end
        if not PL_FlyBV or not PL_FlyBV.Parent then
            return
        end
        local cam = PL_Camera()
        if not cam then
            return
        end
        local cf = cam.CFrame
        local move = PL_FlyMoveVector()
        if move.Magnitude > 0 then
            PL_FlyBV.Velocity = move.Unit * PL_Config.FlySpeed
        else
            PL_FlyBV.Velocity = Vector3.zero
        end
        if PL_FlyBG and PL_FlyBG.Parent then
            PL_FlyBG.CFrame = cf
        end
    end)
end

local function PL_SetFly(state)
    PL_Config.Fly = state == true
    if PL_Config.Fly then
        PL_FlyStart()
    else
        PL_FlyStop()
    end
end

local function PL_ReadBackpack()
    local backpack = PL_Backpack()
    if not backpack then
        return {}
    end
    local names = {}
    for _, child in ipairs(backpack:GetChildren()) do
        if child:IsA("Tool") then
            names[#names + 1] = child.Name
        end
    end
    return names
end

local function PL_BackpackOrder()
    if PL_AppliedOrder ~= "" then
        return PL_AppliedOrder
    end
    local names = PL_ReadBackpack()
    table.sort(names)
    if #names == 0 then
        return "empty"
    end
    return table.concat(names, " > ")
end

local function PL_InventoryOpen()
    local ok, result = pcall(function()
        local gui = PL_CoreGui:FindFirstChild("RobloxGui")
        local backpack = gui and gui:FindFirstChild("Backpack")
        if not backpack then
            return nil
        end
        local panel = backpack:FindFirstChild("Inventory") or backpack:FindFirstChild("Hotbar")
        if panel and panel:IsA("GuiObject") then
            return panel.Visible
        end
        return nil
    end)
    if ok then
        return result
    end
    return nil
end

local function PL_ToggleInventory()
    local ok = pcall(function()
        PL_VirtualInput:SendKeyEvent(true, Enum.KeyCode.Backquote, false, game)
    end)
    if not ok then
        return false
    end
    task.wait(PL_Tune.KeyWait)
    pcall(function()
        PL_VirtualInput:SendKeyEvent(false, Enum.KeyCode.Backquote, false, game)
    end)
    return true
end

local function PL_RenderWait()
    for _ = 1, PL_Tune.RenderFrames do
        PL_RunService.RenderStepped:Wait()
    end
end

local function PL_SortBackpack()
    if PL_Sorting then
        if os.clock() - PL_SortStarted < PL_Tune.SortTimeout then
            return -1, "busy", ""
        end
        PL_Sorting = false
    end

    local backpack = PL_Backpack()
    local char = PL_Character()
    local hum = PL_Humanoid()
    if not backpack or not char or not hum then
        return 0, "no backpack", ""
    end

    local held = char:FindFirstChildOfClass("Tool")

    if PL_Config.FirstWeapon ~= "Auto" then
        local have = false
        for _, name in ipairs(PL_ReadBackpack()) do
            if name == PL_Config.FirstWeapon then
                have = true
                break
            end
        end
        if held and held.Name == PL_Config.FirstWeapon then
            have = true
        end
        if not have then
            return 0, "missing first", ""
        end
    end

    local function cmp(a, b)
        local ra = PL_Rank(a.Name)
        local rb = PL_Rank(b.Name)
        if ra == rb then
            return a.Name < b.Name
        end
        return ra < rb
    end

    local all = {}
    for _, child in ipairs(backpack:GetChildren()) do
        if child:IsA("Tool") then
            all[#all + 1] = child
        end
    end
    if held then
        all[#all + 1] = held
    end
    if #all < 2 then
        return 0, "only one tool", ""
    end

    local ordered = table.clone(all)
    table.sort(ordered, cmp)

    local names = {}
    for _, tool in ipairs(ordered) do
        names[#names + 1] = tool.Name
    end
    local wanted = table.concat(names, " > ")

    PL_Sorting = true
    PL_SortStarted = os.clock()
    local opened = false
    local moved = {}
    local count = 0
    local reason = "ok"

    local ok = pcall(function()
        if PL_Config.SortOpenInventory and PL_InventoryOpen() ~= true then
            if PL_ToggleInventory() then
                opened = true
                task.wait(PL_Tune.SortOpenWait)
            end
        end

        pcall(function()
            hum:UnequipTools()
        end)
        task.wait(PL_Tune.SortEquipWait)

        local tools = {}
        for _, child in ipairs(backpack:GetChildren()) do
            if child:IsA("Tool") then
                tools[#tools + 1] = child
            end
        end
        if #tools < 2 then
            reason = "only one tool"
            return
        end

        table.sort(tools, cmp)

        for _, tool in ipairs(tools) do
            moved[#moved + 1] = tool
            tool.Parent = nil
        end
        PL_RenderWait()
        task.wait(PL_Tune.SortClearWait)
        PL_RenderWait()

        for _, tool in ipairs(tools) do
            tool.Parent = backpack
            PL_RenderWait()
            task.wait(PL_Tune.SortInsertWait)
        end
        task.wait(PL_Tune.SortSettleWait)

        PL_ToggleInventory()
        task.wait(PL_Tune.SortRefreshWait)
        PL_ToggleInventory()
        task.wait(PL_Tune.SortRefreshWait)
        PL_RenderWait()

        count = #tools
    end)

    pcall(function()
        for _, tool in ipairs(moved) do
            if tool and tool.Parent == nil then
                tool.Parent = backpack
                PL_RunService.Heartbeat:Wait()
            end
        end
    end)

    pcall(function()
        if opened then
            task.wait(PL_Tune.SortCloseWait)
            PL_ToggleInventory()
        end
    end)
    PL_Sorting = false

    if not ok then
        return 0, "error", ""
    end
    if count > 0 then
        PL_AppliedOrder = wanted
    end
    return count, reason, PL_BackpackOrder()
end

local function PL_BackpackSignature()
    local names = PL_ReadBackpack()
    local char = PL_Character()
    local held = char and char:FindFirstChildOfClass("Tool")
    if held then
        names[#names + 1] = held.Name
    end
    table.sort(names)
    return table.concat(names, "|")
end

local function PL_ESPContainer()
    if PL_ESPFolder and PL_ESPFolder.Parent then
        return PL_ESPFolder
    end
    PL_ESPFolder = Instance.new("Folder")
    PL_ESPFolder.Name = "PL_ESP"
    PL_ESPFolder.Parent = PL_Workspace
    return PL_ESPFolder
end

local function PL_ESPColor(player)
    local teamName = player.Team and player.Team.Name
    if teamName == "Guards" then
        return PL_FromHex(PL_Config.ColorGuard)
    end
    if teamName == "Inmates" then
        return PL_FromHex(PL_Config.ColorInmate)
    end
    if teamName == "Criminals" then
        return PL_FromHex(PL_Config.ColorCriminal)
    end
    return PL_FromHex(PL_Config.ColorNeutral)
end

local function PL_ClearEntry(entry)
    if entry.highlight then
        entry.highlight:Destroy()
    end
    if entry.billboard then
        entry.billboard:Destroy()
    end
end

local function PL_BuildLabels(container, adornee)
    local billboard = Instance.new("BillboardGui")
    billboard.Adornee = adornee
    billboard.Size = UDim2.fromOffset(PL_Look.LabelWidth, PL_Look.LabelHeight)
    billboard.StudsOffset = Vector3.new(0, PL_Look.LabelLift, 0)
    billboard.AlwaysOnTop = true
    billboard.LightInfluence = 0
    billboard.MaxDistance = PL_Look.LabelRange
    billboard.Parent = container

    local name = Instance.new("TextLabel")
    name.BackgroundTransparency = 1
    name.Position = UDim2.fromOffset(0, 0)
    name.Size = UDim2.new(1, 0, 0, PL_Look.NameHeight)
    name.Font = Enum.Font.GothamBold
    name.TextSize = PL_Look.NameSize
    name.TextColor3 = Color3.new(1, 1, 1)
    name.TextStrokeColor3 = Color3.new(0, 0, 0)
    name.TextStrokeTransparency = 0
    name.Text = ""
    name.Parent = billboard

    local info = Instance.new("TextLabel")
    info.BackgroundTransparency = 1
    info.Position = UDim2.fromOffset(0, PL_Look.InfoOffset)
    info.Size = UDim2.new(1, 0, 0, PL_Look.InfoHeight)
    info.Font = Enum.Font.GothamMedium
    info.TextSize = PL_Look.InfoSize
    info.TextColor3 = Color3.fromRGB(240, 240, 240)
    info.TextStrokeColor3 = Color3.new(0, 0, 0)
    info.TextStrokeTransparency = 0
    info.Text = ""
    info.Parent = billboard

    return billboard, name, info
end

local function PL_UpdateESP()
    local container = PL_ESPContainer()
    local wanted = {}
    local root = PL_Root()
    local origin = root and root.Position or Vector3.zero

    if PL_Config.ESP then
        for _, player in ipairs(PL_Players:GetPlayers()) do
            if player ~= PL_LocalPlayer then
                local char = player.Character
                local hrp = char and char:FindFirstChild("HumanoidRootPart")
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                if hrp and hum and hum.Health > 0 then
                    wanted[player] = {
                        char = char,
                        hrp = hrp,
                        hum = hum,
                        dist = (hrp.Position - origin).Magnitude,
                    }
                end
            end
        end
    end

    for player, entry in pairs(PL_ESP) do
        if not wanted[player] then
            PL_ClearEntry(entry)
            PL_ESP[player] = nil
        end
    end

    for player, info in pairs(wanted) do
        local entry = PL_ESP[player]
        if not entry then
            local highlight = Instance.new("Highlight")
            highlight.Adornee = info.char
            highlight.FillTransparency = PL_Look.PlayerFill
            highlight.OutlineTransparency = 0
            highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            highlight.Parent = container
            local billboard, nameLabel, infoLabel = PL_BuildLabels(container, info.hrp)
            entry = {
                highlight = highlight,
                billboard = billboard,
                name = nameLabel,
                info = infoLabel,
                char = info.char,
            }
            PL_ESP[player] = entry
        end

        if entry.char ~= info.char then
            entry.highlight.Adornee = info.char
            entry.char = info.char
        end
        entry.billboard.Adornee = info.hrp

        local color = PL_ESPColor(player)
        entry.highlight.FillColor = color
        entry.highlight.OutlineColor = color
        entry.name.TextColor3 = color

        entry.billboard.Enabled = PL_Config.ESPPanel
        if PL_Config.ESPPanel then
            entry.name.Visible = PL_Config.ESPName
            entry.name.Text = player.Name

            local parts = {}
            if PL_Config.ESPHealthText then
                parts[#parts + 1] = string.format("%d HP", math.floor(math.max(0, info.hum.Health)))
            end
            if PL_Config.ESPTool then
                local tool = info.char:FindFirstChildOfClass("Tool")
                parts[#parts + 1] = tool and tool.Name or "unarmed"
            end
            if PL_Config.ESPDistance then
                parts[#parts + 1] = string.format("%d st", math.floor(info.dist))
            end
            entry.info.Text = table.concat(parts, "  |  ")
            entry.info.Visible = #parts > 0

            if PL_Config.ESPName and #parts > 0 then
                entry.billboard.Size = UDim2.fromOffset(PL_Look.LabelWidth, PL_Look.LabelHeight)
                entry.info.Position = UDim2.fromOffset(0, PL_Look.InfoOffset)
            elseif PL_Config.ESPName then
                entry.billboard.Size = UDim2.fromOffset(PL_Look.LabelWidth, PL_Look.NameHeight + 2)
            else
                entry.billboard.Size = UDim2.fromOffset(PL_Look.LabelWidth, PL_Look.NameHeight)
                entry.info.Position = UDim2.fromOffset(0, 0)
            end
        end
    end
end

local function PL_VehicleList()
    local out = {}
    local seen = {}
    local function consider(model)
        if not model:IsA("Model") or seen[model] then
            return
        end
        local seat = model:FindFirstChildWhichIsA("VehicleSeat", true)
            or model:FindFirstChildWhichIsA("DriveSeat", true)
        if not seat then
            return
        end
        seen[model] = true
        out[#out + 1] = { model = model, part = seat }
    end
    for _, folderName in ipairs({ "Vehicles", "CarContainer" }) do
        local folder = PL_Workspace:FindFirstChild(folderName)
        if folder then
            for _, model in ipairs(folder:GetChildren()) do
                consider(model)
            end
        end
    end
    for _, model in ipairs(PL_Workspace:GetChildren()) do
        consider(model)
    end
    return out
end

local function PL_UpdateVehicleESP()
    local container = PL_ESPContainer()
    local wanted = {}
    local root = PL_Root()
    local origin = root and root.Position or Vector3.zero

    if PL_Config.VehicleESP then
        for _, item in ipairs(PL_VehicleList()) do
            if item.part.Parent then
                wanted[item.model] = {
                    part = item.part,
                    dist = (item.part.Position - origin).Magnitude,
                }
            end
        end
    end

    for model, entry in pairs(PL_VESP) do
        if not wanted[model] then
            PL_ClearEntry(entry)
            PL_VESP[model] = nil
        end
    end

    local color = PL_FromHex(PL_Config.ColorVehicle)
    for model, info in pairs(wanted) do
        local entry = PL_VESP[model]
        if not entry then
            local highlight = Instance.new("Highlight")
            highlight.Adornee = model
            highlight.FillTransparency = PL_Look.VehicleFill
            highlight.OutlineTransparency = 0
            highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            highlight.Parent = container
            local billboard, nameLabel, infoLabel = PL_BuildLabels(container, info.part)
            entry = {
                highlight = highlight,
                billboard = billboard,
                name = nameLabel,
                info = infoLabel,
            }
            PL_VESP[model] = entry
        end
        entry.billboard.Adornee = info.part
        entry.highlight.FillColor = color
        entry.highlight.OutlineColor = color
        entry.name.TextColor3 = color
        entry.name.Text = model.Name
        entry.info.Text = string.format("%d st", math.floor(info.dist))
        entry.billboard.Enabled = true
    end
end

local function PL_ClearESP()
    for player, entry in pairs(PL_ESP) do
        PL_ClearEntry(entry)
        PL_ESP[player] = nil
    end
    for model, entry in pairs(PL_VESP) do
        PL_ClearEntry(entry)
        PL_VESP[model] = nil
    end
    if PL_ESPFolder then
        PL_ESPFolder:Destroy()
        PL_ESPFolder = nil
    end
end

local function PL_StreamAssist()
    if not PL_Workspace.StreamingEnabled then
        return
    end
    local root = PL_Root()
    if root then
        pcall(function()
            PL_LocalPlayer:RequestStreamAroundAsync(root.Position)
        end)
    end
    local count = 0
    for player in pairs(PL_ESP) do
        if count >= PL_Tune.StreamTargets then
            break
        end
        local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        if hrp then
            count += 1
            pcall(function()
                PL_LocalPlayer:RequestStreamAroundAsync(hrp.Position)
            end)
        end
    end
end

local function PL_SaveLighting()
    if PL_LightSaved then
        return
    end
    PL_LightSaved = {
        TimeOfDay = PL_Lighting.TimeOfDay,
        Brightness = PL_Lighting.Brightness,
        Ambient = PL_Lighting.Ambient,
        OutdoorAmbient = PL_Lighting.OutdoorAmbient,
        FogEnd = PL_Lighting.FogEnd,
        FogStart = PL_Lighting.FogStart,
    }
end

local function PL_RestoreLighting()
    if not PL_LightSaved then
        return
    end
    pcall(function()
        PL_Lighting.TimeOfDay = PL_LightSaved.TimeOfDay
        PL_Lighting.Brightness = PL_LightSaved.Brightness
        PL_Lighting.Ambient = PL_LightSaved.Ambient
        PL_Lighting.OutdoorAmbient = PL_LightSaved.OutdoorAmbient
        PL_Lighting.FogEnd = PL_LightSaved.FogEnd
        PL_Lighting.FogStart = PL_LightSaved.FogStart
    end)
end

local function PL_ApplyLighting()
    if PL_Config.Day then
        PL_Lighting.TimeOfDay = PL_Tune.DayTime
        PL_Lighting.Brightness = PL_Look.DayBrightness
        PL_Lighting.Ambient = PL_Look.DayAmbient
        PL_Lighting.OutdoorAmbient = PL_Look.DayAmbient
        PL_Lighting.FogEnd = PL_Look.ClearFog
        PL_Lighting.FogStart = PL_Look.ClearFog
    elseif PL_Config.Night then
        PL_Lighting.TimeOfDay = PL_Tune.NightTime
        PL_Lighting.Brightness = PL_Look.NightBrightness
        PL_Lighting.Ambient = PL_Look.NightAmbient
        PL_Lighting.OutdoorAmbient = PL_Look.NightAmbient
    end
end

local function PL_UpdateFOVCircle()
    if not (PL_Config.SilentAim and PL_Config.ShowFOV and not PL_Config.Silent360) then
        if PL_FOVCircle then
            PL_FOVCircle.Visible = false
        end
        return
    end
    local cam = PL_Camera()
    if not cam then
        return
    end
    if not (PL_FOVGui and PL_FOVGui.Parent) then
        PL_FOVGui = Instance.new("ScreenGui")
        PL_FOVGui.IgnoreGuiInset = true
        PL_FOVGui.ResetOnSpawn = false
        PL_FOVGui.DisplayOrder = 999
        PL_FOVGui.Parent = PL_LocalPlayer:FindFirstChildOfClass("PlayerGui")

        PL_FOVCircle = Instance.new("Frame")
        PL_FOVCircle.BackgroundTransparency = 1
        PL_FOVCircle.AnchorPoint = Vector2.new(0.5, 0.5)
        PL_FOVCircle.Parent = PL_FOVGui

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(1, 0)
        corner.Parent = PL_FOVCircle

        local stroke = Instance.new("UIStroke")
        stroke.Thickness = PL_Look.FovStroke
        stroke.Color = Color3.new(1, 1, 1)
        stroke.Transparency = PL_Look.FovStrokeAlpha
        stroke.Parent = PL_FOVCircle
    end
    local radius = PL_Config.SilentFOV
    PL_FOVCircle.Size = UDim2.fromOffset(radius * 2, radius * 2)
    PL_FOVCircle.Position = UDim2.fromOffset(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
    PL_FOVCircle.Visible = true
end

local function PL_DestroyFOV()
    if PL_FOVGui then
        PL_FOVGui:Destroy()
        PL_FOVGui = nil
        PL_FOVCircle = nil
    end
end

local function PL_Visible(char, part)
    local cam = PL_Camera()
    if not cam then
        return true
    end
    PL_RayParams.FilterDescendantsInstances = { PL_Character() or PL_Workspace }
    local origin = cam.CFrame.Position
    local hit = PL_Workspace:Raycast(origin, part.Position - origin, PL_RayParams)
    return (not hit) or (hit.Instance and hit.Instance:IsDescendantOf(char))
end

local function PL_PriorityTeam()
    if PL_Config.Priority ~= "Auto" then
        return PL_Config.Priority
    end
    local mine = PL_LocalPlayer.Team and PL_LocalPlayer.Team.Name
    if mine == "Guards" then
        return "Criminals"
    end
    if mine == "Criminals" or mine == "Inmates" then
        return "Guards"
    end
    return "None"
end

local function PL_ResolvePart(char, partName)
    local part = char:FindFirstChild(partName)
    if part and part:IsA("BasePart") then
        return part
    end
    for _, name in ipairs({ "Head", "HumanoidRootPart", "Torso", "UpperTorso" }) do
        local fallback = char:FindFirstChild(name)
        if fallback and fallback:IsA("BasePart") then
            return fallback
        end
    end
    return nil
end

local function PL_Candidate(player, partName)
    if player == PL_LocalPlayer then
        return nil
    end
    local char = player.Character
    if not char then
        return nil
    end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then
        return nil
    end
    if not char:FindFirstChild("HumanoidRootPart") then
        return nil
    end
    if char:FindFirstChildOfClass("ForceField") then
        return nil
    end
    if PL_Config.TeamCheck and player.Team and player.Team == PL_LocalPlayer.Team then
        return nil
    end
    return PL_ResolvePart(char, partName), char
end

local function PL_AimPoint(part)
    if PL_Config.Predict then
        return part.Position + part.AssemblyLinearVelocity * PL_Config.PredictAmount
    end
    return part.Position
end

local function PL_UpdateTarget()
    if not PL_Config.SilentAim then
        PL_Target = nil
        PL_Silent.position = nil
        PL_Silent.origin = nil
        return
    end
    local cam = PL_Camera()
    if not cam then
        PL_Target = nil
        return
    end

    local root = PL_Root()
    local myPos = root and root.Position or cam.CFrame.Position
    local center = cam.ViewportSize / 2
    local fov = math.max(1, PL_Config.SilentFOV)
    local priority = PL_PriorityTeam()
    local ignoreFov = PL_Config.Silent360
    local byDistance = PL_Config.TargetMode == "Distance"
    local wallCheck = PL_Config.WallCheck

    if not byDistance and PL_Target then
        local part = PL_Candidate(PL_Target, PL_Config.TargetPart)
        if part then
            local teamName = PL_Target.Team and PL_Target.Team.Name
            local allowed = not (PL_Config.OnlyPriority and priority ~= "None" and teamName ~= priority)
            if allowed then
                local screen, onScreen = cam:WorldToViewportPoint(part.Position)
                if onScreen then
                    local offset = (Vector2.new(screen.X, screen.Y) - center).Magnitude
                    if ignoreFov or offset <= fov * PL_Tune.LockFovScale then
                        if not wallCheck or PL_Visible(PL_Target.Character, part) then
                            PL_Silent.position = PL_AimPoint(part)
                            PL_Silent.origin = cam.CFrame.Position
                            return
                        end
                    end
                end
            end
        end
        PL_Target = nil
    end

    local best, bestScore, bestPart = nil, math.huge, nil
    for _, player in ipairs(PL_Players:GetPlayers()) do
        local part, char = PL_Candidate(player, PL_Config.TargetPart)
        if part then
            local teamName = player.Team and player.Team.Name
            if not (PL_Config.OnlyPriority and priority ~= "None" and teamName ~= priority) then
                local screen, onScreen = cam:WorldToViewportPoint(part.Position)
                if onScreen then
                    local offset = (Vector2.new(screen.X, screen.Y) - center).Magnitude
                    if ignoreFov or offset <= fov then
                        local score
                        if byDistance then
                            score = (part.Position - myPos).Magnitude
                            if wallCheck and not PL_Visible(char, part) then
                                score = math.huge
                            end
                        else
                            score = offset / fov
                            if priority ~= "None" then
                                if teamName == priority then
                                    score -= PL_Tune.PriorityBonus
                                else
                                    score += PL_Tune.PriorityPenalty
                                end
                            end
                            if PL_Config.PreferArmed then
                                local tool = char:FindFirstChildOfClass("Tool")
                                if tool and PL_GunSet[tool.Name] then
                                    score -= PL_Tune.ArmedBonus
                                end
                            end
                            if PL_Visible(char, part) then
                                score -= PL_Tune.VisibleBonus
                            elseif wallCheck then
                                score = math.huge
                            end
                        end
                        if score < bestScore then
                            best = player
                            bestScore = score
                            bestPart = part
                        end
                    end
                end
            end
        end
    end

    PL_Target = best
    if bestPart then
        PL_Silent.position = PL_AimPoint(bestPart)
        PL_Silent.origin = cam.CFrame.Position
    else
        PL_Silent.position = nil
        PL_Silent.origin = nil
    end
end

local function PL_InstallSilent()
    if PL_SilentHooked then
        return true
    end
    if type(hookmetamethod) ~= "function" or type(getnamecallmethod) ~= "function" then
        return false
    end
    local original
    local wrapper = function(self, ...)
        if getnamecallmethod() == "ViewportPointToRay" and PL_Running and PL_Config.SilentAim then
            local goal = PL_Silent.position
            local origin = PL_Silent.origin
            if goal and origin and self == PL_Camera() then
                if math.random(1, PL_Tune.ChanceRoll) <= PL_Config.SilentChance then
                    PL_SilentHits += 1
                    return Ray.new(origin, (goal - origin).Unit)
                end
            end
        end
        return original(self, ...)
    end
    if type(newcclosure) == "function" then
        local ok, wrapped = pcall(newcclosure, wrapper)
        if ok and wrapped then
            wrapper = wrapped
        end
    end
    local ok = pcall(function()
        original = hookmetamethod(game, "__namecall", wrapper)
    end)
    if ok and original then
        PL_SilentHooked = true
        return true
    end
    return false
end

local function PL_GiverKind(part)
    local ok, name = pcall(function()
        return part.Parent.Parent.Name
    end)
    if ok and (name == "giver" or name == "single" or name == "buttons") then
        return "ITEM"
    end
    return "TAG"
end

local function PL_ScanGivers()
    PL_Givers = {}
    local function add(model)
        local toolName = model:GetAttribute("ToolName") or model.Name
        if type(toolName) ~= "string" or PL_Givers[toolName] then
            return
        end
        local part = model:FindFirstChildWhichIsA("BasePart", true)
        if part then
            PL_Givers[toolName] = { model = model, part = part }
        end
    end
    for _, tag in ipairs({ "Giver", "TouchGiver" }) do
        for _, model in ipairs(PL_CollectionService:GetTagged(tag)) do
            add(model)
        end
    end
    local items = PL_Workspace:FindFirstChild("Prison_ITEMS")
    local folder = items and items:FindFirstChild("giver")
    if folder then
        for _, model in ipairs(folder:GetChildren()) do
            add(model)
        end
    end
    local names = {}
    for name in pairs(PL_Givers) do
        names[#names + 1] = name
    end
    table.sort(names, function(a, b)
        local ra = PL_Rank(a)
        local rb = PL_Rank(b)
        if ra == rb then
            return a < b
        end
        return ra < rb
    end)
    if #names == 0 then
        names = { "none found" }
    end
    return names
end

local function PL_HasTool(name)
    local backpack = PL_Backpack()
    if backpack and backpack:FindFirstChild(name) then
        return true
    end
    local char = PL_Character()
    return char ~= nil and char:FindFirstChild(name) ~= nil
end

local function PL_GiverTeamOk(model)
    if PL_CollectionService:HasTag(model, "Team_Any") then
        return true
    end
    local teamName = PL_LocalPlayer.Team and PL_LocalPlayer.Team.Name
    return teamName ~= nil and PL_CollectionService:HasTag(model, "Team_" .. teamName)
end

local function PL_GetGun(toolName)
    if PL_GettingGun then
        return
    end
    PL_GettingGun = true

    local char = PL_Character()
    local root = PL_Root()
    if not (char and root and PL_Humanoid()) then
        PL_Notify("Get Item", "No character.", "Error", 3)
        PL_GettingGun = false
        return
    end

    if char:FindFirstChildOfClass("ForceField") then
        PL_Notify("Get Item", "Waiting for spawn protection to drop...", "Info", 4)
        local deadline = os.clock() + PL_Tune.GiverSpawnTimeout
        while os.clock() < deadline do
            task.wait(PL_Tune.GiverSpawnPoll)
            char = PL_Character()
            if not char or not char:FindFirstChildOfClass("ForceField") then
                break
            end
        end
        char = PL_Character()
        root = PL_Root()
        if not (char and root and PL_Humanoid()) or char:FindFirstChildOfClass("ForceField") then
            PL_Notify("Get Item", "Spawn protection still up.", "Warning", 5)
            PL_GettingGun = false
            return
        end
    end

    if PL_HasTool(toolName) then
        PL_Notify("Get Item", "You already have " .. toolName, "Info", 3)
        PL_GettingGun = false
        return
    end

    local entry = PL_Givers[toolName]
    if not entry or not entry.part.Parent then
        PL_Notify("Get Item", "No giver for " .. toolName .. ". Try Rescan.", "Error", 5)
        PL_GettingGun = false
        return
    end

    if not PL_GiverTeamOk(entry.model) then
        PL_Notify("Get Item", toolName .. " is restricted to another team.", "Warning", 5)
        PL_GettingGun = false
        return
    end

    local part, model = entry.part, entry.model
    local saved = root.CFrame
    local wasFlying = PL_Config.Fly
    PL_SetFly(false)

    local lift = Vector3.new(0, PL_Tune.TeleportLift, 0)
    local function place()
        pcall(function()
            root.CFrame = CFrame.new(part.Position + lift)
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end)
    end
    local function fireItem()
        if PL_Interact then
            pcall(function()
                PL_Interact:InvokeServer(part)
            end)
        end
    end
    local function fireTag()
        if PL_GiverPressed then
            pcall(function()
                PL_GiverPressed:FireServer(model)
            end)
        end
    end

    place()
    task.wait(PL_Tune.GiverPlaceWait)

    local kind = PL_GiverKind(part)
    if kind == "ITEM" then
        fireItem()
    else
        fireTag()
    end
    task.wait(PL_Tune.GiverFireWait)

    if not PL_HasTool(toolName) then
        place()
        task.wait(PL_Tune.GiverRetryWait)
        if kind == "ITEM" then
            fireTag()
        else
            fireItem()
        end
        task.wait(PL_Tune.GiverFireWait)
    end

    pcall(function()
        root.CFrame = saved
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end)
    task.wait(PL_Tune.GiverReturnWait)
    if wasFlying then
        PL_SetFly(true)
    end
    PL_GettingGun = false

    if PL_HasTool(toolName) then
        PL_Notify("Get Item", "Got " .. toolName, "Success", 3)
        PL_BackpackSig = ""
    else
        PL_Notify("Get Item", "Giver did not hand over " .. toolName .. ".", "Warning", 5)
    end
end

local function PL_GetAllGuns()
    if PL_GettingGun then
        return
    end
    local names = {}
    for name in pairs(PL_Givers) do
        names[#names + 1] = name
    end
    table.sort(names, function(a, b)
        local ra = PL_Rank(a)
        local rb = PL_Rank(b)
        if ra == rb then
            return a < b
        end
        return ra < rb
    end)
    for _, name in ipairs(names) do
        if not PL_HasTool(name) then
            PL_GetGun(name)
            task.wait(PL_Tune.GiverAllGap)
        end
    end
    PL_Notify("Get Item", "Finished grabbing available items.", "Success", 4)
end

local function PL_ChangeTeam(teamName)
    if not PL_TeamRemote then
        PL_Notify("Team", "Team remote not found.", "Error", 4)
        return
    end
    local team = PL_Teams:FindFirstChild(teamName)
    if not team then
        PL_Notify("Team", "No team named " .. teamName, "Error", 4)
        return
    end
    task.spawn(function()
        if teamName == "Guards" then
            local neutral = PL_Teams:FindFirstChild("Neutral")
            if neutral and PL_LocalPlayer.Team ~= neutral then
                pcall(function()
                    PL_TeamRemote:InvokeServer(neutral, 1)
                end)
                task.wait(PL_Tune.ServerDelay)
            end
        end
        pcall(function()
            PL_TeamRemote:InvokeServer(team, 1)
        end)
        task.wait(PL_Tune.ServerDelay)
        PL_Notify("Team", "Now on: " .. (PL_LocalPlayer.Team and PL_LocalPlayer.Team.Name or "none"), "Info", 4)
    end)
end

local function PL_BuildLocations()
    PL_Locations = {}
    local seen = {}
    local lift = Vector3.new(0, PL_Tune.TeleportLift, 0)
    local function add(label, position)
        local key = label .. string.format("|%.0f,%.0f,%.0f", position.X, position.Y, position.Z)
        if seen[key] then
            return
        end
        seen[key] = true
        PL_Locations[#PL_Locations + 1] = { label = label, position = position }
    end

    local spawns = PL_Workspace:FindFirstChild("Prison_spawn")
    if spawns then
        for _, area in ipairs(spawns:GetChildren()) do
            local count = 0
            for _, item in ipairs(area:GetDescendants()) do
                if item:IsA("SpawnLocation") then
                    count += 1
                    local label = area.Name
                    if count > 1 then
                        label = label .. " " .. count
                    end
                    add(label, item.Position + lift)
                end
            end
        end
    end

    for _, name in ipairs({ "Criminals Spawn", "NEUTRAL SPAWNLOCATIONS" }) do
        local model = PL_Workspace:FindFirstChild(name)
        if model then
            local base = name == "Criminals Spawn" and "Criminal Base" or "Neutral Spawn"
            local count = 0
            for _, item in ipairs(model:GetDescendants()) do
                if item:IsA("SpawnLocation") then
                    count += 1
                    local label = base
                    if count > 1 then
                        label = label .. " " .. count
                    end
                    add(label, item.Position + lift)
                end
            end
        end
    end

    local items = PL_Workspace:FindFirstChild("Prison_ITEMS")
    local buttons = items and items:FindFirstChild("buttons")
    if buttons then
        local counts = {}
        for _, group in ipairs(buttons:GetChildren()) do
            counts[group.Name] = (counts[group.Name] or 0) + 1
            local part = group:FindFirstChildWhichIsA("BasePart", true)
            if part then
                local label = group.Name
                if counts[group.Name] > 1 then
                    label = label .. " " .. counts[group.Name]
                end
                add(label, part.Position + lift)
            end
        end
    end

    local racks = {}
    for _, model in ipairs(PL_Workspace:GetChildren()) do
        if model:IsA("Model") and (model.Name == "Gun racks" or model.Name == "SWAT gun rack") then
            racks[model.Name] = (racks[model.Name] or 0) + 1
            local part = model:FindFirstChildWhichIsA("BasePart", true)
            if part then
                local base = model.Name == "SWAT gun rack" and "SWAT Rack" or "Gun Rack"
                local label = base
                if racks[model.Name] > 1 then
                    label = label .. " " .. racks[model.Name]
                end
                add(label, part.Position + lift)
            end
        end
    end

    table.sort(PL_Locations, function(a, b)
        return a.label < b.label
    end)
    local names = {}
    for _, entry in ipairs(PL_Locations) do
        names[#names + 1] = entry.label
    end
    if #names == 0 then
        names = { "none found" }
    end
    return names
end

local function PL_TeleportTo(position)
    local hrp = PL_Root()
    if not hrp then
        PL_Notify("Teleport", "No character.", "Error", 3)
        return
    end
    hrp.AssemblyLinearVelocity = Vector3.zero
    hrp.CFrame = CFrame.new(position)
end

local function PL_Unload()
    if not PL_Running then
        return
    end
    PL_Running = false
    PL_Config.Hitbox = false
    PL_Config.SilentAim = false
    PL_Config.ESP = false
    PL_Config.VehicleESP = false
    PL_Config.Noclip = false
    PL_Config.Fly = false
    PL_Config.InfJump = false
    PL_Config.AutoSort = false
    PL_Config.Day = false
    PL_Config.Night = false
    PL_Config.WalkSpeed = PL_Defaults.WalkSpeed
    PL_Config.JumpHeight = PL_Defaults.JumpHeight
    PL_Target = nil
    PL_Silent.position = nil
    PL_Silent.origin = nil
    PL_UpdateHitboxes()
    PL_RestoreNoclip()
    PL_RestoreScripts()
    PL_FlyStop()
    PL_ClearESP()
    PL_DestroyFOV()
    PL_RestoreLighting()
    local hum = PL_Humanoid()
    if hum then
        pcall(function()
            hum.WalkSpeed = PL_Defaults.WalkSpeed
            hum.JumpHeight = PL_Defaults.JumpHeight
        end)
    end
    for _, connection in ipairs(PL_Connections) do
        pcall(function()
            connection:Disconnect()
        end)
    end
    PL_Connections = {}
    PL_Env.PL_Cleanup = nil
    PL_Env.PL_Unload = nil
    PL_Notify("PL Hub", "Unloaded.", "Success", 3)
    task.delay(PL_Tune.UnloadDelay, function()
        pcall(function()
            PL_Window:Destroy()
        end)
    end)
end

PL_Track(PL_UserInput.JumpRequest:Connect(function()
    if PL_Config.Fly then
        PL_FlyUpUntil = tick() + 0.25
    end
    if not PL_Running or not PL_Config.InfJump then
        return
    end
    local hum = PL_Humanoid()
    if hum and hum.Health > 0 then
        hum:ChangeState(Enum.HumanoidStateType.Jumping)
    end
end))

PL_Track(PL_RunService.Stepped:Connect(function()
    if PL_Running and PL_Config.Noclip then
        PL_ApplyNoclip()
    end
end))

PL_Track(PL_LocalPlayer.CharacterAdded:Connect(function()
    task.wait(PL_Tune.RespawnWait)
    if not PL_Running then
        return
    end
    PL_RespawnAt = os.clock()
    PL_BackpackSig = ""
    PL_AppliedOrder = ""
    PL_CollideSaved = {}
    PL_FlyBV = nil
    PL_FlyBG = nil
    PL_ApplyStats()
    PL_ApplyCollisionBypass()
    if PL_Config.InfJump then
        local char = PL_Character()
        PL_DisableScript(char and char:FindFirstChild("AntiJump"))
    end
    if PL_Config.Noclip then
        PL_ApplyNoclip()
    end
    if PL_Config.Fly then
        PL_FlyStart()
    end
end))

local function PL_HookPlayer(player)
    if player == PL_LocalPlayer then
        return
    end
    PL_Track(player.CharacterAdded:Connect(function()
        task.wait(PL_Tune.TargetResetWait)
        if not PL_Running then
            return
        end
        PL_UpdateHitboxes()
        if PL_Target == player then
            PL_Target = nil
        end
    end))
end

for _, player in ipairs(PL_Players:GetPlayers()) do
    PL_HookPlayer(player)
end
PL_Track(PL_Players.PlayerAdded:Connect(PL_HookPlayer))

PL_Track(PL_Players.PlayerRemoving:Connect(function(player)
    PL_FriendCache[player.UserId] = nil
    if PL_Target == player then
        PL_Target = nil
    end
    local entry = PL_ESP[player]
    if entry then
        PL_ClearEntry(entry)
        PL_ESP[player] = nil
    end
end))

PL_Track(PL_LocalPlayer.Idled:Connect(function()
    if not PL_Running or not PL_Config.AntiAFK then
        return
    end
    pcall(function()
        PL_VirtualUser:CaptureController()
        PL_VirtualUser:ClickButton2(Vector2.new())
    end)
end))

PL_Track(PL_Lighting:GetPropertyChangedSignal("TimeOfDay"):Connect(function()
    if PL_Running and (PL_Config.Day or PL_Config.Night) then
        PL_ApplyLighting()
    end
end))

PL_Track(PL_RunService.Heartbeat:Connect(function()
    if not PL_Running then
        return
    end
    local now = os.clock()

    if now >= PL_NextScan then
        PL_NextScan = now + PL_Tune.ScanInterval
        PL_UpdateTarget()
    end

    if now >= PL_NextHitbox then
        PL_NextHitbox = now + PL_Tune.HitboxInterval
        PL_UpdateHitboxes()
    end

    if now < PL_NextSlow then
        return
    end
    PL_NextSlow = now + PL_Tune.SlowInterval

    PL_ApplyStats()
    PL_ApplyCollisionBypass()
    PL_UpdateESP()
    PL_UpdateVehicleESP()
    PL_UpdateFOVCircle()

    if now >= PL_NextStream then
        PL_NextStream = now + PL_Tune.StreamInterval
        task.spawn(PL_StreamAssist)
    end

    local hum = PL_Humanoid()
    local alive = hum and hum.Health > 0
    local settled = (now - PL_RespawnAt) > PL_Tune.RespawnSettle
    if PL_Config.AutoSort and alive and settled and now >= PL_NextSort and not PL_Sorting and not PL_GettingGun then
        PL_NextSort = now + PL_Tune.SortInterval
        local signature = PL_BackpackSignature()
        if signature ~= PL_BackpackSig then
            task.spawn(function()
                PL_SortBackpack()
                PL_BackpackSig = PL_BackpackSignature()
            end)
        end
    end
end))

PL_Window = PL_Eazy:CreateWindow({
    Name = "Prison Life Hub",
    SubTitle = "by AkiraDev",
    Size = UDim2.fromOffset(580, 470),
    MinimizeKey = Enum.KeyCode.RightShift,
    ConfigId = "PL_Hub_v3",
    AutoLoad = true,
    NotifyPosition = "BottomRight",
    LoadingTitle = "Prison Life Hub",
    LoadingSubtitle = "Loading PL Hub...",
    LoadingDuration = 1.2,
    Discord = { Enabled = true, Invite = "2ksQSAnnW6" },
})

if type(PL_Window) ~= "table" or type(PL_Window.AddTab) ~= "function" then
    PL_Notify("PL Hub", "UI failed to open.", "Error", 8)
    return
end

local PL_Tabs = {
    Main = PL_Window:AddTab({ Title = "Main", Icon = "house" }),
    Combat = PL_Window:AddTab({ Title = "Combat", Icon = "target" }),
    Visuals = PL_Window:AddTab({ Title = "Visuals", Icon = "eye" }),
    Movement = PL_Window:AddTab({ Title = "Movement", Icon = "zap" }),
    Weapons = PL_Window:AddTab({ Title = "Weapons", Icon = "hammer" }),
    Teleport = PL_Window:AddTab({ Title = "Teleport", Icon = "navigation" }),
    Server = PL_Window:AddTab({ Title = "Server", Icon = "globe" }),
    Settings = PL_Window:AddTab({ Title = "Settings", Icon = "settings" }),
    Credits = PL_Window:AddTab({ Title = "Credits", Icon = "info" }),
}

PL_Tabs.Main:AddSection({ Title = "about" })
PL_Tabs.Main:AddParagraph({
    Title = "Objective",
    Content = "Combat, visuals, movement and quality-of-life tools for Prison Life.",
})
PL_Tabs.Main:AddParagraph({
    Title = "Safety",
    Content = "Everything runs on your client. Use an alternate account.",
})

PL_Tabs.Main:AddSection({ Title = "information" })
PL_Tabs.Main:AddParagraph({
    Title = "Version Info",
    Content = "Script: v" .. PL_Version .. "\nUI Library: Eazy UI " .. tostring(PL_UIVersion) .. "\nDeveloper: AkiraDev\nGitHub: github.com/akiradv",
})

PL_Tabs.Main:AddSection({ Title = "community" })
PL_Tabs.Main:AddButton({
    Title = "Join Discord",
    Description = "Get the invite link",
    ButtonText = "Copy Link",
    Callback = function()
        local invite = "https://discord.gg/9VE4PXFDSg"
        if type(setclipboard) == "function" then
            setclipboard(invite)
            PL_Notify("Discord", "Invite link copied to clipboard!", "Success", 3)
        else
            PL_Notify("Discord", "Copy this link: " .. invite, "Info", 10)
        end
    end,
})

PL_Tabs.Main:AddSection({ Title = "team" })
PL_Tabs.Main:AddButton({
    Title = "Become Guard",
    Description = "Join the guards",
    ButtonText = "Switch",
    Callback = function()
        PL_ChangeTeam("Guards")
    end,
})
PL_Tabs.Main:AddButton({
    Title = "Become Inmate",
    Description = "Join the inmates",
    ButtonText = "Switch",
    Callback = function()
        PL_ChangeTeam("Inmates")
    end,
})
PL_Tabs.Main:AddButton({
    Title = "Become Neutral",
    Description = "Leave any team",
    ButtonText = "Switch",
    Callback = function()
        PL_ChangeTeam("Neutral")
    end,
})

PL_Tabs.Combat:AddSection({ Title = "hitbox expander" })
PL_Tabs.Combat:AddToggle({
    Title = "Hitbox Expander",
    Description = "Makes opponents easier to hit",
    Flag = "PL_Hitbox",
    Default = PL_Config.Hitbox,
    Callback = function(state)
        PL_Config.Hitbox = state
        PL_UpdateHitboxes()
    end,
})
PL_Tabs.Combat:AddSlider({
    Title = "Hitbox Size",
    Description = "How big the hit area is",
    Min = 2,
    Max = 12,
    Default = PL_Config.HitboxSize,
    Step = 0.5,
    Flag = "PL_HitboxSize",
    Callback = function(value)
        PL_Config.HitboxSize = value
        PL_UpdateHitboxes()
    end,
})
PL_Tabs.Combat:AddSlider({
    Title = "Hitbox Visibility",
    Description = "How visible the hit area is",
    Min = 0,
    Max = 1,
    Default = PL_Config.HitboxTransparency,
    Step = 0.05,
    Flag = "PL_HitboxTransparency",
    Callback = function(value)
        PL_Config.HitboxTransparency = value
        PL_UpdateHitboxes()
    end,
})
PL_Tabs.Combat:AddToggle({
    Title = "Team Check",
    Description = "Never affect your own team",
    Flag = "PL_HitboxTeamCheck",
    Default = PL_Config.HitboxTeamCheck,
    Callback = function(state)
        PL_Config.HitboxTeamCheck = state
        PL_UpdateHitboxes()
    end,
})
PL_Tabs.Combat:AddToggle({
    Title = "Skip Guards",
    Description = "Leave guards out",
    Flag = "PL_HitboxSkipGuards",
    Default = PL_Config.HitboxSkipGuards,
    Callback = function(state)
        PL_Config.HitboxSkipGuards = state
        PL_UpdateHitboxes()
    end,
})
PL_Tabs.Combat:AddToggle({
    Title = "Skip Inmates",
    Description = "Leave inmates out",
    Flag = "PL_HitboxSkipInmates",
    Default = PL_Config.HitboxSkipInmates,
    Callback = function(state)
        PL_Config.HitboxSkipInmates = state
        PL_UpdateHitboxes()
    end,
})
PL_Tabs.Combat:AddToggle({
    Title = "Skip Criminals",
    Description = "Leave criminals out",
    Flag = "PL_HitboxSkipCriminals",
    Default = PL_Config.HitboxSkipCriminals,
    Callback = function(state)
        PL_Config.HitboxSkipCriminals = state
        PL_UpdateHitboxes()
    end,
})
PL_Tabs.Combat:AddToggle({
    Title = "Skip Spawn Protection",
    Description = "Ignore players who just spawned",
    Flag = "PL_HitboxSkipForceField",
    Default = PL_Config.HitboxSkipForceField,
    Callback = function(state)
        PL_Config.HitboxSkipForceField = state
        PL_UpdateHitboxes()
    end,
})
PL_Tabs.Combat:AddToggle({
    Title = "Skip Friends",
    Description = "Leave your friends out",
    Flag = "PL_HitboxSkipFriends",
    Default = PL_Config.HitboxSkipFriends,
    Callback = function(state)
        PL_Config.HitboxSkipFriends = state
        PL_UpdateHitboxes()
    end,
})
PL_Tabs.Combat:AddButton({
    Title = "Hitbox Status",
    Description = "See who is affected",
    ButtonText = "Check",
    Callback = PL_HitboxReport,
})

PL_Tabs.Combat:AddSection({ Title = "silent aim" })
PL_Tabs.Combat:AddToggle({
    Title = "Silent Aim",
    Description = "Your shots land on the chosen target",
    Flag = "PL_SilentAim",
    Default = PL_Config.SilentAim,
    Callback = function(state)
        PL_Config.SilentAim = state
        if state and not PL_InstallSilent() then
            PL_Config.SilentAim = false
            PL_Notify("Silent Aim", "Not supported on this executor.", "Error", 6)
        end
        PL_UpdateFOVCircle()
    end,
})
PL_Tabs.Combat:AddDropdown({
    Title = "Target Selection",
    Description = "Distance = nearest to you. Crosshair = nearest to your aim.",
    Values = { "Distance", "Crosshair" },
    Default = PL_Config.TargetMode,
    Flag = "PL_TargetMode",
    Callback = function(value)
        PL_Config.TargetMode = value
        PL_Target = nil
    end,
})
PL_Tabs.Combat:AddDropdown({
    Title = "Target Part",
    Description = "Where shots aim",
    Values = { "Head", "HumanoidRootPart", "Torso", "UpperTorso", "LowerTorso" },
    Default = PL_Config.TargetPart,
    Flag = "PL_TargetPart",
    Callback = function(value)
        PL_Config.TargetPart = value
    end,
})
PL_Tabs.Combat:AddSlider({
    Title = "Silent FOV",
    Description = "How far from the crosshair a target can be",
    Min = 20,
    Max = 800,
    Default = PL_Config.SilentFOV,
    Step = 5,
    Flag = "PL_SilentFOV",
    Callback = function(value)
        PL_Config.SilentFOV = value
        PL_UpdateFOVCircle()
    end,
})
PL_Tabs.Combat:AddSlider({
    Title = "Hit Chance",
    Description = "How often shots connect",
    Min = 1,
    Max = 100,
    Default = PL_Config.SilentChance,
    Step = 1,
    Flag = "PL_SilentChance",
    Callback = function(value)
        PL_Config.SilentChance = value
    end,
})
PL_Tabs.Combat:AddToggle({
    Title = "Ignore FOV",
    Description = "Allow any target on screen",
    Flag = "PL_Silent360",
    Default = PL_Config.Silent360,
    Callback = function(state)
        PL_Config.Silent360 = state
        PL_UpdateFOVCircle()
    end,
})
PL_Tabs.Combat:AddDropdown({
    Title = "Priority Team",
    Description = "Prefer this team (Crosshair mode)",
    Values = { "Auto", "Guards", "Criminals", "Inmates", "None" },
    Default = PL_Config.Priority,
    Flag = "PL_Priority",
    Callback = function(value)
        PL_Config.Priority = value
        PL_Target = nil
    end,
})
PL_Tabs.Combat:AddToggle({
    Title = "Only Priority Team",
    Description = "Only target that team",
    Flag = "PL_OnlyPriority",
    Default = PL_Config.OnlyPriority,
    Callback = function(state)
        PL_Config.OnlyPriority = state
        PL_Target = nil
    end,
})
PL_Tabs.Combat:AddToggle({
    Title = "Prefer Armed",
    Description = "Prefer players holding weapons (Crosshair mode)",
    Flag = "PL_PreferArmed",
    Default = PL_Config.PreferArmed,
    Callback = function(state)
        PL_Config.PreferArmed = state
    end,
})
PL_Tabs.Combat:AddToggle({
    Title = "Team Check",
    Description = "Never target your own team",
    Flag = "PL_TeamCheck",
    Default = PL_Config.TeamCheck,
    Callback = function(state)
        PL_Config.TeamCheck = state
        PL_Target = nil
    end,
})
PL_Tabs.Combat:AddToggle({
    Title = "Wall Check",
    Description = "Only target players you can see",
    Flag = "PL_WallCheck",
    Default = PL_Config.WallCheck,
    Callback = function(state)
        PL_Config.WallCheck = state
    end,
})
PL_Tabs.Combat:AddToggle({
    Title = "Velocity Prediction",
    Description = "Lead moving targets",
    Flag = "PL_Predict",
    Default = PL_Config.Predict,
    Callback = function(state)
        PL_Config.Predict = state
    end,
})
PL_Tabs.Combat:AddSlider({
    Title = "Prediction Strength",
    Description = "How much to lead moving targets",
    Min = 0.01,
    Max = 0.25,
    Default = PL_Config.PredictAmount,
    Step = 0.01,
    Flag = "PL_PredictAmount",
    Callback = function(value)
        PL_Config.PredictAmount = value
    end,
})
PL_Tabs.Combat:AddToggle({
    Title = "Show FOV Circle",
    Description = "Draw the aim limit on screen",
    Flag = "PL_ShowFOV",
    Default = PL_Config.ShowFOV,
    Callback = function(state)
        PL_Config.ShowFOV = state
        PL_UpdateFOVCircle()
    end,
})
PL_Tabs.Combat:AddButton({
    Title = "Silent Aim Status",
    Description = "See the current target",
    ButtonText = "Check",
    Callback = function()
        local dist = "-"
        local root = PL_Root()
        if PL_Target and root then
            local hrp = PL_Target.Character and PL_Target.Character:FindFirstChild("HumanoidRootPart")
            if hrp then
                dist = string.format("%.0f st", (hrp.Position - root.Position).Magnitude)
            end
        end
        PL_Notify("Silent Aim", string.format("active=%s hits=%d mode=%s target=%s (%s)",
            tostring(PL_SilentHooked), PL_SilentHits, PL_Config.TargetMode,
            PL_Target and PL_Target.Name or "none", dist), "Info", 8)
    end,
})

PL_Tabs.Visuals:AddSection({ Title = "esp" })
PL_Tabs.Visuals:AddToggle({
    Title = "Player ESP",
    Description = "See every player through walls",
    Flag = "PL_ESP",
    Default = PL_Config.ESP,
    Callback = function(state)
        PL_Config.ESP = state
        PL_UpdateESP()
    end,
})
PL_Tabs.Visuals:AddToggle({
    Title = "Vehicle ESP",
    Description = "See cars and helicopters nearby",
    Flag = "PL_VehicleESP",
    Default = PL_Config.VehicleESP,
    Callback = function(state)
        PL_Config.VehicleESP = state
        PL_UpdateVehicleESP()
    end,
})
PL_Tabs.Visuals:AddSection({ Title = "labels" })
PL_Tabs.Visuals:AddToggle({
    Title = "Show Labels",
    Description = "Show info above players",
    Flag = "PL_ESPPanel",
    Default = PL_Config.ESPPanel,
    Callback = function(state)
        PL_Config.ESPPanel = state
        PL_UpdateESP()
    end,
})
PL_Tabs.Visuals:AddToggle({
    Title = "Name",
    Description = "Show player names",
    Flag = "PL_ESPName",
    Default = PL_Config.ESPName,
    Callback = function(state)
        PL_Config.ESPName = state
        PL_UpdateESP()
    end,
})
PL_Tabs.Visuals:AddToggle({
    Title = "Health",
    Description = "Show health",
    Flag = "PL_ESPHealthText",
    Default = PL_Config.ESPHealthText,
    Callback = function(state)
        PL_Config.ESPHealthText = state
        PL_UpdateESP()
    end,
})
PL_Tabs.Visuals:AddToggle({
    Title = "Held Item",
    Description = "Show what they are holding",
    Flag = "PL_ESPTool",
    Default = PL_Config.ESPTool,
    Callback = function(state)
        PL_Config.ESPTool = state
        PL_UpdateESP()
    end,
})
PL_Tabs.Visuals:AddToggle({
    Title = "Distance",
    Description = "Show how far they are",
    Flag = "PL_ESPDistance",
    Default = PL_Config.ESPDistance,
    Callback = function(state)
        PL_Config.ESPDistance = state
        PL_UpdateESP()
    end,
})
PL_Tabs.Visuals:AddSection({ Title = "world" })
PL_Tabs.Visuals:AddToggle({
    Title = "Always Day",
    Description = "Keep the world bright",
    Flag = "PL_Day",
    Default = PL_Config.Day,
    Callback = function(state)
        PL_Config.Day = state
        if state then
            PL_Config.Night = false
            PL_SaveLighting()
            PL_ApplyLighting()
        elseif not PL_Config.Night then
            PL_RestoreLighting()
        end
    end,
})
PL_Tabs.Visuals:AddToggle({
    Title = "Always Night",
    Description = "Keep the world dark",
    Flag = "PL_Night",
    Default = PL_Config.Night,
    Callback = function(state)
        PL_Config.Night = state
        if state then
            PL_Config.Day = false
            PL_SaveLighting()
            PL_ApplyLighting()
        elseif not PL_Config.Day then
            PL_RestoreLighting()
        end
    end,
})
PL_Tabs.Visuals:AddSection({ Title = "team colors" })
PL_Tabs.Visuals:AddColorPicker({
    Title = "Guards",
    Description = "Guard highlight color",
    Default = PL_FromHex(PL_Config.ColorGuard),
    Flag = "PL_ColorGuard",
    Callback = function(color)
        PL_Config.ColorGuard = PL_ToHex(color)
        PL_UpdateESP()
    end,
})
PL_Tabs.Visuals:AddColorPicker({
    Title = "Inmates",
    Description = "Inmate highlight color",
    Default = PL_FromHex(PL_Config.ColorInmate),
    Flag = "PL_ColorInmate",
    Callback = function(color)
        PL_Config.ColorInmate = PL_ToHex(color)
        PL_UpdateESP()
    end,
})
PL_Tabs.Visuals:AddColorPicker({
    Title = "Criminals",
    Description = "Criminal highlight color",
    Default = PL_FromHex(PL_Config.ColorCriminal),
    Flag = "PL_ColorCriminal",
    Callback = function(color)
        PL_Config.ColorCriminal = PL_ToHex(color)
        PL_UpdateESP()
    end,
})
PL_Tabs.Visuals:AddColorPicker({
    Title = "Neutral",
    Description = "Neutral highlight color",
    Default = PL_FromHex(PL_Config.ColorNeutral),
    Flag = "PL_ColorNeutral",
    Callback = function(color)
        PL_Config.ColorNeutral = PL_ToHex(color)
        PL_UpdateESP()
    end,
})
PL_Tabs.Visuals:AddColorPicker({
    Title = "Vehicles",
    Description = "Vehicle highlight color",
    Default = PL_FromHex(PL_Config.ColorVehicle),
    Flag = "PL_ColorVehicle",
    Callback = function(color)
        PL_Config.ColorVehicle = PL_ToHex(color)
        PL_UpdateVehicleESP()
    end,
})

PL_Tabs.Movement:AddSection({ Title = "stats" })
PL_Tabs.Movement:AddSlider({
    Title = "Walk Speed",
    Description = "How fast you run",
    Min = 16,
    Max = 120,
    Default = PL_Config.WalkSpeed,
    Step = 1,
    Flag = "PL_WalkSpeed",
    Callback = function(value)
        PL_Config.WalkSpeed = value
        PL_ApplyStats()
    end,
})
PL_Tabs.Movement:AddSlider({
    Title = "Jump Height",
    Description = "How high you jump",
    Min = 5.5,
    Max = 60,
    Default = PL_Config.JumpHeight,
    Step = 0.5,
    Flag = "PL_JumpHeight",
    Callback = function(value)
        PL_Config.JumpHeight = value
        PL_ApplyStats()
    end,
})

PL_Tabs.Movement:AddSection({ Title = "movement" })
PL_Tabs.Movement:AddToggle({
    Title = "Infinite Jump",
    Description = "Jump again in midair",
    Flag = "PL_InfJump",
    Default = PL_Config.InfJump,
    Callback = function(state)
        PL_SetInfJump(state)
    end,
})
PL_Tabs.Movement:AddToggle({
    Title = "Noclip",
    Description = "Walk through walls",
    Flag = "PL_Noclip",
    Default = PL_Config.Noclip,
    Callback = function(state)
        PL_Config.Noclip = state
        if state then
            PL_ApplyCollisionBypass()
            PL_ApplyNoclip()
        else
            PL_RestoreNoclip()
            PL_RestoreScripts()
        end
    end,
})

PL_Tabs.Movement:AddSection({ Title = "fly" })
PL_FlyToggle = PL_Tabs.Movement:AddToggle({
    Title = "Fly",
    Description = "Move freely with WASD",
    Flag = "PL_Fly",
    Default = PL_Config.Fly,
    Callback = function(state)
        PL_SetFly(state)
    end,
})
PL_Tabs.Movement:AddKeybind({
    Title = "Fly Key",
    Description = "Toggle fly with a key",
    Default = Enum.KeyCode.G,
    Flag = "PL_FlyBind",
    Callback = function()
        if PL_FlyToggle then
            PL_FlyToggle:Set(not PL_FlyToggle.Value)
        end
    end,
})
PL_Tabs.Movement:AddSlider({
    Title = "Fly Speed",
    Description = "How fast you fly",
    Min = 20,
    Max = 200,
    Default = PL_Config.FlySpeed,
    Step = 5,
    Flag = "PL_FlySpeed",
    Callback = function(value)
        PL_Config.FlySpeed = value
    end,
})

local PL_WeaponValues = { "Auto" }
for _, name in ipairs(PL_GunNames) do
    PL_WeaponValues[#PL_WeaponValues + 1] = name
end

PL_Tabs.Weapons:AddSection({ Title = "inventory order" })
PL_Tabs.Weapons:AddDropdown({
    Title = "First Weapon",
    Description = "Which weapon goes to slot 1",
    Values = PL_WeaponValues,
    Default = PL_Config.FirstWeapon,
    Flag = "PL_FirstWeapon",
    Callback = function(value)
        PL_Config.FirstWeapon = value
        PL_BackpackSig = ""
    end,
})
PL_Tabs.Weapons:AddToggle({
    Title = "Open Inventory While Sorting",
    Description = "Opens the bag while organizing",
    Flag = "PL_SortOpenInventory",
    Default = PL_Config.SortOpenInventory,
    Callback = function(state)
        PL_Config.SortOpenInventory = state
    end,
})
PL_Tabs.Weapons:AddButton({
    Title = "Sort Backpack Now",
    Description = "Organize your weapons once",
    ButtonText = "Sort",
    Callback = function()
        task.spawn(function()
            local count, reason, order = PL_SortBackpack()
            if count == -1 then
                PL_Notify("Inventory", "Already sorting, wait a moment.", "Info", 3)
            elseif reason == "only one tool" then
                PL_Notify("Inventory", "Only one tool in the backpack.", "Info", 3)
            elseif reason == "missing first" then
                PL_Notify("Inventory", "You don't have " .. PL_Config.FirstWeapon .. ". Sort skipped.", "Warning", 6)
            elseif reason == "error" then
                PL_Notify("Inventory", "Sort interrupted, weapons restored.", "Warning", 5)
            else
                PL_Notify("Inventory", "Order: " .. order, "Success", 6)
            end
            PL_BackpackSig = PL_BackpackSignature()
        end)
    end,
})
PL_Tabs.Weapons:AddButton({
    Title = "Show Backpack Order",
    Description = "See the last applied order",
    ButtonText = "Read",
    Callback = function()
        PL_Notify("Backpack", PL_BackpackOrder(), "Info", 8)
    end,
})
PL_Tabs.Weapons:AddButton({
    Title = "Toggle Inventory",
    Description = "Open or close the bag",
    ButtonText = "Toggle",
    Callback = function()
        if PL_ToggleInventory() then
            PL_Notify("Inventory", "Done.", "Info", 4)
        else
            PL_Notify("Inventory", "Not available on this executor.", "Error", 4)
        end
    end,
})
PL_Tabs.Weapons:AddToggle({
    Title = "Auto Sort",
    Description = "Organize when you pick up or drop a weapon",
    Flag = "PL_AutoSort",
    Default = PL_Config.AutoSort,
    Callback = function(state)
        PL_Config.AutoSort = state
        PL_BackpackSig = ""
    end,
})

PL_Tabs.Weapons:AddSection({ Title = "item giver" })
local PL_GiverNames = PL_ScanGivers()
local PL_SelectedGun = PL_GiverNames[1]
local PL_GunDropdown = PL_Tabs.Weapons:AddDropdown({
    Title = "Select Item",
    Description = "Pick what to grab",
    Values = PL_GiverNames,
    Default = PL_SelectedGun,
    Flag = "PL_GunSelect",
    Callback = function(value)
        PL_SelectedGun = value
    end,
})
PL_Tabs.Weapons:AddButton({
    Title = "Get Item",
    Description = "Grab the selected item",
    ButtonText = "Get",
    Callback = function()
        task.spawn(PL_GetGun, PL_SelectedGun)
    end,
})
PL_Tabs.Weapons:AddButton({
    Title = "Get All Items",
    Description = "Grab everything available",
    ButtonText = "Get All",
    Callback = function()
        task.spawn(PL_GetAllGuns)
    end,
})
PL_Tabs.Weapons:AddButton({
    Title = "Rescan Givers",
    Description = "Refresh the item list",
    ButtonText = "Rescan",
    Callback = function()
        PL_GiverNames = PL_ScanGivers()
        PL_SelectedGun = PL_GiverNames[1]
        pcall(function()
            PL_GunDropdown:SetValues(PL_GiverNames)
        end)
        PL_Notify("Item Giver", "Found " .. #PL_GiverNames .. " items.", "Success", 3)
    end,
})

local PL_LocationNames = PL_BuildLocations()
local PL_SelectedLocation = PL_LocationNames[1]
local PL_LocationDropdown = PL_Tabs.Teleport:AddDropdown({
    Title = "Select Location",
    Description = "Pick a place to go",
    Values = PL_LocationNames,
    Default = PL_SelectedLocation,
    Flag = "PL_Location",
    Callback = function(value)
        PL_SelectedLocation = value
    end,
})
PL_Tabs.Teleport:AddSection({ Title = "locations" })
PL_Tabs.Teleport:AddButton({
    Title = "Teleport to Location",
    Description = "Go to the selected place",
    ButtonText = "Go",
    Callback = function()
        for _, entry in ipairs(PL_Locations) do
            if entry.label == PL_SelectedLocation then
                PL_TeleportTo(entry.position)
                PL_Notify("Teleport", "Moved to " .. entry.label, "Success", 2)
                return
            end
        end
        PL_Notify("Teleport", "Location not found.", "Error", 3)
    end,
})
PL_Tabs.Teleport:AddButton({
    Title = "Refresh Locations",
    Description = "Reload the place list",
    ButtonText = "Refresh",
    Callback = function()
        PL_LocationNames = PL_BuildLocations()
        PL_SelectedLocation = PL_LocationNames[1]
        pcall(function()
            PL_LocationDropdown:SetValues(PL_LocationNames)
        end)
        PL_Notify("Teleport", "Found " .. #PL_Locations .. " locations.", "Success", 3)
    end,
})
PL_Tabs.Teleport:AddSection({ Title = "players" })
local PL_PlayerNames = {}
local function PL_RefreshPlayers()
    PL_PlayerNames = {}
    for _, player in ipairs(PL_Players:GetPlayers()) do
        if player ~= PL_LocalPlayer then
            PL_PlayerNames[#PL_PlayerNames + 1] = player.Name
        end
    end
    if #PL_PlayerNames == 0 then
        PL_PlayerNames = { "none" }
    end
    return PL_PlayerNames
end
PL_RefreshPlayers()
local PL_SelectedPlayer = PL_PlayerNames[1]
local PL_PlayerDropdown = PL_Tabs.Teleport:AddDropdown({
    Title = "Select Player",
    Description = "Pick someone to go to",
    Values = PL_PlayerNames,
    Default = PL_SelectedPlayer,
    Flag = "PL_TargetPlayer",
    Callback = function(value)
        PL_SelectedPlayer = value
    end,
})
PL_Tabs.Teleport:AddButton({
    Title = "Teleport to Player",
    Description = "Go to the selected player",
    ButtonText = "Go",
    Callback = function()
        local target = PL_Players:FindFirstChild(PL_SelectedPlayer)
        local hrp = target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
        if hrp then
            PL_TeleportTo(hrp.Position + Vector3.new(0, PL_Tune.TeleportLift, 0))
            PL_Notify("Teleport", "Moved to " .. target.Name, "Success", 2)
        else
            PL_Notify("Teleport", "Player has no character.", "Error", 3)
        end
    end,
})
PL_Tabs.Teleport:AddButton({
    Title = "Refresh Player List",
    Description = "Reload the player list",
    ButtonText = "Refresh",
    Callback = function()
        PL_RefreshPlayers()
        pcall(function()
            PL_PlayerDropdown:SetValues(PL_PlayerNames)
        end)
    end,
})

PL_Tabs.Server:AddSection({ Title = "utility" })
PL_Tabs.Server:AddToggle({
    Title = "Anti-AFK",
    Description = "Never get kicked for idling",
    Flag = "PL_AntiAFK",
    Default = PL_Config.AntiAFK,
    Callback = function(state)
        PL_Config.AntiAFK = state
    end,
})
PL_Tabs.Server:AddSection({ Title = "server" })
PL_Tabs.Server:AddButton({
    Title = "Rejoin",
    Description = "Reload this same server",
    ButtonText = "Rejoin",
    Callback = function()
        PL_Notify("Server", "Reconnecting...", "Info", 2)
        task.delay(PL_Tune.ServerDelay, function()
            pcall(function()
                PL_TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, PL_LocalPlayer)
            end)
        end)
    end,
})
PL_Tabs.Server:AddButton({
    Title = "Server Hop",
    Description = "Join a different server",
    ButtonText = "Join",
    Callback = function()
        PL_Notify("Server", "Joining another server...", "Info", 2)
        task.delay(PL_Tune.ServerDelay, function()
            pcall(function()
                PL_TeleportService:Teleport(game.PlaceId, PL_LocalPlayer)
            end)
        end)
    end,
})

PL_Tabs.Settings:AddSection({ Title = "misc" })
PL_Tabs.Settings:AddButton({
    Title = "Unload",
    Description = "Turn everything off and restore",
    ButtonText = "Unload",
    Callback = PL_Unload,
})
PL_Window:BuildConfigSection(PL_Tabs.Settings)

PL_Tabs.Credits:AddSection({ Title = "credits" })
PL_Tabs.Credits:AddParagraph({
    Title = "Development",
    Content = "Developer: AkiraDev\nGitHub: github.com/akiradv\nDiscord: discord.gg/9VE4PXFDSg\n\nUI Library: Eazy UI " .. tostring(PL_UIVersion) .. " by AkiraDev",
})

PL_Env.PL_Cleanup = PL_Unload
PL_Env.PL_Unload = PL_Unload

PL_ApplyStats()
PL_ApplyCollisionBypass()
PL_UpdateHitboxes()
PL_UpdateESP()
PL_UpdateVehicleESP()
PL_UpdateFOVCircle()
if PL_Config.Fly then
    PL_FlyStart()
end
if PL_Config.SilentAim then
    PL_InstallSilent()
end
if PL_Config.InfJump then
    PL_SetInfJump(true)
end
if PL_Config.Day or PL_Config.Night then
    PL_SaveLighting()
    PL_ApplyLighting()
end

PL_Notify("PL Hub", "v" .. PL_Version .. " loaded", "Success", 3)