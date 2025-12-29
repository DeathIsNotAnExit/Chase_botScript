-- Services
local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = nil
pcall(function()
    VirtualInputManager = game:GetService("VirtualInputManager")
end)
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

-- Config
local CONFIG = {
    activationKey = Enum.KeyCode.M,
    destroyKey = Enum.KeyCode.P,

    maxTargetDistance = 2000,
    targetUpdateInterval = 0.2,
    distanceWeight = 1.0,
    healthBias = 0.35,
    highlightTarget = true,

    approachClickDistance = 6,
    attackCooldown = 0.35,
    attackDelayMin = 0.25,
    attackDelayMax = 0.7,
    requireActiveForAttack = true,
    attackRemoteArg = 0,

    dynamicSpeedEnabled = false,
    speedMinMultiplier = 1.25,
    speedMaxMultiplier = 3.5,
    speedNearDistance = 12,
    speedFarDistance = 90,
    speedSmoothing = 0.45,
    baseWalkSpeed = 18,
    directChaseBoost = 1.2,

    pathUpdateInterval = 0.05,
    recomputeCooldown = 0.05,
    forceRecomputeCooldown = 0.02,
    pathMaxAge = 1.0,
    pathRecomputeTargetDistance = 8.0,
    pathRecomputeWindow = 4.0,
    pathRecomputeThreshold = 4,
    pathRecomputeDistanceEpsilon = 2.0,
    pathGroundHeight = 8.0,
    pathGroundDepth = 120.0,
    pathAdjustMaxDeltaY = 10.0,
    parkourEnabled = true,
    parkourSearchDistance = 120.0,
    parkourSearchStep = 6.0,
    parkourMaxCandidates = 10,
    parkourMinTargetOffset = 6.0,
    agentRadius = 2.0,
    agentHeight = 5.0,
    agentMaxSlope = 45,
    waypointSpacing = 3.0,
    groundProbeRadius = 1.4,
    groundProbeMinHits = 2,

    jumpMaxPower = 2500,
    jumpBasePower = 50,
    jumpPowerPerStud = 10,
    jumpHeightBuffer = 3.0,
    jumpCooldown = 0.35,
    jumpMinDistance = 4.0,
    jumpMaxDistance = 2000.0,
    jumpPathFallbackEnabled = true,
    jumpPathMaxDistance = 2000.0,
    jumpPathIgnoreArc = true,
    gapCheckDepth = 12.0,
    gapCheckSpacing = 3.0,

    stepHeight = 2.5,
    stepDistance = 4.0,

    raycastHeights = {1.5, 3.5, 5.5},
    sideOffsets = {0, 1.5, -1.5},
    obstacleRayLength = 8.0,

    terrainMaxSlope = 50,

    stuckProgressEpsilon = 0.5,
    stuckTime = 2.0,
    stuckJumpDelay = 2.0,
    stuckTweenDelay = 4.5,
    stuckHistorySize = 6,

    tweenDuration = 0.9,
    tweenMaxWaypoints = 4,
    tweenMaxDistance = 20.0,
    tweenCooldown = 3.0,

    directChaseLoSRange = 200,
    directJumpCutoffRatio = 1.35,
    directChaseCloseRange = 20.0,
    waypointTolerance = 5.0,
    movementLookahead = 4.0,
    followPredictionTime = 0.2,

    fallCheckDepth = 18.0,
    fallAvoidRadius = 12.0,
    fallRepeatLimit = 3,

    jumpArcSamples = 8,
    jumpArcRayRadius = 1.0,
    lineOfSightHeight = 3.0,
    directChaseLoSHeights = {1.5, 3.0},
    directChaseRayPadding = 0.2,

    sprintEnabled = true,
    sprintKey = Enum.KeyCode.LeftShift,
    sprintKeepAliveInterval = 1.5,
    sprintSticky = true,
    useDirectionalMove = false,

    debugDrawEnabled = true,
    debugLogEnabled = true,

    runAnimationId = "",
    useExistingAnimateTrack = true,
}

math.randomseed(os.clock() * 1000 % 1000000)

local GROUND_PROBE_RADIUS = CONFIG.groundProbeRadius or math.max(CONFIG.agentRadius * 0.6, 1)
local GROUND_PROBE_OFFSETS = {
    Vector3.new(0, 0, 0),
    Vector3.new(GROUND_PROBE_RADIUS, 0, 0),
    Vector3.new(-GROUND_PROBE_RADIUS, 0, 0),
    Vector3.new(0, 0, GROUND_PROBE_RADIUS),
    Vector3.new(0, 0, -GROUND_PROBE_RADIUS),
}

-- State
local localCharacter = nil
local localHumanoid = nil
local localHRP = nil

local currentTarget = nil
local targetHumanoid = nil
local targetHRP = nil

local currentPath = nil
local waypoints = nil
local currentWaypointIndex = 0
local currentPathGoal = nil
local lastPathTargetPos = nil
local usingSyntheticPath = false
local directJumpTarget = nil
local directJumpPower = nil
local directJumpExpire = 0
local parkourJumpTarget = nil
local parkourJumpPower = nil
local parkourJumpStart = nil
local parkourActive = false
local getGroundedPosition = nil
local canWalkDirectly = nil
local isBlockingInstance = nil
local hasGroundBelow = nil
local setSyntheticPath = nil
local clearParkourState = nil
local defaultWalkSpeed = nil
local defaultJumpPower = nil
local defaultJumpHeight = nil
local lastHumanoid = nil
local jumpPowerOverride = false
local lastJumpPowerOverrideTime = 0

local currentMode = "direct"
local movementMode = "normal"

local lastPathComputeTime = 0
local lastPathUpdate = 0
local lastMoveTime = 0
local lastJumpTime = 0
local lastAttackTime = 0
local nextAttackTime = 0
local attackPressActive = false
local attackRemote = nil
local lastAttackRemoteSearch = 0

local lastProgressTime = 0
local lastProgressDistance = math.huge
local stuckPointHistory = {}

local runTrack = nil
local isActuallyMoving = false

local isActive = false
local isDestroyed = false

local dynamicSpeed = 1.0

local pathBlockedConnection = nil
local activeTween = nil
local lastTweenTime = 0
local lastTargetUpdate = 0
local lastSprintKeepAlive = 0
local lastFallCheck = 0
local lastFallCheckY = nil
local avoidFallZones = {}
local targetHighlight = nil
local pathComputeId = 0
local lastPathRequestTime = 0
local lastPathRecomputeTime = 0
local lastPathRecomputeDistance = nil
local pathRecomputeCount = 0
local lastDirectCheck = 0
local debugParts = {}
local debugFolder = nil
local tweenRecomputePending = false
local logThrottle = {}
local inputBeganConnection = nil
local inputEndedConnection = nil
local heartbeatConnection = nil
local lastSpeedLogValue = nil
local lastSpeedLogTime = 0
local pathComputeInFlight = false
local pathComputeInFlightTime = 0

-- Utilities
local function isFiniteNumber(n)
    return typeof(n) == "number" and n == n and n > -math.huge and n < math.huge
end

local function isValidVector3(v)
    return typeof(v) == "Vector3" and isFiniteNumber(v.X) and isFiniteNumber(v.Y) and isFiniteNumber(v.Z)
end

local function safeUnit(v)
    if not isValidVector3(v) then
        return Vector3.new(0, 0, 0)
    end
    local mag = v.Magnitude
    if mag <= 1e-6 then
        return Vector3.new(0, 0, 0)
    end
    return v / mag
end

local function getSideVector(direction)
    local flat = Vector3.new(direction.X, 0, direction.Z)
    if flat.Magnitude < 0.05 then
        return Vector3.new(1, 0, 0)
    end
    return Vector3.new(-flat.Z, 0, flat.X).Unit
end

local function clamp(value, minValue, maxValue)
    if value < minValue then
        return minValue
    end
    if value > maxValue then
        return maxValue
    end
    return value
end

local function formatVector(value)
    if not isValidVector3(value) then
        return "(invalid)"
    end
    return string.format("(%.1f, %.1f, %.1f)", value.X, value.Y, value.Z)
end

local function now()
    return os.clock()
end

local function makeRayParams(ignoreList)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = ignoreList or {}
    params.IgnoreWater = false
    return params
end

local function makeMovementRayParams(ignoreList)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local ignore = {}
    if ignoreList then
        for _, inst in ipairs(ignoreList) do
            table.insert(ignore, inst)
        end
    end
    if localCharacter then
        table.insert(ignore, localCharacter)
    end
    if currentTarget then
        table.insert(ignore, currentTarget)
    end
    if debugFolder then
        table.insert(ignore, debugFolder)
    end
    params.FilterDescendantsInstances = ignore
    params.IgnoreWater = true
    pcall(function()
        params.RespectCanCollide = true
    end)
    return params
end

local function makeOverlapParams(ignoreList)
    local params = OverlapParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local ignore = {}
    if ignoreList then
        for _, inst in ipairs(ignoreList) do
            table.insert(ignore, inst)
        end
    end
    if localCharacter then
        table.insert(ignore, localCharacter)
    end
    if currentTarget then
        table.insert(ignore, currentTarget)
    end
    if debugFolder then
        table.insert(ignore, debugFolder)
    end
    params.FilterDescendantsInstances = ignore
    pcall(function()
        params.RespectCanCollide = true
    end)
    return params
end

local function raycast(origin, direction, ignoreList)
    if not isValidVector3(origin) or not isValidVector3(direction) then
        return nil
    end
    return Workspace:Raycast(origin, direction, makeRayParams(ignoreList))
end

local function raycastWithParams(origin, direction, params)
    if not isValidVector3(origin) or not isValidVector3(direction) then
        return nil
    end
    return Workspace:Raycast(origin, direction, params)
end

local function getKeyCodeValue(key)
    if typeof(key) == "EnumItem" then
        return key.Value
    end
    return key
end

local function isRobloxActive()
    if typeof(isrbxactive) == "function" then
        local ok, active = pcall(isrbxactive)
        if ok then
            return active
        end
    end
    return true
end

local function sendKeyEvent(isDown, keyCode)
    if VirtualInputManager then
        pcall(function()
            VirtualInputManager:SendKeyEvent(isDown, keyCode, false, game)
        end)
        return
    end
    if isDown then
        if typeof(keypress) == "function" then
            pcall(keypress, keyCode)
        elseif typeof(keyclick) == "function" then
            pcall(keyclick, keyCode)
        end
    else
        if typeof(keyrelease) == "function" then
            pcall(keyrelease, keyCode)
        end
    end
end

local function logInfo(message)
    print("[ChaseBot] " .. message)
end

local function logDebug(message)
    print("[ChaseBot][DEBUG] " .. message)
end

local function logWarn(message)
    warn("[ChaseBot][WARN] " .. message)
end

local function logError(message)
    warn("[ChaseBot][ERROR] " .. message)
end

local function debugLog(key, message, interval)
    if not CONFIG.debugLogEnabled then
        return
    end
    local timeNow = now()
    local lastTime = logThrottle[key] or 0
    local throttle = interval or 1
    if timeNow - lastTime >= throttle then
        logThrottle[key] = timeNow
        logDebug(message)
    end
