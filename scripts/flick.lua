local Flick_Genv = (getgenv and getgenv()) or _G
if Flick_Genv.FLICK_UNLOAD then pcall(Flick_Genv.FLICK_UNLOAD) end

local Flick_EZ = loadstring(game:HttpGet("https://raw.githubusercontent.com/akiradv/eazyuilib/main/eazyui.lua"))()
local Flick_Version = "1.3.0"
local Flick_Discord = "2ksQSAnnW6"

local Flick_Players = game:GetService("Players")
local Flick_Runs = game:GetService("RunService")
local Flick_Input = game:GetService("UserInputService")
local Flick_Reps = game:GetService("ReplicatedStorage")
local Flick_VUser = game:GetService("VirtualUser")
local Flick_Workspace = game:GetService("Workspace")
local Flick_TpSvc = game:GetService("TeleportService")
local Flick_LocalPlayer = Flick_Players.LocalPlayer
local Flick_Camera = Flick_Workspace.CurrentCamera

local Flick_Options = {
    SilentAim = false, Triggerbot = false, TriggerDelay = 0.05,
    Wallcheck = true, ThreeSixty = false, TargetPart = "Head",
    FOV = 150, ShowFOV = true, FOVColor = Color3.fromRGB(0, 255, 140),
    AntiAFK = true,
    ESPEnabled = true, ESPBots = false, ShowBox = false, ShowCorners = true, ShowSkeleton = true,
    ShowHealth = true, ShowName = true, ShowWeapon = true, ShowDistance = true,
    ESPColor = Color3.fromRGB(255, 80, 80), RainbowESP = false,
}

local Flick_Tune = {
    BulletScale = 20.224489795918366, AngleTolerance = 20,
    MinTargetDist = 5,
    PartPriority = { "HumanoidRootPart", "UpperTorso", "Torso", "LowerTorso", "Head" },
    BonesR15 = {
        { "Head", "UpperTorso" }, { "UpperTorso", "LowerTorso" },
        { "UpperTorso", "LeftUpperArm" }, { "UpperTorso", "RightUpperArm" },
        { "LowerTorso", "LeftUpperLeg" }, { "LowerTorso", "RightUpperLeg" },
    },
    BonesR6 = {
        { "Head", "Torso" }, { "Torso", "Left Arm" }, { "Torso", "Right Arm" },
        { "Torso", "Left Leg" }, { "Torso", "Right Leg" },
    },
    ESPLines = 15,
    AFKInterval = 20,
}

local Flick_Modules = {}
local Flick_Bullet = nil
local Flick_Signal = nil
local Flick_Lifespan = {}
local Flick_Running = true
local Flick_Shots = 0
local Flick_ESP = { players = {}, bots = {} }
local Flick_Trigger = { last = 0 }
local Flick_Cache = { target = nil, origin = nil, stamp = 0 }

