local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local controlEvent = ReplicatedStorage:FindFirstChild("PlaneControlEvent")
if not controlEvent then
	controlEvent = Instance.new("RemoteEvent")
	controlEvent.Name = "PlaneControlEvent"
	controlEvent.Parent = ReplicatedStorage
end

local statusEvent = ReplicatedStorage:FindFirstChild("PlaneStatusEvent")
if not statusEvent then
	statusEvent = Instance.new("RemoteEvent")
	statusEvent.Name = "PlaneStatusEvent"
	statusEvent.Parent = ReplicatedStorage
end

local planeModel = Instance.new("Model")
planeModel.Name = "StarterPlane"
planeModel.Parent = workspace

local body = Instance.new("Part")
body.Name = "Body"
body.Size = Vector3.new(7, 2, 18)
body.Color = Color3.fromRGB(70, 70, 70)
body.TopSurface = Enum.SurfaceType.Smooth
body.BottomSurface = Enum.SurfaceType.Smooth
body.CanCollide = true
body.Anchored = true
body.Position = Vector3.new(30, 6, 0)
body.Parent = planeModel

local wing = Instance.new("Part")
wing.Name = "Wing"
wing.Size = Vector3.new(18, 1, 4)
wing.Color = Color3.fromRGB(85, 85, 85)
wing.TopSurface = Enum.SurfaceType.Smooth
wing.BottomSurface = Enum.SurfaceType.Smooth
wing.Anchored = true
wing.CanCollide = false
wing.CanTouch = false
wing.CanQuery = false
wing.Massless = true
wing.CastShadow = false
wing.CFrame = body.CFrame
wing.Parent = planeModel

local seat = Instance.new("Seat")
seat.Name = "PilotSeat"
seat.Size = Vector3.new(2, 1, 2)
seat.CFrame = body.CFrame * CFrame.new(0, 2, 0)
seat.CanCollide = false
seat.Anchored = true
seat.Parent = planeModel

local weld = Instance.new("WeldConstraint")
weld.Part0 = body
weld.Part1 = seat
weld.Parent = body

planeModel.PrimaryPart = body

local prompt = Instance.new("ProximityPrompt")
prompt.ActionText = "Enter Plane"
prompt.ObjectText = "Square Plane"
prompt.HoldDuration = 0
prompt.MaxActivationDistance = 10
prompt.Parent = body

local refuelZone = Instance.new("Part")
refuelZone.Name = "RefuelZone"
refuelZone.Size = Vector3.new(26, 0.2, 26)
refuelZone.Position = Vector3.new(55, 0.1, 0)
refuelZone.Anchored = true
refuelZone.CanCollide = false
refuelZone.CanTouch = false
refuelZone.CanQuery = false
refuelZone.Material = Enum.Material.Neon
refuelZone.Color = Color3.fromRGB(70, 255, 90)
refuelZone.Transparency = 0.55
refuelZone.Parent = workspace

local pilotPlayer: Player? = nil
local steerInput = 0
local targetSteerInput = 0
local pitchInput = 0
local targetPitchInput = 0
local throttleInput = 0
local speed = 0
local yaw = 0
local pitchAngle = 0
local gForceLiftCharge = 0
local gForceDiveCharge = 0
local verticalSpeed = 0
local visualBank = 0
local statusTick = 0
local fuel = 100
local grounded = true
local refueling = false
local airborneTime = 0
local maneuverReady = false