end

local function safeCall(label, func)
    local ok, err = pcall(func)
    if not ok then
        logWarn("Input error (" .. label .. "): " .. tostring(err))
    end
    return ok
end

local function resolveAttackRemote()
    if attackRemote and attackRemote.Parent then
        return attackRemote
    end
    local timeNow = now()
    if timeNow - lastAttackRemoteSearch < 1.5 then
        return nil
    end
    lastAttackRemoteSearch = timeNow
    if not LocalPlayer then
        return nil
    end
    local direct = LocalPlayer:FindFirstChild("RemoteFunction")
    if direct and direct:IsA("RemoteFunction") then
        attackRemote = direct
        return attackRemote
    end
    local gui = LocalPlayer:FindFirstChild("PlayerGui")
    if gui then
        local round = gui:FindFirstChild("Round")
        local gameFolder = round and round:FindFirstChild("Game")
        local nested = gameFolder and gameFolder:FindFirstChild("RemoteFunction")
        if nested and nested:IsA("RemoteFunction") then
            attackRemote = nested
            return attackRemote
        end
    end
    return nil
end

local function getAttackDelay()
    local minDelay = math.max(CONFIG.attackDelayMin or 0, 0)
    local maxDelay = math.max(CONFIG.attackDelayMax or minDelay, minDelay)
    if maxDelay <= 0 then
        return 0
    end
    return minDelay + math.random() * (maxDelay - minDelay)
end

local function scheduleNextAttack(timeNow)
    local cooldown = CONFIG.attackCooldown or 0
    nextAttackTime = timeNow + cooldown + getAttackDelay()
end

local function performAttackClick()
    if CONFIG.requireActiveForAttack and typeof(isrbxactive) == "function" then
        local ok, active = pcall(isrbxactive)
        if ok and not active then
            return false
        end
    end
    if attackPressActive then
        return false
    end
    local remote = resolveAttackRemote()
    if not remote then
        debugLog("attack-remote", "Attack RemoteFunction not found", 2)
        return false
    end
    attackPressActive = true
    task.spawn(function()
        safeCall("attack-remote", function()
            remote:InvokeServer(CONFIG.attackRemoteArg)
        end)
        attackPressActive = false
    end)
    return true
end

local function attackIfClose(targetPos)
    if not localHRP or not targetPos then
        return
    end
    if (localHRP.Position - targetPos).Magnitude > CONFIG.approachClickDistance then
        return
    end
    local timeNow = now()
    if timeNow < nextAttackTime then
        return
    end
    if performAttackClick() then
        lastAttackTime = timeNow
        scheduleNextAttack(timeNow)
    else
        scheduleNextAttack(timeNow)
        debugLog("attack-fail", "Attack failed; no click method", 2)
    end
end

local function clearDebugParts()
    if #debugParts == 0 then
        return
    end
    for _, part in ipairs(debugParts) do
        pcall(function()
            part:Destroy()
        end)
    end
    debugParts = {}
end

local function ensureDebugFolder()
    if debugFolder and debugFolder.Parent then
        return debugFolder
    end
    local folder = Instance.new("Folder")
    folder.Name = "ChaseBotDebug"
    folder.Parent = Workspace
    debugFolder = folder
    return folder
end

local function createDebugPart(position, color, size, shape)
    local part = Instance.new("Part")
    part.Anchored = true
    part.CanCollide = false
    part.Material = Enum.Material.Neon
    part.Color = color
    part.Size = size
    part.Transparency = 0.35
    if shape then
        part.Shape = shape
    end
    part.CFrame = CFrame.new(position)
    part.Parent = ensureDebugFolder()
    table.insert(debugParts, part)
    return part
end

local function drawPathDebug(pathPoints, success, endPos)
    if not CONFIG.debugDrawEnabled then
        clearDebugParts()
        return
    end
    clearDebugParts()
    if not success then
        if endPos and isValidVector3(endPos) then
            createDebugPart(endPos, Color3.fromRGB(255, 60, 60), Vector3.new(0.8, 0.8, 0.8), Enum.PartType.Ball)
        end
        return
    end
    if not pathPoints or #pathPoints == 0 then
        return
    end

    local folder = ensureDebugFolder()
    for i = 1, #pathPoints do
        local wp = pathPoints[i]
        if wp and wp.Position then
            createDebugPart(wp.Position, Color3.fromRGB(130, 255, 130), Vector3.new(0.5, 0.5, 0.5), Enum.PartType.Ball)
            local nextWp = pathPoints[i + 1]
            if nextWp and nextWp.Position then
                local startPos = wp.Position
                local endPos = nextWp.Position
                local dir = endPos - startPos
                local length = dir.Magnitude
                if length > 0.1 then
                    local line = Instance.new("Part")
                    line.Anchored = true
                    line.CanCollide = false
                    line.Material = Enum.Material.Neon
                    line.Color = Color3.fromRGB(0, 110, 0)
                    line.Size = Vector3.new(0.2, 0.2, length)
                    line.Transparency = 0.4
                    line.CFrame = CFrame.new(startPos + dir / 2, endPos)
                    line.Parent = folder
                    table.insert(debugParts, line)
                end
            end
        end
    end
end

-- Targeting
local function getLocalCharacter()
    return LocalPlayer and LocalPlayer.Character or nil
end

local function refreshLocalReferences()
    local character = getLocalCharacter()
    if character ~= localCharacter then
        localCharacter = character
        localHumanoid = nil
        localHRP = nil
    end
    if localCharacter then
        if not localHumanoid or not localHumanoid.Parent then
            localHumanoid = localCharacter:FindFirstChildOfClass("Humanoid")
        end
        if not localHRP or not localHRP.Parent then
            localHRP = localCharacter:FindFirstChild("HumanoidRootPart")
        end
    end
    if localHumanoid then
        if localHumanoid ~= lastHumanoid then
            lastHumanoid = localHumanoid
            defaultWalkSpeed = localHumanoid.WalkSpeed
            defaultJumpPower = localHumanoid.JumpPower
            defaultJumpHeight = localHumanoid.JumpHeight
            jumpPowerOverride = false
            lastJumpPowerOverrideTime = 0
        end
        pcall(function()
            localHumanoid.AutoRotate = true
        end)
    end
end

local function ensureTargetHighlight()
    if not CONFIG.highlightTarget then
        if targetHighlight then
            targetHighlight:Destroy()
            targetHighlight = nil
        end
        return
    end
    if not targetHighlight then
        local hl = Instance.new("Highlight")
        hl.Name = "ChaseBotTargetHighlight"
        hl.FillColor = Color3.fromRGB(255, 80, 80)
        hl.OutlineColor = Color3.fromRGB(255, 255, 255)
        hl.FillTransparency = 0.5
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        targetHighlight = hl
    end
end

local function setTargetHighlight(model)
    if not CONFIG.highlightTarget then
        if targetHighlight then
            targetHighlight.Adornee = nil
        end
        return
    end
    ensureTargetHighlight()
    if targetHighlight then
        targetHighlight.Adornee = model
        targetHighlight.Parent = model and Workspace or nil
    end
end

local function isValidTargetModel(model)
    return model and model:IsA("Model") and model ~= localCharacter
end

local function getTargetComponents(model)
    if not isValidTargetModel(model) then
        return nil, nil
    end
    local hum = model:FindFirstChildOfClass("Humanoid")
    local hrp = model:FindFirstChild("HumanoidRootPart")
    if not hum or not hrp or hum.Health <= 0 then
        return nil, nil
    end
    return hum, hrp
end

local function computeTargetScore(hum, hrp)
    if not localHRP or not hrp then
        return math.huge, math.huge
    end
    local distance = (localHRP.Position - hrp.Position).Magnitude
    if distance > CONFIG.maxTargetDistance then
        return math.huge, distance
    end
    local healthFrac = 1.0
    local maxHealth = hum and hum.MaxHealth or 0
    if isFiniteNumber(maxHealth) and maxHealth > 0 then
        healthFrac = clamp(hum.Health / maxHealth, 0, 1)
    end
    local healthBiasFactor = (1 - healthFrac) * CONFIG.healthBias
    local score = distance * CONFIG.distanceWeight * (1 - healthBiasFactor)
    return score, distance
end

local function setCurrentTarget(model)
    currentTarget = model
    targetHumanoid = nil
    targetHRP = nil
    if currentTarget then
        targetHumanoid = currentTarget:FindFirstChildOfClass("Humanoid")
        targetHRP = currentTarget:FindFirstChild("HumanoidRootPart")
    end
    currentPath = nil
    waypoints = nil
    currentWaypointIndex = 0
    currentPathGoal = nil
    lastPathTargetPos = nil
    usingSyntheticPath = false
    directJumpTarget = nil
    directJumpPower = nil
    directJumpExpire = 0
    clearParkourState()
    nextAttackTime = 0
    attackPressActive = false
    lastProgressTime = now()
    lastProgressDistance = math.huge
    stuckPointHistory = {}
    setTargetHighlight(currentTarget)
end

local function updateTarget()
    if isDestroyed or not isActive then
        return
    end
    refreshLocalReferences()
    if not localHRP or not localHumanoid or localHumanoid.Health <= 0 then
        if currentTarget then
            setCurrentTarget(nil)
        end
        return
    end
    local timeNow = now()
    if timeNow - lastTargetUpdate < CONFIG.targetUpdateInterval then
        return
    end
    lastTargetUpdate = timeNow

    local bestModel = nil
    local bestScore = math.huge
    local folder = Workspace:FindFirstChild("Players")
    if folder then
        for _, model in ipairs(folder:GetChildren()) do
            if isValidTargetModel(model) then
                local hum, hrp = getTargetComponents(model)
                if hum and hrp then
                    local score = computeTargetScore(hum, hrp)
                    if score < bestScore then
                        bestScore = score
                        bestModel = model
                    end
                end
            end
        end
    end
    if not bestModel then
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer then
                local character = player.Character
                if character and isValidTargetModel(character) then
                    local hum, hrp = getTargetComponents(character)
                    if hum and hrp then
                        local score = computeTargetScore(hum, hrp)
                        if score < bestScore then
                            bestScore = score
                            bestModel = character
                        end
                    end
                end
            end
        end
    end

    if not bestModel then
        if currentTarget then
            setCurrentTarget(nil)
        end
        debugLog("target-none", "No valid target found", 2)
        return
    end

    if bestModel ~= currentTarget then
        setCurrentTarget(bestModel)
        debugLog("target-set", "Target set: " .. tostring(bestModel.Name), 1.5)
    else
        if currentTarget then
            targetHumanoid, targetHRP = getTargetComponents(currentTarget)
            if not targetHumanoid or not targetHRP then
                setCurrentTarget(nil)
                debugLog("target-lost", "Target lost", 1.5)
            end
        end
    end
end

-- Animation
local lastAnimPosition = nil
local lastAnimTime = 0

