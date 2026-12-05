local IS_Eazy = loadstring(game:HttpGet("https://raw.githubusercontent.com/akiradv/eazyuilib/refs/heads/main/eazyui.lua"))()
local IS_Version = "1.1.1"
local IS_UIVersion = IS_Eazy.Version

local IS_Players = game:GetService("Players")
local IS_LocalPlayer = IS_Players.LocalPlayer
local IS_Workspace = game:GetService("Workspace")
local IS_ReplicatedStorage = game:GetService("ReplicatedStorage")
local IS_RunService = game:GetService("RunService")
local IS_UserInput = game:GetService("UserInputService")
local IS_TeleportService = game:GetService("TeleportService")
local IS_VirtualUser = game:GetService("VirtualUser")
local IS_HttpService = game:GetService("HttpService")

if not game:IsLoaded() then game.Loaded:Wait() end

local IS_Env = _G
pcall(function()
    if type(getgenv) == "function" then
        local g = getgenv()
        if type(g) == "table" then IS_Env = g end
    end
end)

if type(IS_Env.IS_HubCleanup) == "function" then pcall(IS_Env.IS_HubCleanup) end

local IS_Shared = IS_Env.IS_HubShared
if type(IS_Shared) ~= "table" then
    IS_Shared = { Restores = {} }
    IS_Env.IS_HubShared = IS_Shared
end
if type(IS_Shared.Restores) ~= "table" then IS_Shared.Restores = {} end

local IS_CurveSchema = 2

local IS_Config = IS_Shared.Config
if type(IS_Config) ~= "table" then
    IS_Config = {
        InfStamina = false,
        AntiAFK = true,
        CurveAssist = false,
        CurveSide = "Right",
        CurveRandomSide = false,
        CurveRandomPower = false,
        AutoDribble = false,
    }
    IS_Shared.Config = IS_Config
end
if IS_Config.CurveSide ~= "Left" and IS_Config.CurveSide ~= "Right" then
    IS_Config.CurveSide = "Right"
end

local IS_Roll = IS_Shared.Roll
if type(IS_Roll) ~= "table" then
    IS_Roll = { active = false, sign = 1, scale = 1, streak = 0, lastSign = 0 }
    IS_Shared.Roll = IS_Roll
end

local IS_Tune = {
    Scan = 0.008, FireGap = 0.35, QualifyPadding = 5, ContactPadding = 1.2,
    CloseNow = 2, ScanRange = 44, InterceptSteps = 12, FireLead = 0.10,
    FireGrace = 0.06, RearAim = 0.55, RearBehind = 0.20, KickRange = 24,
    KickAim = 0.45, KickFlight = 0.40, KickRecordLife = 1.4, PowerFloor = 0.5,
    MaxStreak = 2, CooldownFloor = 0.02, HopLimit = 100, HopDelay = 0.5,
}

local IS_Running = true
local IS_Connections = {}
local IS_Window

local function IS_Track(connection)
    table.insert(IS_Connections, connection)
    return connection
end

local function IS_Notify(title, content, style, duration)
    task.defer(function()
        pcall(function()
            IS_Eazy:Notify({ Title = title, Content = content, Style = style or "Info", Duration = duration or 4 })
        end)
    end)
end

local function IS_Finite(n)
    return type(n) == "number" and n == n and math.abs(n) < math.huge
end

local function IS_Flat(v)
    return Vector3.new(v.X, 0, v.Z)
end

local function IS_Root(character): any
    return character and character:FindFirstChild("HumanoidRootPart")
end

local function IS_Humanoid(character): any
    return character and character:FindFirstChildOfClass("Humanoid")
end

local function IS_Require(obj)
    local done, ok, value = false, false, nil
    task.spawn(function()
        ok, value = pcall(require, obj)
        done = true
    end)
    local deadline = os.clock() + 30
    while not done and os.clock() < deadline do task.wait(0.02) end
    if done and ok then return value end
    return nil
end

local function IS_LoadModule(path)
    local obj = IS_ReplicatedStorage
    for name in string.gmatch(path, "[^%.]+") do
        obj = obj:WaitForChild(name, 10)
        if not obj then return nil end
    end
    local result = IS_Require(obj)
    if type(result) == "table" then return result end
    return nil
end

local IS_M: { [string]: any } = {}
local IS_ModulePaths = {
    ShootClient = "Client.Gameplay.Actions.Shoot",
    KickCore = "Modules.Actions.KickCore",
    CurvedKicks = "Modules.CurvedKicks",
    Sprint = "Client.Gameplay.Player.Sprint",
    Controls = "Modules.Gameplay.Controls",
    Dodge = "Client.Gameplay.Actions.Dodge",
    Match = "Modules.Gameplay.MatchSettings",
    Teams = "Client.Gameplay.ActorTeams",
    Actors = "Modules.Characters.Actors",
    Ragdoll = "Modules.Characters.Ragdoll",
    SlideTackle = "Modules.Actions.SlideTackle",
    Hitboxes = "Modules.Gameplay.HitboxSettings",
}

local IS_OldCore = IS_Shared.Modules and IS_Shared.Modules.KickCore
for name, path in pairs(IS_ModulePaths) do
    IS_M[name] = IS_LoadModule(path)
end
if IS_OldCore ~= IS_M.KickCore then
    IS_Shared.CurveHooked = false
    IS_Shared.CurveSchema = nil
end
IS_Shared.Modules = IS_M

local IS_Slide = {
    delay = 0, active = 0, total = 0,
    travel = 0, dashDistance = 0, dashSeconds = 0,
    reachMax = 0, ready = false,
}
local IS_BoxHalf = 0

local function IS_LoadSlide()
    local tackle = IS_M.SlideTackle
    if type(tackle) ~= "table" then return false end
    if type(tackle.GetSlidingUntil) ~= "function" then return false end
    if type(tackle.GetTravel) ~= "function" then return false end
    local constants = tackle.Constants
    if type(constants) ~= "table" then return false end
    local delay = constants.HitboxDelaySeconds
    local active = constants.HitboxSeconds
    local total = constants.TotalMotionSeconds
    local travel = constants.Distance
    local dashDistance = constants.StartupDashDistance
    local dashSeconds = constants.StartupDashSeconds
    if not (IS_Finite(delay) and IS_Finite(active) and IS_Finite(total)
        and IS_Finite(travel) and IS_Finite(dashDistance) and IS_Finite(dashSeconds)) then
        return false
    end
    if dashSeconds <= 0 or total <= dashSeconds or dashDistance <= 0 then return false end
    local box = IS_M.Hitboxes and IS_M.Hitboxes.SlideTackle
    if type(box) ~= "table" or typeof(box.Size) ~= "Vector3" then return false end
    IS_Slide.delay = delay
    IS_Slide.active = active
    IS_Slide.total = total
    IS_Slide.travel = travel
    IS_Slide.dashDistance = dashDistance
    IS_Slide.dashSeconds = dashSeconds
    local reachMax = constants.TargetReachMaximumStuds
    if IS_Finite(reachMax) and reachMax > 0 then
        IS_Slide.reachMax = reachMax
    end
    IS_BoxHalf = math.max(box.Size.X, box.Size.Z) * 0.5
    IS_Slide.ready = true
    return true
end

