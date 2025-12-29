-- Services
local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

-- Config
local CONFIG = {
    activationKey = Enum.KeyCode.F6,
    destroyKey = Enum.KeyCode.F7,

    maxTargetDistance = 20000,
    targetUpdateInterval = 0.5,
    distanceWeight = 1.0,
    healthBias = 0.35,
    highlightTarget = true,

    approachClickDistance = 6,
    attackCooldown = 0.35,

    dynamicSpeedEnabled = true,
    speedMinMultiplier = 1.25,
    speedMaxMultiplier = 3.5,
    speedNearDistance = 12,
    speedFarDistance = 90,
    speedSmoothing = 0.45,
    baseWalkSpeed = 18,
    directChaseBoost = 1.2,

    pathUpdateInterval = 0.08,
    recomputeCooldown = 0.15,
    forceRecomputeCooldown = 0.05,
    pathMaxAge = 1.5,
    pathRecomputeTargetDistance = 8.0,
    pathGroundHeight = 8.0,
    pathGroundDepth = 120.0,
    longRangeEnabled = true,
    longRangeSegmentDistance = 800.0,
    longRangeRecomputeDistance = 12.0,
    longRangeGroundHeight = 80.0,
    longRangeGroundDepth = 300.0,

    agentRadius = 2.0,
    agentHeight = 5.0,
    agentMaxSlope = 45,
    waypointSpacing = 3.0,

    jumpMaxPower = 250,
    jumpBasePower = 50,
    jumpPowerPerStud = 10,
    jumpHeightBuffer = 3.0,
    jumpCooldown = 0.35,
    jumpMinDistance = 4.0,
    jumpMaxDistance = 50.0,

    stepHeight = 2.5,
    stepDistance = 4.0,

    raycastHeights = {1.5, 3.5, 5.5},
    sideOffsets = {0, 1.5, -1.5},
    obstacleRayLength = 8.0,

    terrainMaxSlope = 50,

    stuckProgressEpsilon = 1.25,
    stuckTime = 2.0,
    stuckJumpDelay = 2.0,
    stuckTweenDelay = 4.0,
    stuckHistorySize = 6,

    tweenDuration = 2.2,
    tweenMaxWaypoints = 4,
    tweenMaxDistance = 20.0,
    tweenCooldown = 3.0,

    directChaseLoSRange = 200,
    directJumpCutoffRatio = 1.35,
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

    debugDrawEnabled = true,
    debugLogEnabled = true,

    runAnimationId = "",
    useExistingAnimateTrack = true,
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

local currentMode = "direct"
local movementMode = "normal"

local lastPathComputeTime = 0
local lastPathUpdate = 0
local lastMoveTime = 0
local lastJumpTime = 0
local lastAttackTime = 0

local lastProgressTime = 0
local lastProgressDistance = math.huge
local stuckPointHistory = {}

local runTrack = nil
local isActuallyMoving = false

local isActive = true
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
local lastDirectCheck = 0
local debugParts = {}
local debugFolder = nil
local tweenRecomputePending = false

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

local function clamp(value, minValue, maxValue)
    if value < minValue then
        return minValue
    end
    if value > maxValue then
        return maxValue
    end
    return value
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

local function safeMouse1Click()
    if typeof(mouse1click) == "function" then
        pcall(mouse1click)
        return
    end
    if VirtualInputManager then
        local x, y = 0, 0
        pcall(function()
            VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 0)
            VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 0)
        end)
    end
end

local function performAttack()
    local timeNow = now()
    if timeNow - lastAttackTime < CONFIG.attackCooldown then
        return
    end
    lastAttackTime = timeNow

    local tool = localCharacter and localCharacter:FindFirstChildOfClass("Tool")
    if tool then
        pcall(function()
            tool:Activate()
        end)
        return
    end

    local isActiveOk = true
    if typeof(isrbxactive) == "function" then
        local ok, active = pcall(isrbxactive)
        if ok then
            isActiveOk = active
        end
    end
    if not isActiveOk then
        if VirtualInputManager then
            pcall(function()
                VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 0)
                VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 0)
            end)
        end
        if typeof(mouse1click) == "function" then
            pcall(mouse1click)
        end
        return
    end

    safeMouse1Click()