local function getAnimator()
    if not localHumanoid then
        return nil
    end
    local animator = localHumanoid:FindFirstChildOfClass("Animator")
    if not animator then
        animator = Instance.new("Animator")
        animator.Parent = localHumanoid
    end
    return animator
end

local function findExistingAnimateTrack()
    if not localHumanoid or not CONFIG.useExistingAnimateTrack then
        return nil
    end
    local animator = localHumanoid:FindFirstChildOfClass("Animator")
    if animator then
        local ok, tracks = pcall(function()
            return animator:GetPlayingAnimationTracks()
        end)
        if ok and tracks then
            for _, track in ipairs(tracks) do
                local name = string.lower(track.Name or "")
                if name == "run" or name == "walk" then
                    return track
                end
            end
        end
    end
    local animate = localCharacter and localCharacter:FindFirstChild("Animate")
    if animate then
        local animObj = nil
        local anims = animate:FindFirstChild("Anims")
        if anims then
            local defaultFolder = anims:FindFirstChild("Default")
            if defaultFolder then
                animObj = defaultFolder:FindFirstChild("Run") or defaultFolder:FindFirstChild("Walk")
            end
        end
        if not animObj then
            animObj = animate:FindFirstChild("run") or animate:FindFirstChild("Run")
                or animate:FindFirstChild("walk") or animate:FindFirstChild("Walk")
        end
        if animObj and animObj:IsA("Animation") then
            local animatorInstance = getAnimator()
            if animatorInstance then
                local ok, track = pcall(function()
                    return animatorInstance:LoadAnimation(animObj)
                end)
                if ok then
                    return track
                end
            end
        end
    end
    return nil
end

local function loadRunTrack()
    if runTrack and runTrack.Parent then
        return runTrack
    end
    local existing = findExistingAnimateTrack()
    if existing then
        runTrack = existing
        return runTrack
    end
    if not CONFIG.runAnimationId or CONFIG.runAnimationId == "" then
        runTrack = nil
        return nil
    end
    local animator = getAnimator()
    if not animator then
        return nil
    end
    local animation = Instance.new("Animation")
    animation.Name = "ChaseBotRunAnimation"
    animation.AnimationId = CONFIG.runAnimationId
    local ok, track = pcall(function()
        return animator:LoadAnimation(animation)
    end)
    if ok and track then
        track.Priority = Enum.AnimationPriority.Movement
        track.Looped = true
        runTrack = track
        return runTrack
    end
    return nil
end

local function updateRunAnimation()
    if movementMode == "tween" or not localHRP then
        if runTrack and runTrack.IsPlaying then
            pcall(function()
                runTrack:Stop(0.1)
            end)
        end
        isActuallyMoving = false
        return
    end

    local currentPos = localHRP.Position
    if not isValidVector3(currentPos) then
        return
    end
    local timeNow = now()
    if not lastAnimPosition then
        lastAnimPosition = currentPos
        lastAnimTime = timeNow
        return
    end
    local dt = math.max(timeNow - lastAnimTime, 1 / 60)
    local speed = (currentPos - lastAnimPosition).Magnitude / dt
    lastAnimPosition = currentPos
    lastAnimTime = timeNow

    local moving = speed > 0.1
    isActuallyMoving = moving
    if moving then
        local track = loadRunTrack()
        if track and not track.IsPlaying then
            pcall(function()
                track:Play(0.1, 1, 1)
            end)
        end
    else
        if runTrack and runTrack.IsPlaying then
            pcall(function()
                runTrack:Stop(0.1)
            end)
        end
    end
end

-- Movement primitives
local function stopActiveTween()
    if activeTween then
        pcall(function()
            activeTween:Cancel()
        end)
        activeTween = nil
    end
end

local function setMovementMode(mode)
    if movementMode == mode then
        return
    end
    local previousMode = movementMode
    movementMode = mode
    if movementMode == "normal" then
        stopActiveTween()
        if previousMode == "tween" then
            tweenRecomputePending = true
        end
    end
end

local function moveToPosition(position)
    if movementMode ~= "normal" then
        return
    end
    if not localHumanoid or not localHRP then
        return
    end
    if not isValidVector3(position) then
        return
    end
    if CONFIG.useDirectionalMove then
        local delta = position - localHRP.Position
        local flat = Vector3.new(delta.X, 0, delta.Z)
        if flat.Magnitude < 0.05 then
            localHumanoid:Move(Vector3.new(0, 0, 0), false)
        else
            localHumanoid:Move(flat.Unit, false)
        end
    else
        localHumanoid:MoveTo(position)
    end
    lastMoveTime = now()
end