local function IS_Hook(object, key, build)
    if not (object and type(object[key]) == "function") then return false end
    local original = object[key]
    if type(hookfunction) == "function" then
        local callOriginal
        local wrapper = build(function(...) return callOriginal(...) end)
        local ok, restored = pcall(hookfunction, original, wrapper)
        if ok then
            callOriginal = restored
            return true
        end
    end
    local wrapper = build(original)
    local ok = pcall(function() object[key] = wrapper end)
    if ok and object[key] == wrapper then
        IS_Shared.Restores[#IS_Shared.Restores + 1] = function()
            if object[key] == wrapper then object[key] = original end
        end
        return true
    end
    return false
end

local function IS_LocalCharging()
    local client = IS_M.ShootClient
    if not (client and type(client.IsCharging) == "function") then return false end
    local ok, charging = pcall(client.IsCharging)
    if not (ok and charging == true) then return false end
    if type(client.IsForcedClearCharging) == "function" then
        local okClear, clearing = pcall(client.IsForcedClearCharging)
        if okClear and clearing == true then return false end
    end
    return true
end

local function IS_CurvePower()
    local curves = IS_M.CurvedKicks
    if type(curves) ~= "table" then return 0 end
    if type(curves.IsEnabled) == "function" then
        local ok, enabled = pcall(curves.IsEnabled)
        if ok and enabled ~= true then return 0 end
    end
    if type(curves.GetPower) ~= "function" then return 0 end
    local ok, value = pcall(curves.GetPower)
    if ok and IS_Finite(value) then return math.clamp(value, 0, 1) end
    return 0
end

local function IS_RollCurve()
    local sign
    if IS_Config.CurveRandomSide then
        sign = math.random(0, 1) == 1 and 1 or -1
        if IS_Roll.streak >= IS_Tune.MaxStreak and sign == IS_Roll.lastSign then
            sign = -sign
        end
    else
        sign = IS_Config.CurveSide == "Left" and -1 or 1
    end
    local scale = 1
    if IS_Config.CurveRandomPower then
        scale = IS_Tune.PowerFloor + math.random() * (1 - IS_Tune.PowerFloor)
    end
    IS_Roll.sign = sign
    IS_Roll.scale = scale
    IS_Roll.active = true
    IS_Roll.streak = sign == IS_Roll.lastSign and IS_Roll.streak + 1 or 1
    IS_Roll.lastSign = sign
end

local function IS_CurveTarget()
    if not IS_Config.CurveAssist then return nil end
    if not IS_LocalCharging() then
        IS_Roll.active = false
        return nil
    end
    local power = IS_CurvePower()
    if power <= 0 then return nil end
    if not IS_Roll.active then IS_RollCurve() end
    return IS_Roll.sign * IS_Roll.scale * power
end

local IS_CurveWatch = { charging = false }

local function IS_CurveTick()
    local charging = IS_LocalCharging()
    if charging ~= IS_CurveWatch.charging then
        IS_CurveWatch.charging = charging
        IS_Roll.active = false
    end
    if not charging then IS_Roll.active = false end
end

local function IS_InstallCurveHook()
    if IS_Shared.CurveHooked then
        return IS_Shared.CurveSchema == IS_CurveSchema
    end
    local core = IS_M.KickCore
    if not (core and type(core.LimitCurveChange) == "function") then return false end
    local ok = IS_Hook(core, "LimitCurveChange", function(callOriginal)
        return function(current, target, dt)
            if type(current) == "number" and type(target) == "number" then
                local resolve = IS_Shared.CurveResolve
                local desired = nil
                if type(resolve) == "function" then
                    local okResolve, value = pcall(resolve)
                    if okResolve then desired = value end
                end
                if desired then
                    return callOriginal(current, desired, dt)
                end
            end
            return callOriginal(current, target, dt)
        end
    end)
    if ok then
        IS_Shared.CurveHooked = true
        IS_Shared.CurveSchema = IS_CurveSchema
    end
    return ok
end

local IS_StaminaToken = 0

local function IS_SetStamina(on)
    local sprint = IS_M.Sprint
    if not (sprint and type(sprint.SetUnlimitedStamina) == "function") then return false end
    return pcall(sprint.SetUnlimitedStamina, "IS_Hub_InfStamina", on == true)
end

local function IS_ToggleInfStamina(enable)
    IS_Config.InfStamina = enable == true
    if not enable then
        IS_SetStamina(false)
        return true
    end
    if not IS_SetStamina(true) then
        IS_Config.InfStamina = false
        IS_Notify("Infinite Stamina", "Sprint module not found in this game build.", "Error", 6)
        return false
    end
    IS_StaminaToken += 1
    local token = IS_StaminaToken
    task.spawn(function()
        while IS_Running and IS_Config.InfStamina and token == IS_StaminaToken do
            IS_SetStamina(true)
            task.wait(1)
        end
    end)
    return true
end

local function IS_IsKeeper(character)
    local match = IS_M.Match
    if not (match and type(match.IsGoalkeeperCharacter) == "function") then return false end
    local ok, value = pcall(match.IsGoalkeeperCharacter, character)
    return ok and value == true
end

local function IS_IsRagdolled()
    local ragdoll = IS_M.Ragdoll
    if not (ragdoll and type(ragdoll.IsLocallyRagdolled) == "function") then return false end
    local ok, value = pcall(ragdoll.IsLocallyRagdolled, IS_LocalPlayer)
    return ok and value == true
end

local function IS_DodgeActive()
    local dodge = IS_M.Dodge
    if not (dodge and type(dodge.IsDribbling) == "function") then return false end
    local ok, value = pcall(dodge.IsDribbling)
    return ok and value == true
end

local function IS_SameTeam(actor)
    local teams = IS_M.Teams
    if not (teams and type(teams.GetActorTeamName) == "function") then return false end
    local okMine, mine = pcall(teams.GetActorTeamName, IS_LocalPlayer)
    local okTheirs, theirs = pcall(teams.GetActorTeamName, actor)
    return okMine and okTheirs and mine ~= nil and theirs == mine
end

local function IS_ResolveByUserId(userId)
    local actors = IS_M.Actors
    if actors and type(actors.GetByUserId) == "function" then
        local ok, actor = pcall(actors.GetByUserId, userId)
        if ok and actor then
            if type(actors.GetCharacter) == "function" then
                local okChar, character = pcall(actors.GetCharacter, actor)
                if okChar and character then return character end
            end
            local okField, character = pcall(function() return actor.Character end)
            if okField and character then return character end
        end
    end
    for _, player in ipairs(IS_Players:GetPlayers()) do
        if player.UserId == userId then return player.Character end
    end
    return nil
end

local function IS_Candidates()
    local list, seen = {}, {}
    local mine = IS_LocalPlayer.Character
    local function add(character, actor)
        if not character or seen[character] or character == mine then return end
        if not character:IsA("Model") then return end
        local root = IS_Root(character)
        local hum = IS_Humanoid(character)
        if root and hum and hum.Health > 0 then
            seen[character] = true
            list[#list + 1] = { root = root, character = character, actor = actor or character }
        end
    end
    for _, player in ipairs(IS_Players:GetPlayers()) do
        if player ~= IS_LocalPlayer then add(player.Character, player) end
    end
    local folder = IS_Workspace:FindFirstChild("Characters")
    if folder then
        for _, child in ipairs(folder:GetChildren()) do add(child, child) end
        local npcs = folder:FindFirstChild("NPCs")
        if npcs then
            for _, child in ipairs(npcs:GetChildren()) do add(child, child) end
        end
    end
    return list
end

local IS_Slides = setmetatable({}, { __mode = "k" })
local IS_Kicks = setmetatable({}, { __mode = "k" })
local IS_Dodge = { startedAt = 0, durations = {} }
local IS_Dribble = { nextScan = 0, lastFire = 0, firedKey = nil }
local IS_DribbleTick

local function IS_SlideAge(character)
    local ok, untilTime = pcall(IS_M.SlideTackle.GetSlidingUntil, character)
    if not (ok and IS_Finite(untilTime)) then return nil end
    return IS_Workspace:GetServerTimeNow() - (untilTime - IS_Slide.total)
end

local function IS_TravelAt(age)
    if age <= 0 then return 0 end
    local ok, value = pcall(IS_M.SlideTackle.GetTravel, age)
    if ok and IS_Finite(value) then return value end
    local dashSpeed = IS_Slide.dashDistance / IS_Slide.dashSeconds
    if age <= IS_Slide.dashSeconds then return dashSpeed * age end
    local rest = math.max(0, IS_Slide.travel - IS_Slide.dashDistance)
    local restTime = IS_Slide.total - IS_Slide.dashSeconds
    return IS_Slide.dashDistance + rest * math.clamp((age - IS_Slide.dashSeconds) / restTime, 0, 1)
end

local function IS_DodgeSpan()
    local list = IS_Dodge.durations
    if #list == 0 then return 0 end
    local shortest = math.huge
    for _, value in ipairs(list) do
        if value < shortest then shortest = value end
    end
    return shortest
end

local function IS_ConnectAttackWatch()
    local remotes = IS_ReplicatedStorage:FindFirstChild("Remotes")
    local ball = remotes and remotes:FindFirstChild("Ball")
    if not ball then return end
    for _, child in ipairs(ball:GetChildren()) do
        local remote: any = child
        if remote.Name ~= "State" and (remote:IsA("RemoteEvent") or remote:IsA("UnreliableRemoteEvent")) then
            local ok, connection = pcall(function()
                return remote.OnClientEvent:Connect(function(kind, userId, ...)
                    if type(kind) ~= "string" then return end
                    if not IS_Finite(userId) or userId == IS_LocalPlayer.UserId then return end
                    if kind ~= "TackleStarted" and kind ~= "KickChargeStarted"
                        and kind ~= "KickChargeUpdated" and kind ~= "KickReleased"
                        and kind ~= "KickChargeCanceled" then
                        return
                    end
                    local character = IS_ResolveByUserId(userId)
                    if not character then return end
                    local now = IS_Workspace:GetServerTimeNow()

                    if kind == "TackleStarted" then
                        local started
                        for index = 1, select("#", ...) do
                            local value = select(index, ...)
                            if type(value) == "number" and math.abs(value - now) < 3 then
                                started = value
                                break
                            end
                        end
                        local direction
                        for index = 1, select("#", ...) do
                            local value = select(index, ...)
                            if typeof(value) == "Vector3" and math.abs(value.Magnitude - 1) < 0.05 then
                                local flat = IS_Flat(value)
                                if flat.Magnitude > 0.01 then
                                    direction = flat.Unit
                                    break
                                end
                            end
                        end
                        IS_Slides[character] = { started = started or now, seen = now, direction = direction }
                    elseif kind == "KickChargeCanceled" then
                        IS_Kicks[character] = nil
                    elseif kind == "KickReleased" then
                        local record = IS_Kicks[character]
                        if not record then
                            record = {}
                            IS_Kicks[character] = record
                        end
                        record.releasedAt = now
                        record.seen = now
                    else
                        local shot, other = false, false
                        for index = 1, select("#", ...) do
                            local value = select(index, ...)
                            if type(value) == "string" then
                                if value == "Shot" then
                                    shot = true
                                elseif string.find(value, "Pass") or string.find(value, "Lob") or value == "Clear" then
                                    other = true
                                end
                            end
                        end
                        if other and not shot then
                            IS_Kicks[character] = nil
                            return
                        end
                        local record = IS_Kicks[character]
                        if not record then
                            record = {}
                            IS_Kicks[character] = record
                        end
                        record.seen = now
                        record.releasedAt = nil
                    end

                    if IS_DribbleTick then pcall(IS_DribbleTick, true) end
                end)
            end)
            if ok and connection then IS_Track(connection) end
        end
    end
end

local function IS_ConnectDodgeSignal()
    local ok, connection = pcall(function()
        return IS_M.Dodge.DribblingChanged.Event:Connect(function(active)
            if active == true then
                IS_Dodge.startedAt = os.clock()
            elseif IS_Dodge.startedAt > 0 then
                local span = os.clock() - IS_Dodge.startedAt
                if span > 0.05 and span < 2 then
                    table.insert(IS_Dodge.durations, span)
                    if #IS_Dodge.durations > 8 then table.remove(IS_Dodge.durations, 1) end
                end
                IS_Dodge.startedAt = 0
            end
        end)
    end)
    if ok and connection then IS_Track(connection) end
end

local function IS_KickThreat(hrp, entry, now)
    if not IS_M.KickCore then return nil end
    local record = IS_Kicks[entry.character]
    if not record or now - record.seen > IS_Tune.KickRecordLife then return nil end
    local root = entry.root
    local offset = IS_Flat(hrp.Position - root.Position)
    local distance = offset.Magnitude
    if distance > IS_Tune.KickRange or distance < 0.05 then return nil end
    local direction = record.direction
    if not direction then
        local look = IS_Flat(root.CFrame.LookVector)
        if look.Magnitude > 0.01 then direction = look.Unit end
    end
    if not direction then return nil end
    if direction:Dot(offset.Unit) < IS_Tune.KickAim then return nil end
    if record.releasedAt then
        if now - record.releasedAt > IS_Tune.KickFlight then return nil end
        return { root = root, kind = "KICK", fireAt = 0, score = 0 }
    end
    return { root = root, kind = "KICK", fireAt = 0, score = 0.02 }
end

local function IS_SlideThreat(hrp, entry, now, lead)
    local root, character = entry.root, entry.character
    local qualify = IS_BoxHalf + IS_Tune.QualifyPadding
    local contact = IS_BoxHalf + IS_Tune.ContactPadding
    local windowStart = IS_Slide.delay
    local windowEnd = IS_Slide.delay + IS_Slide.active
    local offset = IS_Flat(hrp.Position - root.Position)
    local distance = offset.Magnitude
    if distance > IS_Tune.ScanRange or distance < 0.05 then return nil end

    local age = IS_SlideAge(character)
    local direction
    local record = IS_Slides[character]
    if record and now - record.seen < 2.5 then
        local packetAge = now - record.started
        if not age or packetAge < age then age = packetAge end
        direction = record.direction
    end
    if not age or age < -0.06 or age > windowEnd + IS_Tune.FireGrace then return nil end
    if not direction then
        local look = IS_Flat(root.CFrame.LookVector)
        if look.Magnitude > 0.01 then direction = look.Unit end
    end
    if not direction then return nil end

    local myVelocity = IS_Flat(hrp.AssemblyLinearVelocity)
    local travelNow = IS_TravelAt(age)
    local from = math.max(age, windowStart)
    local contactAt, closestAt, closest = nil, nil, distance
    local steps = IS_Tune.InterceptSteps
    for index = 0, steps do
        local moment = from + (windowEnd - from) * (index / steps)
        if moment >= age then
            local advance = math.max(0, IS_TravelAt(moment) - travelNow)
            local theirPoint = IS_Flat(root.Position + direction * advance)
            local myPoint = IS_Flat(hrp.Position + myVelocity * (moment - age))
            local gap = (myPoint - theirPoint).Magnitude
            if gap < closest then
                closest, closestAt = gap, moment
            end
            if contactAt == nil and gap <= contact then
                contactAt = moment
            end
        end
    end

    local alreadyOnTop = distance <= contact + IS_Tune.CloseNow
    if distance <= contact then
        contactAt = math.max(age, windowStart)
        if closestAt == nil then closestAt = contactAt end
    end

    local target = contactAt
    if target == nil and closestAt ~= nil and closest <= qualify then
        target = closestAt
    end

    local rear = false
    if target == nil and IS_Slide.reachMax > 0 and distance <= IS_Slide.reachMax then
        local heading = myVelocity
        if heading.Magnitude < 2 then heading = IS_Flat(hrp.CFrame.LookVector) end
        if heading.Magnitude > 0.01 then
            local trailing = offset.Unit:Dot(heading.Unit)
            local aim = direction:Dot(offset.Unit)
            if trailing >= IS_Tune.RearBehind and aim >= IS_Tune.RearAim then
                target = math.max(age, windowStart)
                rear = true
            end
        end
    end

    if target == nil then return nil end
    if age > target + IS_Tune.FireGrace and not alreadyOnTop and not rear then return nil end

    local fireAt = math.max(0, target - lead)
    if alreadyOnTop or rear then fireAt = 0 end

    return { root = root, kind = "SLIDE", fireAt = fireAt, score = target }
end

local function IS_FindThreat(hrp)
    local now = IS_Workspace:GetServerTimeNow()
    local span = IS_DodgeSpan()
    local lead = IS_Tune.FireLead
    if span > 0 then lead = math.min(lead, span * 0.25) end
    local best = nil
    for _, entry in ipairs(IS_Candidates()) do
        if not IS_SameTeam(entry.actor) then
            local kick = IS_KickThreat(hrp, entry, now)
            if kick and (not best or kick.score < best.score) then best = kick end
            local slide = IS_SlideThreat(hrp, entry, now, lead)
            if slide and (not best or slide.score < best.score) then best = slide end
        end
    end
    return best
end

IS_DribbleTick = function(immediate)
    if not IS_Running or not IS_Config.AutoDribble or not IS_Slide.ready then return end
    local now = os.clock()
    if not immediate and now < IS_Dribble.nextScan then return end
    IS_Dribble.nextScan = now + IS_Tune.Scan

    local character = IS_LocalPlayer.Character
    local hum = IS_Humanoid(character)
    local hrp = IS_Root(character)
    if not (character and hum and hum.Health > 0 and hrp) then return end
    if IS_IsKeeper(character) then return end
    if IS_LocalCharging() then return end
    if IS_IsRagdolled() then return end
    if IS_DodgeActive() then return end

    local threat = IS_FindThreat(hrp)
    if not threat then
        IS_Dribble.firedKey = nil
        return
    end

    local controls = IS_M.Controls
    local okAvailable, available = pcall(controls.IsAvailable, "Dribble")
    if not (okAvailable and available == true) then return end
    if type(controls.GetCooldownRemaining) == "function" then
        local okRemaining, remaining = pcall(controls.GetCooldownRemaining, "Dribble")
        if okRemaining and IS_Finite(remaining) and remaining > IS_Tune.CooldownFloor then return end
    elseif type(controls.IsOnCooldown) == "function" then
        local okCooling, cooling = pcall(controls.IsOnCooldown, "Dribble")
        if okCooling and cooling == true then return end
    end

    if now < threat.fireAt then return end
    local key = tostring(threat.root) .. ":" .. threat.kind
    if IS_Dribble.firedKey == key then return end
    if now - IS_Dribble.lastFire < IS_Tune.FireGap then return end

    local okInput, input = pcall(controls.CreateInput, "Dribble")
    if not (okInput and input) then return end
    if type(input) == "table" and input.UserInputState == nil then
        pcall(function() input.UserInputState = Enum.UserInputState.Begin end)
    end

    IS_Dribble.firedKey = key
    IS_Dribble.lastFire = now
    pcall(IS_M.Dodge.HandleInputBegan, input, false)
end

local GK = { Enabled = false, Detail = "", Loaded = false }
local GKM = {}
local GKS = {
    nextActionAt = 0, nextPlanAt = 0, nextJumpAt = 0,
    controller = nil, lockName = nil, lockHeld = false, leaseId = 0,
    lastFrame = nil, jump = nil, queueEstimate = 0.05,
    moveOwned = nil, moveChar = nil, manualUntil = 0, manualMoveUntil = 0,
    pending = nil, wasKeeper = false,
    rushKey = nil, rushSince = 0, rushScan = 0, rushSeen = 0,
    posTarget = nil, posKey = nil, posActive = false,
    coverFrame = nil, coverNext = 0, allowPositioning = false,
    lastPosFrame = nil,
    ballSignature = nil,
    lastBallHeight = 0, lastLateralGap = 0,
    coverPressing = false,
}

local GK_DirectionToken = {
    forward = "F", left = "L", right = "R",
    leftForward = "LF", rightForward = "RF",
    back = "B", leftBack = "LB", rightBack = "RB",
}

local GKCfg = {
    highJumps = true, jumpDive = true, diveFilter = "auto", backRecovery = true,
    diveWindow = 1.10, sampleStep = 0.01, goalBuffer = 0.045,
    planRate = 12, urgentRate = 30, urgentWindow = 0.55,
    positionAssist = true, preShotCover = true, manualFirst = true, homeDepth = 8,
    closeRush = true, rushRange = 12, rushCloseRange = 8, rushBoxRange = 20,
    rushAlignMin = 0.72, rushAlignWeight = 2.5, rushContactWeight = 0.15,
    rushDepthGuard = 1.0, rushDepthAlign = 0.25,
    rushContactWindow = 0.35, rushBoxContactWindow = 0.6,
    boxDepth = 28, boxDepthMargin = 2, coverRange = 65, lateralStep = 14,
    delayedCap = 18, coverLead = 0.10, coverLeadCap = 2,
    homeStart = 2.5, homeStop = 1.25, airCarrier = true, frameAge = 0.12,
    overheadHeight = 1.5, overheadRange = 9,
    sideFirst = true, sideFirstThreshold = 1.5,
    lateralCommit = 0.5, farLateralFloor = 0.25,
    wideThreshold = 0.55, wideRamp = 0.45, wideLean = 0.8, wideDepthCap = 4,
    idleDrift = 3, closeDrift = 14, closeDepth = 20,
    pressRange = 14, pressGap = 2.5, idlePressGap = 1.5, pressDepthCap = 16,
    comeOutMin = 4, comeOutMax = 12,
    coverMinGap = 2, coverWideMargin = 22,
    coverStop = 0.45, coverStart = 0.90,
    threatStop = 0.65, threatStart = 1.15,
    depthFirstThreshold = 1.4, depthFirstSideScale = 0.2,
    approachDivisor = 3, moveResponse = 0.14, targetResponse = 0.16,
    coverTargetResponse = 0.06, targetDeadzone = 0.20, manualGrace = 0.18,
    diveContactFloor = 0.03,
    carrierBallGap = 9, pathShoulderScale = 0.4,
    stateGapGrace = 0.40, stateGapRetry = 0.04,
    planBudgetFraction = 0.30, planBudgetFloor = 0.006,
    urgentDelayedCap = 3, urgentSkipAssist = true, refineWinnerAssist = true,
    assistRescue = true, assistRescueCount = 3,
    reapplyMove = true, clobberEpsilon = 0.05,
    airborneDiveBlock = 0.03, jumpMinHeight = 2.0, jumpMaxLateral = 4.0,
    holdMinClearance = 0.15,
    coverRefresh = 0.05, rushScan = 0.05, rushSeenTimeout = 0.15, rushConfirm = 0.02,
    manualActionGrace = 0.30, jumpCooldown = 0.65, jumpTakeoffRise = 0.035,
    jumpTakeoffDelayMin = 0.015, jumpTakeoffDelayMax = 0.20, jumpRequestTimeout = 0.45,
    plannerSampleMaxAge = 0.09, rejectCooldownFloor = 0.25, stateFutureTolerance = 0.10,
    tiny = 0.0001, tinyTime = 0.000001, half = 0.5,
    boundsMargin = 0.01, boundsCoordScale = 0.000001,
    contactPaddingFloor = 1.25, airHighFraction = 0.25,
    rushAlignFloor = 0.30, rushScoreAlignPenalty = 0.08,
    costHold = -10, costJumpDive = 2, costJump = 0.9, costDive = 1, costRearPenalty = 0.18,
    costDelayWeight = 0.8, costClearanceWeight = 0.7, costTimeWeight = 0.05,
    urgentSampleStep = 0.005, dtClamp = 0.1, defaultDt = 1 / 60,
    coverProbeDistance = 3, shoulderMin = 0.5, moveDotThreshold = 0.99,
    cameraDotThreshold = 0.999, assistImproveMargin = 0.001,
    recoverDepth = 6, recoverDivisor = 1,
    moveMinMagnitude = 0.001, desiredMinMagnitude = 0.005, vectorMinMagnitude = 0.05,
    settleFraction = 0.5, startBuffer = 0.05, coverageDepthSideScale = 0.25,
    lateRemaining = 1.3, midRemaining = 0.65,
    highBallDepthDrop = 2.5, highBallDepthMin = 3.5, highBallHeight = 5,
    halfWidthInset = 2, pressSideInset = 1, coverSideInset = 1.5,
    centralityWidthPad = 6, jumpQueueBlend = 0.7, jumpQueueNew = 0.3,
    pathTravelMin = 0.001, reapplyMinMagnitude = 0.001,
    clobberDotThreshold = 0.99, stopDotThreshold = 0.99,
    boxDepthLow = -1, boxDepthHighPad = 6,
    pathDepthLow = -1.5, pathDepthHighPad = 8, pathSidePad = 4,
    carrierVerticalSpeed = 6, carrierCloseMin = 0.25,
    carrierFacing = 0.4, carrierClosing = 1, carrierRunAway = 4,
    sortDelayWeight = 0.2, sortJumpDivePenalty = 0.10,
    delayCandidates = { 0.05, 0.10, 0.20, 0.30 },
    jumpDiveAges = { 0.10, 0.18, 0.26, 0.34, 0.42 },
    rushDirections = { "forward", "leftForward", "left", "leftBack", "rightForward", "right", "rightBack", "back" },
    filterForwardMin = 0.9, filterSideMax = -0.35, filterSideMin = 0.35, filterSidesMin = 0.35,
    jumpVelocityMin = 1, passedDepth = -1, landingEpsilon = 1e-6,
    delayCandidateEpsilon = 0.005, rushSampleStep = 0.01, pathSampleStep = 0.05,
    divePathMin = 0.05, idleSpeed = 2,
    urgentAlphaRemaining = 0.35, midDepthScale = 0.6, settleCap = 0.15,
    idleRetry = 0.1, rushRestoreMin = 0.01,
}

local GK_RP = RaycastParams.new()
GK_RP.FilterType = Enum.RaycastFilterType.Exclude
GK_RP.RespectCanCollide = true

local function GKFlat(v)
    return Vector3.new(v.X, 0, v.Z)
end

local function GKNum(n)
    return type(n) == "number" and n == n and math.abs(n) < math.huge
end

local function GKVec(v)
    return typeof(v) == "Vector3" and GKNum(v.X) and GKNum(v.Y) and GKNum(v.Z)
end

local function GKUnit(v, fallback)
    v = GKFlat(v)
    if v.Magnitude > GKCfg.tiny then return v.Unit end
    return fallback or Vector3.new(0, 0, -1)
end

local function GKLoad()
    if GK.Loaded then return true end
    local paths = {
        Dive = "Modules.Actions.GoalkeeperDive",
        Assist = "Modules.Actions.GoalkeeperDiveAssist",
        Actions = "Modules.Actions.ActionCommands",
        Protocol = "Modules.Actions.ActionRemoteProtocol",
        Locks = "Modules.Actions.ActionLocks",
        Contacts = "Modules.Actions.GoalkeeperActions",
        Physics = "Modules.Ball.Physics",
        Hitboxes = "Modules.Gameplay.HitboxSettings",
        Prediction = "Modules.Gameplay.GoalkeeperPrediction",
        Match = "Modules.Gameplay.MatchSettings",
        Controllers = "Modules.Characters.CharacterControllers",
        Grounding = "Modules.Characters.Grounding",
        Ragdoll = "Modules.Characters.Ragdoll",
        Renderer = "Client.Gameplay.Ball.Renderer",
        Teams = "Client.Gameplay.ActorTeams",
        Practice = "Client.Gameplay.PracticeSession",
        Movement = "Client.Gameplay.Player.Movement",
        Presentation = "Client.Gameplay.Actions.GoalkeeperDivePresentation",
        Slide = "Client.Gameplay.Actions.SlideTackleInput",
        Dodge = "Client.Gameplay.Actions.Dodge",
        Freeze = "Client.Gameplay.KickoffFreeze",
        Replay = "Client.Gameplay.Replay.GoalReplay",
        Clock = "Client.Player.CharacterMotionSmoothing",
        Role = "Client.Gameplay.Player.GoalkeeperRole",
        Actors = "Modules.Characters.Actors",
        Motion = "Modules.Characters.CharacterMotion",
    }
    for name, path in pairs(paths) do
        local m = IS_LoadModule(path)
        if not m then
            GK.Detail = "Missing module: " .. path
            return false
        end
        GKM[name] = m
    end
    GK.Loaded = true
    return true
end

local function GKInputActive()
    if IS_UserInput:GetFocusedTextBox() then return true end
    for _, key in ipairs({ Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D }) do
        if IS_UserInput:IsKeyDown(key) then return true end
    end
    return false
end

local function GKWriteMove(char, vector)
    local ok = pcall(GKM.Controllers.SetMoveCommand, char, vector)
    if not ok then return false end
    GKS.moveOwned = vector
    GKS.moveChar = char
    return true
end

local function GKStopMove()
    local char, owned = GKS.moveChar, GKS.moveOwned
    GKS.moveOwned, GKS.moveChar = nil, nil
    GKS.posActive = false
    GKS.posTarget = nil
    GKS.posKey = nil
    if not owned or owned.Magnitude == 0 then return end
    if not char or not char.Parent then return end
    if GKInputActive() then return end
    local ok, current = pcall(GKM.Controllers.GetMoveCommand, char)
    if not ok or not GKVec(current) then return end
    if current.Magnitude == 0 then return end
    if current.Unit:Dot(owned.Unit) <= GKCfg.stopDotThreshold then return end
    pcall(GKM.Controllers.SetMoveCommand, char, Vector3.zero)
end

local function GKFinishMotion(cancel)
    if GKS.controller and cancel then
        pcall(GKS.controller.Cancel)
    end
    GKS.controller = nil
    if GKS.lockHeld and GKS.lockName then
        pcall(GKM.Movement.UnlockMovement, GKS.lockName)
        GKS.lockHeld = false
    end
end

local function GKReleaseJump()
    if GKS.jump then
        pcall(GKM.Movement.ReleaseJump)
        GKS.jump = nil
    end
end

local function GKReleaseAll()
    GKStopMove()
    GKReleaseJump()
    GKFinishMotion(true)
    GKS.lastFrame = nil
    GKS.lastPosFrame = nil
    GKS.pending = nil
    GKS.wasKeeper = false
    GKS.rushKey = nil
    GKS.coverFrame = nil
    GKS.ballSignature = nil
    GKS.allowPositioning = false
end

local function GKBlocked(char, root)
    local okSuspended, suspended = pcall(GKM.Controllers.IsSuspended, char)
    if okSuspended and suspended then return "SUSPENDED" end
    local ragdolled
    if type(GKM.Ragdoll.IsLocallyRagdolled) == "function" then
        local ok, value = pcall(GKM.Ragdoll.IsLocallyRagdolled, IS_LocalPlayer)
        ragdolled = ok and value
    elseif type(GKM.Ragdoll.IsEnabled) == "function" then
        local ok, value = pcall(GKM.Ragdoll.IsEnabled, char)
        ragdolled = ok and value
    end
    if ragdolled then return "RAGDOLL" end
    local okFreeze, frozen = pcall(GKM.Freeze.IsFrozen)
    local okReplay, replay = pcall(GKM.Replay.IsActive)
    if (okFreeze and frozen) or (okReplay and replay) then return "ROUND TRANSITION" end
    local okSlide, sliding = pcall(GKM.Slide.IsSlideTackling)
    if okSlide and sliding then return "MANUAL SLIDE" end
    local okDodge, dribbling = pcall(GKM.Dodge.IsDribbling)
    if okDodge and dribbling then return "MANUAL DODGE" end
    local okDive, diving = pcall(GKM.Dive.IsDiveConstraintActive, root)
    if okDive and diving then return "DIVE IN PROGRESS" end
    local okVolley, volleyUser = pcall(GKM.Renderer.GetVolleyLockUserId)
    local okLock, locked = pcall(GKM.Locks.HasGoalkeeperDiveBlock, IS_LocalPlayer, okVolley and volleyUser or nil)
    if okLock and locked then return "ACTION LOCK" end
    local okSources, sources = pcall(GKM.Movement.GetZeroWalkSpeedSources)
    if okSources and type(sources) == "table" and #sources > 0 then return "MOVEMENT LOCK" end
    return nil
end

local function GKContext(root, state)
    local okPractice, practiceGoal = pcall(GKM.Practice.GetDefendedGoalPart)
    if not okPractice then practiceGoal = nil end
    local goal = practiceGoal
    local mode, team, attack = "PRACTICE", nil, nil
    if not goal then
        mode = "MATCH"
        local okTeam, name = pcall(GKM.Teams.GetActorTeamName, IS_LocalPlayer)
        team = okTeam and name or nil
        if not team then return nil end
        local map = IS_Workspace:FindFirstChild("Map")
        local data = map and map:FindFirstChild("Data")
        local home = data and data:FindFirstChild(team)
        local okOpp, opponentName = pcall(GKM.Match.GetOpposingTeamName, team)
        local opponent = data and okOpp and opponentName and data:FindFirstChild(opponentName)
        goal = home and home:FindFirstChild("Goal")
        attack = opponent and opponent:FindFirstChild("Goal")
    end
    if not (goal and goal:IsA("BasePart")) then return nil end
    local forward
    if attack and attack:IsA("BasePart") then
        forward = GKUnit(attack.Position - goal.Position)
    else
        local axis = goal.Size.X < goal.Size.Z * GKCfg.half and goal.CFrame.RightVector or goal.CFrame.LookVector
        forward = GKUnit(axis)
        local reference = root.Position - goal.Position
        if math.abs(GKFlat(reference):Dot(forward)) < 0.3 and state and state.Position then
            reference = state.Position - goal.Position
        end
        if reference:Dot(forward) < 0 then forward = -forward end
    end
    return {
        goal = goal, team = team, mode = mode,
        forward = forward, right = Vector3.new(-forward.Z, 0, forward.X),
    }
end

local function GKGoalHalfWidth(context)
    local goal = context.goal
    local frame, size, axis = goal.CFrame, goal.Size, context.right
    return math.max(GKCfg.half, (
        math.abs(frame.RightVector:Dot(axis)) * size.X
        + math.abs(frame.UpVector:Dot(axis)) * size.Y
        + math.abs(frame.LookVector:Dot(axis)) * size.Z
    ) * GKCfg.half)
end

local function GKTrajectory(state)
    if not state or not GKVec(state.Position) or not GKVec(state.Velocity) then return nil end
    return {
        sequence = GKNum(state.MovementSequence) and state.MovementSequence or nil,
        actionId = GKNum(state.ActionId) and state.ActionId or nil,
        flight = GKNum(state.FlightStartedAt) and state.FlightStartedAt or nil,
        radius = GKNum(state.Radius) and state.Radius or nil,
        blocked = state.BlockedGoalTeamName,
    }
end

local function GKSameTrajectory(a, b)
    if a == b then return true end
    if not a or not b then return true end
    return a.sequence == b.sequence and a.actionId == b.actionId
        and a.flight == b.flight and a.radius == b.radius and a.blocked == b.blocked
end

local function GKNoteReplan()
    GKS.lastFrame = nil
    GKS.nextPlanAt = 0
end

local function GKSnapshot(char, root, hum)
    local readClock = os.clock()
    local okOwner, owner = pcall(GKM.Renderer.GetOwnedUserId)
    if okOwner and owner ~= nil then return nil end
    local okState, state, world = pcall(GKM.Renderer.GetAuthoritativeMovementState)
    if not okState or not state or not world then return nil end
    if not GKVec(state.Position) or not GKVec(state.Velocity) then return nil end
    if state.VolleyUserId then return nil end
    local sourceTrajectory = GKTrajectory(state)
    local context = GKContext(root, state)
    if not context then return nil end
    local okClock, timestamp = pcall(GKM.Clock.GetSmoothedServerTime)
    if not okClock or not GKNum(timestamp) then return nil end
    if GKNum(state.UpdatedAt) then
        if state.UpdatedAt > timestamp + GKCfg.stateFutureTolerance then return nil end
        timestamp = math.max(timestamp, state.UpdatedAt)
    end
    local okCurrent, current = pcall(GKM.Physics.GetStateAtTime, state, timestamp, world, {})
    if not okCurrent or type(current) ~= "table" or not GKVec(current.Position) then return nil end
    local radius = current.Radius or GKM.Physics.BallRadius
    if not GKNum(radius) or radius <= 0 then return nil end

    local position, crossingTime
    local ownGoalsOff = false
    if context.team and state.BlockedGoalTeamName == context.team
        and type(GKM.Match.AreOwnGoalsEnabled) == "function" then
        local okOwn, enabled = pcall(GKM.Match.AreOwnGoalsEnabled)
        ownGoalsOff = okOwn and enabled == false
    end
    if not ownGoalsOff then
        local okCross, p, t = pcall(GKM.Prediction.GetGoalCrossing, current, world, context.goal,
            timestamp, GKM.Prediction.Constants.GoalCrossingMaximumPredictionSeconds)
        if okCross then
            position, crossingTime = p, t
        end
    end
    if position ~= nil and (not GKVec(position) or not GKNum(crossingTime)) then return nil end

    local okFloor, floorY = pcall(GKM.Grounding.GetStandingY, hum, root)
    if not okFloor or not GKNum(floorY) then floorY = root.Position.Y end
    local jumpSpeed = hum.UseJumpPower and hum.JumpPower
        or math.sqrt(math.max(0, 2 * IS_Workspace.Gravity * hum.JumpHeight))
    if not GKNum(jumpSpeed) then jumpSpeed = 0 end
    local okStateH, humState = pcall(GKM.Controllers.GetHumanoidState, char, hum)
    local okLanded, landed = pcall(GKM.Controllers.IsLanded, char, hum)
    local okVel, locomotion = pcall(GKM.Controllers.GetLocomotionVelocity, char, hum)
    local movementVelocity = okVel and GKVec(locomotion) and GKFlat(locomotion) or Vector3.zero
    local okBall, ballId = pcall(GKM.Renderer.GetMatchBallId)

    return {
        character = char, root = root, humanoid = hum,
        rootCF = root.CFrame, velocity = root.AssemblyLinearVelocity,
        movementVelocity = movementVelocity,
        floorY = floorY, landed = okLanded and landed == true,
        airborne = okStateH and (humState == Enum.HumanoidStateType.Jumping or humState == Enum.HumanoidStateType.Freefall),
        jumpSpeed = jumpSpeed, gravity = IS_Workspace.Gravity,
        state = current, world = world, at = timestamp, readClock = readClock,
        sourceTrajectory = sourceTrajectory,
        context = context, radius = radius,
        ballId = okBall and ballId or nil,
        flightKey = tostring(okBall and ballId) .. ":" .. tostring(state.ActionId or state.StartedAt),
        goalPosition = position, goalTime = crossingTime,
        eta = position and GKNum(crossingTime) and (crossingTime - timestamp) or nil,
    }
end

local function GKPlannerDeadline(f, plan)
    local anchor = f.plannerAnchor or f.readClock
    local hz = GKNum(f.eta) and f.eta <= GKCfg.urgentWindow and GKCfg.urgentRate or GKCfg.planRate
    local deadline = anchor + 1 / hz
    if plan and plan.kind == "DIVE" and GKNum(plan.delay) and plan.delay > 0 then
        deadline = math.min(deadline, f.readClock + plan.delay)
    end
    return deadline
end

local function GKSampleFlight(f, horizon)
    local points = { { t = 0, p = f.state.Position } }
    if not GKNum(horizon) or horizon <= 0 then return points end
    local step = GKCfg.sampleStep
    if f.eta and f.eta <= GKCfg.urgentWindow then step = math.min(step, GKCfg.urgentSampleStep) end
    local a, b, state = {}, {}, f.state
    local settled = false
    local t = 0
    while t < horizon - GKCfg.tinyTime do
        t = math.min(horizon, t + step)
        if not settled then
            local out = state == a and b or a
            local ok, next = pcall(GKM.Physics.GetStateAtTime, state, f.at + t, f.world, out)
            if not ok or type(next) ~= "table" or not GKVec(next.Position) then break end
            state = next
            if state.Mode == "Resting" and type(GKM.Physics.IsStateSettled) == "function" then
                local okSettled, value = pcall(GKM.Physics.IsStateSettled, state, f.world)
                settled = okSettled and value == true
            end
        end
        points[#points + 1] = { t = t, p = state.Position }
    end
    return points
end

local function GKLandingTime(f)
    if not f.airborne then return 0 end
    local height = math.max(0, f.rootCF.Position.Y - f.floorY)
    local velocity = f.velocity.Y
    if f.gravity > 0 then
        local speed = math.sqrt(velocity * velocity + 2 * f.gravity * height)
        if velocity < 0 then
            return 2 * height / math.max(speed - velocity, GKCfg.landingEpsilon)
        end
        return (velocity + speed) / f.gravity
    end
    return velocity < 0 and height / -velocity or math.huge
end

local function GKNaturalRoot(f, t)
    local dy = 0
    if not f.landed then
        dy = math.max(f.floorY - f.rootCF.Position.Y, f.velocity.Y * t - GKCfg.half * f.gravity * t * t)
    end
    return f.rootCF + f.movementVelocity * t + Vector3.new(0, dy, 0)
end

local function GKJumpedRoot(f, t, queueDelay)
    local elapsed = math.max(0, t - queueDelay)
    local rise = math.max(0, f.jumpSpeed * elapsed - GKCfg.half * f.gravity * elapsed * elapsed)
    return f.rootCF + f.movementVelocity * t + Vector3.new(0, rise, 0)
end

local function GKDiveRoot(f, plan, t)
    local elapsed = math.max(0, t - plan.delay)
    local assist = plan.assist
    local distance = GKM.Dive.Constants.Distance + (assist and assist.ExtraDistance or 0)
    local scale = assist and assist.TravelScale or 1
    local vertical = assist and assist.InitialVerticalVelocity or GKM.Dive.Constants.InitialVerticalVelocity
    local gravity = assist and assist.Gravity or GKM.Dive.Constants.GravityStudsPerSecondSquared
    local direction = plan.direction
    if assist and assist.YawRadians ~= 0 then
        direction = GKM.Dive.RotateFlatDirection(direction, assist.YawRadians)
    end
    local okTravel, travel = pcall(GKM.Dive.GetTravel, elapsed * scale, distance)
    if not okTravel or not GKNum(travel) then travel = 0 end
    local rise = math.max(f.floorY - plan.origin.Position.Y, vertical * elapsed + GKCfg.half * gravity * elapsed * elapsed)
    return plan.origin + direction * travel + Vector3.new(0, rise, 0)
end

local function GKRootAt(f, plan, t)
    if plan.kind == "HOLD" then return GKNaturalRoot(f, t) end
    if plan.kind == "JUMP" then return GKJumpedRoot(f, t, plan.queueDelay) end
    return GKDiveRoot(f, plan, t)
end

local function GKPaddedBox(source, amount)
    return {
        Size = source.Size + Vector3.new(amount, amount, amount),
        CFrameOffset = source.CFrameOffset,
        Shape = source.Shape,
    }
end

local function GKReceiveBox(f, plan, airborne)
    if plan.kind == "HOLD" then
        local source = airborne and GKM.Hitboxes.AirReceive or GKM.Hitboxes.Receive
        local ok, box = pcall(GKM.Hitboxes.ExtendToFeet, source, f.humanoid, f.root)
        if ok and type(box) == "table" then return box end
        return source
    end
    if plan.kind == "JUMP" then
        return GKPaddedBox(GKM.Hitboxes.AirReceive, f.radius * 2)
    end
    local padding = math.max(GKM.Contacts.Constants.ContactPadding or GKCfg.contactPaddingFloor, f.radius * 2)
    return GKPaddedBox(GKM.Hitboxes.AirReceive, padding)
end

local function GKDiveBounds(f, plan)
    local box = GKM.Hitboxes.AirReceive
    local padding = GKM.Contacts.Constants.ContactPadding or GKCfg.contactPaddingFloor
    if not box or not GKVec(box.Size) or box.Size.X <= 0 or box.Size.Y <= 0 or box.Size.Z <= 0
        or typeof(box.CFrameOffset) ~= "CFrame" or not GKVec(box.CFrameOffset.Position)
        or typeof(plan.origin) ~= "CFrame" or not GKVec(plan.origin.Position)
        or not GKNum(f.radius) or f.radius <= 0 then
        return nil, nil
    end
    padding = math.max(GKCfg.contactPaddingFloor, padding, f.radius * 2)
    local half = (box.Size + Vector3.new(padding, padding, padding)) * GKCfg.half
    local basis = plan.origin * box.CFrameOffset
    local right, up, look = basis.RightVector, basis.UpVector, basis.LookVector
    local offset = plan.origin:VectorToWorldSpace(box.CFrameOffset.Position)
    if not GKVec(right) or not GKVec(up) or not GKVec(look) or not GKVec(offset) then
        return nil, nil
    end
    local p = plan.origin.Position
    local margin = GKCfg.boundsMargin + math.max(math.abs(p.X), math.abs(p.Y), math.abs(p.Z)) * GKCfg.boundsCoordScale
    local extent = Vector3.new(
        math.abs(right.X) * half.X + math.abs(up.X) * half.Y + math.abs(look.X) * half.Z + margin,
        math.abs(right.Y) * half.X + math.abs(up.Y) * half.Y + math.abs(look.Y) * half.Z + margin,
        math.abs(right.Z) * half.X + math.abs(up.Z) * half.Y + math.abs(look.Z) * half.Z + margin)
    if not GKVec(extent) then return nil, nil end
    return offset, extent
end

local function GKInspect(f, plan, points, requireContact)
    local isDive = plan.kind == "DIVE" or plan.kind == "JUMP_DIVE"
    local first = isDive and plan.delay or (plan.kind == "JUMP" and plan.queueDelay + GKCfg.sampleStep or 0)
    local last = math.min(f.eta - GKCfg.goalBuffer,
        isDive and (plan.delay + GKM.Dive.Constants.HitboxCurveSeconds) or GKCfg.diveWindow)
    if plan.kind == "JUMP" and f.gravity > 0 and f.jumpSpeed > 0 then
        last = math.min(last, plan.queueDelay + 2 * f.jumpSpeed / f.gravity)
    end
    if last <= first then return nil end

    local landingAt = plan.kind == "HOLD" and GKLandingTime(f) or 0
    local airBox = landingAt > 0 and GKReceiveBox(f, plan, true) or nil
    local groundBox = GKReceiveBox(f, plan, false)
    local contact, nearest, deepest = nil, math.huge, 0
    local prevRoot, prevTime
    local options = isDive and { BallRadius = f.radius } or nil
    local boundOffset, boundExtent
    if isDive then
        boundOffset, boundExtent = GKDiveBounds(f, plan)
    end

    for i = 2, #points do
        local left, right = points[i - 1], points[i]
        if right.t > first and left.t < last then
            local t0 = math.max(first, left.t)
            local stop = math.min(last, right.t)
            while t0 < stop do
                local airborne = airBox ~= nil and t0 < landingAt
                local t1 = airborne and math.min(stop, landingAt) or stop
                local box = airborne and airBox or groundBox
                local width = right.t - left.t
                local p0 = left.p:Lerp(right.p, (t0 - left.t) / width)
                local p1 = left.p:Lerp(right.p, (t1 - left.t) / width)
                local r0 = prevTime == t0 and prevRoot or GKRootAt(f, plan, t0)
                local r1 = GKRootAt(f, plan, t1)
                prevRoot, prevTime = r1, t1

                local relativeHeight = p1.Y - r1.Position.Y
                local relativeEnd
                local measureMiss = true
                if boundExtent and boundOffset then
                    relativeEnd = p1 - r1.Position - boundOffset
                    local dx = math.max(math.abs(relativeEnd.X) - boundExtent.X, 0)
                    local dy = math.max(math.abs(relativeEnd.Y) - boundExtent.Y, 0)
                    local dz = math.max(math.abs(relativeEnd.Z) - boundExtent.Z, 0)
                    local threshold = math.max(nearest, GKCfg.tiny)
                    measureMiss = not (dx * dx + dy * dy + dz * dz > threshold * threshold)
                end

                if measureMiss and (not isDive or relativeHeight <= GKM.Dive.Constants.MaximumSaveHeight) then
                    local okMiss, miss, localPoint = pcall(GKM.Hitboxes.GetMissVector, r1 * box.CFrameOffset, box, p1)
                    if okMiss and GKVec(miss) then
                        nearest = math.min(nearest, miss.Magnitude)
                        if miss.Magnitude < GKCfg.tiny and GKVec(localPoint) then
                            local h = box.Size * GKCfg.half
                            local radial = math.sqrt((localPoint.X / h.X) ^ 2 + (localPoint.Z / h.Z) ^ 2)
                            deepest = math.max(deepest, 1 - math.max(radial, math.abs(localPoint.Y / h.Y)))
                        end
                    end
                end

                local alpha
                if isDive then
                    local possible = not contact or t0 < contact
                    if possible and boundExtent and boundOffset and relativeEnd then
                        local a = p0 - r0.Position - boundOffset
                        local b, h = relativeEnd, boundExtent
                        possible = not (
                            (a.X > h.X and b.X > h.X) or (a.X < -h.X and b.X < -h.X)
                            or (a.Y > h.Y and b.Y > h.Y) or (a.Y < -h.Y and b.Y < -h.Y)
                            or (a.Z > h.Z and b.Z > h.Z) or (a.Z < -h.Z and b.Z < -h.Z))
                    end
                    if possible and options then
                        options.StartRootCFrame = r0
                        options.EndRootCFrame = r1
                        local okHit, hit = pcall(GKM.Contacts.FindDiveSaveContact, IS_LocalPlayer, p0, p1, options)
                        if okHit and type(hit) == "table" then alpha = hit.Alpha end
                    end
                else
                    local okAlpha, value = pcall(GKM.Hitboxes.GetSegmentEnterAlpha,
                        { CFrame = r1 }, box, p0 + r1.Position - r0.Position, p1)
                    if okAlpha then alpha = value end
                end
                if GKNum(alpha) and alpha >= 0 and alpha <= 1 then
                    local time = t0 + (t1 - t0) * alpha
                    if (not airborne or time < landingAt)
                        and time < f.eta - GKCfg.goalBuffer - GKCfg.tinyTime then
                        contact = contact and math.min(contact, time) or time
                        nearest = 0
                    end
                end
                t0 = t1
            end
        end
        if right.t >= last then break end
    end
    if requireContact and not contact then return nil end
    if nearest == math.huge then return nil end
    return { time = contact, miss = nearest, clearance = math.max(0, deepest) }
end

local function GKDirections(f)
    local filter = GKCfg.diveFilter
    local result
    if filter == "front" then
        result = { "forward" }
    elseif filter == "leftOnly" then
        result = { "left", "leftForward" }
    elseif filter == "rightOnly" then
        result = { "right", "rightForward" }
    elseif filter == "sides" then
        result = { "left", "right", "leftForward", "rightForward" }
    else
        result = { "forward", "left", "right", "leftForward", "rightForward" }
    end
    if GKCfg.backRecovery and filter == "auto" then
        local height = f.state.Position.Y - f.rootCF.Position.Y
        local flatGap = GKFlat(f.state.Position - f.rootCF.Position).Magnitude
        local passed = (f.state.Position - f.rootCF.Position):Dot(f.context.forward) < GKCfg.passedDepth
        local high = height > GKM.Hitboxes.AirReceive.Size.Y * GKCfg.airHighFraction
        local overhead = height > GKCfg.overheadHeight and flatGap <= GKCfg.overheadRange
        if passed or high or overhead or (f.eta and f.eta <= GKCfg.urgentWindow) then
            table.insert(result, "back")
            table.insert(result, "leftBack")
            table.insert(result, "rightBack")
        end
    end
    return result
end

local function GKMakeDive(f, kind, delay, name)
    local token = GK_DirectionToken[name] or name
    local basis = CFrame.lookAt(f.rootCF.Position, f.rootCF.Position + f.context.forward)
    local choice = GKM.Dive.GetDirectionChoiceByName(token)
    local origin = kind == "JUMP_DIVE" and GKJumpedRoot(f, delay, GKS.queueEstimate)
        or GKNaturalRoot(f, delay)
    return {
        kind = kind, delay = delay, name = name, token = token, choice = choice,
        direction = GKM.Dive.GetWorldDirection(choice, basis, f.context.forward),
        origin = origin, basis = basis, queueDelay = GKS.queueEstimate,
    }
end

local function GKPrepareAssist(f, plan)
    local ok, assist = pcall(GKM.Assist.GetAssist, f.state, f.world,
        { CFrame = plan.origin, Position = plan.origin.Position },
        plan.direction, f.at + plan.delay)
    if not ok or type(assist) ~= "table" then return nil end
    assist = table.clone(assist)
    if plan.kind == "DIVE" and plan.delay == 0 then
        pcall(GKM.Assist.DropBlockedLaunchYaw, f.root, plan.direction, assist)
    end
    return assist
end

local function GKCost(plan, hit)
    if plan.kind == "HOLD" then return GKCfg.costHold end
    local cost = plan.kind == "JUMP_DIVE" and GKCfg.costJumpDive
        or (plan.kind == "JUMP" and GKCfg.costJump or GKCfg.costDive)
    if plan.name == "back" or plan.name == "leftBack" or plan.name == "rightBack" then
        cost = cost + GKCfg.costRearPenalty
    end
    return cost + plan.delay * GKCfg.costDelayWeight
        - (hit.clearance or 0) * GKCfg.costClearanceWeight
        + hit.time * GKCfg.costTimeWeight
end

local function GKEvaluateDive(f, kind, delay, name, points, prepared, allowAssist)
    local base = prepared or GKMakeDive(f, kind, delay, name)
    base.useAssist = false
    local hit
    if prepared then
        hit = base.rawContact
        base.rawContact = nil
        if hit and not hit.time then hit = nil end
    else
        hit = GKInspect(f, base, points, true)
    end
    local best
    if hit then
        base.contact = hit
        base.score = GKCost(base, hit)
        best = base
    end
    if allowAssist == false then
        return best
    end
    local assist = GKPrepareAssist(f, base)
    if assist then
        local corrected = table.clone(base)
        corrected.assist = assist
        corrected.useAssist = true
        local correctedHit = GKInspect(f, corrected, points, true)
        if correctedHit then
            corrected.contact = correctedHit
            corrected.score = GKCost(corrected, correctedHit)
            if not best or corrected.score < best.score - GKCfg.assistImproveMargin then best = corrected end
        end
    end
    return best
end

local function GKChoose(candidates)
    table.sort(candidates, function(a, b)
        if a.score ~= b.score then return a.score < b.score end
        if a.contact.time ~= b.contact.time then return a.contact.time < b.contact.time end
        return tostring(a.name or a.kind) < tostring(b.name or b.kind)
    end)
    return candidates[1]
end

local function GKPlan(f)
    local began = os.clock()
    GKS.lastBallHeight = f.state.Position.Y - f.rootCF.Position.Y
    GKS.lastLateralGap = math.abs((f.state.Position - f.rootCF.Position):Dot(f.context.right))

    local urgent = GKNum(f.eta) and f.eta <= GKCfg.urgentWindow
    local budget = math.max(GKCfg.planBudgetFloor, f.eta * GKCfg.planBudgetFraction)
    local allowAssist = not (urgent and GKCfg.urgentSkipAssist)
    local delayedCap = urgent
        and math.min(GKCfg.delayedCap, GKCfg.urgentDelayedCap)
        or GKCfg.delayedCap
    local function spent()
        return os.clock() - began
    end

    local horizon = math.min(GKCfg.diveWindow, f.eta - GKCfg.goalBuffer)
    if horizon <= GKCfg.tiny then return nil end
    local points = GKSampleFlight(f, horizon)

    local function refine(plan)
        if not GKCfg.refineWinnerAssist or allowAssist then return plan end
        if not plan or plan.kind ~= "DIVE" or plan.useAssist then return plan end
        local assist = GKPrepareAssist(f, plan)
        if not assist then return plan end
        local corrected = table.clone(plan)
        corrected.assist = assist
        corrected.useAssist = true
        local hit = GKInspect(f, corrected, points, true)
        if hit and (hit.clearance or 0) > (plan.contact.clearance or 0) then
            corrected.contact = hit
            corrected.score = GKCost(corrected, hit)
            return corrected
        end
        return plan
    end

    local hold = { kind = "HOLD", delay = 0 }
    local holdFrame = f
    if GKS.moveOwned then
        holdFrame = table.clone(f)
        holdFrame.movementVelocity = Vector3.zero
    end
    local holdRaw = GKInspect(holdFrame, hold, points, false)
    if holdRaw and holdRaw.time and (holdRaw.clearance or 0) >= GKCfg.holdMinClearance then
        hold.contact = holdRaw
        hold.score = GKCost(hold, holdRaw)
        return hold
    end

    if GKS.jump and not GKCfg.jumpDive then
        return nil
    end

    local candidates = {}
    local jumpAvailable = GKCfg.highJumps and not GKS.jump and f.landed
        and os.clock() >= GKS.nextJumpAt and f.jumpSpeed > 0
        and GKS.lastBallHeight >= GKCfg.jumpMinHeight
        and GKS.lastLateralGap <= GKCfg.jumpMaxLateral
    if jumpAvailable then
        local jump = { kind = "JUMP", delay = 0, queueDelay = GKS.queueEstimate }
        local raw = GKInspect(f, jump, points, false)
        if raw and raw.time then
            jump.contact = raw
            jump.score = GKCost(jump, raw)
            candidates[#candidates + 1] = jump
        end
    end

    local directions = GKDirections(f)
    local rescue = {}
    for _, name in ipairs(directions) do
        local probe = GKMakeDive(f, "DIVE", 0, name)
        local raw = GKInspect(f, probe, points, false)
        if raw then
            rescue[#rescue + 1] = { name = name, miss = raw.miss }
        end
        probe.rawContact = raw
        local plan = GKEvaluateDive(f, "DIVE", 0, name, points, probe, allowAssist)
        if plan then candidates[#candidates + 1] = plan end
    end
    if #candidates > 0 then
        return refine(GKChoose(candidates))
    end

    if GKCfg.assistRescue and not allowAssist and #rescue > 0 then
        table.sort(rescue, function(a, b) return a.miss < b.miss end)
        local limit = math.min(GKCfg.assistRescueCount, #rescue)
        for index = 1, limit do
            if spent() > budget then break end
            local plan = GKEvaluateDive(f, "DIVE", 0, rescue[index].name, points, nil, true)
            if plan then candidates[#candidates + 1] = plan end
        end
        if #candidates > 0 then
            return GKChoose(candidates)
        end
    end

    if spent() > budget then
        return nil
    end

    local possible = {}
    local function consider(kind, delay, name)
        if delay >= horizon - GKCfg.delayCandidateEpsilon then return end
        local plan = GKMakeDive(f, kind, delay, name)
        local raw = GKInspect(f, plan, points, false)
        if raw then
            plan.rawMiss = raw.miss
            plan.rawContact = raw
            possible[#possible + 1] = plan
        end
    end
    for _, name in ipairs(directions) do
        for _, delay in ipairs(GKCfg.delayCandidates) do
            consider("DIVE", delay, name)
        end
        if jumpAvailable and GKCfg.jumpDive then
            for _, age in ipairs(GKCfg.jumpDiveAges) do
                consider("JUMP_DIVE", GKS.queueEstimate + age, name)
            end
        end
    end
    table.sort(possible, function(a, b)
        local av = a.rawMiss + (a.kind == "JUMP_DIVE" and GKCfg.sortJumpDivePenalty or 0) + a.delay * GKCfg.sortDelayWeight
        local bv = b.rawMiss + (b.kind == "JUMP_DIVE" and GKCfg.sortJumpDivePenalty or 0) + b.delay * GKCfg.sortDelayWeight
        if av ~= bv then return av < bv end
        return a.name < b.name
    end)

    local checked = 0
    for _, candidate in ipairs(possible) do
        if checked >= delayedCap or spent() > budget then break end
        checked += 1
        local plan = GKEvaluateDive(f, candidate.kind, candidate.delay, candidate.name,
            points, candidate, allowAssist)
        if plan then candidates[#candidates + 1] = plan end
    end

    if #candidates > 0 then
        return refine(GKChoose(candidates))
    end
    return nil
end

local function GKConfirmHold(f)
    GKS.allowPositioning = false
    if GKS.moveOwned then
        GKStopMove()
        GKS.lastFrame = nil
        GKS.nextPlanAt = 0
        return false
    end
    local fresh = GKSnapshot(f.character, f.root, f.humanoid)
    if not fresh or not fresh.eta or fresh.eta <= 0
        or fresh.flightKey ~= f.flightKey
        or fresh.context.goal ~= f.context.goal then
        GKS.lastFrame = nil
        GKS.nextPlanAt = 0
        return false
    end
    if GKBlocked(fresh.character, fresh.root) then return false end
    local horizon = math.min(GKCfg.diveWindow, fresh.eta - GKCfg.goalBuffer)
    local hit
    if horizon > GKCfg.tiny then
        hit = GKInspect(fresh, { kind = "HOLD", delay = 0 }, GKSampleFlight(fresh, horizon), true)
    end
    if not hit or (hit.clearance or 0) < GKCfg.holdMinClearance then
        GKS.lastFrame = nil
        GKS.nextPlanAt = 0
        return false
    end
    fresh.plannerAnchor = os.clock()
    GKS.lastFrame = fresh
    GKS.nextPlanAt = math.min(GKS.nextPlanAt, GKPlannerDeadline(fresh, { kind = "HOLD" }))
    return true
end

local function GKRequestDive(f, plan)
    if plan.kind ~= "DIVE" or plan.delay ~= 0 then return false end
    if os.clock() - f.readClock > GKCfg.plannerSampleMaxAge then return false end
    if os.clock() < GKS.nextActionAt then return false end
    local why = GKBlocked(f.character, f.root)
    if why then return false end
    if GKS.controller then return false end
    if GKS.jump then
        if GKS.jump.airborne then
            if os.clock() - (GKS.jump.launched or 0) < GKCfg.airborneDiveBlock then return false end
        else
            GKReleaseJump()
        end
    end
    if GKS.moveOwned then GKStopMove() end

    local fresh = GKSnapshot(f.character, f.root, f.humanoid)
    if fresh and not GKSameTrajectory(f.sourceTrajectory, fresh.sourceTrajectory) then
        GKNoteReplan()
        return false
    end
    if not fresh then return false end
    if not fresh.eta then return false end
    if fresh.flightKey ~= f.flightKey then return false end
    if fresh.context.goal ~= f.context.goal then return false end

    local commit = GKMakeDive(fresh, "DIVE", 0, plan.name)
    if plan.useAssist then commit.assist = GKPrepareAssist(fresh, commit) end
    local horizon = math.min(GKM.Dive.Constants.HitboxCurveSeconds, fresh.eta - GKCfg.goalBuffer)
    if horizon <= GKCfg.tiny then return false end
    local flight = GKSampleFlight(fresh, horizon)
    local hit = GKInspect(fresh, commit, flight, true)
    if not hit and commit.assist then
        commit.assist = nil
        hit = GKInspect(fresh, commit, flight, true)
    end
    if not hit then return false end

    local exclusions = { fresh.character }
    local okBall, ball = pcall(GKM.Renderer.GetBall)
    if okBall and ball then table.insert(exclusions, ball) end
    GK_RP.FilterDescendantsInstances = exclusions
    local targetCF = GKDiveRoot(fresh, commit, hit.time)
    local travel = targetCF.Position - fresh.root.Position
    if travel.Magnitude > GKCfg.divePathMin then
        local rayHit = IS_Workspace:Raycast(fresh.root.Position, travel, GK_RP)
        if rayHit then return false end
    end

    GKS.leaseId = GKS.leaseId + 1
    local lockName = "IS_AutoGK." .. tostring(GKS.leaseId)
    GKS.nextActionAt = os.clock() + GKM.Dive.Constants.RepeatDelaySeconds

    local ok = pcall(function()
        GKS.lockName = lockName
        GKS.lockHeld = true
        GKM.Movement.LockMovement(lockName)
        local controller = GKM.Dive.Run(fresh.root, fresh.humanoid, commit.choice,
            function() return commit.basis end,
            {
                Assist = commit.assist,
                StartedAt = fresh.at,
                Finish = function() GKFinishMotion(false) end,
            })
        assert(controller, "Dive controller refused")
        GKS.controller = controller
        local motion = GKM.Dive.GetMotionSample(fresh.root)
        assert(motion, "No motion sample")
        local command = GKM.Actions.GoalkeeperDive({
            AimDirection = commit.direction,
            DirectionName = commit.token,
            DiveMotion = motion,
            ShotTime = fresh.at,
        })
        local sent = GKM.Protocol.Send(command)
        assert(GKNum(sent) and command.ActionId == sent, "Sender returned unexpected id")
        GKS.pending = { id = sent, ballId = fresh.ballId }
        pcall(GKM.Presentation.Play, fresh.character, commit.token, fresh.at)
    end)

    if not ok then
        GKFinishMotion(true)
        GKS.pending = nil
        return false
    end
    GKReleaseJump()
    return true
end

local function GKRequestJump(f, plan)
    if not GKCfg.highJumps then return false end
    if f.jumpSpeed <= 0 then return false end
    if plan.kind == "JUMP_DIVE" and not GKCfg.jumpDive then return false end
    if GKS.jump or os.clock() < GKS.nextJumpAt then return false end
    if not f.landed then return false end
    local why = GKBlocked(f.character, f.root)
    if why then return false end
    if GKS.moveOwned then
        GKStopMove()
        GKS.nextPlanAt = 0
        return false
    end
    local fresh = GKSnapshot(f.character, f.root, f.humanoid)
    if fresh and not GKSameTrajectory(f.sourceTrajectory, fresh.sourceTrajectory) then
        GKNoteReplan()
        return false
    end
    if fresh then
        if not fresh.eta or fresh.eta <= 0 or fresh.flightKey ~= f.flightKey
            or fresh.context.goal ~= f.context.goal
            or not fresh.landed or fresh.jumpSpeed <= 0 then
            return false
        end
        local recheck
        if plan.kind == "JUMP_DIVE" then
            recheck = GKMakeDive(fresh, "JUMP_DIVE", plan.delay, plan.name)
            if plan.useAssist then recheck.assist = GKPrepareAssist(fresh, recheck) end
        else
            recheck = { kind = "JUMP", delay = 0, queueDelay = GKS.queueEstimate }
        end
        local horizon = math.min(GKCfg.diveWindow, fresh.eta - GKCfg.goalBuffer)
        if horizon <= GKCfg.tiny then return false end
        local hit = GKInspect(fresh, recheck, GKSampleFlight(fresh, horizon), true)
        if not hit then return false end
        f = fresh
        f.plannerAnchor = os.clock()
    end
    local ok, requested = pcall(GKM.Movement.Jump)
    GKS.nextJumpAt = os.clock() + GKCfg.jumpCooldown
    if not ok or not requested then
        pcall(GKM.Movement.ReleaseJump)
        return false
    end
    GKS.jump = {
        requested = os.clock(), initialY = f.root.Position.Y,
        character = f.character, root = f.root, flightKey = f.flightKey,
    }
    return true
end

local function GKUpdateJump(char, root, hum)
    local j = GKS.jump
    if not j then return end
    if j.character ~= char or not root.Parent then
        GKReleaseJump()
        return
    end
    local okLanded, landed = pcall(GKM.Controllers.IsLanded, char, hum)
    if root.AssemblyLinearVelocity.Y > GKCfg.jumpVelocityMin
        and root.Position.Y > j.initialY + GKCfg.jumpTakeoffRise
        and not (okLanded and landed) then
        if not j.airborne then
            local delay = math.clamp(os.clock() - j.requested, GKCfg.jumpTakeoffDelayMin, GKCfg.jumpTakeoffDelayMax)
            GKS.queueEstimate = GKS.queueEstimate * GKCfg.jumpQueueBlend + delay * GKCfg.jumpQueueNew
            j.launched = os.clock()
            j.airborne = true
        end
        pcall(GKM.Movement.ReleaseJump)
    elseif not j.airborne and os.clock() - j.requested > GKCfg.jumpRequestTimeout then
        GKReleaseJump()
    elseif j.airborne and okLanded and landed then
        GKS.jump = nil
    end
end

local function GKCarrier(root, context)
    local okOwner, owner = pcall(GKM.Renderer.GetOwnedUserId)
    if not okOwner or not GKNum(owner) then return nil end
    if owner == IS_LocalPlayer.UserId then return nil end
    local okActor, actor = pcall(GKM.Actors.GetByUserId, owner)
    if not okActor or not actor then return nil end
    local okChar, target = pcall(GKM.Actors.GetCharacter, actor)
    if not okChar or not target or not target.Parent then return nil end
    local hum = IS_Humanoid(target)
    local targetRoot = IS_Root(target)
    if not hum or not targetRoot then return nil end
    if hum.Health <= 0 then return nil end
    local okKeeper, keeper = pcall(GKM.Match.IsGoalkeeperCharacter, target)
    if okKeeper and keeper then return nil end
    if context.mode ~= "PRACTICE" then
        local okMine, mine = pcall(GKM.Teams.GetActorTeamName, IS_LocalPlayer)
        local okTheirs, theirs = pcall(GKM.Teams.GetActorTeamName, actor)
        if not okMine or not okTheirs or mine == nil then return nil end
        if mine == theirs then return nil end
    end
    local okPos, position = pcall(GKM.Motion.GetPosition, target)
    local okVel, velocity = pcall(GKM.Motion.GetVelocity, target)
    local okBall, ballPosition = pcall(GKM.Renderer.GetPosition)
    if not okPos or not GKVec(position) then return nil end
    if not okVel or not GKVec(velocity) then velocity = Vector3.zero end
    if not okBall or not GKVec(ballPosition) then return nil end
    local gap = (ballPosition - position).Magnitude
    if gap > GKCfg.carrierBallGap then return nil end
    local okLanded, landed = pcall(GKM.Controllers.IsLanded, target, hum)
    local okFloor, floorY = pcall(GKM.Grounding.GetStandingY, hum, targetRoot)
    if not okFloor or not GKNum(floorY) then floorY = targetRoot.Position.Y end
    return {
        owner = owner, target = target, root = targetRoot, humanoid = hum,
        position = position, velocity = velocity, ball = ballPosition,
        landed = okLanded and landed == true,
        floorY = floorY,
        halfWidth = GKGoalHalfWidth(context),
    }
end

local function GKCarrierBallAt(carrier, t)
    local linear = carrier.ball + carrier.velocity * t
    local y = linear.Y - GKCfg.half * IS_Workspace.Gravity * t * t
    if GKNum(carrier.floorY) and y < carrier.floorY then
        y = carrier.floorY
    end
    return Vector3.new(linear.X, y, linear.Z)
end

local function GKCoverTarget(context, carrier, root)
    local lead = GKFlat(carrier.velocity) * GKCfg.coverLead
    if lead.Magnitude > GKCfg.coverLeadCap then
        lead = lead.Unit * GKCfg.coverLeadCap
    end
    local aimBall = carrier.ball + lead
    local offset = aimBall - context.goal.Position
    local depthAhead = offset:Dot(context.forward)
    local lateral = offset:Dot(context.right)
    local width = GKGoalHalfWidth(context)
    GKS.coverPressing = false
    local wideness = math.clamp(math.abs(lateral) / math.max(width, 1), 0, 1)
    local lean = math.clamp((wideness - GKCfg.wideThreshold) / math.max(GKCfg.wideRamp, 0.01), 0, 1) * GKCfg.wideLean
    local keeperGap = GKFlat(aimBall - root.Position).Magnitude
    if depthAhead <= GKCfg.coverMinGap then return nil end
    if depthAhead > GKCfg.coverRange then return nil end
    if math.abs(lateral) > width + GKCfg.coverWideMargin then return nil end
    if keeperGap <= GKCfg.pressRange then
        local idle = GKFlat(carrier.velocity).Magnitude < GKCfg.idleSpeed
        local gap = idle and GKCfg.idlePressGap or GKCfg.pressGap
        local press = aimBall - context.forward * gap
        local rel = press - context.goal.Position
        local limit = math.max(GKCfg.half, width - GKCfg.pressSideInset)
        local d = math.clamp(rel:Dot(context.forward), 1, GKCfg.pressDepthCap)
        local s = math.clamp(rel:Dot(context.right), -limit, limit)
        GKS.coverPressing = true
        return context.goal.Position + context.forward * d + context.right * s
    end
    local near = depthAhead <= GKCfg.closeDepth
    local reach = math.min(GKCfg.comeOutMax, depthAhead - GKCfg.coverMinGap)
    local stand
    if near then
        stand = reach
    else
        local centrality = math.clamp(1 - math.abs(lateral) / (width + GKCfg.centralityWidthPad), 0, 1)
        stand = GKCfg.comeOutMin + (reach - GKCfg.comeOutMin) * centrality
    end
    stand = math.clamp(stand, GKCfg.comeOutMin, reach)
    if lean > 0 then
        stand = math.max(GKCfg.half, stand + (GKCfg.wideDepthCap - stand) * lean)
    end
    if stand <= 1 then return nil end
    local toLeft = Vector3.new(-width - lateral, 0, -depthAhead)
    local toRight = Vector3.new(width - lateral, 0, -depthAhead)
    local bisector = toLeft.Unit + toRight.Unit
    if math.abs(bisector.Z) < GKCfg.tiny then return nil end
    local shift = lateral + (stand - depthAhead) * bisector.X / bisector.Z
    local distanceFactor = math.clamp(GKCfg.rushRange / math.max(depthAhead, 1), GKCfg.farLateralFloor, 1)
    shift = shift * GKCfg.lateralCommit * distanceFactor
    local limit = math.max(GKCfg.half, width - GKCfg.coverSideInset)
    if lean > 0 then
        local nearPost = math.clamp(lateral, -limit, limit)
        shift = shift + (nearPost - shift) * lean
    end
    local currentSide = (root.Position - context.goal.Position):Dot(context.right)
    local drift = near and GKCfg.closeDrift or GKCfg.idleDrift
    shift = math.clamp(math.clamp(shift, currentSide - drift, currentSide + drift), -limit, limit)
    return context.goal.Position + context.forward * stand + context.right * shift
end

local function GKPosition(f, dt)
    if not GKS.allowPositioning or not GKCfg.positionAssist then
        GKStopMove()
        return
    end
    if GKS.jump or GKS.controller then return end
    if GKCfg.manualFirst and GKInputActive() then
        GKS.manualMoveUntil = os.clock() + GKCfg.manualGrace
        GKS.posActive = false
        GKStopMove()
        return
    end
    if os.clock() < GKS.manualMoveUntil then
        GKStopMove()
        return
    end
    if not f.gapHold and os.clock() - f.readClock >= GKCfg.frameAge then
        GKStopMove()
        return
    end
    local why = GKBlocked(f.character, f.root)
    if why then return end
    local okLanded, landed = pcall(GKM.Controllers.IsLanded, f.character, f.humanoid)
    if not okLanded or not landed then return end

    local context = f.context
    local goal = context.goal.Position
    local halfWidth = math.max(GKCfg.half, GKGoalHalfWidth(context) - GKCfg.halfWidthInset)
    local remaining = f.eta and (f.eta - math.max(0, os.clock() - f.readClock)) or nil
    local threat = remaining ~= nil and remaining > 0 and f.goalPosition ~= nil
    local coverage = f.coverTarget ~= nil

    if coverage and not GKCfg.preShotCover then
        GKStopMove()
        return
    end
    if f.eta and not threat and not coverage then
        GKStopMove()
        return
    end

    local target, key
    if coverage then
        target = f.coverTarget
        key = "COVER:" .. tostring(context.goal) .. ":" .. tostring(f.coverOwner)
    else
        local depth = GKCfg.homeDepth
        local lateral
        if threat then
            local crossing = (f.goalPosition - goal):Dot(context.right)
            local current = (f.root.Position - goal):Dot(context.right)
            lateral = math.clamp(crossing,
                current - GKCfg.lateralStep,
                current + GKCfg.lateralStep)
            if f.state.Position.Y - f.root.Position.Y > GKCfg.highBallHeight then
                depth = math.max(GKCfg.highBallDepthMin, depth - GKCfg.highBallDepthDrop)
            end
        else
            local ballOffset = f.state.Position - goal
            lateral = ballOffset:Dot(context.right) * depth
                / math.max(depth, ballOffset:Dot(context.forward))
        end
        lateral = math.clamp(lateral, -halfWidth, halfWidth)
        target = goal + context.forward * depth + context.right * lateral
        key = "SHOT:" .. tostring(context.goal) .. ":" .. f.flightKey
    end

    if GKS.posKey ~= key then
        GKS.posKey = key
        GKS.posTarget = target
        GKS.posActive = false
    elseif GKFlat(target - GKS.posTarget).Magnitude > GKCfg.targetDeadzone then
        local response = coverage and GKCfg.coverTargetResponse or GKCfg.targetResponse
        local alpha = threat and remaining < GKCfg.urgentAlphaRemaining and 1
            or (1 - math.exp(-math.clamp(dt, 0, GKCfg.dtClamp) / response))
        GKS.posTarget = GKS.posTarget:Lerp(target, alpha)
    end

    local errorVector = GKFlat(GKS.posTarget - f.root.Position)
    local distance = errorVector.Magnitude
    local stop = coverage and GKCfg.coverStop
        or (threat and GKCfg.threatStop or GKCfg.homeStop)
    local start = coverage and GKCfg.coverStart
        or (threat and GKCfg.threatStart or GKCfg.homeStart)
    start = math.max(start, stop + GKCfg.startBuffer)
    local settle = coverage and (stop + math.min(GKCfg.settleCap, (start - stop) * GKCfg.settleFraction)) or stop

    if GKS.posActive then
        if distance <= settle then
            GKStopMove()
            return
        end
    elseif distance < start then
        if GKS.moveOwned then GKStopMove() end
        return
    else
        GKS.posActive = true
    end

    local depthError = errorVector:Dot(context.forward)
    local sideError = errorVector:Dot(context.right)

    local vector = errorVector
    local recovering = false
    if not threat and depthError < -GKCfg.recoverDepth then
        vector = context.forward * depthError
        recovering = true
    elseif coverage then
        if GKCfg.sideFirst and not GKS.coverPressing
            and math.abs(sideError) > GKCfg.sideFirstThreshold then
            vector = context.right * sideError + context.forward * depthError * GKCfg.coverageDepthSideScale
        end
    elseif not threat or remaining > GKCfg.lateRemaining then
        if math.abs(depthError) > GKCfg.depthFirstThreshold then
            vector = context.forward * depthError + context.right * sideError * GKCfg.depthFirstSideScale
        elseif math.abs(sideError) > stop then
            vector = context.right * sideError
        else
            vector = context.forward * depthError
        end
    elseif remaining > GKCfg.midRemaining then
        vector = context.forward * depthError * GKCfg.midDepthScale + context.right * sideError
    end

    if vector.Magnitude < GKCfg.vectorMinMagnitude then
        GKStopMove()
        return
    end

    local divisor = recovering and GKCfg.recoverDivisor or GKCfg.approachDivisor
    local desired = vector.Unit * math.clamp((distance - stop) / divisor, 0, 1)
    if GKS.moveOwned and GKS.moveOwned.Magnitude > GKCfg.moveMinMagnitude then
        local old = GKS.moveOwned
        if old:Dot(desired) < 0 then old = Vector3.zero end
        desired = old:Lerp(desired, 1 - math.exp(-math.clamp(dt, 0, GKCfg.dtClamp) / GKCfg.moveResponse))
    end
    if desired.Magnitude < GKCfg.desiredMinMagnitude then
        GKStopMove()
        return
    end

    if coverage then
        local exclusions = { f.character }
        local okBall, ball = pcall(GKM.Renderer.GetBall)
        if okBall and ball then table.insert(exclusions, ball) end
        GK_RP.FilterDescendantsInstances = exclusions
        local probe = desired.Unit * math.min(distance, GKCfg.coverProbeDistance)
        local shoulder = context.right * math.max(GKCfg.shoulderMin, f.root.Size.X * GKCfg.pathShoulderScale)
        for _, shift in ipairs({ Vector3.zero, shoulder, -shoulder }) do
            local hit = IS_Workspace:Raycast(f.root.Position + shift, probe, GK_RP)
            if hit then
                GKStopMove()
                GKS.allowPositioning = false
                return
            end
        end
    end

    GKS.lastPosFrame = f
    GKWriteMove(f.character, desired)
end

local function GKRushContact(carrier, plan, rootCF)
    local window = carrier.boxWindow and GKCfg.rushBoxContactWindow or GKCfg.rushContactWindow
    local horizon = math.min(window, GKM.Dive.Constants.HitboxCurveSeconds)
    local previousBall, previousRoot, previousTime = carrier.ball, rootCF, 0
    local time = 0
    local fake = { floorY = rootCF.Position.Y, radius = GKM.Physics.BallRadius }
    local box = GKM.Hitboxes.AirReceive
    local floorTime = carrier.close and 0 or GKCfg.diveContactFloor
    local bestSeen = nil
    while time < horizon - GKCfg.tiny do
        time = math.min(horizon, time + GKCfg.rushSampleStep)
        local ballNow = GKCarrierBallAt(carrier, time)
        local rootNow = GKDiveRoot(fake, plan, time)
        local okHit, hit = pcall(GKM.Contacts.FindDiveSaveContact, IS_LocalPlayer,
            previousBall, ballNow, {
                StartRootCFrame = previousRoot,
                EndRootCFrame = rootNow,
                BallRadius = GKM.Physics.BallRadius,
            })
        local okCore, coreAlpha = pcall(GKM.Hitboxes.GetSegmentEnterAlpha,
            { CFrame = rootNow }, box,
            previousBall + rootNow.Position - previousRoot.Position, ballNow)
        if okHit and type(hit) == "table" and GKNum(hit.Alpha) and okCore and GKNum(coreAlpha) then
            local contact = previousTime + (time - previousTime) * math.max(hit.Alpha, coreAlpha)
            bestSeen = bestSeen and math.min(bestSeen, contact) or contact
            if contact >= floorTime then
                return contact, bestSeen
            end
        end
        previousBall, previousRoot, previousTime = ballNow, rootNow, time
    end
    return nil, bestSeen
end

local function GKRushPathClear(carrier, plan, context, char)
    local exclusions = { char, carrier.target }
    local okBall, ball = pcall(GKM.Renderer.GetBall)
    if okBall and ball then table.insert(exclusions, ball) end
    GK_RP.FilterDescendantsInstances = exclusions
    local side = Vector3.new(-plan.direction.Z, 0, plan.direction.X)
    local shoulder = side * math.max(GKCfg.shoulderMin, carrier.myRoot.Size.X * GKCfg.pathShoulderScale)
    local fake = { floorY = carrier.myRoot.Position.Y, radius = GKM.Physics.BallRadius }
    local previous = carrier.myRoot.Position
    local duration = GKM.Dive.Constants.DurationSeconds
    local time = 0
    while time < duration - GKCfg.tiny do
        time = math.min(duration, time + GKCfg.pathSampleStep)
        local position = GKDiveRoot(fake, plan, time).Position
        local rel = position - context.goal.Position
        local depth = rel:Dot(context.forward)
        if depth < GKCfg.pathDepthLow or depth > GKCfg.boxDepth + GKCfg.pathDepthHighPad then return false end
        if math.abs(rel:Dot(context.right)) > carrier.halfWidth + GKCfg.pathSidePad then return false end
        local travel = position - previous
        if travel.Magnitude > GKCfg.pathTravelMin then
            for _, shift in ipairs({ Vector3.zero, shoulder, -shoulder }) do
                if IS_Workspace:Raycast(previous + shift, travel, GK_RP) then return false end
            end
        end
        previous = position
    end
    return true
end

local function GKRushPlan(carrier, rootCF, context, cameraCF, char)
    local toward = GKUnit(carrier.ball - rootCF.Position, context.forward)
    local best
    local bestSeen = nil
    local keeperDepth = (rootCF.Position - context.goal.Position):Dot(context.forward)
    local carrierDepth = (carrier.position - context.goal.Position):Dot(context.forward)
    local depthDelta = carrierDepth - keeperDepth
    local straight = carrier.close == true or carrier.boxWindow == true
    for _, name in ipairs(GKCfg.rushDirections) do
        local token = GK_DirectionToken[name] or name
        local choice = GKM.Dive.GetDirectionChoiceByName(token)
        local direction = GKM.Dive.GetWorldDirection(choice, cameraCF, GKUnit(rootCF.LookVector))
        local forward = direction:Dot(context.forward)
        local side = direction:Dot(context.right)
        local filter = GKCfg.diveFilter
        local allowed = true
        if filter == "front" and forward < GKCfg.filterForwardMin then allowed = false end
        if filter == "leftOnly" and side > GKCfg.filterSideMax then allowed = false end
        if filter == "rightOnly" and side < GKCfg.filterSideMin then allowed = false end
        if filter == "sides" and math.abs(side) < GKCfg.filterSidesMin then allowed = false end
        local alignment = direction:Dot(toward)
        if allowed and straight then
            if alignment < GKCfg.rushAlignMin then allowed = false end
            if depthDelta < -GKCfg.rushDepthGuard and forward > GKCfg.rushDepthAlign then allowed = false end
            if depthDelta > GKCfg.rushDepthGuard and forward < -GKCfg.rushDepthAlign then allowed = false end
        end
        if allowed and alignment > GKCfg.rushAlignFloor then
            local plan = {
                kind = "DIVE", name = name, token = token, choice = choice, direction = direction,
                origin = rootCF, delay = 0, assist = nil,
            }
            local contact, seen = GKRushContact(carrier, plan, rootCF)
            if seen and (not bestSeen or seen < bestSeen) then bestSeen = seen end
            if contact then
                local score
                if straight then
                    score = (1 - alignment) * GKCfg.rushAlignWeight
                        + contact * GKCfg.rushContactWeight
                else
                    score = contact + GKCfg.rushScoreAlignPenalty * (1 - alignment)
                end
                if (not best or score < best.score) and GKRushPathClear(carrier, plan, context, char) then
                    plan.contact = contact
                    plan.score = score
                    best = plan
                end
            end
        end
    end
    return best, bestSeen
end

local function GKTryRush(char, root, hum)
    if not GKCfg.closeRush then return false end
    if GKS.jump or GKS.controller then return false end
    if os.clock() < GKS.rushScan then return false end
    GKS.rushScan = os.clock() + GKCfg.rushScan
    if os.clock() - GKS.rushSeen > GKCfg.rushSeenTimeout then GKS.rushKey = nil end
    if os.clock() < GKS.nextActionAt then return false end
    if os.clock() < GKS.manualMoveUntil then return false end
    if GKInputActive() then return false end
    local why = GKBlocked(char, root)
    if why then return false end
    local okRole, isKeeper = pcall(GKM.Role.IsGoalkeeper)
    if not okRole or not isKeeper then return false end
    local okLanded, landed = pcall(GKM.Controllers.IsLanded, char, hum)
    if not okLanded or not landed then return false end

    local context = GKContext(root, nil)
    if not context then return false end
    local carrier = GKCarrier(root, context)
    if not carrier then return false end
    carrier.myRoot = root
    if not GKCfg.airCarrier then
        if not carrier.landed then return false end
        if math.abs(carrier.velocity.Y) > GKCfg.carrierVerticalSpeed then return false end
    end

    local offset = GKFlat(carrier.position - root.Position)
    local distance = offset.Magnitude
    if distance < GKCfg.carrierCloseMin then return false end

    local goal = context.goal.Position
    local theirDepth = (carrier.position - goal):Dot(context.forward)
    local theirSide = (carrier.position - goal):Dot(context.right)
    local insideBox = theirDepth >= GKCfg.boxDepthLow
        and theirDepth <= GKCfg.boxDepth + GKCfg.boxDepthMargin
        and math.abs(theirSide) <= carrier.halfWidth + GKCfg.pathSidePad
    carrier.boxWindow = insideBox
    local effectiveRange = insideBox and GKCfg.rushBoxRange or GKCfg.rushRange
    if distance > effectiveRange then return false end

    local close = distance <= GKCfg.rushCloseRange
    carrier.close = close
    if not close and not insideBox then
        if theirDepth < GKCfg.boxDepthLow or theirDepth > GKCfg.boxDepth + GKCfg.boxDepthHighPad then return false end
        if math.abs(theirSide) > carrier.halfWidth + GKCfg.pathSidePad then return false end
        local flatVelocity = GKFlat(carrier.velocity)
        if flatVelocity:Dot(context.forward) > GKCfg.carrierRunAway then return false end
        local closing = distance > 0.01 and -flatVelocity:Dot(offset.Unit) or 0
        local towardGoal = GKUnit(goal - carrier.position)
        local facing = GKUnit(carrier.root.CFrame.LookVector):Dot(towardGoal) > GKCfg.carrierFacing
        if closing < GKCfg.carrierClosing and not facing and carrier.landed then return false end
    end

    GKS.rushSeen = os.clock()
    local key = tostring(carrier.owner) .. ":" .. tostring(context.goal)
    if GKS.rushKey ~= key then
        GKS.rushKey = key
        GKS.rushSince = os.clock()
        return false
    end
    if os.clock() - GKS.rushSince < GKCfg.rushConfirm then return false end

    local cam = IS_Workspace.CurrentCamera
    local cameraCF = cam and cam.CFrame or root.CFrame
    local plan = GKRushPlan(carrier, root.CFrame, context, cameraCF, char)
    if not plan then return false end

    local current = GKCarrier(root, context)
    if not current or current.owner ~= carrier.owner then return false end
    if GKInputActive() or GKBlocked(char, root) then return false end
    local camNow = IS_Workspace.CurrentCamera
    local camNowCF = camNow and camNow.CFrame or root.CFrame
    if GKUnit(camNowCF.LookVector):Dot(GKUnit(cameraCF.LookVector)) < GKCfg.cameraDotThreshold then return false end
    local actualChoice = GKM.Dive.GetDirectionChoice(plan.direction, camNowCF, GKUnit(root.CFrame.LookVector))
    if actualChoice.Name ~= plan.choice.Name then return false end

    if GKS.moveOwned then GKStopMove() end
    GKS.allowPositioning = false
    local okBefore, previousMove = pcall(GKM.Controllers.GetMoveCommand, char)
    if not okBefore or not GKVec(previousMove) then return false end

    local wrote = false
    local ok, started = pcall(function()
        wrote = true
        GKM.Controllers.SetMoveCommand(char, plan.direction)
        local okRead, readBack = pcall(GKM.Controllers.GetMoveCommand, char)
        if not okRead or not GKVec(readBack) then return false end
        local selected = GKM.Dive.GetDirectionChoice(readBack, camNowCF, GKUnit(root.CFrame.LookVector))
        if selected.Name ~= plan.choice.Name then return false end
        local final = GKCarrier(root, context)
        if not final or final.owner ~= carrier.owner then return false end
        return GKM.Role.Dive()
    end)

    if wrote and char.Parent then
        local okRead, nowMove = pcall(GKM.Controllers.GetMoveCommand, char)
        if okRead and GKVec(nowMove) and nowMove.Magnitude > GKCfg.rushRestoreMin
            and nowMove.Unit:Dot(plan.direction) > GKCfg.moveDotThreshold then
            pcall(GKM.Controllers.SetMoveCommand, char, previousMove)
        end
    end
    GKS.moveOwned, GKS.moveChar = nil, nil
    GKS.rushKey = nil

    if not ok then
        GKCfg.closeRush = false
        return false
    end
    if started ~= true then return false end

    GKS.nextActionAt = os.clock() + GKM.Dive.Constants.RepeatDelaySeconds
    GKS.nextPlanAt = 0
    return true
end

local function GKConnectObservers()
    local remotes = IS_ReplicatedStorage:FindFirstChild("Remotes")
    local ball = remotes and remotes:FindFirstChild("Ball")
    if not ball then return end

    local state = ball:FindFirstChild("State")
    if state and (state:IsA("RemoteEvent") or state:IsA("UnreliableRemoteEvent")) then
        local ok, connection = pcall(function()
            return state.OnClientEvent:Connect(function(payload)
                if not GK.Enabled or type(payload) ~= "table" then return end
                if payload.Kind == "Movement" or payload.Kind == "Removed" then
                    GKS.nextPlanAt = 0
                    return
                end
                if payload.Kind == "Owned" and payload.OwnerUserId == IS_LocalPlayer.UserId
                    and (payload.IsDiveCatch or payload.IsGoalkeeperJumpCatch) then
                    if GKS.pending and payload.BallId == GKS.pending.ballId then
                        GKS.pending = nil
                    end
                end
            end)
        end)
        if ok and connection then IS_Track(connection) end
    end

    local tackle = ball:FindFirstChild("Tackle")
    if tackle and (tackle:IsA("RemoteEvent") or tackle:IsA("UnreliableRemoteEvent")) then
        local ok, connection = pcall(function()
            return tackle.OnClientEvent:Connect(function(packet)
                if not GK.Enabled or type(packet) ~= "table" or type(packet.Command) ~= "table" then return end
                if packet.Protocol ~= "ActionCommand" or packet.Phase ~= "ExecuteRejected" then return end
                local expected = GKS.pending and GKS.pending.id
                if expected == nil or packet.Command.ActionId ~= expected then return end
                local delay = math.max(GKCfg.rejectCooldownFloor, tonumber(packet.CooldownRemainingSeconds) or GKCfg.rejectCooldownFloor)
                if GKNum(packet.CooldownEndsAt) then
                    delay = math.max(delay, packet.CooldownEndsAt - IS_Workspace:GetServerTimeNow())
                end
                GKS.nextActionAt = math.max(GKS.nextActionAt, os.clock() + delay)
                GKFinishMotion(true)
                if IS_LocalPlayer.Character then
                    pcall(GKM.Presentation.Stop, IS_LocalPlayer.Character)
                end
                GKS.pending = nil
            end)
        end)
        if ok and connection then IS_Track(connection) end
    end
end

local function GKReapplyMove()
    if not IS_Running or not GK.Enabled or not GK.Loaded then return end
    if not GKCfg.reapplyMove then return end
    local owned, char = GKS.moveOwned, GKS.moveChar
    if not owned or owned.Magnitude <= GKCfg.reapplyMinMagnitude then return end
    if not char or not char.Parent then return end
    if GKS.controller or GKS.jump then return end
    if GKCfg.manualFirst and GKInputActive() then return end
    pcall(GKM.Controllers.SetMoveCommand, char, owned)
end

local function GKTick(dt)
    if not GK.Enabled or not GK.Loaded then return end
    dt = GKNum(dt) and math.clamp(dt, 0, GKCfg.dtClamp) or GKCfg.defaultDt
    local char = IS_LocalPlayer.Character
    local hum = IS_Humanoid(char)
    local root = IS_Root(char)
    if not (char and hum and root) or hum.Health <= 0 then
        GKReleaseAll()
        return
    end
    local okKeeper, keeper = pcall(GKM.Match.IsGoalkeeperCharacter, char)
    if not (okKeeper and keeper) then
        if GKS.wasKeeper then GKReleaseAll() end
        return
    end
    GKS.wasKeeper = true
    GKUpdateJump(char, root, hum)
    if GKS.controller then
        GKS.allowPositioning = false
        GKStopMove()
        return
    end
    if os.clock() < GKS.manualUntil then
        GKS.allowPositioning = false
        return
    end
    local why = GKBlocked(char, root)
    if why then
        GKS.allowPositioning = false
        return
    end
    if GKS.jump and not GKS.jump.airborne then return end

    local context = GKContext(root, nil)
    local okOwner, owner = pcall(GKM.Renderer.GetOwnedUserId)
    local okBallId, ballId = pcall(GKM.Renderer.GetMatchBallId)
    local signature = tostring(okBallId and ballId) .. ":" .. tostring(okOwner and owner)
    if signature ~= GKS.ballSignature then
        GKS.ballSignature = signature
        GKS.lastFrame = nil
        GKS.coverFrame = nil
        GKS.nextPlanAt = 0
        GKStopMove()
    end

    if okOwner and owner ~= nil then
        GKS.lastFrame = nil
        local okRush, rushed = pcall(GKTryRush, char, root, hum)
        if not okRush then
            GKCfg.closeRush = false
            GKS.rushKey = nil
        elseif rushed then
            GKS.coverFrame = nil
            return
        end
        if owner == IS_LocalPlayer.UserId then
            GKS.allowPositioning = false
            GKStopMove()
            return
        end
        if GKCfg.preShotCover and GKCfg.positionAssist and context
            and not GKS.jump and not GKS.controller then
            local now = os.clock()
            local frame = GKS.coverFrame
            if not frame or now >= GKS.coverNext
                or frame.owner ~= owner or frame.root ~= root
                or frame.context.goal ~= context.goal then
                GKS.coverNext = now + GKCfg.coverRefresh
                local carrier = GKCarrier(root, context)
                local target = carrier and GKCoverTarget(context, carrier, root)
                frame = target and {
                    character = char, root = root, humanoid = hum, context = context,
                    coverTarget = target, coverOwner = carrier.owner, owner = carrier.owner,
                    state = { Position = carrier.ball },
                    flightKey = "OWNER:" .. tostring(carrier.owner),
                    readClock = now, eta = nil, goalPosition = nil,
                } or nil
                GKS.coverFrame = frame
            end
            if frame and frame.root == root and os.clock() - frame.readClock < GKCfg.frameAge then
                GKS.allowPositioning = true
                GKPosition(frame, dt)
                if GKS.allowPositioning then return end
            end
        end
        GKS.allowPositioning = false
        GKStopMove()
        return
    end

    GKS.coverFrame = nil
    GKS.rushKey = nil
    if os.clock() < GKS.nextPlanAt then
        if GKS.allowPositioning and GKS.lastFrame then GKPosition(GKS.lastFrame, dt) end
        return
    end

    local previousPos = GKS.lastPosFrame
    local f = GKSnapshot(char, root, hum)
    if not f then
        local held = previousPos
        if held and held.root == root and held.context
            and os.clock() - held.readClock < GKCfg.stateGapGrace then
            local bridge = table.clone(held)
            bridge.gapHold = true
            bridge.readClock = os.clock()
            GKS.allowPositioning = true
            GKPosition(bridge, dt)
            GKS.nextPlanAt = os.clock() + GKCfg.stateGapRetry
            return
        end
        GKS.lastFrame = nil
        GKS.allowPositioning = false
        GKStopMove()
        GKS.nextPlanAt = os.clock() + GKCfg.idleRetry
        return
    end
    GKS.lastFrame = f
    f.plannerAnchor = os.clock()
    if not f.eta or f.eta <= GKCfg.goalBuffer then
        GKS.allowPositioning = true
        GKPosition(f, dt)
        GKS.nextPlanAt = GKPlannerDeadline(f, nil)
        return
    end
    if f.eta > GKCfg.diveWindow then
        GKS.allowPositioning = true
        GKPosition(f, dt)
        GKS.nextPlanAt = GKPlannerDeadline(f, nil)
        return
    end

    GKS.allowPositioning = false
    if GKS.moveOwned then GKStopMove() end

    local plan = GKPlan(f)
    GKS.nextPlanAt = GKPlannerDeadline(f, plan)
    if not plan then
        GKS.allowPositioning = true
        GKPosition(f, dt)
        return
    end
    if plan.kind == "HOLD" then
        GKConfirmHold(f)
        return
    end
    if os.clock() < GKS.nextActionAt then
        GKS.allowPositioning = true
        GKPosition(f, dt)
        return
    end
    if plan.kind == "JUMP" or plan.kind == "JUMP_DIVE" then
        GKRequestJump(f, plan)
    elseif plan.delay > 0 then
        GKS.nextPlanAt = math.min(GKS.nextPlanAt, f.readClock + plan.delay)
        GKS.allowPositioning = true
        GKPosition(f, dt)
    else
        GKRequestDive(f, plan)
    end
end

local function GKSetEnabled(state)
    GK.Enabled = state == true
    if GK.Enabled then
        if not GKLoad() then
            GK.Enabled = false
            IS_Notify("Auto GK", GK.Detail, "Error", 6)
            return false
        end
        GKS.nextPlanAt = 0
    else
        GKReleaseAll()
    end
    return true
end

local function IS_ResolveRequest()
    local ok, env = pcall(function()
        if type(getgenv) == "function" then return getgenv() end
        return _G
    end)
    if not ok or type(env) ~= "table" then return nil end
    local fn = env.http_request or env.request
    if type(fn) == "function" then return fn end
    local syn = env.syn
    if type(syn) == "table" and type(syn.request) == "function" then return syn.request end
    local http = env.http
    if type(http) == "table" and type(http.request) == "function" then return http.request end
    return nil
end

local function IS_ServerHop()
    local placeId = game.PlaceId
    local jobId = game.JobId
    local ok, payload = pcall(function()
        local req = IS_ResolveRequest()
        if not req then return nil end
        local res = req({
            Url = string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=%d", placeId, IS_Tune.HopLimit),
            Method = "GET",
        })
        if not res or not res.Body then return nil end
        return IS_HttpService:JSONDecode(res.Body)
    end)
    if ok and type(payload) == "table" and type(payload.data) == "table" then
        local options = {}
        for _, server in ipairs(payload.data) do
            if type(server) == "table" and type(server.id) == "string" and server.id ~= jobId then
                local playing = tonumber(server.playing) or 0
                local capacity = tonumber(server.maxPlayers) or math.huge
                if playing < capacity then
                    options[#options + 1] = server.id
                end
            end
        end
        if #options > 0 then
            local target = options[math.random(1, #options)]
            IS_Notify("Server", "Joining a different server...", "Info", 2)
            task.delay(IS_Tune.HopDelay, function()
                pcall(function()
                    IS_TeleportService:TeleportToPlaceInstance(placeId, target, IS_LocalPlayer)
                end)
            end)
            return
        end
    end
    IS_Notify("Server", "No list available, using matchmaking...", "Warning", 4)
    task.delay(IS_Tune.HopDelay, function()
        pcall(function() IS_TeleportService:Teleport(placeId, IS_LocalPlayer) end)
    end)
end

local function IS_Unload()
    if not IS_Running then return end
    IS_Running = false
    IS_Config.AutoDribble = false
    IS_Config.CurveAssist = false
    IS_Roll.active = false
    IS_Shared.CurveResolve = nil
    GK.Enabled = false
    if GK.Loaded then GKReleaseAll() end
    IS_ToggleInfStamina(false)
    for _, connection in ipairs(IS_Connections) do
        pcall(function() connection:Disconnect() end)
    end
    IS_Connections = {}
    for _, restore in ipairs(IS_Shared.Restores) do pcall(restore) end
    IS_Shared.Restores = {}
    IS_Env.IS_HubCleanup = nil
    IS_Env.IS_Unload = nil
    IS_Notify("Illegal Soccer Hub", "Unloaded.", "Success", 3)
    task.delay(0.4, function() pcall(function() IS_Window:Destroy() end) end)
end

IS_Shared.CurveResolve = IS_CurveTarget
IS_LoadSlide()
IS_InstallCurveHook()
if IS_Slide.ready then
    IS_ConnectAttackWatch()
    IS_ConnectDodgeSignal()
end
GKConnectObservers()

IS_Track(IS_UserInput.InputBegan:Connect(function(input, processed)
    if not IS_Running or processed or not GK.Enabled then return end
    for _, key in ipairs({ Enum.KeyCode.E, Enum.KeyCode.Space, Enum.KeyCode.Q }) do
        if input.KeyCode == key then
            GKS.manualUntil = os.clock() + GKCfg.manualActionGrace
            GKS.allowPositioning = false
            GKStopMove()
            return
        end
    end
end))

IS_Track(IS_LocalPlayer.Idled:Connect(function()
    if not IS_Running or not IS_Config.AntiAFK then return end
    pcall(function()
        IS_VirtualUser:CaptureController()
        IS_VirtualUser:ClickButton2(Vector2.new())
    end)
end))

IS_Track(IS_RunService.RenderStepped:Connect(function()
    pcall(GKReapplyMove)
end))

IS_Track(IS_RunService.Heartbeat:Connect(function(dt)
    if not IS_Running then return end
    pcall(IS_CurveTick)
    pcall(IS_DribbleTick, false)
    pcall(GKTick, dt)
end))

IS_Window = IS_Eazy:CreateWindow({
    Name = "Illegal Soccer Hub",
    SubTitle = "by AkiraDev",
    Size = UDim2.fromOffset(580, 460),
    MinimizeKey = Enum.KeyCode.RightShift,
    ConfigId = "IS_Hub_v3",
    AutoLoad = true,
    NotifyPosition = "BottomRight",
    LoadingTitle = "Illegal Soccer Hub",
    LoadingSubtitle = "Loading Illegal Soccer Hub...",
    LoadingDuration = 1.2,
    Discord = { Enabled = false },
})

if type(IS_Window) ~= "table" or type(IS_Window.AddTab) ~= "function" then
    IS_Notify("Illegal Soccer Hub", "UI failed to open.", "Error", 8)
    return
end

local IS_Tabs = {
    Main = IS_Window:AddTab({ Title = "Main", Icon = "house" }),
    Striker = IS_Window:AddTab({ Title = "Striker", Icon = "target" }),
    Keeper = IS_Window:AddTab({ Title = "Goalkeeper", Icon = "shield" }),
    Server = IS_Window:AddTab({ Title = "Server", Icon = "globe" }),
    Settings = IS_Window:AddTab({ Title = "Settings", Icon = "settings" }),
    Credits = IS_Window:AddTab({ Title = "Credits", Icon = "info" }),
}

IS_Tabs.Main:AddSection({ Title = "about" })
IS_Tabs.Main:AddParagraph({
    Title = "Objective",
    Content = "Shooting, curve, dribble, goalkeeper and stamina for Illegal Soccer, focused on quality of life without breaking the game experience.",
})
IS_Tabs.Main:AddParagraph({
    Title = "Local & Security",
    Content = "This script is 100% Open Source and runs locally on your executor. The code is open to ensure total transparency, security, and community trust.",
})

IS_Tabs.Main:AddSection({ Title = "information" })
IS_Tabs.Main:AddParagraph({
    Title = "Version Info",
    Content = "Script: v" .. IS_Version .. "\nUI Library: Eazy UI " .. tostring(IS_UIVersion) .. "\nDeveloper: AkiraDev\nGitHub: github.com/akiradv",
})

IS_Tabs.Main:AddSection({ Title = "community" })
IS_Tabs.Main:AddButton({
    Title = "Join Discord",
    Description = "Copy the invite link to join the server",
    ButtonText = "Copy Link",
    Callback = function()
        local invite = "https://discord.gg/9VE4PXFDSg"
        if type(setclipboard) == "function" then
            setclipboard(invite)
            IS_Notify("Discord", "Invite link copied to clipboard!", "Success", 3)
        else
            IS_Notify("Discord", "Copy this link: " .. invite, "Info", 10)
        end
    end,
})

IS_Tabs.Main:AddSection({ Title = "utility" })
IS_Tabs.Main:AddToggle({
    Title = "Infinite Stamina",
    Description = "Unlimited sprint stamina",
    Flag = "IS_InfStamina",
    Default = IS_Config.InfStamina,
    Callback = function(state) IS_ToggleInfStamina(state) end,
})

IS_Tabs.Striker:AddSection({ Title = "shooting" })
IS_Tabs.Striker:AddToggle({
    Title = "Curved shots",
    Description = "Bends the ball at full strength when you shoot",
    Flag = "IS_CurveAssist",
    Default = IS_Config.CurveAssist,
    Callback = function(state)
        IS_Config.CurveAssist = state
        IS_Roll.active = false
        if state and not IS_InstallCurveHook() then
            IS_Config.CurveAssist = false
            if IS_Shared.CurveHooked then
                IS_Notify("Curved shots", "Rejoin once to refresh the curve hook.", "Error", 8)
            else
                IS_Notify("Curved shots", "Not available in this game build.", "Error", 6)
            end
        end
    end,
})
IS_Tabs.Striker:AddDropdown({
    Title = "Curve side",
    Description = "Which way the ball bends",
    Values = { "Right", "Left" },
    Default = IS_Config.CurveSide,
    Flag = "IS_CurveSide",
    Callback = function(value)
        IS_Config.CurveSide = value
        IS_Roll.active = false
    end,
})
IS_Tabs.Striker:AddToggle({
    Title = "Random side",
    Description = "Changes the curve side every shot",
    Flag = "IS_CurveRandomSide",
    Default = IS_Config.CurveRandomSide,
    Callback = function(state)
        IS_Config.CurveRandomSide = state
        IS_Roll.active = false
    end,
})
IS_Tabs.Striker:AddToggle({
    Title = "Random strength",
    Description = "Varies the bend between half and full strength",
    Flag = "IS_CurveRandomPower",
    Default = IS_Config.CurveRandomPower,
    Callback = function(state)
        IS_Config.CurveRandomPower = state
        IS_Roll.active = false
    end,
})

IS_Tabs.Striker:AddSection({ Title = "dribble" })
IS_Tabs.Striker:AddToggle({
    Title = "Auto Dribble",
    Description = "Dodges slide tackles and shots aimed at you",
    Flag = "IS_AutoDribble",
    Default = IS_Config.AutoDribble,
    Callback = function(state)
        if state and not IS_Slide.ready then
            IS_Config.AutoDribble = false
            IS_Notify("Auto Dribble", "Tackle module not found in this game build.", "Error", 6)
            return
        end
        IS_Config.AutoDribble = state
    end,
})
IS_Tabs.Striker:AddParagraph({
    Title = "Dribble cooldown",
    Content = "The game blocks Dribble for a few seconds after each use, so back to back threats can still land.",
})

IS_Tabs.Keeper:AddSection({ Title = "auto gk" })
IS_Tabs.Keeper:AddToggle({
    Title = "Auto GK",
    Description = "Plays goalkeeper for you: covers the angle, presses the shooter, jumps and dives for shots that would score. Only acts while you are the goalkeeper.",
    Flag = "IS_AutoGK",
    Default = false,
    Callback = function(state) GKSetEnabled(state) end,
})
IS_Tabs.Keeper:AddToggle({
    Title = "Manual movement first",
    Description = "While you hold a movement key the script hands control back to you and never moves the keeper",
    Flag = "IS_GKManualFirst",
    Default = true,
    Callback = function(state)
        GKCfg.manualFirst = state
        if state then
            GKS.manualMoveUntil = os.clock() + GKCfg.manualGrace
        end
    end,
})

IS_Tabs.Server:AddSection({ Title = "utility" })
IS_Tabs.Server:AddToggle({
    Title = "Anti-AFK",
    Description = "Prevents you from being kicked for being AFK",
    Flag = "IS_AntiAFK",
    Default = IS_Config.AntiAFK,
    Callback = function(state) IS_Config.AntiAFK = state end,
})

IS_Tabs.Server:AddSection({ Title = "server" })
IS_Tabs.Server:AddButton({
    Title = "Rejoin",
    Description = "Rejoins the same server you are in",
    ButtonText = "Rejoin",
    Callback = function()
        IS_Notify("Server", "Reconnecting to the same server...", "Info", 2)
        task.delay(IS_Tune.HopDelay, function()
            pcall(function() IS_TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, IS_LocalPlayer) end)
        end)
    end,
})
IS_Tabs.Server:AddButton({
    Title = "Server Hop",
    Description = "Joins a different public server",
    ButtonText = "Join",
    Callback = IS_ServerHop,
})

IS_Tabs.Settings:AddSection({ Title = "misc" })
IS_Tabs.Settings:AddButton({
    Title = "Unload",
    Description = "Stops every feature and closes the hub",
    ButtonText = "Unload",
    Callback = IS_Unload,
})
IS_Window:BuildConfigSection(IS_Tabs.Settings)

IS_Tabs.Credits:AddSection({ Title = "credits" })
IS_Tabs.Credits:AddParagraph({
    Title = "Development",
    Content = "Developer: AkiraDev\nGitHub: github.com/akiradv\nDiscord: discord.gg/9VE4PXFDSg\n\nUI Library: Eazy UI " .. tostring(IS_UIVersion) .. " by AkiraDev",
})

IS_Env.IS_HubCleanup = IS_Unload
IS_Env.IS_Unload = IS_Unload

if IS_Shared.CurveHooked and IS_Shared.CurveSchema ~= IS_CurveSchema then
    IS_Notify("Illegal Soccer Hub", "Rejoin once to refresh the curve hook.", "Warning", 8)
end

IS_Notify("Illegal Soccer Hub", "v" .. IS_Version .. " loaded successfully", "Success", 3)