local function Flick_Hold(c) Flick_Lifespan[#Flick_Lifespan + 1] = c; return c end

local function Flick_GetChar()
    return Flick_LocalPlayer.Character
end

local function Flick_GetHum()
    local c = Flick_LocalPlayer.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end

local function Flick_GetHRP()
    local c = Flick_LocalPlayer.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function Flick_Module(path)
    local cached = Flick_Modules[path]
    if cached ~= nil then return cached or nil end
    local node = Flick_Reps
    for name in string.gmatch(path, "[^%.]+") do
        node = node and node:FindFirstChild(name)
        if not node then Flick_Modules[path] = false; return nil end
    end
    local ok, module = pcall(require, node)
    Flick_Modules[path] = (ok and type(module) == "table") and module or false
    return Flick_Modules[path] or nil
end

local function Flick_ResolveBullet()
    if Flick_Bullet then return Flick_Bullet end
    local cached = Flick_Genv.FLICK_BULLET
    if type(cached) == "table" and type(cached.Fire) == "function" then
        Flick_Bullet = cached
        return Flick_Bullet
    end
    Flick_Bullet = Flick_Module("Shared.Weapons.Client.Bullet")
    if Flick_Bullet then Flick_Genv.FLICK_BULLET = Flick_Bullet end
    return Flick_Bullet
end

local function Flick_ResolveSignal()
    if Flick_Signal then return Flick_Signal end
    Flick_Signal = Flick_Module("SignalManager")
    return Flick_Signal
end

local Flick_RigParts = {
    Head = true, Torso = true, HumanoidRootPart = true,
    UpperTorso = true, LowerTorso = true,
    ["Left Arm"] = true, ["Right Arm"] = true, ["Left Leg"] = true, ["Right Leg"] = true,
}

local function Flick_FindPart(char, partName)
    local p = char:FindFirstChild(partName)
    if p and p:IsA("BasePart") then return p end
    if not Flick_RigParts[partName] then return nil end
    for _, d in ipairs(char:GetDescendants()) do
        if d.Name == partName and d:IsA("BasePart") then return d end
    end
    return nil
end

local Flick_RayParams = RaycastParams.new()
Flick_RayParams.FilterType = Enum.RaycastFilterType.Exclude
Flick_RayParams.IgnoreWater = true

local function Flick_LOS(originPos, partPos, ignoreChar)
    Flick_RayParams.FilterDescendantsInstances = { Flick_LocalPlayer.Character, Flick_Camera, ignoreChar }
    local dir = partPos - originPos
    local dist = dir.Magnitude
    if dist <= 0 then return false end
    local result = Flick_Workspace:Raycast(originPos, dir, Flick_RayParams)
    if not result then return true end
    return result.Distance >= dist - 0.5
end

local function Flick_TargetFromChar(char, originPos)
    if not char or not char.Parent then return nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return nil end
    local chosenPart, chosenPos
    if Flick_Options.Wallcheck then
        local primary = Flick_FindPart(char, Flick_Options.TargetPart)
        if primary and Flick_LOS(originPos, primary.Position, char) then
            chosenPart, chosenPos = primary, primary.Position
        end
        if not chosenPart then
            for _, pName in ipairs(Flick_Tune.PartPriority) do
                if pName ~= Flick_Options.TargetPart then
                    local p = Flick_FindPart(char, pName)
                    if p and Flick_LOS(originPos, p.Position, char) then
                        chosenPart, chosenPos = p, p.Position
                        break
                    end
                end
            end
        end
        if not chosenPart then return nil end
    else
        local primary = Flick_FindPart(char, Flick_Options.TargetPart)
        if primary then
            chosenPart, chosenPos = primary, primary.Position
        else
            for _, pName in ipairs(Flick_Tune.PartPriority) do
                local p = Flick_FindPart(char, pName)
                if p then chosenPart, chosenPos = p, p.Position; break end
            end
        end
        if not chosenPart then return nil end
    end
    return { character = char, humanoid = hum, part = chosenPart, partPos = chosenPos }
end

local function Flick_Target(origin)
    if not (Flick_Options.SilentAim or Flick_Options.Triggerbot) then return nil end
    local frame = math.floor(os.clock() * 120)
    if Flick_Cache.stamp == frame and Flick_Cache.target then
        return Flick_Cache.target
    end
    Flick_Cache.stamp = frame
    Flick_Cache.target = nil

    local targets = {}
    local screenCenter = Vector2.new(Flick_Camera.ViewportSize.X / 2, Flick_Camera.ViewportSize.Y / 2)
    local seen = {}
    local myChar = Flick_GetChar()

    local function evaluate(char)
        if char == myChar or seen[char] then return end
        seen[char] = true
        local info = Flick_TargetFromChar(char, origin)
        if not info then return end
        local pos = info.partPos
        if Flick_Options.ThreeSixty and not Flick_LOS(origin, pos, char) then return end
        local sp, onScreen = Flick_Camera:WorldToViewportPoint(pos)
        local screenDist = onScreen and (Vector2.new(sp.X, sp.Y) - screenCenter).Magnitude or 99999
        if not Flick_Options.ThreeSixty then
            if not onScreen then return end
            if screenDist > Flick_Options.FOV then return end
        end
        local dist3D = (pos - origin).Magnitude
        if dist3D < Flick_Tune.MinTargetDist then return end
        table.insert(targets, { position = pos, dist = screenDist, dist3D = dist3D, onScreen = onScreen, part = info.part, character = char })
    end

    for _, player in ipairs(Flick_Players:GetPlayers()) do
        if player ~= Flick_LocalPlayer and player.Character then evaluate(player.Character) end
    end

    table.sort(targets, function(a, b)
        if a.onScreen ~= b.onScreen then return a.onScreen end
        if a.onScreen and b.onScreen then
            if math.abs(a.dist - b.dist) < 30 then return a.dist3D < b.dist3D end
            return a.dist < b.dist
        end
        return a.dist3D < b.dist3D
    end)
    Flick_Cache.target = targets[1]
    return targets[1]
end

local function Flick_Speed(def)
    local force = tonumber(def and def.BulletForce) or 100
    if force <= 0 then force = 100 end
    return force * Flick_Tune.BulletScale
end

local function Flick_Accel(def)
    local g = tonumber(def and def.Gravity) or 0
    if g == 0 then return 0 end
    return math.abs(g * Flick_Workspace.Gravity)
end

local function Flick_Solve(origin, targetPos, speed, accel)
    local d = targetPos - origin
    if d.Magnitude < 0.01 then return d.Unit end
    if accel <= 0.001 or speed <= 0 then return d.Unit end
    local hDist = math.sqrt(d.X * d.X + d.Z * d.Z)
    if hDist < 0.01 then return Vector3.new(0, d.Y, 0).Unit end
    local v2 = speed * speed
    local disc = v2 * v2 - accel * (accel * hDist * hDist + 2 * d.Y * v2)
    if disc < 0 then return d.Unit end
    local root = math.sqrt(disc)
    local tanA = (v2 - root) / (accel * hDist)
    return (Vector3.new(d.X, 0, d.Z).Unit + Vector3.new(0, tanA, 0)).Unit
end

local function Flick_Patch(payload, fire)
    if type(payload) ~= "table" then return fire(payload) end

    local camCF = payload.CameraCFrame
    local camPos = typeof(camCF) == "CFrame" and camCF.Position or nil
    local origin = camPos or (typeof(payload.Origin) == "Vector3" and payload.Origin or nil)
    local hum = Flick_GetHum()
    local hrp = Flick_GetHRP()
    local airborne = hum and hum.FloorMaterial == Enum.Material.Air

    if airborne and hrp and origin then
        origin = hrp.Position + Vector3.new(0, 1.5, 0)
        if typeof(camCF) == "CFrame" then
            payload.CameraCFrame = CFrame.new(origin, origin + camCF.LookVector)
        end
        if typeof(payload.Origin) == "Vector3" then payload.Origin = origin end
        if typeof(payload.Muzzle) == "Vector3" then payload.Muzzle = origin end
    end

    local spoof = nil

    if origin then
        local target = Flick_Target(origin)
        if target then
            local newDir = Flick_Solve(origin, target.position, Flick_Speed(payload.Def), Flick_Accel(payload.Def))
            payload.Direction = newDir
            if typeof(payload.CameraCFrame) == "CFrame" then
                payload.CameraCFrame = CFrame.lookAt(origin, origin + newDir)
            end

            local dot = math.clamp(Flick_Camera.CFrame.LookVector:Dot(newDir), -1, 1)
            local angle = math.deg(math.acos(dot))
            if Flick_Options.ThreeSixty then
                spoof = CFrame.lookAt(origin, origin + newDir)
            elseif angle > Flick_Tune.AngleTolerance and not airborne then
                spoof = CFrame.lookAt(origin, origin + newDir)
            end
        end
    end

    Flick_Shots += 1
    local saved = nil
    if spoof then saved = Flick_Camera.CFrame; Flick_Camera.CFrame = spoof end
    local result = fire(payload)
    if spoof and saved then Flick_Camera.CFrame = saved end
    return result
end

local function Flick_HookBullet()
    local bullet = Flick_ResolveBullet()
    if type(bullet) ~= "table" or type(bullet.Fire) ~= "function" then return false end
    local previous = Flick_Genv.FLICK_ORIGINAL_FIRE
    if type(previous) == "function" and bullet.Fire ~= previous then
        bullet.Fire = previous
    end
    local original = bullet.Fire
    Flick_Genv.FLICK_ORIGINAL_FIRE = original
    Flick_Genv.FLICK_BULLET = bullet
    bullet.Fire = function(payload) return Flick_Patch(payload, original) end
    return true
end

local function Flick_UnhookBullet()
    local bullet = Flick_Bullet or Flick_Genv.FLICK_BULLET
    local original = Flick_Genv.FLICK_ORIGINAL_FIRE
    if type(bullet) == "table" and type(original) == "function" and bullet.Fire ~= original then
        pcall(function() bullet.Fire = original end)
    end
end

local function Flick_TriggerInterval(tool)
    local rate = tool and tonumber(tool:GetAttribute("FireRate")) or 0
    if rate <= 0 then rate = Flick_Options.TriggerDelay end
    return math.max(Flick_Options.TriggerDelay, rate) + 0.02
end

Flick_Hold(Flick_Runs.Heartbeat:Connect(function()
    if not Flick_Options.Triggerbot then return end
    local char = Flick_GetChar()
    if not char then return end
    local tool = char:FindFirstChildOfClass("Tool")
    if not tool then return end
    local now = os.clock()
    if now - Flick_Trigger.last < Flick_TriggerInterval(tool) then return end
    if not Flick_Target(Flick_Camera.CFrame.Position) then return end
    Flick_Trigger.last = now
    local signal = Flick_ResolveSignal()
    if not signal or type(signal.Fire) ~= "function" then return end
    pcall(function() signal.Fire("FireWeapon", Enum.UserInputState.Begin) end)
    pcall(function() signal.Fire("FireWeapon", Enum.UserInputState.End) end)
end))

local Flick_FovCircle = Drawing.new("Circle")
Flick_FovCircle.Thickness = 1.5
Flick_FovCircle.Transparency = 0.6
Flick_FovCircle.Filled = false
Flick_FovCircle.NumSides = 64
Flick_FovCircle.Visible = false

local function Flick_NewLine()
    local l = Drawing.new("Line")
    l.Thickness = 1.0
    l.Visible = false
    l.Transparency = 1
    return l
end
local function Flick_NewText()
    local t = Drawing.new("Text")
    t.Size = 13
    t.Center = true
    t.Outline = true
    t.OutlineColor = Color3.new(0, 0, 0)
    t.Visible = false
    t.Font = 2
    return t
end
local function Flick_NewSquare()
    local s = Drawing.new("Square")
    s.Thickness = 1
    s.Filled = false
    s.Visible = false
    return s
end
local function Flick_IsR15(char) return char:FindFirstChild("UpperTorso") ~= nil end
local function Flick_Bones(char) return Flick_IsR15(char) and Flick_Tune.BonesR15 or Flick_Tune.BonesR6 end

local Flick_ESPCache = {}

local function Flick_GetESPData(player, char)
    local data = Flick_ESPCache[player]
    if data and data.char == char and data.hum and data.hum.Parent == char
        and data.hum == char:FindFirstChildOfClass("Humanoid")
        and data.parts.Head and (data.parts.HumanoidRootPart or data.parts.Torso) then
        return data
    end
    data = { char = char, parts = {}, bones = Flick_Bones(char), hum = char:FindFirstChildOfClass("Humanoid") }
    for _, d in ipairs(char:GetDescendants()) do
        if d:IsA("BasePart") and data.parts[d.Name] == nil then data.parts[d.Name] = d end
    end
    Flick_ESPCache[player] = data
    return data
end

local Flick_ESPParts = { "box", "boxOutline", "cornerTL", "cornerTR", "cornerBL", "cornerBR", "healthBg", "healthFg", "nameText", "weaponText", "distanceText", "healthText" }

local function Flick_HideESP(tbl)
    for _, l in ipairs(tbl.lines) do l.Visible = false end
    for _, k in ipairs(Flick_ESPParts) do tbl[k].Visible = false end
end

local function Flick_BuildESP()
    local tbl = {
        lines = {},
        box = Flick_NewSquare(), boxOutline = Flick_NewSquare(),
        cornerTL = Flick_NewLine(), cornerTR = Flick_NewLine(),
        cornerBL = Flick_NewLine(), cornerBR = Flick_NewLine(),
        healthBg = Flick_NewLine(), healthFg = Flick_NewLine(),
    }
    for i = 1, Flick_Tune.ESPLines do tbl.lines[i] = Flick_NewLine() end
    tbl.nameText = Flick_NewText()
    tbl.weaponText = Flick_NewText()
    tbl.distanceText = Flick_NewText()
    tbl.healthText = Flick_NewText()
    return tbl
end

local function Flick_DestroyESP(tbl)
    for _, l in ipairs(tbl.lines) do pcall(function() l:Remove() end) end
    for _, k in ipairs(Flick_ESPParts) do pcall(function() tbl[k]:Remove() end) end
end

local function Flick_ClearESP(player)
    local tbl = Flick_ESP.players[player]
    if not tbl then return end
    Flick_DestroyESP(tbl)
    Flick_ESP.players[player] = nil
    Flick_ESPCache[player] = nil
end

local function Flick_SetupPlayer(player)
    if player == Flick_LocalPlayer then return end
    if not Flick_ESP.players[player] then Flick_ESP.players[player] = Flick_BuildESP() end
end

for _, p in ipairs(Flick_Players:GetPlayers()) do Flick_SetupPlayer(p) end
Flick_Hold(Flick_Players.PlayerAdded:Connect(Flick_SetupPlayer))
Flick_Hold(Flick_Players.PlayerRemoving:Connect(function(p) Flick_ClearESP(p) end))

local function Flick_IsBot(model)
    if typeof(model) ~= "Instance" or not model:IsA("Model") then return false end
    local lower = string.lower(model.Name)
    if string.find(lower, "viewmodel", 1, true) or lower == "deadbody" then return false end
    if model:IsDescendantOf(Flick_Camera) then return false end
    local hum = model:FindFirstChildOfClass("Humanoid")
    if not hum then return false end
    if hum:GetState() == Enum.HumanoidStateType.Dead then return false end
    if model == Flick_LocalPlayer.Character then return false end
    if Flick_Players:GetPlayerFromCharacter(model) then return false end
    return true
end

local function Flick_AddBot(model)
    if not Flick_ESP.bots[model] then Flick_ESP.bots[model] = Flick_BuildESP() end
end

local function Flick_ClearESPBot(model)
    local tbl = Flick_ESP.bots[model]
    if not tbl then return end
    Flick_DestroyESP(tbl)
    Flick_ESP.bots[model] = nil
    Flick_ESPCache[model] = nil
end

local function Flick_ClearAllBots()
    for model in pairs(Flick_ESP.bots) do Flick_ClearESPBot(model) end
end

local function Flick_RefreshBots()
    if not Flick_Options.ESPBots then return end
    local folder = Flick_Workspace:FindFirstChild("Bots")
    if folder then
        for _, m in ipairs(folder:GetChildren()) do
            if Flick_IsBot(m) then Flick_AddBot(m) end
        end
    end
    for _, m in ipairs(Flick_Workspace:GetChildren()) do
        if m:IsA("Model") and Flick_IsBot(m) then Flick_AddBot(m) end
    end
end

Flick_Hold(Flick_Workspace.DescendantAdded:Connect(function(d)
    if not Flick_Options.ESPBots then return end
    if d:IsA("Humanoid") and d.Parent then
        if Flick_IsBot(d.Parent) then Flick_AddBot(d.Parent) end
    elseif d:IsA("Model") and d.Parent == Flick_Workspace then
        if Flick_IsBot(d) then Flick_AddBot(d) end
    end
end))

task.spawn(function()
    while Flick_Running do
        task.wait(2)
        if Flick_Options.ESPBots then Flick_RefreshBots() end
    end
end)

local Flick_AFK = { pulses = 0, lastPulse = 0 }

local function Flick_AFKPulse()
    if not Flick_Options.AntiAFK then return end
    Flick_AFK.pulses += 1
    Flick_AFK.lastPulse = os.clock()
    pcall(function()
        Flick_VUser:CaptureController()
        Flick_VUser:ClickButton2(Vector2.new(0, 0))
    end)
end

Flick_Hold(Flick_LocalPlayer.Idled:Connect(Flick_AFKPulse))

task.spawn(function()
    while Flick_Running do
        if Flick_Options.AntiAFK and os.clock() - Flick_AFK.lastPulse >= Flick_Tune.AFKInterval then
            Flick_AFKPulse()
        end
        task.wait(1)
    end
end)

local function Flick_WeaponName(char)
    local tool = char:FindFirstChildOfClass("Tool")
    return tool and tool.Name or nil
end

local function Flick_DrawESP(tbl, char, data, name, baseColor)
    local hum = data.hum
    local root = data.parts.HumanoidRootPart or data.parts.Torso
    if Flick_Options.RainbowESP then
        baseColor = Color3.fromHSV(os.clock() * 0.3 % 1, 0.8, 1)
    end

    if Flick_Options.ShowSkeleton then
        local i = 0
        local thick = math.clamp(1.0 - (((Flick_Camera.CFrame.Position - root.Position).Magnitude - 20) / 200), 0.3, 1.0)
        for _, pair in ipairs(data.bones) do
            local a = data.parts[pair[1]]
            local b = data.parts[pair[2]]
            i += 1
            if a and b then
                local a3, aOn = Flick_Camera:WorldToViewportPoint(a.Position)
                local b3, bOn = Flick_Camera:WorldToViewportPoint(b.Position)
                if aOn and bOn then
                    local ln = tbl.lines[i]
                    ln.From = Vector2.new(a3.X, a3.Y)
                    ln.To = Vector2.new(b3.X, b3.Y)
                    ln.Color = baseColor
                    ln.Thickness = thick
                    ln.Visible = true
                else tbl.lines[i].Visible = false end
            else tbl.lines[i].Visible = false end
        end
        for j = i + 1, #tbl.lines do tbl.lines[j].Visible = false end
    else
        for _, l in ipairs(tbl.lines) do l.Visible = false end
    end

    local head = data.parts.Head
    local boxVisible, boxW, boxH, boxPos = false, nil, nil, nil

    if (Flick_Options.ShowBox or Flick_Options.ShowCorners) and head and root then
        local okB, cf, size = pcall(function() return char:GetBoundingBox() end)
        if okB and cf and size then
            local hx, hy, hz = size.X / 2, size.Y / 2, size.Z / 2
            local minX, minY, maxX, maxY
            for _, sx in ipairs({ -1, 1 }) do
                for _, sy in ipairs({ -1, 1 }) do
                    for _, sz in ipairs({ -1, 1 }) do
                        local sp, on = Flick_Camera:WorldToViewportPoint(cf * Vector3.new(hx * sx, hy * sy, hz * sz))
                        if on then
                            minX = minX and math.min(minX, sp.X) or sp.X
                            maxX = maxX and math.max(maxX, sp.X) or sp.X
                            minY = minY and math.min(minY, sp.Y) or sp.Y
                            maxY = maxY and math.max(maxY, sp.Y) or sp.Y
                        end
                    end
                end
            end
            if minX and maxX and minY and maxY and maxX > minX and maxY > minY then
                boxW = (maxX - minX) + 4
                boxH = (maxY - minY) + 4
                boxPos = Vector2.new(minX - 2, minY - 2)
                boxVisible = true
            end
        end
        if not boxVisible then
            local topScreen, topOn = Flick_Camera:WorldToViewportPoint(head.Position + Vector3.new(0, head.Size.Y / 2, 0))
            local botScreen, botOn = Flick_Camera:WorldToViewportPoint(root.Position - Vector3.new(0, 3, 0))
            if topOn and botOn then
                boxH = math.abs(botScreen.Y - topScreen.Y)
                boxW = boxH * 0.65
                boxPos = Vector2.new(topScreen.X - boxW / 2, topScreen.Y)
                boxVisible = true
            end
        end
        if boxVisible then
            if Flick_Options.ShowBox then
                tbl.box.Size = Vector2.new(boxW, boxH)
                tbl.box.Position = boxPos
                tbl.box.Color = baseColor
                tbl.box.Visible = true
                tbl.boxOutline.Size = Vector2.new(boxW, boxH)
                tbl.boxOutline.Position = boxPos
                tbl.boxOutline.Color = Color3.new(0, 0, 0)
                tbl.boxOutline.Visible = true
            else
                tbl.box.Visible = false
                tbl.boxOutline.Visible = false
            end

            if Flick_Options.ShowCorners then
                local cl = math.min(boxW, boxH) / 4
                local x, y = boxPos.X, boxPos.Y
                tbl.cornerTL.From = Vector2.new(x, y); tbl.cornerTL.To = Vector2.new(x + cl, y); tbl.cornerTL.Color = baseColor; tbl.cornerTL.Thickness = 2; tbl.cornerTL.Visible = true
                tbl.cornerTR.From = Vector2.new(x + boxW, y); tbl.cornerTR.To = Vector2.new(x + boxW - cl, y); tbl.cornerTR.Color = baseColor; tbl.cornerTR.Thickness = 2; tbl.cornerTR.Visible = true
                tbl.cornerBL.From = Vector2.new(x, y + boxH); tbl.cornerBL.To = Vector2.new(x + cl, y + boxH); tbl.cornerBL.Color = baseColor; tbl.cornerBL.Thickness = 2; tbl.cornerBL.Visible = true
                tbl.cornerBR.From = Vector2.new(x + boxW, y + boxH); tbl.cornerBR.To = Vector2.new(x + boxW - cl, y + boxH); tbl.cornerBR.Color = baseColor; tbl.cornerBR.Thickness = 2; tbl.cornerBR.Visible = true
            else
                tbl.cornerTL.Visible = false; tbl.cornerTR.Visible = false
                tbl.cornerBL.Visible = false; tbl.cornerBR.Visible = false
            end
        else
            tbl.box.Visible = false; tbl.boxOutline.Visible = false
            tbl.cornerTL.Visible = false; tbl.cornerTR.Visible = false
            tbl.cornerBL.Visible = false; tbl.cornerBR.Visible = false
        end
    else
        tbl.box.Visible = false; tbl.boxOutline.Visible = false
        tbl.cornerTL.Visible = false; tbl.cornerTR.Visible = false
        tbl.cornerBL.Visible = false; tbl.cornerBR.Visible = false
    end

    if Flick_Options.ShowHealth and boxVisible then
        local pct = math.clamp(hum.Health / hum.MaxHealth, 0, 1)
        local barX = boxPos.X - 8
        tbl.healthBg.From = Vector2.new(barX, boxPos.Y)
        tbl.healthBg.To = Vector2.new(barX, boxPos.Y + boxH)
        tbl.healthBg.Color = Color3.fromRGB(30, 30, 30)
        tbl.healthBg.Thickness = 4
        tbl.healthBg.Visible = true
        local fillH = boxH * pct
        tbl.healthFg.From = Vector2.new(barX, boxPos.Y + (boxH - fillH))
        tbl.healthFg.To = Vector2.new(barX, boxPos.Y + boxH)
        tbl.healthFg.Color = pct > 0.5 and Color3.fromRGB(0, 255, 80) or pct > 0.25 and Color3.fromRGB(255, 200, 0) or Color3.fromRGB(255, 50, 50)
        tbl.healthFg.Thickness = 3
        tbl.healthFg.Visible = true
    else
        tbl.healthBg.Visible = false
        tbl.healthFg.Visible = false
    end

    if not head then return end
    local screenHead, onHead = Flick_Camera:WorldToViewportPoint(head.Position + Vector3.new(0, head.Size.Y / 2, 0))
    if not onHead then
        tbl.nameText.Visible = false; tbl.weaponText.Visible = false
        tbl.distanceText.Visible = false; tbl.healthText.Visible = false
        return
    end

    local y = screenHead.Y - 20
    if Flick_Options.ShowName then
        tbl.nameText.Text = name
        tbl.nameText.Position = Vector2.new(screenHead.X, y)
        tbl.nameText.Color = baseColor
        tbl.nameText.Visible = true
        y -= 16
    else tbl.nameText.Visible = false end

    if Flick_Options.ShowWeapon then
        local w = Flick_WeaponName(char)
        if w then
            tbl.weaponText.Text = "[" .. w .. "]"
            tbl.weaponText.Position = Vector2.new(screenHead.X, y)
            tbl.weaponText.Color = Color3.fromRGB(255, 220, 100)
            tbl.weaponText.Visible = true
            y -= 16
        else tbl.weaponText.Visible = false end
    else tbl.weaponText.Visible = false end

    if Flick_Options.ShowDistance then
        local dist = (Flick_Camera.CFrame.Position - head.Position).Magnitude
        tbl.distanceText.Text = string.format("%d studs", math.floor(dist))
        tbl.distanceText.Position = Vector2.new(screenHead.X, y)
        tbl.distanceText.Color = dist < 100 and Color3.fromRGB(255, 100, 100) or dist < 300 and Color3.fromRGB(255, 255, 100) or Color3.fromRGB(100, 200, 255)
        tbl.distanceText.Visible = true
    else tbl.distanceText.Visible = false end

    if Flick_Options.ShowHealth and boxVisible then
        local pct = math.floor(hum.Health / hum.MaxHealth * 100)
        tbl.healthText.Text = pct .. "%"
        tbl.healthText.Position = Vector2.new(screenHead.X, screenHead.Y + 4)
        tbl.healthText.Color = pct > 50 and Color3.fromRGB(0, 255, 80) or pct > 25 and Color3.fromRGB(255, 200, 0) or Color3.fromRGB(255, 50, 50)
        tbl.healthText.Visible = true
    else
        tbl.healthText.Visible = false
    end
end

Flick_Hold(Flick_Runs.RenderStepped:Connect(function()
    local vp = Flick_Camera.ViewportSize
    Flick_FovCircle.Position = Vector2.new(vp.X / 2, vp.Y / 2)
    Flick_FovCircle.Radius = Flick_Options.FOV
    Flick_FovCircle.Visible = Flick_Options.ShowFOV and (Flick_Options.SilentAim or Flick_Options.Triggerbot) and not Flick_Options.ThreeSixty
    Flick_FovCircle.Color = Flick_Options.SilentAim and Flick_Options.FOVColor or Color3.fromRGB(255, 70, 70)

    if not Flick_Options.ESPEnabled then
        for _, tbl in pairs(Flick_ESP.players) do Flick_HideESP(tbl) end
        for _, tbl in pairs(Flick_ESP.bots) do Flick_HideESP(tbl) end
        return
    end

    for player, tbl in pairs(Flick_ESP.players) do
        local char = player.Character
        local data = char and Flick_GetESPData(player, char)
        if not (data and data.hum and (data.parts.HumanoidRootPart or data.parts.Torso) and data.hum.Health > 0) then
            Flick_HideESP(tbl)
            continue
        end
        local baseColor = (player.Team == Flick_LocalPlayer.Team) and Color3.fromRGB(0, 200, 255) or Flick_Options.ESPColor
        Flick_DrawESP(tbl, char, data, player.Name, baseColor)
    end

    if Flick_Options.ESPBots then
        for model, tbl in pairs(Flick_ESP.bots) do
            if not model.Parent or not Flick_IsBot(model) then
                Flick_ClearESPBot(model)
                continue
            end
            local data = Flick_GetESPData(model, model)
            if not (data and data.hum and (data.parts.HumanoidRootPart or data.parts.Torso) and data.hum.Health > 0) then
                Flick_HideESP(tbl)
                continue
            end
            Flick_DrawESP(tbl, model, data, model.Name, Flick_Options.ESPColor)
        end
    end
end))

local Flick_Window = Flick_EZ:CreateWindow({
    Name = "Flick Hub",
    SubTitle = "by AkiraDev",
    Size = UDim2.fromOffset(660, 520),
    MinimizeKey = Enum.KeyCode.RightShift,
    ConfigId = "Flick_Hub",
    LoadingTitle = "Flick Hub",
    LoadingSubtitle = "Loading modules...",
    Discord = { Enabled = true, Invite = Flick_Discord },
    AutoLoad = true,
    NotifyPosition = "BottomRight",
})

local Flick_Tabs = {
    Main = Flick_Window:AddTab({ Title = "Main", Icon = "house" }),
    Combat = Flick_Window:AddTab({ Title = "Combat", Icon = "crosshair" }),
    Visuals = Flick_Window:AddTab({ Title = "Visuals", Icon = "eye" }),
    Server = Flick_Window:AddTab({ Title = "Server", Icon = "globe" }),
    Settings = Flick_Window:AddTab({ Title = "Settings", Icon = "settings" }),
    Credits = Flick_Window:AddTab({ Title = "Credits", Icon = "info" }),
}

local Flick_Toggles = {}
local function Flick_AddToggle(tab, options)
    local t = tab:AddToggle(options)
    Flick_Toggles[#Flick_Toggles + 1] = t
    return t
end

Flick_Tabs.Main:AddSection({ Title = "about" })
Flick_Tabs.Main:AddParagraph({
    Title = "Objective",
    Content = "Casual, lightweight utility for [FPS] Flick, focused on quality of life without breaking the game experience."
})
Flick_Tabs.Main:AddParagraph({
    Title = "Local & Security",
    Content = "This script is 100% Open Source and runs locally on your executor. The code is open to ensure total transparency, security, and community trust."
})

Flick_Tabs.Main:AddSection({ Title = "information" })
Flick_Tabs.Main:AddParagraph({
    Title = "Version Info",
    Content = "Script: v" .. Flick_Version .. "\nUI Library: Eazy UI " .. tostring(Flick_EZ.Version) .. "\nDeveloper: AkiraDev\nGitHub: github.com/akiradv"
})

Flick_Tabs.Main:AddSection({ Title = "community" })
Flick_Tabs.Main:AddButton({
    Title = "Join Discord",
    Description = "Copy the invite link to join the server",
    ButtonText = "Copy Link",
    Callback = function()
        local url = "https://discord.gg/" .. Flick_Discord
        if setclipboard then
            setclipboard(url)
            Flick_EZ:Notify({ Title = "Discord", Content = "Invite link copied to clipboard!", Style = "Success", Duration = 3 })
        else
            Flick_EZ:Notify({ Title = "Discord", Content = "Copy this link: " .. url, Style = "Info", Duration = 10 })
        end
    end
})

Flick_Tabs.Combat:AddSection({ Title = "aim" })
local Flick_SilentToggle = Flick_AddToggle(Flick_Tabs.Combat, {
    Title = "Silent Aim", Description = "Redirects your shots to the nearest enemy",
    Flag = "Flick_SilentAim", Default = false,
    Callback = function(v) Flick_Options.SilentAim = v end
})
Flick_Tabs.Combat:AddKeybind({
    Title = "Silent Aim Toggle", Description = "Key to toggle silent aim",
    Default = Enum.KeyCode.X, Flag = "Flick_SilentAimKey",
    Callback = function()
        local new = not Flick_Options.SilentAim
        Flick_SilentToggle:Set(new, true)
        Flick_Options.SilentAim = new
    end
})
Flick_Tabs.Combat:AddDropdown({
    Title = "Target Part", Description = "Which body part to aim at",
    Values = { "Head", "HumanoidRootPart", "UpperTorso", "LowerTorso", "Torso" },
    Default = "Head", Flag = "Flick_TargetPart",
    Callback = function(v) Flick_Options.TargetPart = v end
})

Flick_Tabs.Combat:AddSection({ Title = "fire" })
local Flick_TriggerToggle = Flick_AddToggle(Flick_Tabs.Combat, {
    Title = "Triggerbot", Description = "Auto fires when an enemy enters the FOV",
    Flag = "Flick_Triggerbot", Default = false,
    Callback = function(v) Flick_Options.Triggerbot = v end
})
Flick_Tabs.Combat:AddKeybind({
    Title = "Triggerbot Toggle", Description = "Key to toggle triggerbot",
    Default = Enum.KeyCode.T, Flag = "Flick_TriggerbotKey",
    Callback = function()
        local new = not Flick_Options.Triggerbot
        Flick_TriggerToggle:Set(new, true)
        Flick_Options.Triggerbot = new
    end
})
Flick_Tabs.Combat:AddSlider({
    Title = "Trigger Delay", Description = "Delay between trigger shots",
    Min = 1, Max = 50, Default = 5, Step = 1, Flag = "Flick_TriggerDelay",
    Callback = function(v) Flick_Options.TriggerDelay = v / 100 end
})

Flick_Tabs.Combat:AddSection({ Title = "advanced" })
Flick_AddToggle(Flick_Tabs.Combat, {
    Title = "Wallcheck", Description = "Only aims at visible targets",
    Flag = "Flick_Wallcheck", Default = true,
    Callback = function(v) Flick_Options.Wallcheck = v end
})
local Flick_ThreeToggle = Flick_AddToggle(Flick_Tabs.Combat, {
    Title = "360 Aim", Description = "Removes FOV restriction and aims at any angle",
    Flag = "Flick_ThreeSixty", Default = false,
    Callback = function(v) Flick_Options.ThreeSixty = v end
})
Flick_Tabs.Combat:AddKeybind({
    Title = "360 Aim Toggle", Description = "Key to toggle 360 aim",
    Default = Enum.KeyCode.G, Flag = "Flick_ThreeSixtyKey",
    Callback = function()
        local new = not Flick_Options.ThreeSixty
        Flick_ThreeToggle:Set(new, true)
        Flick_Options.ThreeSixty = new
    end
})
Flick_AddToggle(Flick_Tabs.Combat, {
    Title = "Show FOV Circle", Description = "Draws a circle at the screen center showing the aim range",
    Flag = "Flick_ShowFOV", Default = true,
    Callback = function(v) Flick_Options.ShowFOV = v end
})
Flick_Tabs.Combat:AddSlider({
    Title = "FOV", Description = "Aim range in pixels",
    Min = 25, Max = 500, Default = 150, Step = 5, Flag = "Flick_FOV",
    Callback = function(v) Flick_Options.FOV = v end
})
Flick_Tabs.Combat:AddColorPicker({
    Title = "FOV Color", Description = "Color of the FOV circle when silent aim is active",
    Default = Color3.fromRGB(0, 255, 140), Flag = "Flick_FOVColor",
    Callback = function(c) Flick_Options.FOVColor = c end
})

Flick_Tabs.Visuals:AddSection({ Title = "esp" })
Flick_AddToggle(Flick_Tabs.Visuals, {
    Title = "ESP Enabled", Description = "Master toggle for all ESP elements",
    Flag = "Flick_ESP", Default = true,
    Callback = function(v) Flick_Options.ESPEnabled = v end
})
Flick_AddToggle(Flick_Tabs.Visuals, {
    Title = "ESP Bots", Description = "Also draws ESP on NPCs and bots",
    Flag = "Flick_ESPBots", Default = false,
    Callback = function(v)
        Flick_Options.ESPBots = v
        if v then Flick_RefreshBots() else Flick_ClearAllBots() end
    end
})
Flick_AddToggle(Flick_Tabs.Visuals, {
    Title = "Box", Description = "Draws a box around enemies",
    Flag = "Flick_ESPBox", Default = false,
    Callback = function(v) Flick_Options.ShowBox = v end
})
Flick_AddToggle(Flick_Tabs.Visuals, {
    Title = "Corners", Description = "Draws corner brackets around enemies",
    Flag = "Flick_ESPCorners", Default = true,
    Callback = function(v) Flick_Options.ShowCorners = v end
})
Flick_AddToggle(Flick_Tabs.Visuals, {
    Title = "Skeleton", Description = "Draws lines between the enemy's bones",
    Flag = "Flick_ESPSkel", Default = true,
    Callback = function(v) Flick_Options.ShowSkeleton = v end
})
Flick_AddToggle(Flick_Tabs.Visuals, {
    Title = "Health Bar", Description = "Shows a health bar next to the box",
    Flag = "Flick_ESPHealth", Default = true,
    Callback = function(v) Flick_Options.ShowHealth = v end
})
Flick_AddToggle(Flick_Tabs.Visuals, {
    Title = "Name", Description = "Shows the player name above the head",
    Flag = "Flick_ESPName", Default = true,
    Callback = function(v) Flick_Options.ShowName = v end
})
Flick_AddToggle(Flick_Tabs.Visuals, {
    Title = "Weapon", Description = "Shows the currently held weapon",
    Flag = "Flick_ESPWeapon", Default = true,
    Callback = function(v) Flick_Options.ShowWeapon = v end
})
Flick_AddToggle(Flick_Tabs.Visuals, {
    Title = "Distance", Description = "Shows the distance in studs",
    Flag = "Flick_ESPDist", Default = true,
    Callback = function(v) Flick_Options.ShowDistance = v end
})
Flick_AddToggle(Flick_Tabs.Visuals, {
    Title = "Rainbow ESP", Description = "Cycles ESP colors through a rainbow effect",
    Flag = "Flick_Rainbow", Default = false,
    Callback = function(v) Flick_Options.RainbowESP = v end
})
Flick_Tabs.Visuals:AddColorPicker({
    Title = "ESP Color", Description = "Base color of all ESP elements",
    Default = Color3.fromRGB(255, 80, 80), Flag = "Flick_ESPColor",
    Callback = function(c) Flick_Options.ESPColor = c end
})

Flick_Tabs.Server:AddSection({ Title = "server" })
Flick_Tabs.Server:AddButton({
    Title = "Rejoin Server", Description = "Rejoins the same server you are in", ButtonText = "Rejoin",
    Callback = function()
        Flick_EZ:Notify({ Title = "System", Content = "Reconnecting to the same server...", Style = "Info", Duration = 2 })
        task.spawn(function()
            task.wait(0.5)
            local ok = pcall(function()
                Flick_TpSvc:TeleportToPlaceInstance(game.PlaceId, game.JobId, Flick_LocalPlayer)
            end)
            if not ok then Flick_EZ:Notify({ Title = "System", Content = "Rejoin failed on this executor.", Style = "Warning", Duration = 3 }) end
        end)
    end
})
Flick_Tabs.Server:AddButton({
    Title = "Join Another Server", Description = "Joins a different public server", ButtonText = "Join",
    Callback = function()
        local ok = pcall(function() Flick_TpSvc:Teleport(game.PlaceId, Flick_LocalPlayer) end)
        if not ok then Flick_EZ:Notify({ Title = "System", Content = "Teleport failed on this executor.", Style = "Warning", Duration = 3 }) end
    end
})

Flick_Tabs.Settings:AddSection({ Title = "utility" })
Flick_AddToggle(Flick_Tabs.Settings, {
    Title = "Anti-AFK", Description = "Prevents you from being kicked for idling",
    Flag = "Flick_AntiAFK", Default = true,
    Callback = function(v) Flick_Options.AntiAFK = v end
})
Flick_Tabs.Settings:AddButton({
    Title = "Refresh Game Modules", Description = "Rescans for the bullet and signal modules if a feature stops working", ButtonText = "Refresh",
    Callback = function()
        Flick_Modules = {}
        Flick_Bullet = nil
        Flick_Signal = nil
        Flick_UnhookBullet()
        Flick_Genv.FLICK_BULLET = nil
        Flick_Genv.FLICK_ORIGINAL_FIRE = nil
        if Flick_HookBullet() then
            Flick_EZ:Notify({ Title = "System", Content = "Bullet and signal modules refreshed.", Style = "Success", Duration = 3 })
        else
            Flick_EZ:Notify({ Title = "System", Content = "Bullet module not found yet.", Style = "Warning", Duration = 3 })
        end
    end
})
Flick_Window:BuildConfigSection(Flick_Tabs.Settings)

Flick_Tabs.Credits:AddSection({ Title = "credits" })
Flick_Tabs.Credits:AddParagraph({
    Title = "Development",
    Content = "Developer: AkiraDev\nGitHub: github.com/akiradv\nDiscord: discord.gg/" .. Flick_Discord .. "\n\nUI Library: Eazy UI " .. tostring(Flick_EZ.Version) .. " by AkiraDev"
})

local function Flick_Unload()
    Flick_Running = false
    Flick_Options.SilentAim = false
    Flick_Options.Triggerbot = false
    Flick_Options.ESPEnabled = false
    Flick_Options.ThreeSixty = false
    for _, t in ipairs(Flick_Toggles) do pcall(function() t:Set(false, true) end) end
    Flick_UnhookBullet()
    for _, p in pairs(Flick_ESP.players) do
        for _, l in ipairs(p.lines) do pcall(function() l:Remove() end) end
        for _, k in ipairs(Flick_ESPParts) do pcall(function() p[k]:Remove() end) end
    end
    Flick_ESP.players = {}
    Flick_ClearAllBots()
    pcall(function() Flick_FovCircle:Remove() end)
    for _, c in ipairs(Flick_Lifespan) do pcall(function() c:Disconnect() end) end
    Flick_Lifespan = {}
    Flick_Genv.FLICK_UNLOAD = nil
    pcall(function()
        if Flick_Window.Destroy then Flick_Window:Destroy()
        elseif Flick_EZ.Destroy then Flick_EZ:Destroy() end
    end)
end
Flick_Genv.FLICK_UNLOAD = Flick_Unload

if not Flick_HookBullet() then
    task.spawn(function()
        while Flick_Running and not Flick_HookBullet() do task.wait(1) end
    end)
end

Flick_RefreshBots()

Flick_EZ:Notify({ Title = "Flick Hub", Content = "v" .. Flick_Version .. " loaded successfully", Style = "Success", Duration = 3 })
