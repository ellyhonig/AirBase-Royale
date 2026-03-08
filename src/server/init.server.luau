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
body.Size = Vector3.new(18, 2, 18)
body.Color = Color3.fromRGB(70, 70, 70)
body.TopSurface = Enum.SurfaceType.Smooth
body.BottomSurface = Enum.SurfaceType.Smooth
body.CanCollide = true
body.Anchored = true
body.Position = Vector3.new(0, 6, 0)
body.Parent = planeModel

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

local fuelDepot = Instance.new("Model")
fuelDepot.Name = "FuelDepot"
fuelDepot.Parent = workspace

local fuelPad = Instance.new("Part")
fuelPad.Name = "FuelPad"
fuelPad.Anchored = true
fuelPad.Size = Vector3.new(36, 1, 36)
fuelPad.Position = Vector3.new(80, 0.5, 0)
fuelPad.Color = Color3.fromRGB(40, 120, 60)
fuelPad.TopSurface = Enum.SurfaceType.Smooth
fuelPad.BottomSurface = Enum.SurfaceType.Smooth
fuelPad.Parent = fuelDepot

local fuelSign = Instance.new("Part")
fuelSign.Name = "FuelSign"
fuelSign.Anchored = true
fuelSign.Size = Vector3.new(20, 8, 2)
fuelSign.Position = fuelPad.Position + Vector3.new(0, 6, -17)
fuelSign.Color = Color3.fromRGB(30, 30, 30)
fuelSign.Parent = fuelDepot

local prompt = Instance.new("ProximityPrompt")
prompt.ActionText = "Enter Plane"
prompt.ObjectText = "Square Plane"
prompt.HoldDuration = 0
prompt.MaxActivationDistance = 10
prompt.Parent = body

local pilotPlayer: Player? = nil
local targetPitchInput = 0
local targetRollInput = 0
local pitchInput = 0
local rollInput = 0
local throttleInput = 0

local grounded = true
local speed = 0
local verticalSpeed = 0
local fuel = 100
local yaw = 0
local pitchAngle = 0
local bankAngle = 0
local statusTick = 0
local canRefuel = false

local HALF_HEIGHT = body.Size.Y * 0.5
local MAX_FUEL = 100
local INPUT_SMOOTHING = 7

local MAX_GROUND_SPEED = 58
local GROUND_ACCEL = 20
local GROUND_BRAKE = 16
local GROUND_YAW_RATE = math.rad(30)
local TAKEOFF_SPEED = 40
local TAKEOFF_CLIMB_BOOST = 7

local MAX_AIR_SPEED = 92
local AIR_ACCEL = 24
local AIR_DRAG = 6
local AIR_MIN_SPEED = 14
local MAX_PITCH = math.rad(20)
local MAX_BANK = math.rad(35)
local PITCH_RESPONSE = 2.4
local BANK_RESPONSE = 4.2

local BASE_SINK = 5.2
local LIFT_COEFF = 7.5
local PITCH_LIFT_BONUS = 4.2
local STALL_SPEED = 30
local STALL_SINK = 8
local MAX_CLIMB_RATE = 14
local MAX_DIVE_RATE = 22

local FUEL_BURN_PER_SECOND = 7
local REFUEL_PER_SECOND = 18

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

local function getGroundY(position: Vector3): number?
	refreshRaycastFilter()
	local result = workspace:Raycast(position + Vector3.new(0, 60, 0), Vector3.new(0, -500, 0), raycastParams)
	if result then
		return result.Position.Y
	end
	return nil
end

local function forwardFromYawPitch(yawValue: number, pitchValue: number): Vector3
	local cPitch = math.cos(pitchValue)
	return Vector3.new(
		math.sin(yawValue) * cPitch,
		math.sin(pitchValue),
		-math.cos(yawValue) * cPitch
	).Unit
end

local function insideFuelPad(worldPosition: Vector3): boolean
	local localPos = fuelPad.CFrame:PointToObjectSpace(worldPosition)
	return math.abs(localPos.X) <= fuelPad.Size.X * 0.5 and math.abs(localPos.Z) <= fuelPad.Size.Z * 0.5
end

local function placePlane(position: Vector3, yawValue: number, pitchValue: number, bankValue: number)
	local forward = forwardFromYawPitch(yawValue, pitchValue)
	local base = CFrame.lookAt(position, position + forward, Vector3.yAxis)
	planeModel:PivotTo(base * CFrame.Angles(0, 0, bankValue))
end