local HALF_HEIGHT = body.Size.Y * 0.5
local INPUT_SMOOTHING = 8
local TAKEOFF_SPEED = 25
local MAX_GROUND_SPEED = 65
local MAX_REVERSE_SPEED = 22
local GROUND_ACCEL = 48
local GROUND_REVERSE_ACCEL = 34
local GROUND_DRAG = 8
local STEER_RATE = math.rad(72)
local MAX_VISUAL_BANK = math.rad(45)
local BANK_SMOOTHING = 7
local AIR_ACCEL = 20
local AIR_DRAG = 4.5
local AIR_MIN_SPEED = 10
local AIR_MAX_SPEED = 95
local AIR_TURN_RATE = math.rad(40)
local PITCH_RESPONSE = math.rad(42)
local NORMAL_MAX_PITCH_UP = math.rad(25)
local POWERED_MAX_PITCH_UP = math.rad(85)
local MAX_DIVE_PITCH = math.rad(25)
local MAX_DIVEBOMB_PITCH = math.rad(85)
local GFORCE_BUILD_TIME = 3
local GFORCE_DECAY_TIME = 3
local TAKEOFF_PITCHDOWN_LOCKOUT = 0.35
local TAXI_W_MAX_SPEED = MAX_REVERSE_SPEED
local MIN_MANEUVER_HEIGHT = 14
local CLIMB_ACCEL = 16
local DIVE_ACCEL = 18
local GLIDE_SINK = 3.2
local STALL_SINK = 5.5
local LANDING_FRICTION = 10
local MAX_FUEL = 100
local FUEL_BURN_PER_SECOND = 2 -- 100 / 50s hold
local REFUEL_SECONDS_FULL = 10
local REFUEL_PER_SECOND = MAX_FUEL / REFUEL_SECONDS_FULL

local raycastParams = RaycastParams.new()
raycastParams.FilterType = Enum.RaycastFilterType.Exclude
raycastParams.FilterDescendantsInstances = { planeModel }

local function refreshRaycastFilter()
	local exclude = { planeModel }
	if pilotPlayer and pilotPlayer.Character then
		table.insert(exclude, pilotPlayer.Character)
	end
	raycastParams.FilterDescendantsInstances = exclude
end

local function getGroundY(worldPos: Vector3): number
	refreshRaycastFilter()
	local result = workspace:Raycast(worldPos + Vector3.new(0, 60, 0), Vector3.new(0, -500, 0), raycastParams)
	return result and result.Position.Y or 0
end

local function isInRefuelZone(worldPos: Vector3): boolean
	local localPos = refuelZone.CFrame:PointToObjectSpace(worldPos)
	return math.abs(localPos.X) <= (refuelZone.Size.X * 0.5) and math.abs(localPos.Z) <= (refuelZone.Size.Z * 0.5)
end

local function resetGroundState()
	steerInput = 0
	targetSteerInput = 0
	pitchInput = 0
	targetPitchInput = 0
	throttleInput = 0
	speed = 0
	pitchAngle = 0
	gForceLiftCharge = 0
	gForceDiveCharge = 0
	verticalSpeed = 0
	visualBank = 0
	grounded = true
	refueling = false
	airborneTime = 0
	local look = body.CFrame.LookVector
	yaw = math.atan2(look.X, -look.Z)

	local groundY = getGroundY(body.Position)
	local position = Vector3.new(body.Position.X, groundY + HALF_HEIGHT, body.Position.Z)
	local forward = Vector3.new(math.sin(yaw), 0, -math.cos(yaw))
	planeModel:PivotTo(CFrame.lookAt(position, position + forward, Vector3.yAxis))
end

prompt.Triggered:Connect(function(player)
	local character = player.Character
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or seat.Occupant then
		return
	end

	seat:Sit(humanoid)
	pilotPlayer = player
end)

seat:GetPropertyChangedSignal("Occupant"):Connect(function()
	if seat.Occupant then
		resetGroundState()
		return
	end

	if pilotPlayer then
		statusEvent:FireClient(pilotPlayer, 0, TAKEOFF_SPEED, false, 0, MAX_FUEL, true, false, false)
	end

	pilotPlayer = nil
	resetGroundState()
end)

controlEvent.OnServerEvent:Connect(function(player, pitch, roll, throttle, action)
	if player ~= pilotPlayer then
		return
	end

	if action == "eject" then
		local humanoid = seat.Occupant
		if humanoid then
			humanoid.Sit = false
			humanoid.Jump = true
		end
		return
	end

	targetPitchInput = math.clamp(tonumber(pitch) or 0, -1, 1)
	targetSteerInput = math.clamp(tonumber(roll) or 0, -1, 1)
	throttleInput = math.clamp(tonumber(throttle) or 0, 0, 1)
end)