end

local function debugLog(message)
    if CONFIG.debugLogEnabled then
        warn(message)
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

    local folder = Workspace:FindFirstChild("Players")
    if not folder then
        if currentTarget then
            setCurrentTarget(nil)
        end
        return
    end

    local bestModel = nil
    local bestScore = math.huge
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

    if bestModel ~= currentTarget then
        setCurrentTarget(bestModel)
    else
        if currentTarget then
            targetHumanoid, targetHRP = getTargetComponents(currentTarget)
            if not targetHumanoid or not targetHRP then
                setCurrentTarget(nil)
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
    localHumanoid:MoveTo(position)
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
    if localHumanoid.UseJumpPower == false then
        localHumanoid.JumpHeight = clamp(power * 0.2, 0, CONFIG.jumpMaxPower * 0.2)
    else
        localHumanoid.JumpPower = clamp(power, 0, CONFIG.jumpMaxPower)
    end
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
    local origins = buildObstacleCheckOrigins(localHRP.Position)
    for _, entry in ipairs(origins) do
        local result = raycast(entry.origin, entry.dir * distance, {localCharacter})
        if result and result.Instance and result.Instance.CanCollide then
            return result
        end
    end
    return nil
end

local function isObstacleAhead(distance)
    return getObstacleHit(distance) ~= nil
end

local function getGroundBelow(position, depth)
    local origin = position + Vector3.new(0, 2, 0)
    local result = raycast(origin, Vector3.new(0, -depth, 0), {localCharacter})
    if result then
        return result
    end
    return nil
end

local function isSlopeWalkable(normal)
    if not normal then
        return false
    end
    local up = Vector3.new(0, 1, 0)
    local slope = math.deg(math.acos(clamp(normal:Dot(up), -1, 1)))
    return slope <= CONFIG.terrainMaxSlope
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

local function isLineOfSightClear(startPos, endPos)
    local direction = endPos - startPos
    if direction.Magnitude <= 0.1 then
        return true
    end
    local result = raycast(startPos, direction, {localCharacter})
    if result and result.Instance and result.Instance.CanCollide then
        return false
    end
    return true
end

local function isLineOfSightClearMulti(baseStart, baseEnd, heights)
    if not heights or #heights == 0 then
        return isLineOfSightClear(baseStart, baseEnd)
    end
    for _, height in ipairs(heights) do
        local startPos = baseStart + Vector3.new(0, height, 0)
        local endPos = baseEnd + Vector3.new(0, height, 0)
        if not isLineOfSightClear(startPos, endPos) then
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
    if not isLineOfSightClearMulti(baseStart, baseEnd, heights) then
        return false
    end
    local direction = safeUnit(baseEnd - baseStart)
    if direction.Magnitude <= 0 then
        return false
    end
    local rayDistance = math.max(0, CONFIG.obstacleRayLength - CONFIG.directChaseRayPadding)
    if not hasGroundAhead(localHRP.Position, direction, rayDistance) then
        return false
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

    local ground = getGroundBelow(localHRP.Position, CONFIG.fallCheckDepth)
    local velocityY = localHRP.AssemblyLinearVelocity.Y
    if (not ground and deltaY > 6) or (not ground and velocityY < -15) then
        recordFallPoint(localHRP.Position)
        currentPath = nil
        waypoints = nil
    end
end

local function getGroundedPosition(position, height, depth)
    if not isValidVector3(position) then
        return position
    end
    local up = height or CONFIG.pathGroundHeight
    local down = depth or CONFIG.pathGroundDepth
    local origin = position + Vector3.new(0, up, 0)
    local hit = raycast(origin, Vector3.new(0, -down, 0), {localCharacter})
    if hit and hit.Position then
        return hit.Position + Vector3.new(0, 1.5, 0)
    end
    return position
end