local function resetStableOnGround()
	targetPitchInput = 0
	targetRollInput = 0
	pitchInput = 0
	rollInput = 0
	throttleInput = 0
	speed = 0
	verticalSpeed = 0
	pitchAngle = 0
	bankAngle = 0
	grounded = true
	canRefuel = false

	local currentLook = body.CFrame.LookVector
	yaw = math.atan2(currentLook.X, -currentLook.Z)

	local groundY = getGroundY(body.Position) or 0
	local snapped = Vector3.new(body.Position.X, groundY + HALF_HEIGHT, body.Position.Z)
	placePlane(snapped, yaw, 0, 0)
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
		resetStableOnGround()
		return
	end

	if pilotPlayer then
		statusEvent:FireClient(pilotPlayer, 0, MAX_FUEL, 0, true, false)
	end

	pilotPlayer = nil
	resetStableOnGround()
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
	targetRollInput = math.clamp(tonumber(roll) or 0, -1, 1)
	throttleInput = math.clamp(tonumber(throttle) or 0, 0, 1)
end)

resetStableOnGround()

RunService.Heartbeat:Connect(function(dt)
	if not seat.Occupant then
		return
	end

	local inputAlpha = math.min(1, dt * INPUT_SMOOTHING)
	pitchInput += (targetPitchInput - pitchInput) * inputAlpha
	rollInput += (targetRollInput - rollInput) * inputAlpha

	local throttleActive = throttleInput > 0.01 and fuel > 0
	local position = body.Position

	if grounded then
		if throttleActive then
			speed = math.min(MAX_GROUND_SPEED, speed + GROUND_ACCEL * dt)
			fuel = math.max(0, fuel - FUEL_BURN_PER_SECOND * dt)
		else
			speed = math.max(0, speed - GROUND_BRAKE * dt)
		end

		local steerScale = 0.2 + 0.8 * math.clamp(speed / MAX_GROUND_SPEED, 0, 1)
		yaw += rollInput * GROUND_YAW_RATE * steerScale * dt
		pitchAngle = 0
		bankAngle += ((-rollInput * math.rad(14)) - bankAngle) * math.min(1, dt * 7)
		verticalSpeed = 0

		if speed >= TAKEOFF_SPEED and pitchInput > 0.35 and throttleActive then
			grounded = false
			verticalSpeed = TAKEOFF_CLIMB_BOOST
			pitchAngle = math.rad(6)
		end
	else
		if throttleActive then
			speed = math.min(MAX_AIR_SPEED, speed + AIR_ACCEL * dt)
			fuel = math.max(0, fuel - FUEL_BURN_PER_SECOND * dt)
		else
			speed = math.max(AIR_MIN_SPEED, speed - AIR_DRAG * dt)
		end

		local targetPitch = pitchInput * MAX_PITCH
		pitchAngle += (targetPitch - pitchAngle) * math.min(1, dt * PITCH_RESPONSE)

		local targetBank = -rollInput * MAX_BANK
		bankAngle += (targetBank - bankAngle) * math.min(1, dt * BANK_RESPONSE)

		local speedRatio = math.clamp(speed / MAX_AIR_SPEED, 0, 1)
		local liftAccel = speedRatio * speedRatio * LIFT_COEFF
		local climbAssist = math.max(0, pitchInput) * PITCH_LIFT_BONUS
		local stallPenalty = speed < STALL_SPEED and ((STALL_SPEED - speed) / STALL_SPEED) * STALL_SINK or 0
		local verticalAccel = (liftAccel + climbAssist) - (BASE_SINK + stallPenalty)
		verticalSpeed = math.clamp(verticalSpeed + verticalAccel * dt, -MAX_DIVE_RATE, MAX_CLIMB_RATE)

		local turnRate = math.rad(24) * (bankAngle / MAX_BANK) * math.clamp(speed / MAX_AIR_SPEED, 0.3, 1.4)
		yaw += turnRate * dt
	end

	local forward = forwardFromYawPitch(yaw, pitchAngle)
	position += forward * speed * dt
	position += Vector3.new(0, verticalSpeed * dt, 0)

	local groundY = getGroundY(position) or 0
	local minY = groundY + HALF_HEIGHT
	if grounded then
		position = Vector3.new(position.X, minY, position.Z)
	end
	if position.Y <= minY then
		position = Vector3.new(position.X, minY, position.Z)
		if not grounded then
			grounded = true
			pitchAngle = 0
		end
		verticalSpeed = 0
		speed = math.max(0, speed - 10 * dt)
	end

	placePlane(position, yaw, pitchAngle, bankAngle)

	canRefuel = grounded and speed < 6 and insideFuelPad(position)
	if canRefuel then
		fuel = math.min(MAX_FUEL, fuel + REFUEL_PER_SECOND * dt)
	end

	statusTick += dt
	if pilotPlayer and statusTick >= 0.1 then
		statusTick = 0
		statusEvent:FireClient(pilotPlayer, fuel, MAX_FUEL, speed, grounded, canRefuel)
	end
end)