local function buildTweenWaypoints()
    if not localHRP then
        return nil
    end
    if not waypoints or #waypoints == 0 then
        return nil
    end
    local points = {}
    local startIndex = math.max(currentWaypointIndex, 1)
    local maxCount = math.min(CONFIG.tweenMaxWaypoints, #waypoints - startIndex + 1)
    local totalDistance = 0
    local lastPos = localHRP.Position
    for i = 0, maxCount - 1 do
        local wp = waypoints[startIndex + i]
        if wp and wp.Position then
            local pos = wp.Position
            local segment = (pos - lastPos).Magnitude
            totalDistance = totalDistance + segment
            if totalDistance > CONFIG.tweenMaxDistance then
                break
            end
            table.insert(points, pos)
            lastPos = pos
        end
    end
    if #points == 0 then
        return nil
    end
    return points
end

local function startTweenMovement()
    if movementMode == "tween" then
        return
    end
    local timeNow = now()
    if timeNow - lastTweenTime < CONFIG.tweenCooldown then
        return
    end
    if not localHRP then
        return
    end
    local points = buildTweenWaypoints()
    if not points then
        return
    end

    lastTweenTime = timeNow
    setMovementMode("tween")
    stopActiveTween()

    local totalSegments = #points
    local currentIndex = 1

    local function tweenNext()
        if movementMode ~= "tween" or not localHRP then
            setMovementMode("normal")
            return
        end
        local targetPos = points[currentIndex]
        if not targetPos then
            setMovementMode("normal")
            return
        end
        local duration = CONFIG.tweenDuration / totalSegments
        local info = TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
        activeTween = TweenService:Create(localHRP, info, {CFrame = CFrame.new(targetPos)})
        activeTween:Play()
        local completedConn = nil
        completedConn = activeTween.Completed:Connect(function()
            if completedConn then
                completedConn:Disconnect()
                completedConn = nil
            end
            currentIndex = currentIndex + 1
            if currentIndex > totalSegments then
                setMovementMode("normal")
                return
            end
            tweenNext()
        end)
    end

    tweenNext()
end

-- Jump logic
local function setJumpPower(power)
    if not localHumanoid then
        return
    end
    if defaultJumpPower == nil then
        defaultJumpPower = localHumanoid.JumpPower
        defaultJumpHeight = localHumanoid.JumpHeight
    end
    if localHumanoid.UseJumpPower == false then
        localHumanoid.JumpHeight = clamp(power * 0.2, 0, CONFIG.jumpMaxPower * 0.2)
    else
        localHumanoid.JumpPower = clamp(power, 0, CONFIG.jumpMaxPower)
    end
    jumpPowerOverride = true
    lastJumpPowerOverrideTime = now()
end

local function performJump(power)
    local timeNow = now()
    if timeNow - lastJumpTime < CONFIG.jumpCooldown then
        return false
    end
    lastJumpTime = timeNow
    if power then
        setJumpPower(power)
    end
    if localHumanoid then
        localHumanoid.Jump = true
        return true
    end
    return false
end

local function estimateRequiredJumpPower(verticalDelta)
    local basePower = CONFIG.jumpBasePower or 50
    local perStud = CONFIG.jumpPowerPerStud or 8
    if verticalDelta <= 0 then
        return basePower
    end
    local extra = verticalDelta * perStud
    return clamp(basePower + extra, basePower, CONFIG.jumpMaxPower)
end

local function getJumpArcPoint(startPos, endPos, t, apexHeight)
    local flatStart = Vector3.new(startPos.X, 0, startPos.Z)
    local flatEnd = Vector3.new(endPos.X, 0, endPos.Z)
    local flat = flatStart:Lerp(flatEnd, t)
    local y = startPos.Y + (endPos.Y - startPos.Y) * t
    local heightOffset = 4 * apexHeight * t * (1 - t)
    return Vector3.new(flat.X, y + heightOffset, flat.Z)
end

local function isJumpArcClear(startPos, endPos, apexHeight, ignoreList)
    if not isValidVector3(startPos) or not isValidVector3(endPos) then
        return false
    end
    local params = makeRayParams(ignoreList)
    local flatDir = Vector3.new(endPos.X - startPos.X, 0, endPos.Z - startPos.Z)
    local right = Vector3.new(0, 0, 0)
    if flatDir.Magnitude > 0.01 then
        local dirUnit = flatDir.Unit
        right = Vector3.new(-dirUnit.Z, 0, dirUnit.X) * CONFIG.jumpArcRayRadius
    end
    local offsets = {Vector3.new(0, 0, 0)}
    if right.Magnitude > 0 then
        table.insert(offsets, right)
        table.insert(offsets, -right)
    end

    local prevPoint = startPos
    for i = 1, CONFIG.jumpArcSamples do
        local t = i / (CONFIG.jumpArcSamples + 1)
        local arcPoint = getJumpArcPoint(startPos, endPos, t, apexHeight)
        for _, offset in ipairs(offsets) do
            local from = prevPoint + offset
            local to = arcPoint + offset
            local hit = raycastWithParams(from, to - from, params)
            if hit then
                return false
            end
        end
        prevPoint = arcPoint
    end
    for _, offset in ipairs(offsets) do
        local from = prevPoint + offset
        local to = endPos + offset
        local hit = raycastWithParams(from, to - from, params)
        if hit then
            return false
        end
    end
    return true
end

local function isJumpFeasible(startPos, endPos)
    if not isValidVector3(startPos) or not isValidVector3(endPos) then
        return false, nil
    end
    local delta = endPos - startPos
    local horizontal = Vector3.new(delta.X, 0, delta.Z).Magnitude
    local vertical = delta.Y
    if horizontal > CONFIG.jumpMaxDistance then
        return false, nil
    end
    if horizontal < CONFIG.jumpMinDistance and vertical < CONFIG.stepHeight then
        return false, nil
    end
    local requiredPower = estimateRequiredJumpPower(vertical + CONFIG.jumpHeightBuffer)
    local apexHeight = math.max(3, vertical + CONFIG.jumpHeightBuffer)
    local ignoreList = {localCharacter}
    if not isJumpArcClear(startPos, endPos, apexHeight, ignoreList) then
        return false, nil
    end
    return true, requiredPower
end

local function isJumpFeasibleLoose(startPos, endPos)
    if not isValidVector3(startPos) or not isValidVector3(endPos) then
        return false, nil
    end
    local delta = endPos - startPos
    local horizontal = Vector3.new(delta.X, 0, delta.Z).Magnitude
    local vertical = delta.Y
    if horizontal > CONFIG.jumpMaxDistance then
        return false, nil
    end
    if horizontal < CONFIG.jumpMinDistance and vertical < CONFIG.stepHeight then
        return false, nil
    end
    local requiredPower = estimateRequiredJumpPower(vertical + CONFIG.jumpHeightBuffer)
    if CONFIG.jumpPathIgnoreArc then
        return true, requiredPower
    end
    local apexHeight = math.max(3, vertical + CONFIG.jumpHeightBuffer)
    local ignoreList = {localCharacter}
    if not isJumpArcClear(startPos, endPos, apexHeight, ignoreList) then
        return false, nil
    end
    return true, requiredPower
end

local function buildJumpFallbackPath(startPos, endPos)
    if not CONFIG.jumpPathFallbackEnabled then
        return nil
    end
    if not isValidVector3(startPos) or not isValidVector3(endPos) then
        return nil
    end
    local delta = endPos - startPos
    local horizontal = Vector3.new(delta.X, 0, delta.Z).Magnitude
    if horizontal > CONFIG.jumpPathMaxDistance then
        return nil
    end
    if not CONFIG.jumpPathIgnoreArc then
        local apexHeight = math.max(3, delta.Y + CONFIG.jumpHeightBuffer)
        if not isJumpArcClear(startPos, endPos, apexHeight, {localCharacter}) then
            return nil
        end
    end
    return {
        {Position = startPos, Action = Enum.PathWaypointAction.Walk},
        {Position = endPos, Action = Enum.PathWaypointAction.Jump},
    }
end

local function tryDirectJumpTo(targetPosition)
    if not localHRP then
        return false
    end
    local ok, requiredPower = isJumpFeasible(localHRP.Position, targetPosition)
    if ok then
        performJump(requiredPower)
        return true
    end
    return false
end

local function findJumpLanding(startPos, targetPos)
    if not isValidVector3(startPos) or not isValidVector3(targetPos) then
        return nil, nil
    end
    local delta = targetPos - startPos
    local flat = Vector3.new(delta.X, 0, delta.Z)
    local distance = flat.Magnitude
    if distance < CONFIG.jumpMinDistance then
        return nil, nil
    end
    local maxDistance = math.min(distance, CONFIG.jumpMaxDistance)
    if maxDistance < CONFIG.jumpMinDistance then
        return nil, nil
    end
    local dir = flat.Unit
    local step = math.max(CONFIG.waypointSpacing * 2, 6)
    for d = maxDistance, CONFIG.jumpMinDistance, -step do
        local candidate = startPos + dir * d
        local grounded = getGroundedPosition(candidate, CONFIG.pathGroundHeight, CONFIG.pathGroundDepth)
        local ok, power = isJumpFeasible(startPos, grounded)
        if ok then
            local remaining = (targetPos - grounded).Magnitude
            if remaining <= CONFIG.jumpMinDistance or canWalkDirectly(grounded, targetPos) then
                return grounded, power
            end
        end
    end
    return nil, nil
end

local function evaluateCutoffJump(pathLength, directDistance)
    if pathLength <= 0 or directDistance <= 0 then
        return false
    end
    return pathLength / directDistance >= CONFIG.directJumpCutoffRatio
end

-- Obstacle and terrain checks
local function buildObstacleCheckOrigins(basePosition)
    local origins = {}
    local forward = localHRP and localHRP.CFrame.LookVector or Vector3.new(0, 0, -1)
    local right = localHRP and localHRP.CFrame.RightVector or Vector3.new(1, 0, 0)
    for _, height in ipairs(CONFIG.raycastHeights) do
        for _, offset in ipairs(CONFIG.sideOffsets) do
            local origin = basePosition + Vector3.new(0, height, 0) + right * offset
            table.insert(origins, {origin = origin, dir = forward})
        end
    end
    return origins
end

local function getObstacleHit(distance)
    if not localHRP then
        return nil
    end
    local params = makeMovementRayParams()
    local origins = buildObstacleCheckOrigins(localHRP.Position)
    for _, entry in ipairs(origins) do
        local result = raycastWithParams(entry.origin, entry.dir * distance, params)
        if result and result.Instance and isBlockingInstance(result.Instance) then
            return result
        end
    end
    return nil
end

local function isObstacleAhead(distance)
    return getObstacleHit(distance) ~= nil
end

local function getSurfaceSlopeDegrees(normal)
    local up = Vector3.new(0, 1, 0)
    local dot = clamp(normal:Dot(up), -1, 1)
    return math.deg(math.acos(dot))
end

isBlockingInstance = function(instance)
    if not instance then
        return false
    end
    if instance:IsA("Terrain") then
        return true
    end
    if instance:IsA("BasePart") and instance.CanCollide then
        return true
    end
    return false
end

local function getGroundHitRaw(position, depth)
    if not isValidVector3(position) then
        return nil
    end
    local params = makeMovementRayParams()
    local origin = position + Vector3.new(0, 6, 0)
    return raycastWithParams(origin, Vector3.new(0, -depth, 0), params)
end

local function getMaxSlopeBetween(fromPos, toPos)
    if not isValidVector3(fromPos) or not isValidVector3(toPos) then
        return 0
    end
    local direction = toPos - fromPos
    local distance = direction.Magnitude
    if distance < CONFIG.gapCheckSpacing then
        return 0
    end
    local steps = math.floor(distance / CONFIG.gapCheckSpacing)
    if steps <= 0 then
        return 0
    end
    local dirUnit = direction.Unit
    local maxSlope = 0
    for i = 1, steps do
        local sample = fromPos + dirUnit * (i * CONFIG.gapCheckSpacing)
        local hit = getGroundHitRaw(sample, CONFIG.gapCheckDepth + 6)
        if hit and isBlockingInstance(hit.Instance) then
            local slope = getSurfaceSlopeDegrees(hit.Normal)
            if slope > maxSlope then
                maxSlope = slope
            end
        end
    end
    return maxSlope
end

local function isSegmentBlocked(fromPos, toPos)
    if not isValidVector3(fromPos) or not isValidVector3(toPos) then
        return true
    end
    local direction = toPos - fromPos
    if direction.Magnitude < 0.1 then
        return false
    end
    local params = makeMovementRayParams()
    local side = getSideVector(direction)
    for _, sideOffset in ipairs(CONFIG.sideOffsets) do
        for _, height in ipairs(CONFIG.raycastHeights) do
            local origin = fromPos + side * sideOffset + Vector3.new(0, height, 0)
            local result = raycastWithParams(origin, direction, params)
            if result and isBlockingInstance(result.Instance) then
                return true
            end
        end
    end
    return false
end

local function isGapBetween(fromPos, toPos)
    if not isValidVector3(fromPos) or not isValidVector3(toPos) then
        return true
    end
    local direction = toPos - fromPos
    local distance = direction.Magnitude
    if distance < CONFIG.gapCheckSpacing then
        return false
    end
    local steps = math.floor(distance / CONFIG.gapCheckSpacing)
    if steps <= 0 then
        return false
    end
    local dirUnit = direction.Unit
    for i = 1, steps do
        local sample = fromPos + dirUnit * (i * CONFIG.gapCheckSpacing)
        if not hasGroundBelow(sample, CONFIG.gapCheckDepth) then
            return true
        end
    end
    return false
end

local function isCorridorBlocked(fromPos, toPos)
    if not isValidVector3(fromPos) or not isValidVector3(toPos) then
        return true
    end
    local direction = toPos - fromPos
    local distance = direction.Magnitude
    if distance < 0.1 then
        return false
    end
    local radius = CONFIG.agentRadius or 2
    if localHRP and localHRP.Size then
        radius = math.max(radius, math.max(localHRP.Size.X, localHRP.Size.Z) * 0.5)
    end
    local baseStep = math.max(CONFIG.gapCheckSpacing or 3, radius)
    local samples = clamp(math.floor(distance / baseStep), 1, 12)
    local step = distance / samples
    local halfWidth = math.max(radius, 1) * 1.05
    local height = math.max(CONFIG.agentHeight or 5, 4)
    local dirUnit = direction.Unit
    local params = makeOverlapParams()
    local boxDepth = step + halfWidth * 2
    for i = 0, samples do
        local pos = fromPos + dirUnit * (i * step)
        local center = pos
        local cf = CFrame.new(center, center + dirUnit)
        local size = Vector3.new(halfWidth * 2, height, boxDepth)
        local parts = Workspace:GetPartBoundsInBox(cf, size, params)
        for _, part in ipairs(parts) do
            if isBlockingInstance(part) then
                return true
            end
        end
    end
    return false
end

canWalkDirectly = function(fromPos, toPos)
    if not isValidVector3(fromPos) or not isValidVector3(toPos) then
        return false
    end
    if isSegmentBlocked(fromPos, toPos) then
        return false
    end
    if isGapBetween(fromPos, toPos) then
        return false
    end
    if isCorridorBlocked(fromPos, toPos) then
        return false
    end
    return true
end

local function getGroundBelow(position, depth)
    if not isValidVector3(position) then
        return nil
    end
    local origin = position + Vector3.new(0, 2, 0)
    local params = makeMovementRayParams()
    local result = raycastWithParams(origin, Vector3.new(0, -depth, 0), params)
    if result then
        return result
    end
    return nil
end

local function isSlopeWalkable(normal, maxSlope)
    if not normal then
        return false
    end
    local slope = getSurfaceSlopeDegrees(normal)
    local limit = maxSlope or CONFIG.terrainMaxSlope
    return slope <= limit
end

local function isWalkableGroundHit(result)
    if not result or not result.Instance then
        return false
    end
    if not isBlockingInstance(result.Instance) then
        return false
    end
    local maxSlope = CONFIG.agentMaxSlope or CONFIG.terrainMaxSlope
    if result.Instance:IsA("Terrain") then
        maxSlope = math.min(maxSlope, CONFIG.terrainMaxSlope)
    end
    return isSlopeWalkable(result.Normal, maxSlope)
end

local function getGroundHit(position, depth)
    if not isValidVector3(position) then
        return nil
    end
    local params = makeMovementRayParams()
    local origin = position + Vector3.new(0, CONFIG.pathGroundHeight, 0)
    local result = raycastWithParams(origin, Vector3.new(0, -depth, 0), params)
    if result and isWalkableGroundHit(result) then
        return result
    end
    return nil
end

local function isWaypointWalkable(waypoint)
    if not waypoint or not isValidVector3(waypoint.Position) then
        return false
    end
    local hit = getGroundHit(waypoint.Position, CONFIG.pathGroundDepth + 6)
    if not hit or not hit.Position or not isValidVector3(hit.Position) then
        return false
    end
    if math.abs(waypoint.Position.Y - hit.Position.Y) > (CONFIG.pathGroundHeight + 2) then
        return false
    end
    local groundInstance = hit.Instance
    local radius = CONFIG.agentRadius or 2
    if localHRP and localHRP.Size then
        radius = math.max(radius, math.max(localHRP.Size.X, localHRP.Size.Z) * 0.5)
    end
    local probeRadius = math.max(radius * 0.35, 0.5)
    local center = waypoint.Position + Vector3.new(0, 1, 0)
    local size = Vector3.new(probeRadius * 2, 2, probeRadius * 2)
    local parts = Workspace:GetPartBoundsInBox(CFrame.new(center), size, makeOverlapParams())
    for _, part in ipairs(parts) do
        if isBlockingInstance(part) and part ~= groundInstance then
            if part:IsA("BasePart") then
                local localPos = part.CFrame:PointToObjectSpace(waypoint.Position)
                local half = part.Size * 0.5
                local margin = 0.05
                if math.abs(localPos.X) <= half.X - margin
                    and math.abs(localPos.Y) <= half.Y - margin
                    and math.abs(localPos.Z) <= half.Z - margin
                then
                    return false
                end
            else
                return false
            end
        end
    end
    return true
end

local function isWithinAdjustLimit(position)
    if not isValidVector3(position) then
        return false
    end
    if localHRP and isValidVector3(localHRP.Position) then
        return math.abs(position.Y - localHRP.Position.Y) <= CONFIG.pathAdjustMaxDeltaY
    end
    return true
end

local function getAdjustedWaypointPosition(position)
    if not isValidVector3(position) then
        return nil
    end
    local hit = getGroundHit(position, CONFIG.pathGroundDepth + 6)
    if not hit or not hit.Position then
        return nil
    end
    local adjusted = hit.Position + Vector3.new(0, 1.5, 0)
    if not isWithinAdjustLimit(adjusted) then
        return nil
    end
    return adjusted
end

local function sanitizeWaypoints(pathPoints)
    if not pathPoints or #pathPoints == 0 then
        return nil
    end
    local sanitized = {}
    for _, wp in ipairs(pathPoints) do
        if wp and isValidVector3(wp.Position) then
            local adjusted = getAdjustedWaypointPosition(wp.Position)
            if adjusted
                and wp.Position.Y < adjusted.Y - 0.1
                and isWaypointWalkable({Position = adjusted, Action = wp.Action})
            then
                table.insert(sanitized, {Position = adjusted, Action = wp.Action})
            else
                table.insert(sanitized, wp)
            end
        end
    end
    if #sanitized < 2 then
        return nil
    end
    return sanitized
end

clearParkourState = function()
    parkourJumpTarget = nil
    parkourJumpPower = nil
    parkourJumpStart = nil
    parkourActive = false
end

local function isPathSegmentClear(fromPos, toPos, actionA, actionB)
    if not isValidVector3(fromPos) or not isValidVector3(toPos) then
        return false
    end
    if actionA == Enum.PathWaypointAction.Jump or actionB == Enum.PathWaypointAction.Jump then
        return true
    end
    local distance = (toPos - fromPos).Magnitude
    if distance <= (CONFIG.waypointSpacing * 2.5) then
        return true
    end
    local blocked = isSegmentBlocked(fromPos, toPos)
        or isGapBetween(fromPos, toPos)
        or isCorridorBlocked(fromPos, toPos)
    if blocked then
        local ok = isJumpFeasible(fromPos, toPos)
        return ok
    end
    return true
end

local function isPathWalkable(pathPoints)
    if not pathPoints or #pathPoints < 2 then
        return false
    end
    for i = 1, #pathPoints - 1 do
        local a = pathPoints[i]
        local b = pathPoints[i + 1]
        if a and b and a.Position and b.Position then
            if not isPathSegmentClear(a.Position, b.Position, a.Action, b.Action) then
                return false
            end
        end
    end
    return true
end

local function tryBuildParkourPlan(startPos, targetPos)
    if not CONFIG.parkourEnabled then
        return nil
    end
    if not isValidVector3(startPos) or not isValidVector3(targetPos) then
        return nil
    end
    local flatDir = Vector3.new(targetPos.X - startPos.X, 0, targetPos.Z - startPos.Z)
    local flatDist = flatDir.Magnitude
    if flatDist < CONFIG.jumpMinDistance then
        return nil
    end
    local dirUnit = flatDir.Unit
    local maxSearch = math.min(flatDist - CONFIG.parkourMinTargetOffset, CONFIG.parkourSearchDistance)
    if maxSearch <= CONFIG.parkourMinTargetOffset then
        return nil
    end
    local step = math.max(CONFIG.parkourSearchStep, CONFIG.waypointSpacing)
    local attempts = 0
    for d = CONFIG.parkourMinTargetOffset, maxSearch, step do
        attempts = attempts + 1
        if attempts > CONFIG.parkourMaxCandidates then
            break
        end
        local sample = targetPos - dirUnit * d
        local grounded = getGroundedPosition(sample, CONFIG.pathGroundHeight, CONFIG.pathGroundDepth)
        if not isWithinAdjustLimit(grounded) then
            goto nextCandidate
        end
        if not hasGroundBelow(grounded, CONFIG.gapCheckDepth) then
            goto nextCandidate
        end
        local landing, power = findJumpLanding(grounded, targetPos)
        if not landing or not power then
            local ok, directPower = isJumpFeasible(grounded, targetPos)
            if ok then
                landing = targetPos
                power = directPower
            end
        end
        if landing and power then
            local jumpHeight = getDesiredJumpHeight(startPos, grounded)
            local path = computePathAsync(startPos, grounded, jumpHeight)
            if path then
                local points = sanitizeWaypoints(path:GetWaypoints())
                if points and #points >= 2 and isPathWalkable(points) then
                    return {
                        path = path,
                        jumpStart = grounded,
                        jumpTarget = landing,
                        jumpPower = power,
                    }
                end
            end
        end
        ::nextCandidate::
    end
    return nil
end

hasGroundBelow = function(position, depth)
    if not isValidVector3(position) then
        return false
    end
    local params = makeMovementRayParams()
    local origin = position + Vector3.new(0, 2, 0)
    local hits = 0
    local minHits = CONFIG.groundProbeMinHits or 1
    for _, offset in ipairs(GROUND_PROBE_OFFSETS) do
        local result = raycastWithParams(origin + offset, Vector3.new(0, -depth, 0), params)
        if isWalkableGroundHit(result) then
            hits = hits + 1
            if hits >= minHits then
                return true
            end
        end
    end
    return false
end

local function hasGroundAhead(position, direction, distance)
    local forwardPos = position + direction * distance
    local result = getGroundBelow(forwardPos, CONFIG.fallCheckDepth)
    if not result then
        return false
    end
    return isSlopeWalkable(result.Normal)
end

local function canStepUp(obstacleHit)
    if not obstacleHit or not obstacleHit.Position then
        return false
    end
    if not localHRP then
        return false
    end
    local verticalDelta = obstacleHit.Position.Y - localHRP.Position.Y
    if verticalDelta > CONFIG.stepHeight + 0.25 then
        return false
    end
    local hitPos = obstacleHit.Position
    local stepCheckPos = hitPos + Vector3.new(0, CONFIG.stepHeight, 0)
    local aheadDir = localHRP and localHRP.CFrame.LookVector or Vector3.new(0, 0, -1)
    local clearance = raycast(stepCheckPos, aheadDir * CONFIG.stepDistance, {localCharacter})
    if clearance then
        return false
    end
    local ground = getGroundBelow(stepCheckPos, CONFIG.stepHeight + 3)
    if not ground then
        return false
    end
    return true
end

local function isLineOfSightClear(startPos, endPos, targetModel)
    local direction = endPos - startPos
    if direction.Magnitude <= 0.1 then
        return true
    end
    local ignoreList = {localCharacter}
    if targetModel then
        table.insert(ignoreList, targetModel)
    end
    local result = raycast(startPos, direction, ignoreList)
    if result and result.Instance and result.Instance.CanCollide then
        if targetModel and result.Instance:IsDescendantOf(targetModel) then
            return true
        end
        return false
    end
    return true
end

local function isLineOfSightClearMulti(baseStart, baseEnd, heights, targetModel)
    if not heights or #heights == 0 then
        return isLineOfSightClear(baseStart, baseEnd, targetModel)
    end
    for _, height in ipairs(heights) do
        local startPos = baseStart + Vector3.new(0, height, 0)
        local endPos = baseEnd + Vector3.new(0, height, 0)
        if not isLineOfSightClear(startPos, endPos, targetModel) then
            return false
        end
    end
    return true
end

local function isDirectChaseSafe(targetPosition)
    if not localHRP then
        return false
    end
    local distance = (localHRP.Position - targetPosition).Magnitude
    if CONFIG.directChaseLoSRange > 0 and distance > CONFIG.directChaseLoSRange then
        return false
    end
    local baseStart = localHRP.Position
    local baseEnd = targetPosition
    local heights = CONFIG.directChaseLoSHeights or {CONFIG.lineOfSightHeight}
    if not isLineOfSightClearMulti(baseStart, baseEnd, heights, currentTarget) then
        return false
    end
    local direction = safeUnit(baseEnd - baseStart)
    if direction.Magnitude <= 0 then
        return false
    end
    local rayDistance = math.max(0, CONFIG.obstacleRayLength - CONFIG.directChaseRayPadding)
    if distance > (CONFIG.fallAvoidRadius or 0) then
        if not hasGroundAhead(localHRP.Position, direction, rayDistance) then
            return false
        end
    end
    local obstacleHit = getObstacleHit(rayDistance)
    if obstacleHit then
        if not canStepUp(obstacleHit) then
            return false
        end
    end
    return true
end

local function recordFallPoint(position)
    if not isValidVector3(position) then
        return
    end
    table.insert(avoidFallZones, {pos = position, time = now(), count = 1})
    if #avoidFallZones > 12 then
        table.remove(avoidFallZones, 1)
    end
end

local function isInAvoidFallZone(position)
    for _, entry in ipairs(avoidFallZones) do
        if (entry.pos - position).Magnitude <= CONFIG.fallAvoidRadius then
            return true
        end
    end
    return false
end

local function updateFallZones(position)
    local timeNow = now()
    for i = #avoidFallZones, 1, -1 do
        local entry = avoidFallZones[i]
        if timeNow - entry.time > 20 then
            table.remove(avoidFallZones, i)
        elseif (entry.pos - position).Magnitude <= CONFIG.fallAvoidRadius then
            entry.count = entry.count + 1
            if entry.count >= CONFIG.fallRepeatLimit then
                entry.time = timeNow
            end
        end
    end
end

local function checkFallRisk()
    if not localHRP then
        return
    end
    local timeNow = now()
    if timeNow - lastFallCheck < 0.2 then
        return
    end
    lastFallCheck = timeNow
    local currentY = localHRP.Position.Y
    if not lastFallCheckY then
        lastFallCheckY = currentY
        return
    end
    local deltaY = lastFallCheckY - currentY
    lastFallCheckY = currentY

    local hasGround = hasGroundBelow(localHRP.Position, CONFIG.fallCheckDepth)
    local velocityY = localHRP.AssemblyLinearVelocity.Y
    if (not hasGround and deltaY > 6) or (not hasGround and velocityY < -15) then
        recordFallPoint(localHRP.Position)
        currentPath = nil
        waypoints = nil
    end
end

getGroundedPosition = function(position, height, depth)
    if not isValidVector3(position) then
        return position
    end
    local up = height or CONFIG.pathGroundHeight
    local down = depth or CONFIG.pathGroundDepth
    local origin = position + Vector3.new(0, up, 0)
    local hit = raycastWithParams(origin, Vector3.new(0, -down, 0), makeMovementRayParams())
    if hit and hit.Position then
        return hit.Position + Vector3.new(0, 1.5, 0)
    end
    return position
end

local function getDesiredJumpHeight(startPos, endPos)
    local baseHeight = 7
    if localHumanoid then
        if localHumanoid.UseJumpPower == false then
            baseHeight = localHumanoid.JumpHeight
        elseif isFiniteNumber(localHumanoid.JumpHeight) and localHumanoid.JumpHeight > 0 then
            baseHeight = localHumanoid.JumpHeight
        end
    end
    if not isValidVector3(startPos) or not isValidVector3(endPos) then
        return baseHeight
    end
    local deltaY = endPos.Y - startPos.Y
    local desired = baseHeight
    if isFiniteNumber(deltaY) then
        desired = math.max(baseHeight, deltaY + CONFIG.jumpHeightBuffer)
    end
    if desired < 0 then
        desired = baseHeight
    end
    return desired
end

local function getPathGoalPosition(targetPos)
    return targetPos
end

-- Pathfinding
local function disconnectPathBlocked()
    if pathBlockedConnection then
        pathBlockedConnection:Disconnect()
        pathBlockedConnection = nil
    end
end

local function computePathAsync(startPos, endPos, jumpHeight)
    if isFiniteNumber(jumpHeight) and jumpHeight < 0 then
        jumpHeight = 0
    end
    local agentRadius = CONFIG.agentRadius
    local agentHeight = CONFIG.agentHeight
    if localHRP and localHRP.Size then
        agentRadius = math.max(agentRadius, math.max(localHRP.Size.X, localHRP.Size.Z) * 0.5)
        agentHeight = math.max(agentHeight, localHRP.Size.Y)
    end
    local path = PathfindingService:CreatePath({
        AgentRadius = agentRadius,
        AgentHeight = agentHeight,
        AgentCanJump = true,
        AgentJumpHeight = jumpHeight,
        AgentMaxSlope = math.min(CONFIG.agentMaxSlope, CONFIG.terrainMaxSlope),
        WaypointSpacing = CONFIG.waypointSpacing,
    })
    local ok, err = pcall(function()
        path:ComputeAsync(startPos, endPos)
    end)
    if not ok then
        if isDestroyed or not isActive then
            return nil
        end
        logError("Path compute failed: " .. tostring(err))
        return nil
    end
    if path.Status ~= Enum.PathStatus.Success then
        logWarn("Path status: " .. tostring(path.Status))
        return nil
    end
    return path
end

local function selectBestWaypointIndex(pathPoints)
    if not localHRP or not pathPoints or #pathPoints == 0 then
        return 1
    end
    local pos = localHRP.Position
    local forward = localHRP.CFrame.LookVector
    local bestIndex = 1
    local bestDistance = math.huge
    local foundAhead = false
    for i, point in ipairs(pathPoints) do
        local toPoint = point.Position - pos
        local distance = toPoint.Magnitude
        if distance > 0.1 then
            local dir = toPoint.Unit
            local alignment = dir:Dot(forward)
            if alignment > 0.15 then
                if distance < bestDistance then
                    bestDistance = distance
                    bestIndex = i
                    foundAhead = true
                end
            elseif not foundAhead and distance < bestDistance then
                bestDistance = distance
                bestIndex = i
            end
        end
    end
    return bestIndex
end

local function setNewPath(path, targetPos, goalPos)
    if isDestroyed or not isActive then
        return false
    end
    disconnectPathBlocked()
    currentPath = path
    waypoints = path and path:GetWaypoints() or nil
    usingSyntheticPath = false
    currentWaypointIndex = 1
    currentPathGoal = goalPos
    lastPathTargetPos = targetPos
    if waypoints then
        waypoints = sanitizeWaypoints(waypoints)
    end
    if waypoints == nil then
        currentPath = nil
        currentWaypointIndex = 0
        currentPathGoal = nil
        usingSyntheticPath = false
        lastPathComputeTime = now()
        drawPathDebug(nil, false, targetPos)
        debugLog("path-reject", "Path rejected (unwalkable terrain)", 2)
        return false
    end
    if not isPathWalkable(waypoints) then
        local startPos = localHRP and getGroundedPosition(localHRP.Position, CONFIG.pathGroundHeight, CONFIG.pathGroundDepth) or nil
        local fallback = nil
        if startPos and targetPos then
            fallback = buildJumpFallbackPath(startPos, targetPos)
        end
        if fallback then
            setSyntheticPath(fallback, targetPos)
            return
        end
        currentPath = nil
        waypoints = nil
        currentWaypointIndex = 0
        currentPathGoal = nil
        usingSyntheticPath = false
        lastPathComputeTime = now()
        drawPathDebug(nil, false, targetPos)
        debugLog("path-reject-blocked", "Path rejected (blocked segment)", 2)
        return false
    end
    if waypoints and #waypoints > 1 then
        currentWaypointIndex = selectBestWaypointIndex(waypoints)
    end
    if path then
        pathBlockedConnection = path.Blocked:Connect(function()
            currentPath = nil
            waypoints = nil
            currentWaypointIndex = 0
            currentPathGoal = nil
            lastPathRequestTime = 0
            lastPathComputeTime = 0
            usingSyntheticPath = false
        end)
    end
    lastPathComputeTime = now()
    local success = waypoints and #waypoints > 0
    drawPathDebug(waypoints, success, targetPos)
    if success then
        debugLog("path-ok", "Path updated (" .. tostring(#waypoints) .. " waypoints)", 1.5)
    else
        logWarn("Path failed to compute")
    end
    return success
end

setSyntheticPath = function(pathPoints, targetPos)
    if isDestroyed or not isActive then
        return
    end
    disconnectPathBlocked()
    currentPath = nil
    waypoints = pathPoints
    usingSyntheticPath = true
    currentWaypointIndex = 1
    currentPathGoal = targetPos
    lastPathTargetPos = targetPos
    lastPathComputeTime = now()
    local success = waypoints and #waypoints > 0
    drawPathDebug(waypoints, success, targetPos)
    if success then
        debugLog("path-jump", "Path updated (jump fallback)", 1.5)
    else
        logWarn("Path failed to compute")
    end
end

local function shouldRecomputePath(targetPos)
    local timeNow = now()
    local effectiveTarget = targetPos
    if parkourActive and parkourJumpStart and isValidVector3(parkourJumpStart) then
        effectiveTarget = parkourJumpStart
    end
    if timeNow - lastPathRequestTime < CONFIG.recomputeCooldown then
        return false
    end
    if (not currentPath and not usingSyntheticPath) or not waypoints or #waypoints == 0 then
        return true
    end
    if not localHRP or not effectiveTarget then
        return true
    end
    if isInAvoidFallZone(localHRP.Position) then
        return true
    end
    local targetMoved = math.huge
    if lastPathTargetPos and isValidVector3(lastPathTargetPos) then
        targetMoved = (lastPathTargetPos - effectiveTarget).Magnitude
    end
    if targetMoved > CONFIG.pathRecomputeTargetDistance then
        return true
    end
    if timeNow - lastPathComputeTime > CONFIG.pathMaxAge then
        if targetMoved > CONFIG.pathRecomputeTargetDistance * 0.5 then
            return true
        end
    end
    local wp = waypoints[#waypoints]
    if wp and (wp.Position - effectiveTarget).Magnitude > CONFIG.waypointSpacing * 2 then
        return true
    end
    return false
end

local function shouldTriggerTweenOnRecompute(targetPos)
    if not localHRP or not targetPos then
        return false
    end
    local window = CONFIG.pathRecomputeWindow or 0
    local threshold = CONFIG.pathRecomputeThreshold or 0
    local epsilon = CONFIG.pathRecomputeDistanceEpsilon or 0
    if window <= 0 or threshold <= 0 then
        return false
    end
    local timeNow = now()
    if timeNow - lastProgressTime < CONFIG.stuckTweenDelay then
        return false
    end
    local distance = (targetPos - localHRP.Position).Magnitude
    if lastPathRecomputeDistance
        and math.abs(distance - lastPathRecomputeDistance) <= epsilon
        and timeNow - lastPathRecomputeTime <= window then
        pathRecomputeCount = pathRecomputeCount + 1
    else
        pathRecomputeCount = 1
    end
    lastPathRecomputeTime = timeNow
    lastPathRecomputeDistance = distance
    if pathRecomputeCount >= threshold then
        pathRecomputeCount = 0
        return true
    end
    return false
end

local function recomputePath(targetPos, force)
    if not localHRP or not targetPos then
        return
    end
    if isDestroyed or not isActive then
        return
    end
    local isParkourTarget = parkourActive
        and parkourJumpStart
        and isValidVector3(parkourJumpStart)
        and (targetPos - parkourJumpStart).Magnitude <= (CONFIG.waypointTolerance + 1)
    local timeNow = now()
    if pathComputeInFlight and (timeNow - pathComputeInFlightTime) < 2.5 then
        debugLog("path-inflight", "Path compute in flight", 1.5)
        return
    end
    local cooldown = CONFIG.recomputeCooldown
    if force then
        cooldown = CONFIG.forceRecomputeCooldown or CONFIG.recomputeCooldown
    end
    if timeNow - lastPathRequestTime < cooldown then
        debugLog("path-cooldown", "Path recompute cooldown", 1.5)
        return
    end
    lastPathRequestTime = timeNow
    pathComputeInFlight = true
    pathComputeInFlightTime = timeNow
    pathComputeId = pathComputeId + 1
    local requestId = pathComputeId
    debugLog("path-recompute", ("Recompute path (force=%s)"):format(tostring(force)), 1)
    local triggerTween = shouldTriggerTweenOnRecompute(targetPos)
    local startPos = getGroundedPosition(localHRP.Position, CONFIG.pathGroundHeight, CONFIG.pathGroundDepth)
    local goalPos = getPathGoalPosition(targetPos)
    goalPos = getGroundedPosition(goalPos, CONFIG.pathGroundHeight, CONFIG.pathGroundDepth)
    local jumpHeight = getDesiredJumpHeight(startPos, goalPos)
    debugLog("path-input", ("Path from %s to %s (dist %.1f)"):format(
        formatVector(startPos),
        formatVector(goalPos),
        (startPos - goalPos).Magnitude
    ), 1.5)
    debugLog("path-jump-height", ("AgentJumpHeight %.1f"):format(jumpHeight), 2)
    local newPath = computePathAsync(startPos, goalPos, jumpHeight)
    if not newPath and goalPos and targetPos and (goalPos - targetPos).Magnitude > 1 then
        local groundedTarget = getGroundedPosition(targetPos, CONFIG.pathGroundHeight, CONFIG.pathGroundDepth)
        local jumpHeightTarget = getDesiredJumpHeight(startPos, groundedTarget)
        newPath = computePathAsync(startPos, groundedTarget, jumpHeightTarget)
        goalPos = groundedTarget
    end
    pathComputeInFlight = false
    if requestId ~= pathComputeId or isDestroyed or not isActive then
        return
    end
    if not newPath then
        local parkourPlan = tryBuildParkourPlan(startPos, targetPos)
        if parkourPlan then
            clearParkourState()
            parkourJumpStart = parkourPlan.jumpStart
            parkourJumpTarget = parkourPlan.jumpTarget
            parkourJumpPower = parkourPlan.jumpPower
            parkourActive = true
            if not setNewPath(parkourPlan.path, parkourJumpStart, parkourJumpStart) then
                clearParkourState()
                return
            end
            if triggerTween then
                startTweenMovement()
            end
            debugLog("parkour", "Parkour path set", 2)
            return
        end
        local fallback = buildJumpFallbackPath(startPos, targetPos)
        if fallback then
            if not isParkourTarget then
                clearParkourState()
            end
            setSyntheticPath(fallback, targetPos)
            return
        end
        if not isParkourTarget then
            clearParkourState()
        end
        return
    end
    local ok = setNewPath(newPath, targetPos, goalPos)
    if not ok then
        local parkourPlan = tryBuildParkourPlan(startPos, targetPos)
        if parkourPlan then
            clearParkourState()
            parkourJumpStart = parkourPlan.jumpStart
            parkourJumpTarget = parkourPlan.jumpTarget
            parkourJumpPower = parkourPlan.jumpPower
            parkourActive = true
            if not setNewPath(parkourPlan.path, parkourJumpStart, parkourJumpStart) then
                clearParkourState()
                return
            end
            if triggerTween then
                startTweenMovement()
            end
            debugLog("parkour", "Parkour path set", 2)
            return
        end
        local fallback = buildJumpFallbackPath(startPos, targetPos)
        if fallback then
            if not isParkourTarget then
                clearParkourState()
            end
            setSyntheticPath(fallback, targetPos)
            return
        end
        if not isParkourTarget then
            clearParkourState()
        end
        return
    end
    if not isParkourTarget then
        clearParkourState()
    end
    if triggerTween then
        startTweenMovement()
    end
end

-- Path following and direct chase
local function advanceWaypoint()
    if not waypoints then
        return
    end
    currentWaypointIndex = math.min(currentWaypointIndex + 1, #waypoints)
end

local function getCurrentWaypoint()
    if not waypoints or #waypoints == 0 then
        return nil
    end
    return waypoints[currentWaypointIndex]
end

local function getPredictedTargetPosition()
    if not targetHRP then
        return nil
    end
    local velocity = targetHRP.AssemblyLinearVelocity
    local prediction = velocity * CONFIG.followPredictionTime
    local predicted = targetHRP.Position + prediction
    if not isValidVector3(predicted) then
        return targetHRP.Position
    end
    return predicted
end

local function estimatePathLength()
    if not waypoints or #waypoints == 0 or not localHRP then
        return 0
    end
    local total = 0
    local lastPos = localHRP.Position
    for i = currentWaypointIndex, #waypoints do
        local wp = waypoints[i]
        if wp and wp.Position then
            total = total + (wp.Position - lastPos).Magnitude
            lastPos = wp.Position
        end
    end
    return total
end

local function tryCutoffJump(targetPos)
    if not targetPos or not localHRP then
        return false
    end
    if isInAvoidFallZone(localHRP.Position) then
        return false
    end
    local distance = (localHRP.Position - targetPos).Magnitude
    if distance < CONFIG.jumpMinDistance or distance > CONFIG.jumpMaxDistance then
        return false
    end
    local pathLength = estimatePathLength()
    if pathLength > 0 and not evaluateCutoffJump(pathLength, distance) then
        return false
    end
    return tryDirectJumpTo(targetPos)
end

local function updateDirectChase(targetPos)
    if not targetPos or not localHRP then
        return false
    end
    local timeNow = now()
    if directJumpTarget then
        if timeNow > directJumpExpire or (localHRP.Position - directJumpTarget).Magnitude <= CONFIG.waypointTolerance then
            directJumpTarget = nil
            directJumpPower = nil
            directJumpExpire = 0
        else
            if directJumpPower and performJump(directJumpPower) then
                directJumpPower = nil
            end
            currentMode = "direct"
            moveToPosition(directJumpTarget)
            return true
        end
    end
    local distance = (localHRP.Position - targetPos).Magnitude
    local canDirectWalk = canWalkDirectly(localHRP.Position, targetPos)
    if canDirectWalk and not isDirectChaseSafe(targetPos) then
        canDirectWalk = false
    end
    local canDirectJump, jumpPower = isJumpFeasible(localHRP.Position, targetPos)
    local pathLength = estimatePathLength()
    local preferJump = false
    if canDirectJump then
        if pathLength <= 0 then
            preferJump = true
        elseif pathLength >= distance * CONFIG.directJumpCutoffRatio then
            preferJump = true
        end
    end
    if canDirectWalk then
        local slope = getMaxSlopeBetween(localHRP.Position, targetPos)
        if slope >= (CONFIG.terrainMaxSlope - 2) then
            canDirectWalk = false
        end
    end
    local landing = nil
    local landingPower = nil
    if not canDirectWalk and not canDirectJump then
        if pathLength <= 0 or evaluateCutoffJump(pathLength, distance) then
            landing, landingPower = findJumpLanding(localHRP.Position, targetPos)
        end
    end
    if canDirectWalk or canDirectJump then
        if currentMode ~= "direct" then
            debugLog("mode-direct", "Mode -> direct chase", 2)
        end
        currentMode = "direct"
        if preferJump and jumpPower then
            performJump(jumpPower)
        end
        moveToPosition(targetPos)
        return true
    end
    if landing and landingPower then
        if currentMode ~= "direct" then
            debugLog("mode-direct", "Mode -> direct chase", 2)
        end
        directJumpTarget = landing
        directJumpPower = landingPower
        directJumpExpire = timeNow + 1.5
        currentMode = "direct"
        if performJump(landingPower) then
            directJumpPower = nil
        end
        moveToPosition(landing)
        return true
    end
    directJumpTarget = nil
    directJumpPower = nil
    directJumpExpire = 0
    return false
end

local function updatePathFollow(targetPos)
    if not targetPos or not localHRP then
        return
    end
    if currentMode ~= "path" then
        debugLog("mode-path", "Mode -> pathfinding", 2)
    end
    currentMode = "path"
    if not waypoints or #waypoints == 0 then
        recomputePath(targetPos, true)
        if not waypoints or #waypoints == 0 then
            if canWalkDirectly(localHRP.Position, targetPos) then
                moveToPosition(targetPos)
            else
                moveToPosition(localHRP.Position)
            end
            return
        end
    end
    if currentWaypointIndex <= 0 then
        currentWaypointIndex = selectBestWaypointIndex(waypoints)
    end
    local wp = getCurrentWaypoint()
    while wp and isInAvoidFallZone(wp.Position) do
        advanceWaypoint()
        wp = getCurrentWaypoint()
    end
    if not wp then
        moveToPosition(targetPos)
        return
    end
    local distance = (localHRP.Position - wp.Position).Magnitude
    while wp and distance <= CONFIG.waypointTolerance do
        advanceWaypoint()
        wp = getCurrentWaypoint()
        if not wp then
            moveToPosition(targetPos)
            return
        end
        distance = (localHRP.Position - wp.Position).Magnitude
    end
    local lookaheadIndex = currentWaypointIndex
    if CONFIG.movementLookahead > 0 then
        local maxIndex = math.min(currentWaypointIndex + 2, #waypoints)
        for i = currentWaypointIndex, maxIndex do
            local candidate = waypoints[i]
            if candidate and candidate.Position then
                local candidateDistance = (candidate.Position - localHRP.Position).Magnitude
                if candidateDistance <= CONFIG.movementLookahead then
                    lookaheadIndex = i
                end
            end
        end
    end
    local followWp = waypoints[lookaheadIndex] or wp

    if parkourActive then
        if not parkourJumpStart or not parkourJumpTarget then
            clearParkourState()
        else
            local distToStart = (localHRP.Position - parkourJumpStart).Magnitude
            local endWp = waypoints[#waypoints]
            local nearEnd = endWp and (localHRP.Position - endWp.Position).Magnitude <= (CONFIG.waypointTolerance + 1)
            if distToStart <= (CONFIG.waypointTolerance + 1) or nearEnd then
                local jumpPower = parkourJumpPower or estimateRequiredJumpPower(
                    (parkourJumpTarget.Y - localHRP.Position.Y) + CONFIG.jumpHeightBuffer
                )
                performJump(jumpPower)
                directJumpTarget = parkourJumpTarget
                directJumpPower = parkourJumpPower
                directJumpExpire = now() + 1.5
                moveToPosition(parkourJumpTarget)
                currentPath = nil
                waypoints = nil
                currentWaypointIndex = 0
                currentPathGoal = nil
                lastPathTargetPos = nil
                usingSyntheticPath = false
                clearParkourState()
                return
            end
        end
    end
    if wp.Action == Enum.PathWaypointAction.Jump then
        local jumpDelta = wp.Position.Y - localHRP.Position.Y
        local jumpPower = estimateRequiredJumpPower(jumpDelta + CONFIG.jumpHeightBuffer)
        performJump(jumpPower)
    end
    local obstacleHit = getObstacleHit(CONFIG.stepDistance)
    if obstacleHit then
        if canStepUp(obstacleHit) then
            performJump(estimateRequiredJumpPower(CONFIG.stepHeight))
        else
            recomputePath(targetPos, true)
        end
    end
    if not canWalkDirectly(localHRP.Position, followWp.Position) then
        local ok, jumpPower = isJumpFeasible(localHRP.Position, followWp.Position)
        if ok then
            performJump(jumpPower)
        end
    end
    moveToPosition(followWp.Position)
end

local function updateMovement(targetPos)
    if movementMode == "tween" then
        return
    end
    if parkourActive then
        if targetPos and localHRP then
            local canDirectWalk = canWalkDirectly(localHRP.Position, targetPos)
            local canDirectJump = select(1, isJumpFeasible(localHRP.Position, targetPos))
            if canDirectWalk or canDirectJump then
                clearParkourState()
            end
        end
        if parkourJumpStart and isValidVector3(parkourJumpStart) then
            updatePathFollow(parkourJumpStart)
            return
        end
        clearParkourState()
    end
    if updateDirectChase(targetPos) then
        return
    end
    updatePathFollow(targetPos)
end

-- Stuck detection and recovery
local function resetStuckState()
    lastProgressTime = now()
    lastProgressDistance = math.huge
end

local function recordStuckPoint(position)
    if not isValidVector3(position) then
        return
    end
    table.insert(stuckPointHistory, position)
    if #stuckPointHistory > CONFIG.stuckHistorySize then
        table.remove(stuckPointHistory, 1)
    end
end

local function isRepeatedStuckPoint(position)
    local count = 0
    for _, point in ipairs(stuckPointHistory) do
        if (point - position).Magnitude <= CONFIG.waypointTolerance then
            count = count + 1
        end
    end
    return count >= CONFIG.stuckHistorySize - 1
end

local function handleStuck(targetPos)
    if not localHRP or not targetPos then
        return
    end
    local distance = (localHRP.Position - targetPos).Magnitude
    local timeNow = now()
    if distance < lastProgressDistance - CONFIG.stuckProgressEpsilon then
        lastProgressDistance = distance
        lastProgressTime = timeNow
        return
    end
    if timeNow - lastProgressTime >= CONFIG.stuckTime and timeNow - lastJumpTime >= CONFIG.stuckJumpDelay then
        recordStuckPoint(localHRP.Position)
        local obstacleHit = getObstacleHit(CONFIG.stepDistance)
        if obstacleHit then
            if canStepUp(obstacleHit) then
                performJump(estimateRequiredJumpPower(CONFIG.stepHeight))
                return
            end
            if tryDirectJumpTo(targetPos) then
                return
            end
            performJump(CONFIG.jumpMaxPower)
        end
    end
    if timeNow - lastProgressTime >= CONFIG.stuckTweenDelay then
        if isRepeatedStuckPoint(localHRP.Position) then
            startTweenMovement()
        end
    end
end

-- Dynamic speed and sprint
local function updateDynamicSpeed(targetPos, deltaTime)
    if not localHumanoid then
        return
    end
    local baseSpeed = defaultWalkSpeed or CONFIG.baseWalkSpeed
    if not CONFIG.dynamicSpeedEnabled or not targetPos or not localHRP then
        localHumanoid.WalkSpeed = baseSpeed
        return
    end
    local distance = (localHRP.Position - targetPos).Magnitude
    local t = 0
    if distance <= CONFIG.speedNearDistance then
        t = 0
    elseif distance >= CONFIG.speedFarDistance then
        t = 1
    else
        t = (distance - CONFIG.speedNearDistance) / (CONFIG.speedFarDistance - CONFIG.speedNearDistance)
    end
    local targetMultiplier = CONFIG.speedMinMultiplier + (CONFIG.speedMaxMultiplier - CONFIG.speedMinMultiplier) * t
    local response = clamp(CONFIG.speedSmoothing * deltaTime * 60, 0, 1)
    dynamicSpeed = dynamicSpeed + (targetMultiplier - dynamicSpeed) * response
    local boost = 1.0
    if currentMode == "direct" and CONFIG.directChaseBoost then
        boost = CONFIG.directChaseBoost
    end
    local speedValue = baseSpeed * dynamicSpeed * boost
    localHumanoid.WalkSpeed = speedValue
    if CONFIG.debugLogEnabled then
        local timeNow = now()
        if (not lastSpeedLogValue)
            or math.abs(dynamicSpeed - lastSpeedLogValue) >= 0.05
            or timeNow - lastSpeedLogTime >= 3
        then
            lastSpeedLogValue = dynamicSpeed
            lastSpeedLogTime = timeNow
            debugLog("speed", ("Speed %.2f (x%.2f)"):format(speedValue, dynamicSpeed), 1.5)
        end
    end
end

local function restoreDefaults()
    if not localHumanoid then
        return
    end
    if defaultWalkSpeed then
        localHumanoid.WalkSpeed = defaultWalkSpeed
    end
    if defaultJumpPower then
        if localHumanoid.UseJumpPower == false then
            if defaultJumpHeight then
                localHumanoid.JumpHeight = defaultJumpHeight
            end
        else
            localHumanoid.JumpPower = defaultJumpPower
        end
    end
end

local function restoreJumpPowerIfNeeded()
    if not localHumanoid or not jumpPowerOverride then
        return
    end
    local timeNow = now()
    if timeNow - lastJumpPowerOverrideTime < 0.6 then
        return
    end
    if localHumanoid.FloorMaterial == Enum.Material.Air then
        return
    end
    restoreDefaults()
    jumpPowerOverride = false
end

local function keepSprintAlive()
    if not CONFIG or not CONFIG.sprintEnabled then
        return
    end
    if typeof(CONFIG.sprintKey) ~= "EnumItem" then
        return
    end
    if not isFiniteNumber(CONFIG.sprintKeepAliveInterval) or CONFIG.sprintKeepAliveInterval <= 0 then
        return
    end
    local ok = pcall(function()
        local timeNow = now()
        if lastSprintKeepAlive == 0 or timeNow - lastSprintKeepAlive >= CONFIG.sprintKeepAliveInterval then
            lastSprintKeepAlive = timeNow
            sendKeyEvent(true, CONFIG.sprintKey)
        end
    end)
    if not ok then
        debugLog("sprint-error", "Sprint keepalive failed", 2)
    end
end

-- Main loops and finalize
local function refreshCharacterState()
    refreshLocalReferences()
    if not localCharacter or not localHumanoid or not localHRP then
        return false
    end
    if localHumanoid.Health <= 0 then
        return false
    end
    return true
end

local function getTargetPosition()
    if not targetHRP or not targetHumanoid or targetHumanoid.Health <= 0 then
        return nil
    end
    return getPredictedTargetPosition()
end

local function handleInteraction(targetPos)
    if not targetPos or not localHRP then
        return
    end
    attackIfClose(targetPos)
end

local function onHeartbeat(deltaTime)
    if isDestroyed then
        restoreDefaults()
        return
    end
    if not isActive then
        restoreDefaults()
        return
    end
    if not refreshCharacterState() then
        return
    end
    if not CONFIG.debugDrawEnabled and #debugParts > 0 then
        clearDebugParts()
    end

    updateTarget()
    if not currentTarget or not targetHRP or not targetHumanoid then
        return
    end

    local targetPos = getTargetPosition()
    if not targetPos then
        return
    end

    updateDynamicSpeed(targetPos, deltaTime)
    keepSprintAlive()
    restoreJumpPowerIfNeeded()
    updateFallZones(localHRP.Position)
    checkFallRisk()

    if tweenRecomputePending then
        tweenRecomputePending = false
        recomputePath(targetPos, true)
    end

    updateMovement(targetPos)

    local timeNow = now()
    if currentMode == "path" then
        if timeNow - lastPathUpdate >= CONFIG.pathUpdateInterval then
            lastPathUpdate = timeNow
            local pathTarget = targetPos
            if parkourActive and parkourJumpStart and isValidVector3(parkourJumpStart) then
                pathTarget = parkourJumpStart
            end
            if shouldRecomputePath(pathTarget) then
                recomputePath(pathTarget, false)
            end
        end
    end
    handleStuck(targetPos)
    handleInteraction(targetPos)
    updateRunAnimation()
end

local function destroyBot()
    if isDestroyed then
        return
    end
    isDestroyed = true
    isActive = false
    pathComputeId = pathComputeId + 1
    stopActiveTween()
    setMovementMode("normal")
    sendKeyEvent(false, CONFIG.sprintKey)
    disconnectPathBlocked()
    if runTrack and runTrack.IsPlaying then
        pcall(function()
            runTrack:Stop(0.1)
        end)
    end
    if targetHighlight then
        targetHighlight:Destroy()
        targetHighlight = nil
    end
    currentTarget = nil
    targetHumanoid = nil
    targetHRP = nil
    usingSyntheticPath = false
    directJumpTarget = nil
    directJumpPower = nil
    directJumpExpire = 0
    clearParkourState()
    nextAttackTime = 0
    attackPressActive = false
    attackRemote = nil
    lastAttackRemoteSearch = 0
    pathComputeInFlight = false
    pathComputeInFlightTime = 0
    restoreDefaults()
    clearDebugParts()
    if debugFolder then
        pcall(function()
            debugFolder:Destroy()
        end)
        debugFolder = nil
    end
    logInfo("Destroyed")
    if inputBeganConnection then
        inputBeganConnection:Disconnect()
        inputBeganConnection = nil
    end
    if inputEndedConnection then
        inputEndedConnection:Disconnect()
        inputEndedConnection = nil
    end
    if heartbeatConnection then
        heartbeatConnection:Disconnect()
        heartbeatConnection = nil
    end
    pcall(function()
        script:Destroy()
    end)
end

local function onInputBegan(input, gameProcessed)
    if isDestroyed then
        return
    end
    if input.KeyCode == CONFIG.activationKey then
        isActive = not isActive
        if isActive then
            lastTargetUpdate = 0
            lastPathUpdate = 0
            lastPathRequestTime = 0
            lastPathComputeTime = 0
            lastProgressTime = now()
            lastProgressDistance = math.huge
            currentPath = nil
            waypoints = nil
            currentWaypointIndex = 0
            currentPathGoal = nil
            lastPathTargetPos = nil
            usingSyntheticPath = false
            pathComputeInFlight = false
            pathComputeInFlightTime = 0
            stuckPointHistory = {}
            clearParkourState()
            nextAttackTime = 0
            attackPressActive = false
            attackRemote = nil
            lastAttackRemoteSearch = 0
            logInfo("Enabled")
        else
            stopActiveTween()
            setMovementMode("normal")
            sendKeyEvent(false, CONFIG.sprintKey)
            if runTrack and runTrack.IsPlaying then
                pcall(function()
                    runTrack:Stop(0.1)
                end)
            end
            pathComputeId = pathComputeId + 1
            currentPath = nil
            waypoints = nil
            currentWaypointIndex = 0
            currentPathGoal = nil
            lastPathTargetPos = nil
            usingSyntheticPath = false
            pathComputeInFlight = false
            pathComputeInFlightTime = 0
            currentTarget = nil
            targetHumanoid = nil
            targetHRP = nil
            directJumpTarget = nil
            directJumpPower = nil
            directJumpExpire = 0
            clearParkourState()
            setTargetHighlight(nil)
            restoreDefaults()
            nextAttackTime = 0
            attackPressActive = false
            attackRemote = nil
            lastAttackRemoteSearch = 0
            logInfo("Disabled")
        end
    elseif input.KeyCode == CONFIG.destroyKey then
        destroyBot()
    end
end

local function onInputEnded(input, gameProcessed)
    if gameProcessed then
        return
    end
    if isDestroyed or not isActive then
        return
    end
    if CONFIG.sprintEnabled and CONFIG.sprintSticky and input.KeyCode == CONFIG.sprintKey then
        sendKeyEvent(true, CONFIG.sprintKey)
    end
end

inputBeganConnection = UserInputService.InputBegan:Connect(onInputBegan)
inputEndedConnection = UserInputService.InputEnded:Connect(onInputEnded)
heartbeatConnection = RunService.Heartbeat:Connect(onHeartbeat)

pcall(function()
    if typeof(getgenv) == "function" then
        local env = getgenv()
        if type(env.__ChaseBotStop) == "function" then
            env.__ChaseBotStop()
        end
        env.__ChaseBotStop = destroyBot
    end
end)

logInfo(("Loaded. Toggle: %s, Destroy: %s"):format(CONFIG.activationKey.Name, CONFIG.destroyKey.Name))