local function getPathGoalPosition(targetPos)
    if not CONFIG.longRangeEnabled or not localHRP or not targetPos then
        return targetPos
    end
    local delta = targetPos - localHRP.Position
    local flat = Vector3.new(delta.X, 0, delta.Z)
    local distance = flat.Magnitude
    if distance <= CONFIG.longRangeSegmentDistance then
        return targetPos
    end
    if distance < 0.1 then
        return targetPos
    end
    local dir = flat.Unit
    local flatGoal = localHRP.Position + dir * CONFIG.longRangeSegmentDistance
    local rayOrigin = flatGoal + Vector3.new(0, CONFIG.longRangeGroundHeight, 0)
    local groundHit = raycast(rayOrigin, Vector3.new(0, -CONFIG.longRangeGroundDepth, 0), {localCharacter})
    if groundHit and isSlopeWalkable(groundHit.Normal) then
        local goalPos = Vector3.new(flatGoal.X, groundHit.Position.Y + 1.5, flatGoal.Z)
        if not isInAvoidFallZone(goalPos) then
            return goalPos
        end
    end
    return targetPos
end

-- Pathfinding
local function disconnectPathBlocked()
    if pathBlockedConnection then
        pathBlockedConnection:Disconnect()
        pathBlockedConnection = nil
    end
end

local function computePathAsync(startPos, endPos)
    local path = PathfindingService:CreatePath({
        AgentRadius = CONFIG.agentRadius,
        AgentHeight = CONFIG.agentHeight,
        AgentCanJump = true,
        AgentMaxSlope = CONFIG.agentMaxSlope,
        WaypointSpacing = CONFIG.waypointSpacing,
    })
    local ok, err = pcall(function()
        path:ComputeAsync(startPos, endPos)
    end)
    if not ok then
        debugLog("Path compute failed: " .. tostring(err))
        return nil
    end
    if path.Status ~= Enum.PathStatus.Success then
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
    disconnectPathBlocked()
    currentPath = path
    waypoints = path and path:GetWaypoints() or nil
    currentWaypointIndex = 1
    currentPathGoal = goalPos
    lastPathTargetPos = targetPos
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
        end)
    end
    lastPathComputeTime = now()
    local success = waypoints and #waypoints > 0
    drawPathDebug(waypoints, success, targetPos)
end