resetGroundState()

RunService.Heartbeat:Connect(function(dt)
	if not seat.Occupant then
		return
	end

	local alpha = math.min(1, dt * INPUT_SMOOTHING)
	steerInput += (targetSteerInput - steerInput) * alpha
	pitchInput += (targetPitchInput - pitchInput) * alpha

	if grounded then
		visualBank = 0
	else
		local targetVisualBank = -steerInput * MAX_VISUAL_BANK
		visualBank += (targetVisualBank - visualBank) * math.min(1, dt * BANK_SMOOTHING)
	end

	local canThrottle = throttleInput > 0.01 and fuel > 0
	refueling = false
	if grounded then
		maneuverReady = false
		local forwardCommand = pitchInput < -0.2
		local reverseCommand = pitchInput > 0.2
		if canThrottle then
			speed = math.min(MAX_GROUND_SPEED, speed + GROUND_ACCEL * dt)
			fuel = math.max(0, fuel - FUEL_BURN_PER_SECOND * dt)
		elseif reverseCommand then
			speed = math.max(-MAX_REVERSE_SPEED, speed - GROUND_REVERSE_ACCEL * dt)
		elseif forwardCommand then
			speed = math.min(TAXI_W_MAX_SPEED, speed + (GROUND_ACCEL * 0.22) * dt)
		elseif speed > 0 then
			speed = math.max(0, speed - GROUND_DRAG * dt)
		elseif speed < 0 then
			speed = math.min(0, speed + GROUND_DRAG * dt)
		else
			speed = 0
		end

		local steerScale = 0.2 + 0.8 * math.clamp(math.abs(speed) / MAX_GROUND_SPEED, 0, 1)
		yaw += steerInput * STEER_RATE * steerScale * dt

		local forward = Vector3.new(math.sin(yaw), 0, -math.cos(yaw))
		local position = body.Position + forward * speed * dt
		local groundY = getGroundY(position)
		position = Vector3.new(position.X, groundY + HALF_HEIGHT, position.Z)
		local baseCFrame = CFrame.lookAt(position, position + forward, Vector3.yAxis)
		planeModel:PivotTo(baseCFrame * CFrame.Angles(0, 0, visualBank))

		local canRefuelHere = speed < 4 and isInRefuelZone(position) and fuel < MAX_FUEL
		if canRefuelHere then
			refueling = true
			fuel = math.min(MAX_FUEL, fuel + REFUEL_PER_SECOND * dt)
		end

		if speed >= TAKEOFF_SPEED and canThrottle then
			grounded = false
			verticalSpeed = 4
			pitchAngle = math.rad(6)
		end
	else
		airborneTime += dt
		if canThrottle then
			speed = math.min(AIR_MAX_SPEED, speed + AIR_ACCEL * dt)
			fuel = math.max(0, fuel - FUEL_BURN_PER_SECOND * dt)
		else
			speed = math.max(AIR_MIN_SPEED, speed - AIR_DRAG * dt)
		end

		local effectivePitchInput = pitchInput
		if airborneTime < TAKEOFF_PITCHDOWN_LOCKOUT and effectivePitchInput < 0 then
			effectivePitchInput = 0
		end

		local currentGroundY = getGroundY(body.Position)
		local heightAboveGround = body.Position.Y - (currentGroundY + HALF_HEIGHT)
		local canManeuver = heightAboveGround >= MIN_MANEUVER_HEIGHT
		maneuverReady = canManeuver
		local effectiveSteerInput = canManeuver and steerInput or 0
		if not canManeuver and effectivePitchInput < 0 then
			effectivePitchInput = 0
		end

		local speedRatio = math.clamp(speed / AIR_MAX_SPEED, 0, 1)
		yaw += effectiveSteerInput * AIR_TURN_RATE * math.clamp(speedRatio, 0.3, 1) * dt

		local liftEngaged = canThrottle and effectivePitchInput > 0.1 and speed >= TAKEOFF_SPEED
		if liftEngaged then
			gForceLiftCharge = math.min(1, gForceLiftCharge + (dt / GFORCE_BUILD_TIME))
		else
			gForceLiftCharge = math.max(0, gForceLiftCharge - (dt / GFORCE_DECAY_TIME))
		end

		local straightDive = effectivePitchInput < -0.1 and math.abs(effectiveSteerInput) < 0.15 and speed >= TAKEOFF_SPEED
		local diveEngaged = straightDive
		if diveEngaged then
			gForceDiveCharge = math.min(1, gForceDiveCharge + (dt / GFORCE_BUILD_TIME))
		else
			gForceDiveCharge = math.max(0, gForceDiveCharge - (dt / GFORCE_DECAY_TIME))
		end

		local effectiveMaxPitchUp = NORMAL_MAX_PITCH_UP + (POWERED_MAX_PITCH_UP - NORMAL_MAX_PITCH_UP) * gForceLiftCharge
		local effectiveMaxDivePitch = MAX_DIVE_PITCH + (MAX_DIVEBOMB_PITCH - MAX_DIVE_PITCH) * gForceDiveCharge

		if speed < TAKEOFF_SPEED then
			pitchAngle += (0 - pitchAngle) * math.min(1, dt * 3.5)
			gForceLiftCharge = math.max(0, gForceLiftCharge - (dt / GFORCE_DECAY_TIME))
			gForceDiveCharge = math.max(0, gForceDiveCharge - (dt / GFORCE_DECAY_TIME))
			verticalSpeed -= (GLIDE_SINK + STALL_SINK * (1 - speed / TAKEOFF_SPEED)) * dt
		else
			local targetPitch = 0
			if effectivePitchInput >= 0 then
				targetPitch = effectivePitchInput * effectiveMaxPitchUp
			else
				-- Only straight W gets deep divebomb; W+A/D keeps normal dive control.
				local diveLimit = straightDive and effectiveMaxDivePitch or MAX_DIVE_PITCH
				targetPitch = effectivePitchInput * diveLimit
			end
			targetPitch = math.clamp(targetPitch, -effectiveMaxDivePitch, effectiveMaxPitchUp)
			pitchAngle += (targetPitch - pitchAngle) * math.min(1, dt * 3)
			if effectivePitchInput >= 0 then
				verticalSpeed += effectivePitchInput * CLIMB_ACCEL * speedRatio * dt
			else
				verticalSpeed += effectivePitchInput * DIVE_ACCEL * dt
			end
			if not canThrottle then
				verticalSpeed -= GLIDE_SINK * dt
			end
		end

		verticalSpeed = math.clamp(verticalSpeed, -26, 16)

		local forward = Vector3.new(
			math.sin(yaw) * math.cos(pitchAngle),
			math.sin(pitchAngle),
			-math.cos(yaw) * math.cos(pitchAngle)
		).Unit

		local position = body.Position + forward * speed * dt + Vector3.new(0, verticalSpeed * dt, 0)
		local groundY = getGroundY(position)
		local minY = groundY + HALF_HEIGHT
		if position.Y <= minY then
			position = Vector3.new(position.X, minY, position.Z)
			grounded = true
			pitchAngle = 0
			verticalSpeed = 0
			airborneTime = 0
			speed = math.max(0, speed - LANDING_FRICTION * dt)
			forward = Vector3.new(math.sin(yaw), 0, -math.cos(yaw))
		end

		local baseCFrame = CFrame.lookAt(position, position + forward, Vector3.yAxis)
		local rollVisual = canManeuver and visualBank or 0
		planeModel:PivotTo(baseCFrame * CFrame.Angles(0, 0, rollVisual))
	end

	local liftoffReady = speed >= TAKEOFF_SPEED
	statusTick += dt
	if pilotPlayer and statusTick >= 0.1 then
		statusTick = 0
		statusEvent:FireClient(pilotPlayer, speed, TAKEOFF_SPEED, liftoffReady, fuel, MAX_FUEL, grounded, refueling, maneuverReady)
	end
end)
