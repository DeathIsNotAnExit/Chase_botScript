-- LocalScript (client-side). Place in StarterPlayerScripts.
local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local VirtualInputManager = nil
pcall(function()
	VirtualInputManager = game:GetService("VirtualInputManager")
end)

local pcallFn = pcall
local typeofFn = typeof
local tonumberFn = tonumber
local typeFn = type

local function safeTypeof(value)
	if typeFn and typeFn(typeofFn) == "function" then
		return typeofFn(value)
	end
	if typeFn and typeFn(typeFn) == "function" then
		return typeFn(value)
	end
	return nil
end

local function safePcall(func, ...)
	if pcallFn then
		return pcallFn(func, ...)
	end
	return false, "pcall missing"
end

local LOCAL_PLAYER = Players.LocalPlayer
local CONFIG = {
	activationKey = Enum.KeyCode.M,
	destroyKey = Enum.KeyCode.P,
	distanceSpeedEnabled = true,
	distanceSpeedMinMultiplier = 1,
	distanceSpeedMaxMultiplier = 3,
	distanceSpeedNear = 30,
	distanceSpeedFar = 200,
	distanceSpeedResponse = 4,
	targetUpdateInterval = 0.4,
	pathUpdateInterval = 0.45,
	directMoveInterval = 0.1,
	loopCheckInterval = 0.4,
	maxTargetDistance = 1500,
	closeDistance = 60,
	healthBias = 40,
	lowHealthRatio = 0.4,
	predictionLeadMin = 0.1,
	predictionLeadMax = 0.8,
	loopProgressThreshold = 4,
	loopMaxSamples = 6,
	losToggleWindow = 3,
	losToggleThreshold = 3,
	sprintSpeed = 26,
	sprintKey = Enum.KeyCode.LeftShift,
	speedBoost = 30,
	speedBoostDuration = 1.8,
	approachClickDistance = 8,
	maxJumpPower = 120,
	jumpHeightBuffer = 2,
	jumpTriggerHeight = 4,
	jumpHorizontalDistance = 14,
	jumpCooldown = 0.65,
	jumpMinDistance = 3,
	jumpArcSampleDistance = 3,
	jumpSpeedMultiplier = 1.05,
	jumpSpeedMultiplierHigh = 1.25,
	maxFallAngle = 70,
	waypointSpacing = 2,
	maxVizPoints = 80,
	agentRadius = 2,
	agentHeight = 5,
	agentMaxSlope = 45,
	pathStuckTime = 1.0,
	pathProgressEpsilon = 0.6,
	pathRecomputeCooldown = 0.25,
	pathTargetRecomputeDistance = 6,
	pathMaxAge = 2.0,
	waypointBlockCheckInterval = 0.15,
	cutoffLookahead = 14,
	cutoffCheckInterval = 0.12,
	cutoffMinDistance = 4,
	gapCheckDepth = 12,
	gapCheckSpacing = 3,
	directStuckTime = 0.85,
	directProgressEpsilon = 0.6,
	sprintKeepAliveInterval = 0.75,
	startWaypointScanCount = 8,
	startWaypointForwardDot = -0.1,
	obstacleRayHeightLow = 1.2,
	obstacleRayHeightHigh = 3.6,
	obstacleSideOffset = 1.4,
	jumpArcSideOffset = 1.2,
	stepUpRayHeightLow = 1.1,
	stepUpRayHeightHigh = 3.2,
	stepUpCheckDistance = 3.5,
	stepUpCooldown = 0.6,
	obstacleJumpExtraHeight = 2.5,
	obstacleJumpMaxDistance = 12,
	gapJumpExtraHeight = 4,
	gapJumpMaxDistance = 18,
	jumpSearchStep = 2.5,
	highJumpDeltaY = 8,
	highJumpExtraHeight = 6,
	highJumpMaxDistance = 24,
	groundProbeRadius = 1.4,
	groundProbeMinHits = 2,
	fallCheckInterval = 0.15,
	fallMinDrop = 6,
	fallAvoidRadius = 7,
	fallAvoidDuration = 6,
	fallRepathCooldown = 0.7,
	stuckJumpDelay = 2,
	stuckTweenDelay = 4,
	stuckMoveEpsilon = 0.6,
	stuckCheckInterval = 0.15,
	tweenBypassDistance = 6,
	tweenBypassDuration = 0.45,
	tweenCooldown = 2,
	useDirectionalMove = false,
	pathFollowLookahead = 3,
	animMoveEpsilon = 0.25,
	animCheckInterval = 0.1,
	animStopDelay = 0.25,
	terrainMaxSlope = 35,
	tweenPathEnabled = true,
	tweenPathDuration = 2.4,
	tweenPathMaxWaypoints = 6,
	tweenPathMaxDistance = 28,
	stuckWaypointThreshold = 5,
	stuckWaypointWindow = 6,
	stuckPointRadius = 3,
	pathRecomputeWindow = 4,
	pathRecomputeThreshold = 4,
	pathRecomputeDistanceEpsilon = 2,
	jumpPreferPathRatio = 1.25,
	logThrottleInterval = 1.5,
	logErrorThrottle = 4,
	enablePathWalkableCheck = false,
	useSmartStartWaypoint = false,
}

local GROUND_PROBE_RADIUS = CONFIG.groundProbeRadius or math.max(CONFIG.agentRadius * 0.6, 1)
local GROUND_PROBE_OFFSETS = {
	Vector3.new(0, 0, 0),
	Vector3.new(GROUND_PROBE_RADIUS, 0, 0),
	Vector3.new(-GROUND_PROBE_RADIUS, 0, 0),
	Vector3.new(0, 0, GROUND_PROBE_RADIUS),
	Vector3.new(0, 0, -GROUND_PROBE_RADIUS),
}
local OBSTACLE_SIDE_OFFSET = CONFIG.obstacleSideOffset or math.max(CONFIG.agentRadius * 0.7, 1)
local OBSTACLE_SIDE_OFFSETS = { 0, OBSTACLE_SIDE_OFFSET, -OBSTACLE_SIDE_OFFSET }
local OBSTACLE_RAY_HEIGHTS = { CONFIG.obstacleRayHeightLow, CONFIG.obstacleRayHeightHigh }
local JUMP_ARC_SIDE_OFFSET = CONFIG.jumpArcSideOffset or math.max(CONFIG.agentRadius * 0.6, 1)
local JUMP_ARC_SIDE_OFFSETS = { 0, JUMP_ARC_SIDE_OFFSET, -JUMP_ARC_SIDE_OFFSET }

local logTag = "[Bot]"

local botActive = false
local destroyed = false

local localCharacter = nil
local localHumanoid = nil
local localHRP = nil
local defaultWalkSpeed = nil
local defaultJumpPower = nil
local defaultJumpHeight = nil
local desiredWalkSpeed = nil
local sprintHeld = false

local currentTarget = nil
local currentTargetPlayer = nil
local currentTargetChar = nil
local currentTargetHumanoid = nil
local currentTargetHRP = nil

local currentPath = nil
local currentWaypoints = nil
local currentWaypointIndex = 0
local currentMode = "idle"
local pathBlockedConnection = nil
local pathRecomputeRequested = false

local lastPathUpdate = 0
local lastTargetUpdate = 0
local lastDirectMove = 0
local lastAttackTime = 0
local lastPathComputeAttempt = 0
local lastWaypointDistance = nil
local lastWaypointProgressTime = 0
local lastWaypointBlockCheck = 0
local lastJumpTime = 0
local lastPathTarget = nil
local lastCutoffCheck = 0
local lastPathComputeTime = 0
local lastDirectDistance = nil
local lastDirectProgressTime = 0
local lastSprintKeepAlive = 0
local lastFallCheck = 0
local lastFallRecordTime = 0
local lastGroundedPos = nil
local lastGroundedTime = 0
local lastStepUpTime = 0
local lastMoveSampleTime = 0
local lastMovePos = nil
local lastMovedTime = 0
local lastStuckJumpTime = 0
local lastSpeedUpdateTime = 0
local pathRecomputeCount = 0
local lastPathRecomputeTime = 0
local lastPathRecomputeDistance = nil
local lastTweenTime = 0
local tweening = false
local activeTween = nil
local movementMode = "normal"
local lastAnimSampleTime = 0
local lastAnimPos = nil
local lastAnimMoveTime = 0
local isActuallyMoving = false
local stuckPointHistory = {}
local directJumpTarget = nil
local directJumpSolution = nil
local directJumpReason = nil
local directJumpExpire = 0

local fallAvoidZones = {}

local adaptiveLeadMultiplier = 1
local adaptivePathInterval = CONFIG.pathUpdateInterval

local movementConnection = nil
local inputConnection = nil
local characterAddedConnection = nil
local playerRemovingConnection = nil

local highlight = nil
local vizFolder = nil
local playersFolder = nil
local playersFolderConn = nil
local playersFolderRemovedConn = nil
local playersFolderChildAddedConn = nil
local playersFolderChildRemovedConn = nil
local survivorModels = {}

local targetProfiles = {}
local loopState = {
	samples = {},
	lastLos = nil,
	lastToggleTime = 0,
	losToggleCount = 0,
	boosted = false,
	boostEnd = 0,
}

local runAnimation = nil
local runTrack = nil
local runTrackSpeed = nil
local runAnimationWarned = false
local resetRunAnimation = nil
local loadRunTrack = nil

local function log(message)
	print(logTag .. " " .. message)
end

local function warnLog(message)
	warn(logTag .. " " .. message)
end

local logCooldowns = {}
local function logThrottled(key, message, cooldown, warnMessage)
	local now = os.clock()
	local limit = cooldown or (CONFIG.logThrottleInterval or 1.5)
	if not logCooldowns[key] or now - logCooldowns[key] >= limit then
		logCooldowns[key] = now
		if warnMessage then
			warnLog(message)
		else
			log(message)
		end
	end
end

local function safeCall(key, callback)
	local ok, err = xpcall(callback, function(message)
		local text = message
		if text == nil or text == "" then
			text = "unknown error"
		end
		local trace = debug.traceback(tostring(text), 2)
		trace = trace:gsub("[\n\r]+", " | "):gsub("\t", " ")
		if #trace > 360 then
			trace = trace:sub(1, 360) .. "..."
		end
		return trace
	end)
	if not ok then
		logThrottled(key, "Call failed: " .. tostring(err), CONFIG.logErrorThrottle, true)
	end
	return ok
end

local function safeConnect(key, signal, callback)
	return signal:Connect(function(...)
		local args = table.pack(...)
		safeCall(key, function()
			callback(table.unpack(args, 1, args.n))
		end)
	end)
end

local function getPlayersFolder()
	if playersFolder and playersFolder.Parent == Workspace then
		return playersFolder
	end
	playersFolder = Workspace:FindFirstChild("Players")
	return playersFolder
end

local function removeSurvivorModel(model)
	for i = #survivorModels, 1, -1 do
		if survivorModels[i] == model then
			table.remove(survivorModels, i)
		end
	end
end

local function rebuildSurvivorModels()
	table.clear(survivorModels)
	local folder = getPlayersFolder()
	if not folder then
		return
	end
	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("Model") then
			table.insert(survivorModels, child)
		end
	end
end