local function shouldRecomputePath(targetPos)
    local timeNow = now()
    if timeNow - lastPathRequestTime < CONFIG.recomputeCooldown then
        return false
    end
    if not currentPath or not waypoints or #waypoints == 0 then
        return true
    end
    if not localHRP or not targetPos then
        return true
    end
    if isInAvoidFallZone(localHRP.Position) then
        return true
    end
    local targetMoved = math.huge
    if lastPathTargetPos and isValidVector3(lastPathTargetPos) then
        targetMoved = (lastPathTargetPos - targetPos).Magnitude
    end
    if targetMoved > CONFIG.pathRecomputeTargetDistance then
        return true
    end
    if timeNow - lastPathComputeTime > CONFIG.pathMaxAge then
        if targetMoved > CONFIG.pathRecomputeTargetDistance * 0.5 then
            return true
        end
    end
    if CONFIG.longRangeEnabled and currentPathGoal and targetPos then
        local targetDistance = (localHRP.Position - targetPos).Magnitude
        if targetDistance > CONFIG.longRangeSegmentDistance then
            local goalDistance = (localHRP.Position - currentPathGoal).Magnitude
            local goalToTarget = (currentPathGoal - targetPos).Magnitude
            if goalToTarget > CONFIG.longRangeRecomputeDistance
                and goalDistance <= CONFIG.longRangeRecomputeDistance then
                return true
            end
        end
    end
    local wp = waypoints[#waypoints]
    if wp and (wp.Position - targetPos).Magnitude > CONFIG.waypointSpacing * 2 then
        return true
    end
    return false
end

local function recomputePath(targetPos, force)
    if not localHRP or not targetPos then
        return
    end
    local timeNow = now()
    local cooldown = CONFIG.recomputeCooldown
    if force then
        cooldown = CONFIG.forceRecomputeCooldown or CONFIG.recomputeCooldown
    end
    if timeNow - lastPathRequestTime < cooldown then
        return
    end
    lastPathRequestTime = timeNow
    local startPos = getGroundedPosition(localHRP.Position, CONFIG.pathGroundHeight, CONFIG.pathGroundDepth)
    local goalPos = getPathGoalPosition(targetPos)
    goalPos = getGroundedPosition(goalPos, CONFIG.pathGroundHeight, CONFIG.pathGroundDepth)
    local newPath = computePathAsync(startPos, goalPos)
    if not newPath and goalPos and targetPos and (goalPos - targetPos).Magnitude > 1 then
        local groundedTarget = getGroundedPosition(targetPos, CONFIG.pathGroundHeight, CONFIG.pathGroundDepth)
        newPath = computePathAsync(startPos, groundedTarget)
        goalPos = groundedTarget
    end
    setNewPath(newPath, targetPos, goalPos)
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
    if isInAvoidFallZone(localHRP.Position) then
        return false
    end
    if not isDirectChaseSafe(targetPos) then
        return false
    end
    local obstacleHit = getObstacleHit(CONFIG.stepDistance)
    if obstacleHit and canStepUp(obstacleHit) then
        performJump(estimateRequiredJumpPower(CONFIG.stepHeight))
    end
    local distance = (localHRP.Position - targetPos).Magnitude
    if distance <= CONFIG.jumpMaxDistance then
        local pathLength = estimatePathLength()
        if pathLength > 0 and evaluateCutoffJump(pathLength, distance) then
            if tryDirectJumpTo(targetPos) then
                currentMode = "direct"
                return true
            end
        end
    end
    currentMode = "direct"
    moveToPosition(targetPos)
    return true
end

local function updatePathFollow(targetPos)
    if not targetPos or not localHRP then
        return
    end
    currentMode = "path"
    if not waypoints or #waypoints == 0 then
        recomputePath(targetPos, true)
        if not waypoints or #waypoints == 0 then
            if isDirectChaseSafe(targetPos) then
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
    moveToPosition(followWp.Position)
end

local function updateMovement(targetPos)
    if movementMode == "tween" then
        return
    end
    if updateDirectChase(targetPos) then
        return
    end
    if tryCutoffJump(targetPos) then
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
    if not CONFIG.dynamicSpeedEnabled or not targetPos or not localHRP then
        localHumanoid.WalkSpeed = CONFIG.baseWalkSpeed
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
    localHumanoid.WalkSpeed = CONFIG.baseWalkSpeed * dynamicSpeed * boost
end

local function keepSprintAlive()
    if not CONFIG.sprintEnabled then
        return
    end
    local timeNow = now()
    if lastSprintKeepAlive == 0 or timeNow - lastSprintKeepAlive >= CONFIG.sprintKeepAliveInterval then
        lastSprintKeepAlive = timeNow
        sendKeyEvent(true, CONFIG.sprintKey)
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
    if (localHRP.Position - targetPos).Magnitude <= CONFIG.approachClickDistance then
        performAttack()
    end
end

local function onHeartbeat(deltaTime)
    if isDestroyed then
        return
    end
    if not isActive then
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
    updateFallZones(localHRP.Position)
    checkFallRisk()

    if tweenRecomputePending then
        tweenRecomputePending = false
        recomputePath(targetPos, true)
    end

    local timeNow = now()
    if timeNow - lastPathUpdate >= CONFIG.pathUpdateInterval then
        lastPathUpdate = timeNow
        if shouldRecomputePath(targetPos) then
            recomputePath(targetPos, false)
        end
    end

    updateMovement(targetPos)
    handleStuck(targetPos)
    handleInteraction(targetPos)
    updateRunAnimation()
end

local function onInputBegan(input, gameProcessed)
    if gameProcessed then
        return
    end
    if input.KeyCode == CONFIG.activationKey then
        isActive = not isActive
        if not isActive then
            setMovementMode("normal")
            sendKeyEvent(false, CONFIG.sprintKey)
        end
    elseif input.KeyCode == CONFIG.destroyKey then
        isDestroyed = true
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
        clearDebugParts()
        if debugFolder then
            pcall(function()
                debugFolder:Destroy()
            end)
            debugFolder = nil
        end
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

UserInputService.InputBegan:Connect(onInputBegan)
UserInputService.InputEnded:Connect(onInputEnded)
RunService.Heartbeat:Connect(onHeartbeat)