local function detachPlayersFolderConnections()
	if playersFolderChildAddedConn then
		playersFolderChildAddedConn:Disconnect()
		playersFolderChildAddedConn = nil
	end
	if playersFolderChildRemovedConn then
		playersFolderChildRemovedConn:Disconnect()
		playersFolderChildRemovedConn = nil
	end
end

local function attachPlayersFolderConnections(folder)
	detachPlayersFolderConnections()
	if not folder then
		return
	end
	playersFolderChildAddedConn = safeConnect("players-folder-add", folder.ChildAdded, function(child)
		if child:IsA("Model") then
			table.insert(survivorModels, child)
		end
	end)
	playersFolderChildRemovedConn = safeConnect("players-folder-remove", folder.ChildRemoved, function(child)
		removeSurvivorModel(child)
	end)
end

local function refreshPlayersFolder()
	local folder = getPlayersFolder()
	attachPlayersFolderConnections(folder)
	rebuildSurvivorModels()
end

local function startPlayersFolderWatch()
	refreshPlayersFolder()
	if playersFolderConn then
		playersFolderConn:Disconnect()
		playersFolderConn = nil
	end
	if playersFolderRemovedConn then
		playersFolderRemovedConn:Disconnect()
		playersFolderRemovedConn = nil
	end
	playersFolderConn = safeConnect("players-folder-watch-add", Workspace.ChildAdded, function(child)
		if child.Name == "Players" then
			playersFolder = child
			refreshPlayersFolder()
		end
	end)
	playersFolderRemovedConn = safeConnect("players-folder-watch-remove", Workspace.ChildRemoved, function(child)
		if child == playersFolder then
			playersFolder = nil
			detachPlayersFolderConnections()
			table.clear(survivorModels)
		end
	end)
end

local function getPlayersFolderCharacter(player)
	local folder = getPlayersFolder()
	if not folder then
		return nil
	end
	return folder:FindFirstChild(player.Name)
end

local function resolveCharacterForPlayer(player)
	local character = getPlayersFolderCharacter(player)
	if not character then
		character = player.Character
	end
	if not character then
		return nil, nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local hrp = character:FindFirstChild("HumanoidRootPart")
	return character, humanoid, hrp
end

local function getPlayerDataFromCharacter(character)
	if not character or not character:IsA("Model") then
		return nil, nil, nil, nil
	end
	if character.Name == LOCAL_PLAYER.Name then
		return nil, nil, nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not hrp then
		return nil, nil, nil, nil
	end
	local player = Players:GetPlayerFromCharacter(character)
	if not player or player == LOCAL_PLAYER then
		return nil, nil, nil, nil
	end
	return player, humanoid, hrp, character
end

local function cacheLocalCharacter()
	local character, humanoid, hrp = resolveCharacterForPlayer(LOCAL_PLAYER)
	localCharacter = character
	localHumanoid = humanoid
	localHRP = hrp
	if localHumanoid then
		localHumanoid.UseJumpPower = true
		defaultWalkSpeed = localHumanoid.WalkSpeed
		defaultJumpPower = localHumanoid.JumpPower
		defaultJumpHeight = (defaultJumpPower * defaultJumpPower) / (2 * Workspace.Gravity)
		resetRunAnimation()
		loadRunTrack()
		if botActive then
			applyDesiredSpeed("sprint")
			setSprintState(true)
		end
	end
end

local function applyWalkSpeed(speed, reason)
	if not localHumanoid or not speed then
		return
	end
	if desiredWalkSpeed ~= speed then
		desiredWalkSpeed = speed
		localHumanoid.WalkSpeed = speed
		if reason then
			log(("Speed -> %.1f (%s)"):format(speed, reason))
		end
	end
end

local function getBaseSpeed()
	return math.max(defaultWalkSpeed or 16, CONFIG.sprintSpeed)
end

local function getDistanceSpeedMultiplier(distance)
	if not CONFIG.distanceSpeedEnabled or not distance then
		return 1
	end
	local minDist = math.max(CONFIG.distanceSpeedNear, 1)
	local maxDist = math.max(CONFIG.distanceSpeedFar, minDist + 1)
	local t = math.clamp((distance - minDist) / (maxDist - minDist), 0, 1)
	return CONFIG.distanceSpeedMinMultiplier
		+ (CONFIG.distanceSpeedMaxMultiplier - CONFIG.distanceSpeedMinMultiplier) * t
end

local function computeDesiredSpeed()
	local speed = getBaseSpeed()
	if CONFIG.distanceSpeedEnabled and currentTargetHRP and localHRP then
		local distance = (currentTargetHRP.Position - localHRP.Position).Magnitude
		speed = speed * getDistanceSpeedMultiplier(distance)
	end
	if loopState.boosted then
		speed = math.max(speed, CONFIG.speedBoost)
	end
	return speed
end

local function applyDesiredSpeed(reason)
	lastSpeedUpdateTime = os.clock()
	applyWalkSpeed(computeDesiredSpeed(), reason)
end

local function updateDynamicSpeed()
	if not CONFIG.distanceSpeedEnabled then
		return
	end
	if not localHumanoid or not localHRP or not currentTargetHRP then
		return
	end
	local now = os.clock()
	local dt = now - lastSpeedUpdateTime
	if dt <= 0 then
		dt = 1 / 60
	end
	lastSpeedUpdateTime = now
	local targetSpeed = computeDesiredSpeed()
	local currentSpeed = localHumanoid.WalkSpeed
	local alpha = 1 - math.exp(-CONFIG.distanceSpeedResponse * dt)
	local newSpeed = currentSpeed + (targetSpeed - currentSpeed) * alpha
	applyWalkSpeed(newSpeed, nil)
end

local function sendSprintInput(enabled)
	if VirtualInputManager then
		VirtualInputManager:SendKeyEvent(enabled, CONFIG.sprintKey, false, game)
	elseif enabled and type(keypress) == "function" then
		keypress(CONFIG.sprintKey)
	elseif not enabled and type(keyrelease) == "function" then
		keyrelease(CONFIG.sprintKey)
	end
end

local function sendJumpInput()
	if VirtualInputManager then
		VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
		VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
	elseif type(keypress) == "function" then
		keypress(Enum.KeyCode.Space)
		if type(keyrelease) == "function" then
			keyrelease(Enum.KeyCode.Space)
		end
	end
end

local function setSprintState(enabled)
	if sprintHeld == enabled then
		return
	end
	sprintHeld = enabled
	sendSprintInput(enabled)
	lastSprintKeepAlive = os.clock()
end

local function maintainSprintHold()
	if not sprintHeld then
		return
	end
	local now = os.clock()
	if now - lastSprintKeepAlive >= CONFIG.sprintKeepAliveInterval then
		sendSprintInput(true)
		lastSprintKeepAlive = now
	end
end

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

local function resolveRunAnimation()
	local folder = getPlayersFolder()
	local playerModel = folder and folder:FindFirstChild(LOCAL_PLAYER.Name)
	local animate = playerModel and playerModel:FindFirstChild("Animate")
	local anims = animate and animate:FindFirstChild("Anims")
	local default = anims and anims:FindFirstChild("Default")
	local run = default and default:FindFirstChild("Run")
	if run and run:IsA("Animation") then
		return run
	end
	if localCharacter then
		local animateChar = localCharacter:FindFirstChild("Animate")
		local animsChar = animateChar and animateChar:FindFirstChild("Anims")
		local defaultChar = animsChar and animsChar:FindFirstChild("Default")
		local runChar = defaultChar and defaultChar:FindFirstChild("Run")
		if runChar and runChar:IsA("Animation") then
			return runChar
		end
	end
	return nil
end

resetRunAnimation = function()
	if runTrack then
		runTrack:Stop(0.1)
		runTrack:Destroy()
		runTrack = nil
	end
	runAnimation = nil
	runTrackSpeed = nil
	runAnimationWarned = false
end

loadRunTrack = function()
	if not localHumanoid then
		return
	end
	local anim = resolveRunAnimation()
	if not anim then
		if not runAnimationWarned then
			warnLog("Run animation not found in workspace.Players.<player>.Animate.Anims.Default.Run")
			runAnimationWarned = true
		end
		return
	end
	if runAnimation ~= anim then
		resetRunAnimation()
		runAnimation = anim
	end
	if runTrack then
		return
	end
	local animator = getAnimator()
	if not animator then
		return
	end
	runTrack = animator:LoadAnimation(runAnimation)
	runTrack.Priority = Enum.AnimationPriority.Movement
	runTrack.Looped = true
end

local function setRunActive(active)
	if not localHumanoid then
		return
	end
	if active then
		loadRunTrack()
		if runTrack then
			local speed = math.clamp((localHumanoid.WalkSpeed or 16) / 16, 0.85, 1.8)
			if not runTrack.IsPlaying then
				runTrack:Play(0.1, 1, speed)
				runTrackSpeed = speed
			elseif not runTrackSpeed or math.abs(runTrackSpeed - speed) > 0.05 then
				runTrack:AdjustSpeed(speed)
				runTrackSpeed = speed
			end
		end
	else
		if runTrack and runTrack.IsPlaying then
			runTrack:Stop(0.15)
		end
	end
end

local function getVizFolder()
	if vizFolder and vizFolder.Parent then
		return vizFolder
	end
	vizFolder = Instance.new("Folder")
	vizFolder.Name = "__BotViz"
	vizFolder.Parent = Workspace
	return vizFolder
end

local function clearVisualization()
	if vizFolder then
		vizFolder:ClearAllChildren()
	end
end

local function drawPoint(position, color, size)
	local point = Instance.new("Part")
	point.Shape = Enum.PartType.Ball
	point.Size = Vector3.new(size, size, size)
	point.Anchored = true
	point.CanCollide = false
	point.Material = Enum.Material.Neon
	point.Color = color
	point.CFrame = CFrame.new(position)
	point.Parent = getVizFolder()
	return point
end

local function drawSegment(a, b, color)
	local distance = (b - a).Magnitude
	if distance < 0.1 then
		return
	end
	local part = Instance.new("Part")
	part.Size = Vector3.new(0.2, 0.2, distance)
	part.Anchored = true
	part.CanCollide = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.CFrame = CFrame.lookAt((a + b) * 0.5, b)
	part.Parent = getVizFolder()
	return part
end

local function visualizePath(waypoints)
	clearVisualization()
	if not waypoints or #waypoints == 0 then
		return
	end
	local pathColor = Color3.fromRGB(18, 90, 30)
	local waypointColor = Color3.fromRGB(140, 230, 160)
	local step = 1
	if #waypoints > CONFIG.maxVizPoints then
		step = math.ceil(#waypoints / CONFIG.maxVizPoints)
	end

	local lastIndex = 1
	for i = 1, #waypoints - step, step do
		local nextIndex = math.min(i + step, #waypoints)
		drawSegment(waypoints[i].Position, waypoints[nextIndex].Position, pathColor)
		drawPoint(waypoints[i].Position, waypointColor, 0.5)
		lastIndex = nextIndex
	end
	drawPoint(waypoints[lastIndex].Position, waypointColor, 0.5)
	drawPoint(waypoints[#waypoints].Position, waypointColor, 0.8)
end

local function visualizeFailedTarget(targetPos)
	clearVisualization()
	if not targetPos then
		return
	end
	drawPoint(targetPos, Color3.fromRGB(220, 60, 60), 0.9)
end

local function setHighlight(targetCharacter)
	if highlight then
		highlight:Destroy()
		highlight = nil
	end
	if not targetCharacter then
		return
	end
	local newHighlight = Instance.new("Highlight")
	newHighlight.Name = "BotTargetHighlight"
	newHighlight.Adornee = targetCharacter
	newHighlight.FillColor = Color3.fromRGB(255, 90, 90)
	newHighlight.OutlineColor = Color3.fromRGB(255, 220, 220)
	newHighlight.FillTransparency = 0.4
	newHighlight.OutlineTransparency = 0
	newHighlight.Parent = targetCharacter
	highlight = newHighlight
end

local function updateProfile(player, hrp)
	local now = os.clock()
	local profile = targetProfiles[player.UserId]
	if not profile then
		profile = {
			lastPos = hrp.Position,
			lastVel = hrp.AssemblyLinearVelocity,
			lastTime = now,
			avgSpeed = 0,
			avgTurn = 0,
		}
		targetProfiles[player.UserId] = profile
		return profile
	end

	local dt = math.max(now - profile.lastTime, 1 / 60)
	local velocity = hrp.AssemblyLinearVelocity
	local speed = velocity.Magnitude
	local turn = (velocity - profile.lastVel).Magnitude / dt

	profile.avgSpeed = profile.avgSpeed + (speed - profile.avgSpeed) * 0.2
	profile.avgTurn = profile.avgTurn + (turn - profile.avgTurn) * 0.2
	profile.lastVel = velocity
	profile.lastPos = hrp.Position
	profile.lastTime = now

	return profile
end

local function updateAdaptiveSettings(profile)
	local newLeadMultiplier = 1
	local newPathInterval = CONFIG.pathUpdateInterval

	if profile.avgTurn > 80 then
		newLeadMultiplier = 0.6
		newPathInterval = CONFIG.pathUpdateInterval * 0.6
	elseif profile.avgSpeed > 18 then
		newLeadMultiplier = 1.2
	end

	if math.abs(newLeadMultiplier - adaptiveLeadMultiplier) > 0.05 then
		adaptiveLeadMultiplier = newLeadMultiplier
		log(("Adapt: lead multiplier %.2f"):format(adaptiveLeadMultiplier))
	end

	if math.abs(newPathInterval - adaptivePathInterval) > 0.05 then
		adaptivePathInterval = newPathInterval
		log(("Adapt: path interval %.2f"):format(adaptivePathInterval))
	end
end

local function scoreTarget(localPos, humanoid, hrp)
	local distance = (hrp.Position - localPos).Magnitude
	local healthRatio = 1
	if humanoid.MaxHealth > 0 then
		healthRatio = math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1)
	end

	local score = distance - (1 - healthRatio) * CONFIG.healthBias
	if distance <= CONFIG.closeDistance then
		score = score * 0.6
	end

	return score, distance, healthRatio
end

local function pickBestTarget()
	if not localHRP then
		return nil
	end

	local best = nil
	local bestScore = math.huge
	local folder = getPlayersFolder()
	if folder then
		if #survivorModels == 0 then
			rebuildSurvivorModels()
		end
		for _, character in ipairs(survivorModels) do
			if character.Parent == folder then
				local player, humanoid, hrp, model = getPlayerDataFromCharacter(character)
				if humanoid and hrp and humanoid.Health > 0 then
					local score, distance, healthRatio = scoreTarget(localHRP.Position, humanoid, hrp)
					if distance <= CONFIG.maxTargetDistance and score < bestScore then
						bestScore = score
						best = {
							player = player,
							character = model,
							humanoid = humanoid,
							hrp = hrp,
							distance = distance,
							healthRatio = healthRatio,
							score = score,
						}
					end
				end
			end
		end
	else
		for _, player in ipairs(Players:GetPlayers()) do
			if player ~= LOCAL_PLAYER then
				local character, humanoid, hrp = resolveCharacterForPlayer(player)
				if humanoid and hrp and humanoid.Health > 0 then
					local score, distance, healthRatio = scoreTarget(localHRP.Position, humanoid, hrp)
					if distance <= CONFIG.maxTargetDistance and score < bestScore then
						bestScore = score
						best = {
							player = player,
							character = character,
							humanoid = humanoid,
							hrp = hrp,
							distance = distance,
							healthRatio = healthRatio,
							score = score,
						}
					end
				end
			end
		end
	end

	return best
end

local function hasLineOfSight(fromPos, toPos, targetCharacter)
	local direction = toPos - fromPos
	if direction.Magnitude < 0.1 then
		return true
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude = {}
	if localCharacter then
		table.insert(exclude, localCharacter)
	end
	if targetCharacter then
		table.insert(exclude, targetCharacter)
	end
	local folder = getPlayersFolder()
	if folder then
		table.insert(exclude, folder)
	end
	if vizFolder then
		table.insert(exclude, vizFolder)
	end
	params.FilterDescendantsInstances = exclude
	params.IgnoreWater = true
	local result = Workspace:Raycast(fromPos, direction, params)
	if not result then
		return true
	end
	if targetCharacter and result.Instance:IsDescendantOf(targetCharacter) then
		return true
	end
	return false
end

local function isBlockingInstance(instance)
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

local function isAliveInstance(instance)
	return instance ~= nil and instance.Parent ~= nil
end

local function isFiniteNumber(value)
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function isFiniteVector3(value)
	return typeof(value) == "Vector3"
		and isFiniteNumber(value.X)
		and isFiniteNumber(value.Y)
		and isFiniteNumber(value.Z)
end

local function getSurfaceSlopeDegrees(normal)
	local up = Vector3.new(0, 1, 0)
	local dot = math.clamp(normal:Dot(up), -1, 1)
	return math.deg(math.acos(dot))
end

local function isWalkableHit(result)
	if not result or not isBlockingInstance(result.Instance) then
		return false
	end
	local maxSlope = CONFIG.agentMaxSlope
	if result.Instance:IsA("Terrain") then
		maxSlope = math.min(maxSlope, CONFIG.terrainMaxSlope)
	end
	local slope = getSurfaceSlopeDegrees(result.Normal)
	return slope <= maxSlope
end

local function getSideVector(direction)
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 0.05 then
		return Vector3.new(1, 0, 0)
	end
	return Vector3.new(-flat.Z, 0, flat.X).Unit
end

local function distanceToSegment2D(point, a, b)
	local ap = Vector2.new(point.X - a.X, point.Z - a.Z)
	local ab = Vector2.new(b.X - a.X, b.Z - a.Z)
	local abLenSq = ab:Dot(ab)
	if abLenSq <= 0.001 then
		return ap.Magnitude
	end
	local t = math.clamp(ap:Dot(ab) / abLenSq, 0, 1)
	local closest = Vector2.new(a.X, a.Z) + ab * t
	return (Vector2.new(point.X, point.Z) - closest).Magnitude
end

local function cleanupFallZones(now)
	if #fallAvoidZones == 0 then
		return
	end
	for i = #fallAvoidZones, 1, -1 do
		if now - fallAvoidZones[i].time > CONFIG.fallAvoidDuration then
			table.remove(fallAvoidZones, i)
		end
	end
end

local function addFallAvoidZone(position)
	if not position then
		return
	end
	table.insert(fallAvoidZones, {
		position = position,
		time = os.clock(),
		radius = CONFIG.fallAvoidRadius,
	})
end

local function isSegmentInAvoidZone(fromPos, toPos)
	if #fallAvoidZones == 0 then
		return false
	end
	local now = os.clock()
	cleanupFallZones(now)
	for _, zone in ipairs(fallAvoidZones) do
		if distanceToSegment2D(zone.position, fromPos, toPos) <= zone.radius then
			return true
		end
	end
	return false
end

local function getMovementRaycastParams()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude = {}
	if localCharacter then
		table.insert(exclude, localCharacter)
	end
	if currentTargetChar then
		table.insert(exclude, currentTargetChar)
	end
	local folder = getPlayersFolder()
	if folder then
		table.insert(exclude, folder)
	end
	if vizFolder then
		table.insert(exclude, vizFolder)
	end
	params.FilterDescendantsInstances = exclude
	params.IgnoreWater = true
	pcall(function()
		params.RespectCanCollide = true
	end)
	return params
end

local function isSegmentBlocked(fromPos, toPos)
	local direction = toPos - fromPos
	if direction.Magnitude < 0.1 then
		return false
	end
	if isSegmentInAvoidZone(fromPos, toPos) then
		return true
	end
	local params = getMovementRaycastParams()
	local side = getSideVector(direction)
	for _, sideOffset in ipairs(OBSTACLE_SIDE_OFFSETS) do
		for _, height in ipairs(OBSTACLE_RAY_HEIGHTS) do
			local origin = fromPos + side * sideOffset + Vector3.new(0, height, 0)
			local result = Workspace:Raycast(origin, direction, params)
			if result and isBlockingInstance(result.Instance) then
				return true
			end
		end
	end
	return false
end

local function getMoveSpeed()
	if localHumanoid then
		return math.max(localHumanoid.WalkSpeed, 1)
	end
	return math.max(desiredWalkSpeed or defaultWalkSpeed or 16, 1)
end

local function hasGroundBelow(position, depth)
	local params = getMovementRaycastParams()
	local origin = position + Vector3.new(0, 2, 0)
	local hits = 0
	for _, offset in ipairs(GROUND_PROBE_OFFSETS) do
		local result = Workspace:Raycast(origin + offset, Vector3.new(0, -depth, 0), params)
		if result and isWalkableHit(result) then
			hits = hits + 1
			if hits >= CONFIG.groundProbeMinHits then
				return true
			end
		end
	end
	return false
end

local function getGroundHit(position, depth)
	local params = getMovementRaycastParams()
	local origin = position + Vector3.new(0, 6, 0)
	local result = Workspace:Raycast(origin, Vector3.new(0, -depth, 0), params)
	if result and isWalkableHit(result) then
		return result
	end
	return nil
end

local function getGroundHitRaw(position, depth)
	local params = getMovementRaycastParams()
	local origin = position + Vector3.new(0, 6, 0)
	return Workspace:Raycast(origin, Vector3.new(0, -depth, 0), params)
end

local function getMaxSlopeBetween(fromPos, toPos)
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

local function isGapBetween(fromPos, toPos)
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

local function canWalkDirectly(fromPos, toPos)
	if isSegmentBlocked(fromPos, toPos) then
		return false
	end
	if isGapBetween(fromPos, toPos) then
		return false
	end
	return true
end

local function computeJumpPowerForHeight(height)
	local gravity = Workspace.Gravity
	return math.sqrt(2 * gravity * height)
end

local function getJumpPowerForDeltaY(deltaY, extraHeight)
	if not defaultJumpPower then
		return nil
	end
	if deltaY <= 0 and (not extraHeight or extraHeight <= 0) then
		return defaultJumpPower
	end
	local desiredHeight = deltaY + CONFIG.jumpHeightBuffer
	if extraHeight and extraHeight > 0 then
		if deltaY <= 0 then
			desiredHeight = (defaultJumpHeight or desiredHeight) + extraHeight
		else
			desiredHeight = desiredHeight + extraHeight
		end
	end
	local requiredJumpPower = computeJumpPowerForHeight(desiredHeight)
	return math.clamp(requiredJumpPower, defaultJumpPower, CONFIG.maxJumpPower)
end

local function computeJumpTime(jumpPower, deltaY, gravity)
	local discriminant = jumpPower * jumpPower - 2 * gravity * deltaY
	if discriminant < 0 then
		return nil
	end
	local time = (jumpPower + math.sqrt(discriminant)) / gravity
	if time <= 0 then
		return nil
	end
	return time
end

local function computeJumpSolution(fromPos, toPos, walkSpeed, ignoreMinDistance, extraHeight)
	local delta = toPos - fromPos
	local horizontal = Vector3.new(delta.X, 0, delta.Z).Magnitude
	local deltaY = delta.Y
	if not ignoreMinDistance
		and horizontal < CONFIG.jumpMinDistance
		and math.abs(deltaY) < CONFIG.jumpTriggerHeight
	then
		return nil
	end
	local jumpPower = getJumpPowerForDeltaY(deltaY, extraHeight)
	if not jumpPower then
		return nil
	end
	local gravity = Workspace.Gravity
	local time = computeJumpTime(jumpPower, deltaY, gravity)
	if not time then
		return nil
	end
	local requiredSpeed = horizontal / time
	local maxSpeed = (walkSpeed or getMoveSpeed()) * CONFIG.jumpSpeedMultiplier
	if extraHeight and extraHeight > 0 then
		maxSpeed = maxSpeed * CONFIG.jumpSpeedMultiplierHigh
	end
	if requiredSpeed > maxSpeed then
		return nil
	end
	local fallAngle = math.deg(math.atan2(math.abs(deltaY), math.max(horizontal, 0.01)))
	if deltaY < 0 and fallAngle > CONFIG.maxFallAngle then
		return nil
	end
	return {
		time = time,
		jumpPower = jumpPower,
		horizontal = horizontal,
		vertical = deltaY,
		requiredSpeed = requiredSpeed,
		fallAngle = fallAngle,
	}
end

local function isJumpArcClear(fromPos, toPos, solution)
	local delta = toPos - fromPos
	local horizontal = Vector3.new(delta.X, 0, delta.Z)
	local distance = horizontal.Magnitude
	if distance < 0.1 then
		return true
	end
	local dir = horizontal.Unit
	local side = getSideVector(horizontal)
	local gravity = Workspace.Gravity
	local timeTotal = solution.time
	local speed = math.max(solution.requiredSpeed, 0.1)
	local steps = math.clamp(math.floor(distance / CONFIG.jumpArcSampleDistance), 6, 20)
	local params = getMovementRaycastParams()
	for _, sideOffset in ipairs(JUMP_ARC_SIDE_OFFSETS) do
		local lastPos = fromPos + side * sideOffset
		for i = 1, steps do
			local t = timeTotal * (i / steps)
			local pos = fromPos
				+ side * sideOffset
				+ dir * speed * t
				+ Vector3.new(0, solution.jumpPower * t - 0.5 * gravity * t * t, 0)
			local hit = Workspace:Raycast(lastPos, pos - lastPos, params)
			if hit and isBlockingInstance(hit.Instance) then
				return false
			end
			lastPos = pos
		end
	end
	return true
end

local function canJumpTo(fromPos, toPos, ignoreMinDistance, extraHeight)
	if isSegmentInAvoidZone(fromPos, toPos) then
		return nil
	end
	local solution = computeJumpSolution(fromPos, toPos, getMoveSpeed(), ignoreMinDistance, extraHeight)
	if not solution then
		return nil
	end
	if not isJumpArcClear(fromPos, toPos, solution) then
		return nil
	end
	return solution
end

local function triggerJump(solution, reason)
	if not localHumanoid or not solution then
		return false
	end
	local now = os.clock()
	if now - lastJumpTime < CONFIG.jumpCooldown then
		return false
	end
	localHumanoid.JumpPower = solution.jumpPower
	localHumanoid.Jump = true
	sendJumpInput()
	lastJumpTime = now
	if reason then
		log(("Jump triggered %s (dy=%.1f, dist=%.1f, ang=%.1f)"):format(
			reason,
			solution.vertical,
			solution.horizontal,
			solution.fallAngle
		))
	end
	return true
end

local function adjustJumpForTarget(targetPos)
	if not localHumanoid or not localHRP or not defaultJumpPower then
		return
	end
	if not isFiniteVector3(targetPos) or not isFiniteVector3(localHRP.Position) then
		return
	end
	local deltaY = targetPos.Y - localHRP.Position.Y
	local extraHeight = 0
	if deltaY >= CONFIG.highJumpDeltaY then
		extraHeight = CONFIG.highJumpExtraHeight
	end
	local desiredPower = getJumpPowerForDeltaY(deltaY, extraHeight)
	if not desiredPower then
		return
	end
	if math.abs(localHumanoid.JumpPower - desiredPower) > 0.1 then
		localHumanoid.JumpPower = desiredPower
		log(("JumpPower set %.1f (dy=%.1f)"):format(desiredPower, deltaY))
	end
end

local function tryJumpTo(targetPos, force, extraHeight)
	if not localHumanoid or not localHRP then
		return
	end
	local now = os.clock()
	if now - lastJumpTime < CONFIG.jumpCooldown then
		return
	end
	local solution = computeJumpSolution(localHRP.Position, targetPos, getMoveSpeed(), force, extraHeight)
	if not solution then
		return
	end
	if not force
		and math.abs(solution.vertical) < CONFIG.jumpTriggerHeight
		and solution.horizontal > CONFIG.jumpHorizontalDistance
	then
		return
	end
	localHumanoid.JumpPower = solution.jumpPower
	localHumanoid.Jump = true
	sendJumpInput()
	lastJumpTime = now
	log(("Jump triggered (dy=%.1f, dist=%.1f, ang=%.1f)"):format(
		solution.vertical,
		solution.horizontal,
		solution.fallAngle
	))
end

local function isLowObstacleAhead(fromPos, toPos)
	local direction = toPos - fromPos
	local flat = Vector3.new(direction.X, 0, direction.Z)
	local distance = flat.Magnitude
	if distance < 0.1 then
		return false
	end
	local dir = flat.Unit
	local params = getMovementRaycastParams()
	local checkDistance = math.min(distance, CONFIG.stepUpCheckDistance)
	local lowOrigin = fromPos + Vector3.new(0, CONFIG.stepUpRayHeightLow, 0)
	local lowHit = Workspace:Raycast(lowOrigin, dir * checkDistance, params)
	if lowHit and isBlockingInstance(lowHit.Instance) then
		local highOrigin = fromPos + Vector3.new(0, CONFIG.stepUpRayHeightHigh, 0)
		local highHit = Workspace:Raycast(highOrigin, dir * checkDistance, params)
		if not highHit then
			return true
		end
	end
	return false
end

local function tryStepUp(targetPos, reason)
	if not localHumanoid or not localHRP then
		return false
	end
	local now = os.clock()
	if now - lastStepUpTime < CONFIG.stepUpCooldown then
		return false
	end
	if not isLowObstacleAhead(localHRP.Position, targetPos) then
		return false
	end
	lastStepUpTime = now
	local beforeJump = lastJumpTime
	tryJumpTo(targetPos, true, CONFIG.obstacleJumpExtraHeight)
	if lastJumpTime == beforeJump then
		return false
	end
	if reason then
		log("Step-up jump: " .. reason)
	end
	return true
end

local function getExtraHeightForTarget(targetPos, fallback)
	if not localHRP or not targetPos then
		return fallback
	end
	local deltaY = targetPos.Y - localHRP.Position.Y
	if deltaY >= CONFIG.highJumpDeltaY then
		return math.max(fallback or 0, CONFIG.highJumpExtraHeight)
	end
	return fallback
end

local function shouldAttemptHighJump(targetPos)
	if not localHRP or not targetPos then
		return false
	end
	local delta = targetPos - localHRP.Position
	local horizontal = Vector3.new(delta.X, 0, delta.Z).Magnitude
	return delta.Y >= CONFIG.highJumpDeltaY and horizontal <= CONFIG.highJumpMaxDistance
end

local function findJumpLandingAhead(fromPos, toPos, maxDistance, extraHeight, requireGap, requireBlocked)
	local delta = toPos - fromPos
	local horizontal = Vector3.new(delta.X, 0, delta.Z)
	local distance = horizontal.Magnitude
	if distance < 0.1 then
		return nil, nil
	end
	local step = math.max(CONFIG.jumpSearchStep, 1)
	local maxDist = math.min(distance, maxDistance)
	local dir = horizontal.Unit
	for dist = step, maxDist, step do
		local candidate = fromPos + dir * dist
		if isSegmentInAvoidZone(fromPos, candidate) then
			continue
		end
		local groundHit = getGroundHit(candidate, CONFIG.gapCheckDepth + 8)
		if not groundHit then
			continue
		end
		candidate = Vector3.new(candidate.X, groundHit.Position.Y + 0.1, candidate.Z)
		if not hasGroundBelow(candidate, CONFIG.gapCheckDepth) then
			continue
		end
		if requireGap and not isGapBetween(fromPos, candidate) then
			continue
		end
		if requireBlocked and not isSegmentBlocked(fromPos, candidate) then
			continue
		end
		local solution = canJumpTo(fromPos, candidate, true, extraHeight)
		if solution then
			return candidate, solution
		end
	end
	return nil, nil
end

local function tryObstacleJump(fromPos, toPos, reason)
	if not localHumanoid or not localHRP then
		return false
	end
	local landing, solution = findJumpLandingAhead(
		fromPos,
		toPos,
		CONFIG.obstacleJumpMaxDistance,
		CONFIG.obstacleJumpExtraHeight,
		false,
		true
	)
	if landing and solution then
		if triggerJump(solution, reason) then
			localHumanoid:MoveTo(landing)
			return true
		end
	end
	return false
end

local function tryGapJump(fromPos, toPos, reason)
	if not localHumanoid or not localHRP then
		return false
	end
	local landing, solution = findJumpLandingAhead(
		fromPos,
		toPos,
		CONFIG.gapJumpMaxDistance,
		CONFIG.gapJumpExtraHeight,
		true,
		false
	)
	if landing and solution then
		if triggerJump(solution, reason) then
			localHumanoid:MoveTo(landing)
			return true
		end
	end
	return false
end

local function updateFallState()
	if not botActive or not localHumanoid or not localHRP then
		return
	end
	local now = os.clock()
	if now - lastFallCheck < CONFIG.fallCheckInterval then
		return
	end
	lastFallCheck = now
	cleanupFallZones(now)

	local grounded = hasGroundBelow(localHRP.Position, CONFIG.gapCheckDepth)
	if grounded then
		lastGroundedTime = now
		lastGroundedPos = localHRP.Position
		return
	end

	local state = localHumanoid:GetState()
	if state == Enum.HumanoidStateType.Freefall or state == Enum.HumanoidStateType.FallingDown then
		if lastGroundedPos and localHRP.Position.Y < lastGroundedPos.Y - CONFIG.fallMinDrop then
			if now - lastFallRecordTime >= CONFIG.fallRepathCooldown then
				addFallAvoidZone(lastGroundedPos)
				pathRecomputeRequested = true
				lastFallRecordTime = now
				logThrottled("fall-detected", "Fall detected -> avoid zone", 2)
			end
		end
	end
end

local function recordStuckPoint(position)
	if not position then
		return false
	end
	local now = os.clock()
	for i = #stuckPointHistory, 1, -1 do
		if now - stuckPointHistory[i].time > CONFIG.stuckWaypointWindow then
			table.remove(stuckPointHistory, i)
		end
	end
	table.insert(stuckPointHistory, {
		pos = position,
		time = now,
	})
	local count = 0
	for _, entry in ipairs(stuckPointHistory) do
		if (entry.pos - position).Magnitude <= CONFIG.stuckPointRadius then
			count = count + 1
			if count >= CONFIG.stuckWaypointThreshold then
				table.clear(stuckPointHistory)
				return true
			end
		end
	end
	return false
end

local function findTweenDestination()
	if not localHRP then
		return nil
	end
	local baseDir = localHRP.CFrame.LookVector
	if currentTargetHRP then
		local toTarget = currentTargetHRP.Position - localHRP.Position
		if toTarget.Magnitude > 0.1 then
			baseDir = toTarget.Unit
		end
	end
	local flatDir = Vector3.new(baseDir.X, 0, baseDir.Z)
	if flatDir.Magnitude < 0.05 then
		flatDir = Vector3.new(0, 0, -1)
	end
	flatDir = flatDir.Unit
	local side = Vector3.new(-flatDir.Z, 0, flatDir.X)
	local offsets = {
		side * CONFIG.tweenBypassDistance,
		-side * CONFIG.tweenBypassDistance,
		-flatDir * (CONFIG.tweenBypassDistance * 0.7),
	}
	for _, offset in ipairs(offsets) do
		local candidate = localHRP.Position + offset
		local groundHit = getGroundHit(candidate, CONFIG.gapCheckDepth + 8)
		if groundHit then
			candidate = Vector3.new(candidate.X, groundHit.Position.Y + 0.1, candidate.Z)
		end
		if canWalkDirectly(localHRP.Position, candidate) and hasGroundBelow(candidate, CONFIG.gapCheckDepth) then
			return candidate, flatDir
		end
	end
	return nil
end

local function stopTweenBypass()
	if activeTween then
		activeTween:Cancel()
		activeTween = nil
	end
	if tweening then
		tweening = false
		movementMode = "normal"
		applyDesiredSpeed("tween-end")
	end
end

local function buildTweenPathPositions()
	if not currentWaypoints or not localHRP then
		return nil, 0
	end
	local positions = {}
	local totalDistance = 0
	local lastPos = localHRP.Position
	for i = currentWaypointIndex, #currentWaypoints do
		local pos = currentWaypoints[i].Position
		local groundHit = getGroundHit(pos, CONFIG.gapCheckDepth + 8)
		if groundHit then
			pos = Vector3.new(pos.X, groundHit.Position.Y + 0.1, pos.Z)
		end
		if not hasGroundBelow(pos, CONFIG.gapCheckDepth) then
			break
		end
		local segment = (pos - lastPos).Magnitude
		totalDistance = totalDistance + segment
		table.insert(positions, pos)
		lastPos = pos
		if #positions >= CONFIG.tweenPathMaxWaypoints or totalDistance >= CONFIG.tweenPathMaxDistance then
			break
		end
	end
	if #positions < 2 then
		return nil, 0
	end
	return positions, totalDistance
end

local function startTweenPathTraversal()
	if tweening or not CONFIG.tweenPathEnabled or not localHRP then
		return false
	end
	local positions, totalDistance = buildTweenPathPositions()
	if not positions or totalDistance <= 0 then
		return false
	end
	local now = os.clock()
	if now - lastTweenTime < CONFIG.tweenCooldown then
		return false
	end
	tweening = true
	movementMode = "tween"
	lastTweenTime = now
	applyWalkSpeed(0, "tween-path")
	local duration = math.max(CONFIG.tweenPathDuration, 0.2)
	local speed = totalDistance / duration
	local index = 1

	local function playNext()
		if not tweening or not localHRP then
			return
		end
		local target = positions[index]
		if not target then
			activeTween = nil
			tweening = false
			movementMode = "normal"
			lastMovePos = localHRP.Position
			lastMovedTime = os.clock()
			pathRecomputeRequested = true
			applyDesiredSpeed("tween-end")
			return
		end
		local fromPos = localHRP.Position
		local dist = (target - fromPos).Magnitude
		local segmentTime = math.clamp(dist / math.max(speed, 1), 0.12, 1.2)
		local lookDir = target - fromPos
		if index < #positions then
			lookDir = positions[index + 1] - target
		end
		if lookDir.Magnitude < 0.05 then
			lookDir = localHRP.CFrame.LookVector
		end
		activeTween = TweenService:Create(
			localHRP,
			TweenInfo.new(segmentTime, Enum.EasingStyle.Linear, Enum.EasingDirection.Out),
			{ CFrame = CFrame.new(target, target + lookDir) }
		)
		safeConnect("tween-path-complete", activeTween.Completed, function()
			if not tweening then
				activeTween = nil
				return
			end
			activeTween = nil
			index = index + 1
			playNext()
		end)
		activeTween:Play()
	end

	playNext()
	return true
end

local function startTweenBypass()
	if tweening or not localHRP or not localHumanoid then
		return false
	end
	local now = os.clock()
	if now - lastTweenTime < CONFIG.tweenCooldown then
		return false
	end
	local destination, dir = findTweenDestination()
	if not destination then
		return false
	end
	tweening = true
	movementMode = "tween"
	lastTweenTime = now
	applyWalkSpeed(0, "tween")
	local targetCFrame = CFrame.new(destination, destination + dir)
	activeTween = TweenService:Create(
		localHRP,
		TweenInfo.new(CONFIG.tweenBypassDuration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ CFrame = targetCFrame }
	)
	safeConnect("tween-bypass-complete", activeTween.Completed, function()
		activeTween = nil
		tweening = false
		movementMode = "normal"
		lastMovePos = localHRP.Position
		lastMovedTime = os.clock()
		pathRecomputeRequested = true
		applyDesiredSpeed("tween-end")
	end)
	activeTween:Play()
	return true
end

local function updateStuckState()
	if not botActive or not localHRP or not localHumanoid then
		return
	end
	if not currentTargetHRP and currentMode == "idle" then
		return
	end
	if currentTargetHRP and localHRP then
		local distance = (currentTargetHRP.Position - localHRP.Position).Magnitude
		if distance <= CONFIG.approachClickDistance then
			return
		end
	end
	if tweening then
		return
	end
	local now = os.clock()
	if now - lastMoveSampleTime < CONFIG.stuckCheckInterval then
		return
	end
	lastMoveSampleTime = now

	local state = localHumanoid:GetState()
	if state == Enum.HumanoidStateType.Jumping
		or state == Enum.HumanoidStateType.Freefall
		or state == Enum.HumanoidStateType.FallingDown
	then
		lastMovePos = localHRP.Position
		lastMovedTime = now
		return
	end

	if not lastMovePos then
		lastMovePos = localHRP.Position
		lastMovedTime = now
		return
	end

	local moved = (localHRP.Position - lastMovePos).Magnitude
	if moved >= CONFIG.stuckMoveEpsilon then
		lastMovePos = localHRP.Position
		lastMovedTime = now
		return
	end

	local stuckTime = now - lastMovedTime
	if stuckTime >= CONFIG.stuckJumpDelay and now - lastStuckJumpTime >= CONFIG.jumpCooldown then
		lastStuckJumpTime = now
		local targetPos = currentTargetHRP and currentTargetHRP.Position or (lastPathTarget or localHRP.Position)
		local extraHeight = getExtraHeightForTarget(targetPos, CONFIG.obstacleJumpExtraHeight)
		local solution = canJumpTo(localHRP.Position, targetPos, true, extraHeight)
		if solution then
			triggerJump(solution, "stuck")
		else
			localHumanoid.JumpPower = getJumpPowerForDeltaY(0, extraHeight)
			localHumanoid.Jump = true
			sendJumpInput()
		end
	end

	if stuckTime >= CONFIG.stuckTweenDelay then
		if not startTweenPathTraversal() then
			startTweenBypass()
		end
	end
end

local function getPredictedPosition(targetHRP)
	if not targetHRP or not isAliveInstance(targetHRP) then
		return nil
	end
	if not localHRP then
		if isFiniteVector3(targetHRP.Position) then
			return targetHRP.Position
		end
		return nil
	end
	if not isFiniteVector3(localHRP.Position) then
		return nil
	end
	local distance = (targetHRP.Position - localHRP.Position).Magnitude
	local speed = math.max(desiredWalkSpeed or defaultWalkSpeed or 16, 1)
	local lead = math.clamp(distance / speed, CONFIG.predictionLeadMin, CONFIG.predictionLeadMax)
	lead = lead * adaptiveLeadMultiplier
	local predicted = targetHRP.Position + targetHRP.AssemblyLinearVelocity * lead
	if not isFiniteVector3(predicted) then
		return nil
	end
	return predicted
end

local function resetPathState()
	currentPath = nil
	currentWaypoints = nil
	currentWaypointIndex = 0
	currentMode = "idle"
	pathRecomputeRequested = false
	lastWaypointDistance = nil
	lastWaypointProgressTime = 0
	lastWaypointBlockCheck = 0
	lastPathTarget = nil
	lastCutoffCheck = 0
	lastPathComputeTime = 0
	lastDirectDistance = nil
	lastDirectProgressTime = 0
	directJumpTarget = nil
	directJumpSolution = nil
	directJumpReason = nil
	directJumpExpire = 0
	table.clear(stuckPointHistory)
	pathRecomputeCount = 0
	lastPathRecomputeTime = 0
	lastPathRecomputeDistance = nil
	if pathBlockedConnection then
		pathBlockedConnection:Disconnect()
		pathBlockedConnection = nil
	end
	clearVisualization()
end

local function setTarget(targetData)
	if not targetData then
		currentTarget = nil
		currentTargetPlayer = nil
		currentTargetChar = nil
		currentTargetHumanoid = nil
		currentTargetHRP = nil
		setHighlight(nil)
		resetPathState()
		return
	end

	currentTarget = targetData
	currentTargetPlayer = targetData.player
	currentTargetChar = targetData.character
	currentTargetHumanoid = targetData.humanoid
	currentTargetHRP = targetData.hrp
	setHighlight(currentTargetChar)
	resetPathState()

	local healthPercent = math.floor((targetData.healthRatio or 1) * 100 + 0.5)
	log(("Target -> %s | dist %.1f | hp %d%% | score %.1f"):format(
		currentTargetPlayer.Name,
		targetData.distance,
		healthPercent,
		targetData.score
	))
end

local function updateLoopState(hasLos)
	if not currentTargetHRP or not localHRP then
		return
	end
	local now = os.clock()
	local distance = (currentTargetHRP.Position - localHRP.Position).Magnitude

	table.insert(loopState.samples, distance)
	if #loopState.samples > CONFIG.loopMaxSamples then
		table.remove(loopState.samples, 1)
	end

	if loopState.lastLos ~= nil and loopState.lastLos ~= hasLos then
		loopState.losToggleCount = loopState.losToggleCount + 1
		loopState.lastToggleTime = now
	end
	loopState.lastLos = hasLos

	if now - loopState.lastToggleTime > CONFIG.losToggleWindow then
		loopState.losToggleCount = 0
	end

	if #loopState.samples >= CONFIG.loopMaxSamples then
		local progress = loopState.samples[1] - loopState.samples[#loopState.samples]
		if progress < CONFIG.loopProgressThreshold and loopState.losToggleCount >= CONFIG.losToggleThreshold then
			if not loopState.boosted then
				loopState.boosted = true
				loopState.boostEnd = now + CONFIG.speedBoostDuration
				applyDesiredSpeed("boost")
				logThrottled("loop-boost", "Loop detected -> speed boost", 2)
			end
		end
	end

	if loopState.boosted and (now >= loopState.boostEnd or distance <= CONFIG.approachClickDistance) then
		loopState.boosted = false
		applyDesiredSpeed("sprint")
		logThrottled("loop-restore", "Speed restored", 2)
	end
end

local function updateDirectProgress(distance)
	local now = os.clock()
	if not lastDirectDistance or distance < lastDirectDistance - CONFIG.directProgressEpsilon then
		lastDirectDistance = distance
		lastDirectProgressTime = now
		return
	end
	if now - lastDirectProgressTime >= CONFIG.directStuckTime then
		local speed = localHRP and localHRP.AssemblyLinearVelocity.Magnitude or 0
		if speed < 1 then
			pathRecomputeRequested = true
			currentMode = "path"
			lastDirectProgressTime = now
			lastDirectDistance = distance
			logThrottled("direct-stuck", "Direct stuck -> pathfinding", 2)
		else
			lastDirectProgressTime = now
		end
	end
end

local function shouldTriggerTweenOnRecompute(targetPos)
	if not localHRP or not targetPos then
		return false
	end
	local now = os.clock()
	local distance = (targetPos - localHRP.Position).Magnitude
	if lastPathRecomputeDistance
		and math.abs(distance - lastPathRecomputeDistance) <= CONFIG.pathRecomputeDistanceEpsilon
		and now - lastPathRecomputeTime <= CONFIG.pathRecomputeWindow
	then
		pathRecomputeCount = pathRecomputeCount + 1
	else
		pathRecomputeCount = 1
	end
	lastPathRecomputeTime = now
	lastPathRecomputeDistance = distance
	if pathRecomputeCount >= CONFIG.pathRecomputeThreshold then
		pathRecomputeCount = 0
		return true
	end
	return false
end

local function shouldRecomputePath(targetPos)
	if not currentPath or not currentWaypoints or #currentWaypoints == 0 then
		return true
	end
	if pathRecomputeRequested then
		return true
	end
	if not lastPathTarget then
		return true
	end
	if (targetPos - lastPathTarget).Magnitude >= CONFIG.pathTargetRecomputeDistance then
		return true
	end
	if lastPathComputeTime > 0 and os.clock() - lastPathComputeTime >= CONFIG.pathMaxAge then
		return true
	end
	return false
end

local function getPathFollowPoint()
	local ok, result = safePcall(function()
		if not currentWaypoints or not localHRP then
			return nil
		end
		local current = currentWaypoints[currentWaypointIndex]
		if not current or not isFiniteVector3(current.Position) then
			return nil
		end
		local nextWp = currentWaypoints[currentWaypointIndex + 1]
		if not nextWp or not isFiniteVector3(nextWp.Position) then
			return current.Position
		end
		local a = current.Position
		local b = nextWp.Position
		local ab = b - a
		local abLenSq = ab:Dot(ab)
		if abLenSq <= 0.01 then
			return current.Position
		end
		local t = math.clamp((localHRP.Position - a):Dot(ab) / abLenSq, 0, 1)
		local nearest = a + ab * t
		local lookahead = CONFIG.pathFollowLookahead
		if safeTypeof(lookahead) ~= "number" then
			lookahead = 3
		end
		local advance = math.min(lookahead, (b - nearest).Magnitude)
		if advance <= 0.1 then
			return current.Position
		end
		return nearest + ab.Unit * advance
	end)
	if not ok then
		logThrottled(
			"path-follow-error",
			"Path follow failed: " .. tostring(result),
			CONFIG.logErrorThrottle,
			true
		)
		return nil
	end
	return result
end

local function moveTowardsPosition(targetPos)
	if not localHumanoid or not localHRP or not targetPos then
		return
	end
	if not CONFIG.useDirectionalMove then
		localHumanoid:MoveTo(targetPos)
		return
	end
	local delta = targetPos - localHRP.Position
	local flat = Vector3.new(delta.X, 0, delta.Z)
	if flat.Magnitude < 0.05 then
		localHumanoid:Move(Vector3.new(0, 0, 0), false)
		return
	end
	localHumanoid:Move(flat.Unit, false)
end

local function updateMovementAnimation()
	if not localHRP then
		return
	end
	if movementMode == "tween" then
		setRunActive(false)
		return
	end
	local now = os.clock()
	if now - lastAnimSampleTime < CONFIG.animCheckInterval then
		return
	end
	lastAnimSampleTime = now
	if not lastAnimPos then
		lastAnimPos = localHRP.Position
		lastAnimMoveTime = now
		return
	end
	local moved = (localHRP.Position - lastAnimPos).Magnitude
	if moved >= CONFIG.animMoveEpsilon then
		lastAnimPos = localHRP.Position
		lastAnimMoveTime = now
		isActuallyMoving = true
	else
		if now - lastAnimMoveTime >= CONFIG.animStopDelay then
			isActuallyMoving = false
		end
	end
	setRunActive(isActuallyMoving and not tweening)
end

local function findCutoffWaypoint()
	if not currentWaypoints or not localHRP then
		return nil, nil
	end
	local startPos = localHRP.Position
	local maxIndex = math.min(#currentWaypoints, currentWaypointIndex + CONFIG.cutoffLookahead)
	for idx = maxIndex, currentWaypointIndex + 1, -1 do
		local waypoint = currentWaypoints[idx]
		if waypoint then
			local pos = waypoint.Position
			local horizontal = (Vector3.new(pos.X, 0, pos.Z) - Vector3.new(startPos.X, 0, startPos.Z)).Magnitude
			if horizontal >= CONFIG.cutoffMinDistance then
				if canWalkDirectly(startPos, pos) then
					return idx, nil
				end
				local extraHeight = getExtraHeightForTarget(
					pos,
					math.max(CONFIG.obstacleJumpExtraHeight, CONFIG.gapJumpExtraHeight)
				)
				local solution = canJumpTo(startPos, pos, true, extraHeight)
				if solution then
					return idx, solution
				end
			end
		end
	end
	return nil, nil
end

local function computePathLength(waypoints)
	if not waypoints or type(waypoints) ~= "table" or not localHRP then
		return 0
	end
	local first = rawget(waypoints, 1)
	if not first or not isFiniteVector3(first.Position) then
		return 0
	end
	local length = (first.Position - localHRP.Position).Magnitude
	local index = 2
	while true do
		local current = rawget(waypoints, index)
		if not current then
			break
		end
		local prev = rawget(waypoints, index - 1)
		if not prev then
			return length
		end
		if not isFiniteVector3(current.Position) or not isFiniteVector3(prev.Position) then
			return length
		end
		length = length + (current.Position - prev.Position).Magnitude
		index = index + 1
	end
	return length
end

local function isPathWalkable(waypoints)
	if typeFn(CONFIG) ~= "table" then
		return true
	end
	if CONFIG.enablePathWalkableCheck == false then
		return true
	end
	local ok, result = safePcall(function()
		if not waypoints or safeTypeof(waypoints) ~= "table" then
			return false
		end
		local gapDepth = CONFIG.gapCheckDepth
		if safeTypeof(gapDepth) ~= "number" then
			gapDepth = 12
		end
		local probeDepth = gapDepth + 8
		local index = 1
		while true do
			local okWp, waypoint = safePcall(function()
				return waypoints[index]
			end)
			if not okWp then
				return false
			end
			if waypoint == nil then
				break
			end
			if not isFiniteVector3(waypoint.Position) then
				return false
			end
			local okHit, hit = safePcall(getGroundHit, waypoint.Position, probeDepth)
			if not okHit then
				return false
			end
			if not hit then
				return false
			end
			if hit.Instance:IsA("Terrain") then
				local slope = getSurfaceSlopeDegrees(hit.Normal)
				if slope > CONFIG.terrainMaxSlope then
					return false
				end
			end
			index = index + 1
		end
		return index > 1
	end)
	if not ok then
		logThrottled(
			"path-walkable-error",
			"Path walkable check failed: " .. tostring(result),
			CONFIG.logErrorThrottle,
			true
		)
		return false
	end
	return result
end

local function findPreferredJump(fromPos, targetPos)
	local extraHeight = getExtraHeightForTarget(targetPos, CONFIG.obstacleJumpExtraHeight)
	local directSolution = canJumpTo(fromPos, targetPos, true, extraHeight)
	if directSolution then
		return targetPos, directSolution, "prefer-direct"
	end
	local obstacleLanding, obstacleSolution = findJumpLandingAhead(
		fromPos,
		targetPos,
		CONFIG.obstacleJumpMaxDistance,
		extraHeight,
		false,
		true
	)
	if obstacleLanding and obstacleSolution then
		return obstacleLanding, obstacleSolution, "prefer-obstacle"
	end
	local gapLanding, gapSolution = findJumpLandingAhead(
		fromPos,
		targetPos,
		CONFIG.gapJumpMaxDistance,
		CONFIG.gapJumpExtraHeight,
		true,
		false
	)
	if gapLanding and gapSolution then
		return gapLanding, gapSolution, "prefer-gap"
	end
	return nil, nil, nil
end

local function computePathTo(targetPos)
	if not localHRP or not localHumanoid then
		return
	end
	if not isFiniteVector3(targetPos) then
		logThrottled("path-invalid-target", "Path target invalid -> skip", 2)
		return
	end
	local origin = localHRP.Position
	if not isFiniteVector3(origin) then
		logThrottled("path-invalid-origin", "Path origin invalid -> skip", 2)
		return
	end
	local now = os.clock()
	if now - lastPathComputeAttempt < CONFIG.pathRecomputeCooldown then
		return
	end
	lastPathComputeAttempt = now
	pathRecomputeRequested = false

	adjustJumpForTarget(targetPos)
	local jumpHeight = math.max(defaultJumpHeight or 7, targetPos.Y - origin.Y + CONFIG.jumpHeightBuffer)
	jumpHeight = math.max(jumpHeight, 0)
	if not isFiniteNumber(jumpHeight) then
		jumpHeight = math.max(defaultJumpHeight or 7, 0)
	end

	local path = PathfindingService:CreatePath({
		AgentRadius = CONFIG.agentRadius,
		AgentHeight = CONFIG.agentHeight,
		AgentCanJump = true,
		AgentJumpHeight = jumpHeight,
		AgentMaxSlope = CONFIG.agentMaxSlope,
		WaypointSpacing = CONFIG.waypointSpacing,
	})

	local ok, err = pcall(function()
		path:ComputeAsync(origin, targetPos)
	end)

	if not ok then
		logThrottled("path-compute-fail", "Path compute failed: " .. tostring(err), CONFIG.logErrorThrottle, true)
		visualizeFailedTarget(targetPos)
		return
	end

	if path.Status ~= Enum.PathStatus.Success then
		logThrottled(
			"path-status-fail",
			"Path status not successful: " .. tostring(path.Status),
			CONFIG.logErrorThrottle,
			true
		)
		visualizeFailedTarget(targetPos)
		return
	end

	local waypoints = path:GetWaypoints()
	if not waypoints or rawget(waypoints, 1) == nil then
		return
	end

	local walkableOk, walkableResult = pcall(isPathWalkable, waypoints)
	if not walkableOk then
		logThrottled(
			"path-walkable-error",
			"Path walkable check failed: " .. tostring(walkableResult),
			CONFIG.logErrorThrottle,
			true
		)
		visualizeFailedTarget(targetPos)
		return
	end
	if not walkableResult then
		logThrottled("path-unwalkable", "Path rejected (unwalkable terrain)", 2)
		visualizeFailedTarget(targetPos)
		local jumpLanding, jumpSolution, jumpReason = findPreferredJump(localHRP.Position, targetPos)
		if jumpLanding and jumpSolution then
			currentPath = nil
			currentWaypoints = nil
			currentWaypointIndex = 0
			currentMode = "direct"
			directJumpTarget = jumpLanding
			directJumpSolution = jumpSolution
			directJumpReason = jumpReason
			directJumpExpire = os.clock() + 1.5
		end
		return
	end

	local pathLength = computePathLength(waypoints)
	local directDistance = (targetPos - localHRP.Position).Magnitude
	local jumpLanding, jumpSolution, jumpReason = findPreferredJump(localHRP.Position, targetPos)
	if jumpLanding and jumpSolution and directDistance > 0 then
		if pathLength >= directDistance * CONFIG.jumpPreferPathRatio then
			logThrottled("jump-prefer", "Prefer jump over long path", 2)
			currentPath = nil
			currentWaypoints = nil
			currentWaypointIndex = 0
			currentMode = "direct"
			directJumpTarget = jumpLanding
			directJumpSolution = jumpSolution
			directJumpReason = jumpReason
			directJumpExpire = os.clock() + 1.5
			clearVisualization()
			return
		end
	end

	if pathBlockedConnection then
		pathBlockedConnection:Disconnect()
		pathBlockedConnection = nil
	end
	pathBlockedConnection = safeConnect("path-blocked", path.Blocked, function(blockedIndex)
		if type(currentWaypointIndex) ~= "number" then
			return
		end
		if blockedIndex >= currentWaypointIndex then
			pathRecomputeRequested = true
			logThrottled(
				"path-blocked",
				("Path blocked at %d -> recompute"):format(blockedIndex),
				2
			)
		end
	end)

	currentPath = path
	currentWaypoints = waypoints
	currentWaypointIndex = 1
	currentMode = "path"
	lastWaypointDistance = nil
	lastWaypointProgressTime = os.clock()
	lastPathTarget = targetPos
	lastPathComputeTime = os.clock()
	visualizePath(waypoints)
	logThrottled("path-updated", ("Path updated: %d waypoints"):format(#waypoints), 2)
end

local function stepPath()
	if not currentWaypoints or not localHRP or not localHumanoid then
		return
	end
	if type(currentWaypoints) ~= "table" or #currentWaypoints == 0 then
		pathRecomputeRequested = true
		logThrottled("waypoint-empty", "Waypoints missing -> recompute", 2)
		return
	end
	if type(currentWaypointIndex) ~= "number" or currentWaypointIndex < 1 then
		currentWaypointIndex = 1
	end
	if currentWaypointIndex > #currentWaypoints then
		pathRecomputeRequested = true
		return
	end
	local waypoint = currentWaypoints[currentWaypointIndex]
	if not waypoint then
		pathRecomputeRequested = true
		logThrottled("waypoint-missing", "Waypoint missing -> recompute", 2)
		if currentTargetHRP then
			computePathTo(getPredictedPosition(currentTargetHRP))
		end
		return
	end
	local now = os.clock()
	if now - lastCutoffCheck >= CONFIG.cutoffCheckInterval then
		lastCutoffCheck = now
		local cutoffIndex, cutoffJump = findCutoffWaypoint()
		if cutoffIndex and cutoffIndex > currentWaypointIndex then
			currentWaypointIndex = cutoffIndex
			lastWaypointDistance = nil
			lastWaypointProgressTime = now
			if cutoffJump then
				triggerJump(cutoffJump, "cutoff")
			end
		end
	end

	local distance = (localHRP.Position - waypoint.Position).Magnitude
	if distance < 2 then
		currentWaypointIndex = currentWaypointIndex + 1
		waypoint = currentWaypoints[currentWaypointIndex]
		if not waypoint then
			return
		end
		table.clear(stuckPointHistory)
		lastWaypointDistance = nil
		lastWaypointProgressTime = os.clock()
		distance = (localHRP.Position - waypoint.Position).Magnitude
	end

	if now - lastWaypointBlockCheck >= CONFIG.waypointBlockCheckInterval then
		lastWaypointBlockCheck = now
		if not canWalkDirectly(localHRP.Position, waypoint.Position) then
			if tryGapJump(localHRP.Position, waypoint.Position, "gap") then
				return
			end
			if tryStepUp(waypoint.Position, "waypoint") then
				moveTowardsPosition(waypoint.Position)
				return
			end
			if tryObstacleJump(localHRP.Position, waypoint.Position, "obstacle") then
				return
			end
			local extraHeight = getExtraHeightForTarget(waypoint.Position, CONFIG.obstacleJumpExtraHeight)
			local jumpSolution = canJumpTo(localHRP.Position, waypoint.Position, true, extraHeight)
			if jumpSolution then
				triggerJump(jumpSolution, "obstacle")
			end
			pathRecomputeRequested = true
			logThrottled("waypoint-blocked", "Waypoint blocked or gap -> recompute", 2)
			if currentTargetHRP then
				computePathTo(getPredictedPosition(currentTargetHRP))
			end
			return
		end
	end

	if not lastWaypointDistance or distance < lastWaypointDistance - CONFIG.pathProgressEpsilon then
		lastWaypointDistance = distance
		lastWaypointProgressTime = now
		if #stuckPointHistory > 0 then
			table.clear(stuckPointHistory)
		end
	elseif now - lastWaypointProgressTime >= CONFIG.pathStuckTime then
		if recordStuckPoint(waypoint.Position) then
			if startTweenPathTraversal() then
				return
			end
		end
		if tryGapJump(localHRP.Position, waypoint.Position, "stuck-gap") then
			lastWaypointProgressTime = now
			return
		end
		if tryStepUp(waypoint.Position, "stuck") then
			lastWaypointProgressTime = now
			return
		end
		if tryObstacleJump(localHRP.Position, waypoint.Position, "stuck-obstacle") then
			lastWaypointProgressTime = now
			return
		end
		local extraHeight = getExtraHeightForTarget(waypoint.Position, CONFIG.obstacleJumpExtraHeight)
		local jumpSolution = canJumpTo(localHRP.Position, waypoint.Position, true, extraHeight)
		if jumpSolution then
			triggerJump(jumpSolution, "stuck")
			lastWaypointProgressTime = now
			return
		end
		pathRecomputeRequested = true
		logThrottled("waypoint-stuck", "Stuck on waypoint -> recompute", 2)
		if currentTargetHRP then
			computePathTo(getPredictedPosition(currentTargetHRP))
		end
		return
	end

	local followPoint = getPathFollowPoint()
	if waypoint.Action == Enum.PathWaypointAction.Jump then
		tryJumpTo(waypoint.Position, true, CONFIG.obstacleJumpExtraHeight)
	else
		tryJumpTo(waypoint.Position, false)
	end
	moveTowardsPosition(followPoint or waypoint.Position)
end

local function performAttackClick()
	if type(mouse1click) == "function" then
		if safeCall("attack-click", mouse1click) then
			return true
		end
	end
	if type(mouse1press) == "function" and type(mouse1release) == "function" then
		local ok = safeCall("attack-press", function()
			mouse1press()
			mouse1release()
		end)
		if ok then
			return true
		end
	end
	if VirtualInputManager then
		local ok = safeCall("attack-virtual", function()
			local mousePos = UserInputService:GetMouseLocation()
			VirtualInputManager:SendMouseButtonEvent(mousePos.X, mousePos.Y, 0, true, game, 0)
			VirtualInputManager:SendMouseButtonEvent(mousePos.X, mousePos.Y, 0, false, game, 0)
		end)
		if ok then
			return true
		end
	end
	return false
end

local function attackIfClose()
	if not currentTargetHRP or not localHRP then
		return
	end
	if not isAliveInstance(currentTargetHRP) or not isAliveInstance(localHRP) then
		return
	end
	local distance = (currentTargetHRP.Position - localHRP.Position).Magnitude
	if distance > CONFIG.approachClickDistance then
		return
	end
	local now = os.clock()
	if now - lastAttackTime < 0.5 then
		return
	end
	lastAttackTime = now

	if performAttackClick() then
		log("Attack: LMB")
	else
		warnLog("Attack failed; no click method available")
	end
end

local function updateTarget()
	if not botActive then
		return
	end
	local newTarget = pickBestTarget()
	if not newTarget then
		if currentTarget then
			log("No targets available")
		end
		setTarget(nil)
		return
	end

	if not currentTargetPlayer
		or newTarget.player ~= currentTargetPlayer
		or newTarget.hrp ~= currentTargetHRP
	then
		setTarget(newTarget)
	end

	if currentTargetPlayer and currentTargetHRP then
		local profile = updateProfile(currentTargetPlayer, currentTargetHRP)
		updateAdaptiveSettings(profile)
		updateDynamicSpeed()
	end
end

local function updatePathing()
	if not botActive or not currentTargetHRP or not localHRP then
		return
	end
	if not isAliveInstance(currentTargetHRP) or not isAliveInstance(localHRP) then
		return
	end
	if tweening then
		return
	end

	local targetPos = getPredictedPosition(currentTargetHRP)
	if not isFiniteVector3(targetPos) then
		return
	end
	local hasLos = hasLineOfSight(localHRP.Position, currentTargetHRP.Position, currentTargetChar)
	updateLoopState(hasLos)

	local canDirectWalk = canWalkDirectly(localHRP.Position, targetPos)
	local preferredLanding = nil
	local preferredSolution = nil
	local preferredReason = nil
	local extraHeight = getExtraHeightForTarget(targetPos, CONFIG.obstacleJumpExtraHeight)
	local canDirectJump = canJumpTo(localHRP.Position, targetPos, true, extraHeight)
	if canDirectWalk then
		local slope = getMaxSlopeBetween(localHRP.Position, targetPos)
		if slope >= CONFIG.terrainMaxSlope - 2 then
			preferredLanding, preferredSolution, preferredReason = findPreferredJump(
				localHRP.Position,
				targetPos
			)
		end
	elseif not canDirectJump then
		preferredLanding, preferredSolution, preferredReason = findPreferredJump(
			localHRP.Position,
			targetPos
		)
	end

	if canDirectWalk or canDirectJump or preferredLanding then
		pathRecomputeRequested = false
		if currentMode ~= "direct" then
			currentMode = "direct"
			lastDirectDistance = nil
			lastDirectProgressTime = os.clock()
			lastDirectMove = 0
			clearVisualization()
			logThrottled("mode-direct", "Mode -> direct chase", 2)
		end
		if preferredLanding and preferredSolution then
			directJumpTarget = preferredLanding
			directJumpSolution = preferredSolution
			directJumpReason = preferredReason
			directJumpExpire = os.clock() + 1.5
		else
			directJumpTarget = nil
			directJumpSolution = nil
			directJumpReason = nil
			directJumpExpire = 0
		end
		return
	end

	if currentMode ~= "path" then
		currentMode = "path"
		logThrottled("mode-path", "Mode -> pathfinding", 2)
	end
	directJumpTarget = nil
	directJumpSolution = nil
	directJumpReason = nil
	directJumpExpire = 0
	if shouldRecomputePath(targetPos) then
		if shouldTriggerTweenOnRecompute(targetPos) then
			if startTweenPathTraversal() then
				return
			end
		end
		computePathTo(targetPos)
	end
end

local function onHeartbeat()
	if destroyed then
		return
	end
	if not botActive then
		setRunActive(false)
		return
	end
	if not localHRP or not localHumanoid then
		setRunActive(false)
		return
	end
	if not isAliveInstance(localHRP) or not isAliveInstance(localHumanoid) then
		setRunActive(false)
		return
	end
	if tweening then
		updateDynamicSpeed()
		setRunActive(false)
		updateMovementAnimation()
		return
	end
	maintainSprintHold()
	updateFallState()
	updateStuckState()
	if not currentTargetHRP or not currentTargetHumanoid then
		setRunActive(false)
		return
	end
	if not isAliveInstance(currentTargetHRP) or not isAliveInstance(currentTargetHumanoid) then
		setTarget(nil)
		setRunActive(false)
		return
	end
	if currentTargetHumanoid.Health <= 0 then
		setRunActive(false)
		return
	end
	updateDynamicSpeed()

	if currentMode == "direct" then
		local now = os.clock()
		local jumpTarget = nil
		if directJumpTarget then
			if now > directJumpExpire or (localHRP.Position - directJumpTarget).Magnitude <= 2 then
				directJumpTarget = nil
				directJumpSolution = nil
				directJumpReason = nil
				directJumpExpire = 0
			else
				jumpTarget = directJumpTarget
			end
		end
		local predicted = jumpTarget or getPredictedPosition(currentTargetHRP)
		if not isFiniteVector3(predicted) then
			setRunActive(false)
			updateMovementAnimation()
			return
		end
		if now - lastDirectMove >= CONFIG.directMoveInterval then
			adjustJumpForTarget(predicted)
			local moveTarget = predicted
			if jumpTarget and directJumpSolution then
				if triggerJump(directJumpSolution, directJumpReason or "direct-prefer") then
					directJumpSolution = nil
				end
			end
			if not canWalkDirectly(localHRP.Position, predicted) then
				local jumped = false
				if tryGapJump(localHRP.Position, predicted, "direct-gap") then
					jumped = true
					moveTarget = nil
				elseif tryStepUp(predicted, "direct") then
					jumped = true
				elseif tryObstacleJump(localHRP.Position, predicted, "direct-obstacle") then
					jumped = true
					moveTarget = nil
				else
					local extraHeight = getExtraHeightForTarget(predicted, CONFIG.obstacleJumpExtraHeight)
					local jumpSolution = canJumpTo(localHRP.Position, predicted, true, extraHeight)
					if jumpSolution then
						triggerJump(jumpSolution, "direct")
						jumped = true
					end
				end
				if not jumped then
					pathRecomputeRequested = true
				end
			else
				tryJumpTo(predicted, false)
			end
			if moveTarget then
				moveTowardsPosition(moveTarget)
			end
			lastDirectMove = now
		end
		local highTarget = predicted
		if shouldAttemptHighJump(highTarget) then
			local extraHeight = getExtraHeightForTarget(highTarget, CONFIG.highJumpExtraHeight)
			local solution = canJumpTo(localHRP.Position, highTarget, true, extraHeight)
			if solution then
				triggerJump(solution, "high")
			else
				local jumpPower = getJumpPowerForDeltaY(highTarget.Y - localHRP.Position.Y, extraHeight)
				if jumpPower and os.clock() - lastJumpTime >= CONFIG.jumpCooldown then
					localHumanoid.JumpPower = jumpPower
					localHumanoid.Jump = true
					sendJumpInput()
					lastJumpTime = os.clock()
					log("High jump forced")
				end
			end
		end
		updateDirectProgress((currentTargetHRP.Position - localHRP.Position).Magnitude)
	elseif currentMode == "path" then
		if currentWaypoints then
			local ok = safeCall("step-path", stepPath)
			if not ok then
				resetPathState()
				if currentTargetHRP then
					computePathTo(getPredictedPosition(currentTargetHRP))
				end
			end
		else
			local predicted = getPredictedPosition(currentTargetHRP)
			adjustJumpForTarget(predicted)
			tryJumpTo(predicted, false)
			moveTowardsPosition(predicted)
		end
	end

	attackIfClose()
	updateMovementAnimation()
end

local function resetLoopState()
	loopState.samples = {}
	loopState.lastLos = nil
	loopState.lastToggleTime = 0
	loopState.losToggleCount = 0
	loopState.boosted = false
	loopState.boostEnd = 0
end

local function stopBot()
	botActive = false
	movementMode = "normal"
	resetPathState()
	setHighlight(nil)
	resetLoopState()
	table.clear(fallAvoidZones)
	lastGroundedPos = nil
	lastGroundedTime = 0
	lastFallCheck = 0
	lastFallRecordTime = 0
	lastMoveSampleTime = 0
	lastMovePos = nil
	lastMovedTime = 0
	lastStuckJumpTime = 0
	lastSpeedUpdateTime = 0
	pathRecomputeCount = 0
	lastPathRecomputeTime = 0
	lastPathRecomputeDistance = nil
	lastTweenTime = 0
	lastAnimSampleTime = 0
	lastAnimPos = nil
	lastAnimMoveTime = 0
	isActuallyMoving = false
	table.clear(stuckPointHistory)
	stopTweenBypass()
	setSprintState(false)
	setRunActive(false)

	if localHumanoid and defaultWalkSpeed then
		applyWalkSpeed(defaultWalkSpeed, "default")
	end
	if localHumanoid and defaultJumpPower then
		localHumanoid.JumpPower = defaultJumpPower
	end

	log("Bot stopped")
end

local function destroyBot()
	if destroyed then
		return
	end
	destroyed = true
	stopBot()
	if movementConnection then
		movementConnection:Disconnect()
		movementConnection = nil
	end
	if inputConnection then
		inputConnection:Disconnect()
		inputConnection = nil
	end
	if characterAddedConnection then
		characterAddedConnection:Disconnect()
		characterAddedConnection = nil
	end
	if playerRemovingConnection then
		playerRemovingConnection:Disconnect()
		playerRemovingConnection = nil
	end
	if playersFolderConn then
		playersFolderConn:Disconnect()
		playersFolderConn = nil
	end
	if playersFolderRemovedConn then
		playersFolderRemovedConn:Disconnect()
		playersFolderRemovedConn = nil
	end
	detachPlayersFolderConnections()
	clearVisualization()
	if vizFolder then
		vizFolder:Destroy()
		vizFolder = nil
	end
	resetRunAnimation()
	log("Bot destroyed")
	script:Destroy()
end

local function startBot()
	if botActive then
		log("Bot already active")
		return
	end
	cacheLocalCharacter()
	if not localHumanoid or not localHRP then
		warnLog("Local character missing HumanoidRootPart")
		return
	end
	botActive = true
	movementMode = "normal"
	lastPathUpdate = 0
	lastTargetUpdate = 0
	lastDirectDistance = nil
	lastDirectProgressTime = 0
	lastSprintKeepAlive = os.clock()
	lastFallCheck = 0
	lastFallRecordTime = 0
	lastMoveSampleTime = 0
	lastMovePos = nil
	lastMovedTime = os.clock()
	lastStuckJumpTime = 0
	lastSpeedUpdateTime = 0
	pathRecomputeCount = 0
	lastPathRecomputeTime = 0
	lastPathRecomputeDistance = nil
	lastTweenTime = 0
	lastAnimSampleTime = 0
	lastAnimPos = nil
	lastAnimMoveTime = 0
	isActuallyMoving = false
	table.clear(stuckPointHistory)
	resetLoopState()
	applyDesiredSpeed("sprint")
	setSprintState(true)
	log("Bot started")
end

local function onInputBegan(input, gameProcessed)
	if gameProcessed or destroyed then
		return
	end
	if input.KeyCode == CONFIG.activationKey then
		startBot()
	elseif input.KeyCode == CONFIG.destroyKey then
		destroyBot()
	end
end

local function onPlayerRemoving(player)
	targetProfiles[player.UserId] = nil
	if currentTargetPlayer == player then
		setTarget(nil)
	end
end

startPlayersFolderWatch()
cacheLocalCharacter()

characterAddedConnection = safeConnect("character-added", LOCAL_PLAYER.CharacterAdded, function()
	task.wait(0.2)
	cacheLocalCharacter()
	if botActive then
		log("Character respawned; refreshing state")
		resetPathState()
		table.clear(fallAvoidZones)
		lastGroundedPos = nil
		lastGroundedTime = 0
		lastFallCheck = 0
		lastFallRecordTime = 0
		lastMoveSampleTime = 0
		lastMovePos = nil
		lastMovedTime = os.clock()
		lastStuckJumpTime = 0
		lastSpeedUpdateTime = 0
		pathRecomputeCount = 0
		lastPathRecomputeTime = 0
		lastPathRecomputeDistance = nil
		lastTweenTime = 0
		lastAnimSampleTime = 0
		lastAnimPos = nil
		lastAnimMoveTime = 0
		isActuallyMoving = false
		table.clear(stuckPointHistory)
		stopTweenBypass()
	end
end)

playerRemovingConnection = safeConnect("player-removing", Players.PlayerRemoving, onPlayerRemoving)

inputConnection = safeConnect("input-began", UserInputService.InputBegan, onInputBegan)
movementConnection = RunService.Heartbeat:Connect(function()
	safeCall("heartbeat", onHeartbeat)
end)

task.spawn(function()
	while not destroyed do
		safeCall("bot-loop", function()
			if botActive then
				local now = os.clock()
				if now - lastTargetUpdate >= CONFIG.targetUpdateInterval then
					lastTargetUpdate = now
					updateTarget()
				end
				if currentTargetHRP then
					local nowPath = os.clock()
					local interval = adaptivePathInterval
					if nowPath - lastPathUpdate >= interval then
						lastPathUpdate = nowPath
						updatePathing()
					end
				end
			end
		end)
		task.wait(0.05)
	end
end)

log("Loaded. Press M to start, P to destroy.")
