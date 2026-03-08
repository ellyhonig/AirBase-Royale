local Players = game:GetService("Players")
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local controlEvent = ReplicatedStorage:WaitForChild("PlaneControlEvent")
local statusEvent = ReplicatedStorage:WaitForChild("PlaneStatusEvent")
local combatEvent = ReplicatedStorage:WaitForChild("PlaneCombatEvent")
local camera = workspace.CurrentCamera
local ocean = workspace:FindFirstChild("Ocean")

local pitch = 0
local roll = 0
local keyPitch = 0
local keyRoll = 0
local keyThrottle = 0
local touchThrottle = 0
local touchGasLatched = false
local pilotCameraActive = false
local prevMinZoom = player.CameraMinZoomDistance
local prevMaxZoom = player.CameraMaxZoomDistance
local sHoldTimer = 0
local wHoldTimer = 0
local birdseyeActive = false
local preBirdCameraCFrame: CFrame? = nil
local groundedState = true
local maneuverReady = false
local inWaterState = false
local swimStateCooldown = 0
local lockedTargetId: string? = nil

local AUTOAIM_CONE_LENGTH = 220
local AUTOAIM_CONE_ANGLE_DEG = 18
local AUTOAIM_CONE_COS = math.cos(math.rad(AUTOAIM_CONE_ANGLE_DEG))
local AUTOAIM_CONE_TAN = math.tan(math.rad(AUTOAIM_CONE_ANGLE_DEG))
local AUTOAIM_RING_SEGMENTS = 12
local BOMB_RING_SEGMENTS = 20
local BOMB_RING_RADIUS = 10
local BOMB_MAX_SIM_TIME = 14
local BOMB_SIM_DT = 0.08
local BIRDSEYE_TRIGGER_HOLD = 0.5
local BIRDSEYE_RELEASE_MAX_DELAY = 0.35
local BIRDSEYE_RELEASE_TILT_Y = -0.06
local BIRDSEYE_RELEASE_CLEAR_Y = -0.02
local DEBUG_MODES = { "Cone", "Bomb" }
local debugModeIndex = 1
local debugFolder: Folder? = nil
local debugRays: { BasePart } = {}
local debugRing: { BasePart } = {}
local debugTargetMarker: BasePart? = nil
local bombRing: { BasePart } = {}
local lastCombatFire = 0
local GUN_CLICK_COOLDOWN = 0.08
local BOMB_CLICK_COOLDOWN = 0.25
local mouseFireHeld = false
local birdseyeReleasePending = false
local birdseyeReleaseTimer = 0
local planeHealthBars: { [BasePart]: BillboardGui } = {}
local siloHealthBars: { [BasePart]: BillboardGui } = {}
local BUILDING_BAR_SHOW_DISTANCE = 235
local BUILDING_BAR_HIT_SHOW_TIME = 1.2

local gui = Instance.new("ScreenGui")
gui.Name = "PlaneControls"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local function makePad(name: string, xScale: number)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(xScale, 0, 1, -40)
	frame.Size = UDim2.new(0, 170, 0, 170)
	frame.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
	frame.BackgroundTransparency = 0.35
	frame.BorderSizePixel = 0
	frame.Visible = UserInputService.TouchEnabled
	frame.Parent = gui

	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Position = UDim2.fromScale(0.5, 0.5)
	knob.Size = UDim2.new(0, 70, 0, 70)
	knob.BackgroundColor3 = Color3.fromRGB(210, 210, 210)
	knob.BackgroundTransparency = 0.2
	knob.BorderSizePixel = 0
	knob.Parent = frame

	return frame, knob
end

local leftPad, leftKnob = makePad("LeftPad", 0.18)
local rightPad, rightKnob = makePad("RightPad", 0.82)
leftPad.Visible = false
rightPad.Visible = false

local ejectButton = Instance.new("TextButton")
ejectButton.Name = "EjectButton"
ejectButton.AnchorPoint = Vector2.new(1, 0)
ejectButton.Position = UDim2.new(1, -12, 0, 12)
ejectButton.Size = UDim2.new(0, 86, 0, 34)
ejectButton.BackgroundColor3 = Color3.fromRGB(170, 45, 45)
ejectButton.TextColor3 = Color3.fromRGB(255, 255, 255)
ejectButton.Text = "EJECT"
ejectButton.TextScaled = true
ejectButton.Visible = UserInputService.TouchEnabled
ejectButton.Parent = gui

local gasButton = Instance.new("TextButton")
gasButton.Name = "GasButton"
gasButton.AnchorPoint = Vector2.new(0.5, 0.5)
gasButton.Position = UDim2.new(0.84, 0, 0.92, 0)
gasButton.Size = UDim2.new(0, 150, 0, 52)
gasButton.BackgroundColor3 = Color3.fromRGB(45, 120, 55)
gasButton.TextColor3 = Color3.fromRGB(255, 255, 255)
gasButton.Text = "GAS OFF"
gasButton.TextScaled = true
gasButton.Visible = UserInputService.TouchEnabled
gasButton.Parent = gui

local function setGasButtonVisual(on: boolean)
	if on then
		gasButton.BackgroundColor3 = Color3.fromRGB(34, 180, 62)
		gasButton.Text = "GAS ON"
	else
		gasButton.BackgroundColor3 = Color3.fromRGB(45, 120, 55)
		gasButton.Text = "GAS OFF"
	end
end
setGasButtonVisual(false)

local switchWeaponButton = Instance.new("TextButton")
switchWeaponButton.Name = "SwitchWeaponButton"
switchWeaponButton.AnchorPoint = Vector2.new(0.5, 0.5)
switchWeaponButton.Position = UDim2.new(0.84, 0, 0.72, 0)
switchWeaponButton.Size = UDim2.new(0, 108, 0, 42)
switchWeaponButton.BackgroundColor3 = Color3.fromRGB(45, 45, 70)
switchWeaponButton.TextColor3 = Color3.fromRGB(255, 255, 255)
switchWeaponButton.Text = "SWITCH"
switchWeaponButton.TextScaled = true
switchWeaponButton.Visible = UserInputService.TouchEnabled
switchWeaponButton.Parent = gui

local currentWeaponLabel = Instance.new("TextLabel")
currentWeaponLabel.Name = "CurrentWeaponLabel"
currentWeaponLabel.AnchorPoint = Vector2.new(0.5, 0.5)
currentWeaponLabel.Position = UDim2.new(0.84, 0, 0.79, 0)
currentWeaponLabel.Size = UDim2.new(0, 180, 0, 30)
currentWeaponLabel.BackgroundTransparency = 1
currentWeaponLabel.TextXAlignment = Enum.TextXAlignment.Center
currentWeaponLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
currentWeaponLabel.TextScaled = true
currentWeaponLabel.Visible = UserInputService.TouchEnabled
currentWeaponLabel.Parent = gui

local function updateWeaponUi()
	local mode = DEBUG_MODES[debugModeIndex]
	local weapon = if mode == "Bomb" then "Bombs" else "Gun"
	currentWeaponLabel.Text = "Weapon: " .. weapon
end
updateWeaponUi()

local hud = Instance.new("Frame")
hud.Name = "FlightHud"
hud.AnchorPoint = Vector2.new(1, 0)
hud.Position = UDim2.new(1, -10, 0, 6)
hud.Size = UDim2.new(0, 300, 0, 132)
hud.BackgroundColor3 = Color3.fromRGB(12, 12, 12)
hud.BackgroundTransparency = 0.25
hud.BorderSizePixel = 0
hud.Parent = gui

local statusText = Instance.new("TextLabel")
statusText.Name = "StatusText"
statusText.BackgroundTransparency = 1
statusText.Position = UDim2.new(0, 12, 0, 8)
statusText.Size = UDim2.new(1, -158, 0, 34)
statusText.TextXAlignment = Enum.TextXAlignment.Left
statusText.TextColor3 = Color3.fromRGB(255, 255, 255)
statusText.TextSize = 18
statusText.Text = "Grounded"
statusText.Parent = hud

local fuelBarBack = Instance.new("Frame")
fuelBarBack.Name = "FuelBarBack"
fuelBarBack.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
fuelBarBack.BorderSizePixel = 0
fuelBarBack.Position = UDim2.new(0, 12, 0, 46)
fuelBarBack.Size = UDim2.new(1, -24, 0, 16)
fuelBarBack.Parent = hud

local fuelBarFill = Instance.new("Frame")
fuelBarFill.Name = "FuelBarFill"
fuelBarFill.BackgroundColor3 = Color3.fromRGB(90, 220, 120)
fuelBarFill.BorderSizePixel = 0
fuelBarFill.Size = UDim2.new(1, 0, 1, 0)
fuelBarFill.Parent = fuelBarBack

local fuelBarLabel = Instance.new("TextLabel")
fuelBarLabel.Name = "FuelBarLabel"
fuelBarLabel.BackgroundTransparency = 1
fuelBarLabel.Position = UDim2.new(0, 0, 0, 0)
fuelBarLabel.Size = UDim2.new(1, 0, 1, 0)
fuelBarLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
fuelBarLabel.TextSize = 13
fuelBarLabel.Text = "Fuel 100%"
fuelBarLabel.Parent = fuelBarBack

local bulletBarBack = Instance.new("Frame")
bulletBarBack.Name = "BulletBarBack"
bulletBarBack.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
bulletBarBack.BorderSizePixel = 0
bulletBarBack.Position = UDim2.new(0, 12, 0, 68)
bulletBarBack.Size = UDim2.new(1, -24, 0, 16)
bulletBarBack.Parent = hud

local bulletBarFill = Instance.new("Frame")
bulletBarFill.Name = "BulletBarFill"
bulletBarFill.BackgroundColor3 = Color3.fromRGB(120, 190, 255)
bulletBarFill.BorderSizePixel = 0
bulletBarFill.Size = UDim2.new(1, 0, 1, 0)
bulletBarFill.Parent = bulletBarBack

local bulletBarLabel = Instance.new("TextLabel")
bulletBarLabel.Name = "BulletBarLabel"
bulletBarLabel.BackgroundTransparency = 1
bulletBarLabel.Size = UDim2.new(1, 0, 1, 0)
bulletBarLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
bulletBarLabel.TextSize = 13
bulletBarLabel.Text = "Bullets 50/50"
bulletBarLabel.Parent = bulletBarBack

local bombBarBack = Instance.new("Frame")
bombBarBack.Name = "BombBarBack"
bombBarBack.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
bombBarBack.BorderSizePixel = 0
bombBarBack.Position = UDim2.new(0, 12, 0, 90)
bombBarBack.Size = UDim2.new(1, -24, 0, 16)
bombBarBack.Parent = hud

local bombBarFill = Instance.new("Frame")
bombBarFill.Name = "BombBarFill"
bombBarFill.BackgroundColor3 = Color3.fromRGB(255, 150, 90)
bombBarFill.BorderSizePixel = 0
bombBarFill.Size = UDim2.new(1, 0, 1, 0)
bombBarFill.Parent = bombBarBack

local bombBarLabel = Instance.new("TextLabel")
bombBarLabel.Name = "BombBarLabel"
bombBarLabel.BackgroundTransparency = 1
bombBarLabel.Size = UDim2.new(1, 0, 1, 0)
bombBarLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
bombBarLabel.TextSize = 13
bombBarLabel.Text = "Bombs 5/5"
bombBarLabel.Parent = bombBarBack

local planeBarBack = Instance.new("Frame")
planeBarBack.Name = "PlaneBarBack"
planeBarBack.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
planeBarBack.BorderSizePixel = 0
planeBarBack.Position = UDim2.new(0, 12, 0, 112)
planeBarBack.Size = UDim2.new(1, -24, 0, 16)
planeBarBack.Parent = hud

local planeBarFill = Instance.new("Frame")
planeBarFill.Name = "PlaneBarFill"
planeBarFill.BackgroundColor3 = Color3.fromRGB(120, 235, 150)
planeBarFill.BorderSizePixel = 0
planeBarFill.Size = UDim2.new(1, 0, 1, 0)
planeBarFill.Parent = planeBarBack

local planeBarLabel = Instance.new("TextLabel")
planeBarLabel.Name = "PlaneBarLabel"
planeBarLabel.BackgroundTransparency = 1
planeBarLabel.Size = UDim2.new(1, 0, 1, 0)
planeBarLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
planeBarLabel.TextSize = 13
planeBarLabel.Text = "Plane 100%"
planeBarLabel.Parent = planeBarBack

local activeTouch = {
	LeftPad = nil :: InputObject?,
	RightPad = nil :: InputObject?,
}

local touchGroundButtons = {
	forward = false,
	back = false,
	left = false,
	right = false,
}

local touchFlightButtons = {
	up = false,
	down = false,
	left = false,
	right = false,
}

local touchButtonsContainer = Instance.new("Frame")
touchButtonsContainer.Name = "TouchButtons"
touchButtonsContainer.AnchorPoint = Vector2.new(0.5, 1)
touchButtonsContainer.Position = UDim2.new(0.5, 0, 1, -34)
touchButtonsContainer.Size = UDim2.new(1, -24, 0, 176)
touchButtonsContainer.BackgroundTransparency = 1
touchButtonsContainer.Visible = UserInputService.TouchEnabled
touchButtonsContainer.Parent = gui

local touchGroundFrame = Instance.new("Frame")
touchGroundFrame.Name = "GroundButtons"
touchGroundFrame.Size = UDim2.fromScale(1, 1)
touchGroundFrame.BackgroundTransparency = 1
touchGroundFrame.Parent = touchButtonsContainer

local touchFlightFrame = Instance.new("Frame")
touchFlightFrame.Name = "FlightButtons"
touchFlightFrame.Size = UDim2.fromScale(1, 1)
touchFlightFrame.BackgroundTransparency = 1
touchFlightFrame.Visible = false
touchFlightFrame.Parent = touchButtonsContainer

local function makeTouchHoldButton(parent: Instance, name: string, label: string, xScale: number, yScale: number): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.new(xScale, 0, yScale, 0)
	b.Size = UDim2.new(0, 84, 0, 56)
	b.BackgroundColor3 = Color3.fromRGB(26, 26, 26)
	b.BackgroundTransparency = 0.18
	b.TextColor3 = Color3.fromRGB(255, 255, 255)
	b.TextScaled = true
	b.Font = Enum.Font.GothamBold
	b.Text = label
	b.AutoButtonColor = true
	b.Parent = parent
	return b
end

local gForwardBtn = makeTouchHoldButton(touchGroundFrame, "Forward", "Forward", 0.2, 0.34)
local gBackBtn = makeTouchHoldButton(touchGroundFrame, "Back", "Back", 0.2, 0.82)
local gLeftBtn = makeTouchHoldButton(touchGroundFrame, "Left", "Left", 0.1, 0.58)
local gRightBtn = makeTouchHoldButton(touchGroundFrame, "Right", "Right", 0.3, 0.58)

local fRollLBtn = makeTouchHoldButton(touchFlightFrame, "RollLeft", "Roll L", 0.1, 0.58)
local fRollRBtn = makeTouchHoldButton(touchFlightFrame, "RollRight", "Roll R", 0.3, 0.58)
local fDownBtn = makeTouchHoldButton(touchFlightFrame, "Down", "Dive", 0.2, 0.34)
local fUpBtn = makeTouchHoldButton(touchFlightFrame, "Up", "Pull Up", 0.2, 0.82)

local function recomputeTouchAxes()
	if not groundedState then
		pitch = 0
		if touchFlightButtons.up then
			pitch += 1
		end
		if touchFlightButtons.down then
			pitch -= 1
		end
		roll = 0
		if touchFlightButtons.left then
			roll -= 1
		end
		if touchFlightButtons.right then
			roll += 1
		end
	else
		pitch = 0
		if touchGroundButtons.forward then
			pitch -= 1
		end
		if touchGroundButtons.back then
			pitch += 1
		end
		roll = 0
		if touchGroundButtons.left then
			roll -= 1
		end
		if touchGroundButtons.right then
			roll += 1
		end
	end
end

local function bindHold(button: TextButton, onChanged: (boolean) -> ())
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			onChanged(true)
			recomputeTouchAxes()
		end
	end)
	button.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			onChanged(false)
			recomputeTouchAxes()
		end
	end)
end

bindHold(gForwardBtn, function(v)
	touchGroundButtons.forward = v
end)
bindHold(gBackBtn, function(v)
	touchGroundButtons.back = v
end)
bindHold(gLeftBtn, function(v)
	touchGroundButtons.left = v
end)
bindHold(gRightBtn, function(v)
	touchGroundButtons.right = v
end)

bindHold(fUpBtn, function(v)
	touchFlightButtons.up = v
end)
bindHold(fDownBtn, function(v)
	touchFlightButtons.down = v
end)
bindHold(fRollLBtn, function(v)
	touchFlightButtons.left = v
end)
bindHold(fRollRBtn, function(v)
	touchFlightButtons.right = v
end)

local function updateTouchModeUi(piloting: boolean)
	local visible = UserInputService.TouchEnabled and piloting
	touchButtonsContainer.Visible = visible
	local showFlight = visible and (not groundedState)
	touchFlightFrame.Visible = showFlight
	touchGroundFrame.Visible = visible and (not showFlight)
	ejectButton.Visible = visible
	gasButton.Visible = visible
	switchWeaponButton.Visible = visible
	currentWeaponLabel.Visible = visible
end

local function setJumpButtonVisible(visible: boolean)
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end
	local touchGui = playerGui:FindFirstChild("TouchGui")
	if not touchGui then
		return
	end
	local controlFrame = touchGui:FindFirstChild("TouchControlFrame")
	if not controlFrame then
		return
	end
	local jumpButton = controlFrame:FindFirstChild("JumpButton")
	if jumpButton and jumpButton:IsA("GuiObject") then
		jumpButton.Visible = visible
	end
end

local function isPiloting(): boolean
	local character = player.Character
	if not character then
		return false
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return false
	end

	local seatPart = humanoid.SeatPart
	if not seatPart or not seatPart:IsA("Seat") then
		return false
	end

	return seatPart.Name == "PilotSeat" and seatPart:GetAttribute("OwnerUserId") == player.UserId
end

local function getPilotBody(): BasePart?
	local character = player.Character
	if not character then
		return nil
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return nil
	end

	local seatPart = humanoid.SeatPart
	if not seatPart or not seatPart:IsA("Seat") or seatPart.Name ~= "PilotSeat" then
		return nil
	end
	if seatPart:GetAttribute("OwnerUserId") ~= player.UserId then
		return nil
	end

	local model = seatPart.Parent
	if model and model:IsA("Model") then
		if model.PrimaryPart then
			return model.PrimaryPart
		end
		local bodyPart = model:FindFirstChild("Body")
		if bodyPart and bodyPart:IsA("BasePart") then
			return bodyPart
		end
	end

	return nil
end

local function getPlaneBodyByTargetId(targetId: string?): BasePart?
	if not targetId then
		return nil
	end
	for _, inst in ipairs(workspace:GetDescendants()) do
		if inst:IsA("BasePart") and inst.Name == "Body" and inst:GetAttribute("TargetId") == targetId then
			return inst
		end
	end
	return nil
end

local function getLocalPilotTargetId(): string?
	local body = getPilotBody()
	if not body then
		return nil
	end
	local id = body:GetAttribute("TargetId")
	return if typeof(id) == "string" then id else nil
end

local function createPlaneHealthBar(body: BasePart): BillboardGui
	local gui3d = Instance.new("BillboardGui")
	gui3d.Name = "PlaneHealthBar"
	gui3d.Size = UDim2.new(0, 72, 0, 12)
	gui3d.StudsOffset = Vector3.new(0, 6.2, 0)
	gui3d.AlwaysOnTop = true
	gui3d.MaxDistance = 1800
	gui3d.Adornee = body
	gui3d.Parent = gui

	local back = Instance.new("Frame")
	back.Name = "Back"
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
	back.BorderSizePixel = 0
	back.Parent = gui3d

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(110, 235, 140)
	fill.BorderSizePixel = 0
	fill.Parent = back

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1
	stroke.Color = Color3.fromRGB(0, 0, 0)
	stroke.Transparency = 0.2
	stroke.Parent = back

	return gui3d
end

local function isBodyInAutoAimCone(pilotBody: BasePart, targetBody: BasePart): boolean
	if targetBody == pilotBody then
		return false
	end
	local origin = pilotBody.Position + pilotBody.CFrame.LookVector * 8 + pilotBody.CFrame.UpVector * 1.2
	local forward = pilotBody.CFrame.LookVector
	local center = targetBody.Position
	local ext = targetBody.Size * 0.5
	local radius = math.sqrt(ext.X * ext.X + ext.Y * ext.Y + ext.Z * ext.Z)
	local toCenter = center - origin
	local along = toCenter:Dot(forward)
	if along < -radius or along > AUTOAIM_CONE_LENGTH + radius then
		return false
	end
	local radial = (toCenter - forward * along).Magnitude
	local coneRadius = math.max(0, along) * AUTOAIM_CONE_TAN
	return radial <= coneRadius + radius
end

local function updatePlaneHealthBars()
	local pilotBody = getPilotBody()
	local showBars = pilotBody ~= nil and isPiloting()
	local localTargetId = getLocalPilotTargetId()
	local seen: { [BasePart]: boolean } = {}
	for _, inst in ipairs(workspace:GetDescendants()) do
		if inst:IsA("BasePart") and inst.Name == "Body" then
			local targetIdAttr = inst:GetAttribute("TargetId")
			if typeof(targetIdAttr) == "string" then
				local targetId = targetIdAttr :: string
				if targetId ~= localTargetId then
					seen[inst] = true
					local bar = planeHealthBars[inst]
					if not bar or not bar.Parent then
						bar = createPlaneHealthBar(inst)
						planeHealthBars[inst] = bar
					end
					local inCone = showBars and pilotBody and isBodyInAutoAimCone(pilotBody, inst)
					bar.Enabled = inCone == true
					local maxHealth = 100
					local health = tonumber(inst:GetAttribute("PlaneHealth")) or maxHealth
					local destroyed = inst:GetAttribute("Destroyed") == true
					local ratio = math.clamp(health / maxHealth, 0, 1)
					local back = bar:FindFirstChild("Back")
					local fill = back and back:FindFirstChild("Fill")
					if fill and fill:IsA("Frame") then
						fill.Size = UDim2.fromScale(ratio, 1)
						if destroyed or ratio <= 0 then
							fill.BackgroundColor3 = Color3.fromRGB(120, 120, 120)
						elseif ratio > 0.55 then
							fill.BackgroundColor3 = Color3.fromRGB(110, 235, 140)
						elseif ratio > 0.25 then
							fill.BackgroundColor3 = Color3.fromRGB(235, 190, 80)
						else
							fill.BackgroundColor3 = Color3.fromRGB(230, 90, 90)
						end
					end
				end
			end
		end
	end

	for body, bar in pairs(planeHealthBars) do
		if (not seen[body]) or (not body.Parent) then
			if bar and bar.Parent then
				bar:Destroy()
			end
			planeHealthBars[body] = nil
		end
	end
end

local function isSiloPart(part: Instance): boolean
	if not part:IsA("BasePart") then
		return false
	end
	local n = part.Name
	return n == "BlackSilo" or n == "RedSilo" or n == "SilverSilo"
end

local function getIslandPartFromSilo(silo: BasePart): BasePart?
	local model = silo:FindFirstAncestorOfClass("Model")
	if not model then
		return nil
	end
	local island = model:FindFirstChild("Island")
	if island and island:IsA("BasePart") then
		return island
	end
	return nil
end

local function createSiloBar(silo: BasePart): BillboardGui
	local b = Instance.new("BillboardGui")
	b.Name = "SiloHealthBar"
	b.Size = UDim2.new(0, 96, 0, 14)
	b.StudsOffset = Vector3.new(0, 21, 0)
	b.AlwaysOnTop = true
	b.MaxDistance = 1800
	b.Adornee = silo
	b.Enabled = true
	b.Parent = gui

	local back = Instance.new("Frame")
	back.Name = "Back"
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
	back.BorderSizePixel = 0
	back.Parent = b

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(120, 235, 150)
	fill.BorderSizePixel = 0
	fill.Parent = back

	return b
end

local function getCharacterHumanoidAndRoot(): (Humanoid?, BasePart?)
	local character = player.Character
	if not character then
		return nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return humanoid, root
	end
	return humanoid, nil
end

local function updateBuildingIndicators()
	local _, root = getCharacterHumanoidAndRoot()
	local cameraPos = camera and camera.CFrame.Position or nil
	local now = workspace:GetServerTimeNow()
	local seen: { [BasePart]: boolean } = {}

	for _, inst in ipairs(workspace:GetDescendants()) do
		if isSiloPart(inst) then
			local silo = inst :: BasePart
			seen[silo] = true
			local island = getIslandPartFromSilo(silo)
			local supplyAttrValue = silo:GetAttribute("SupplyAttr")
			local supplyAttr = if typeof(supplyAttrValue) == "string" then (supplyAttrValue :: string) else ""
			local maxSupply = tonumber(silo:GetAttribute("MaxSupply")) or 1
			if supplyAttr == "" then
				if silo.Name == "BlackSilo" then
					supplyAttr = "FuelSupply"
					maxSupply = 300
				elseif silo.Name == "RedSilo" then
					supplyAttr = "BombSupply"
					maxSupply = 15
				elseif silo.Name == "SilverSilo" then
					supplyAttr = "BulletSupply"
					maxSupply = 150
				end
			end
			local currentSupply = 0
			if island and supplyAttr ~= "" then
				currentSupply = tonumber(island:GetAttribute(supplyAttr)) or 0
			end
			currentSupply = math.max(0, currentSupply)
			local ratio = math.clamp(currentSupply / math.max(1, maxSupply), 0, 1)
			local bar = siloHealthBars[silo]
			if not bar or not bar.Parent then
				bar = createSiloBar(silo)
				siloHealthBars[silo] = bar
			end
			local dist = math.huge
			if root then
				dist = (root.Position - silo.Position).Magnitude
			elseif cameraPos then
				dist = (cameraPos - silo.Position).Magnitude
			end
			local lastHit = tonumber(silo:GetAttribute("LastHitAt")) or 0
			local recentlyHit = (now - lastHit) <= BUILDING_BAR_HIT_SHOW_TIME
			local ownerUserId = tonumber(silo:GetAttribute("OwnerUserId")) or 0
			local isOwnSilo = ownerUserId == player.UserId
			bar.Enabled = isOwnSilo or (dist <= BUILDING_BAR_SHOW_DISTANCE) or recentlyHit
			local back = bar:FindFirstChild("Back")
			local fill = back and back:FindFirstChild("Fill")
			if fill and fill:IsA("Frame") then
				fill.Size = UDim2.fromScale(ratio, 1)
				if ratio > 0.55 then
					fill.BackgroundColor3 = Color3.fromRGB(120, 235, 150)
				elseif ratio > 0.25 then
					fill.BackgroundColor3 = Color3.fromRGB(235, 190, 80)
				else
					fill.BackgroundColor3 = Color3.fromRGB(230, 90, 90)
				end
			end
		end
	end

	for silo, bar in pairs(siloHealthBars) do
		if (not seen[silo]) or (not silo.Parent) then
			if bar and bar.Parent then
				bar:Destroy()
			end
			siloHealthBars[silo] = nil
		end
	end
end

local function ensureDebugCone()
	if debugFolder and debugFolder.Parent then
		return
	end

	debugFolder = Instance.new("Folder")
	debugFolder.Name = "AutoAimDebug_" .. tostring(player.UserId)
	debugFolder.Parent = workspace

	local function newLinePart(name: string, color: Color3)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Material = Enum.Material.Neon
		p.Color = color
		p.Size = Vector3.new(0.14, 0.14, 1)
		p.Transparency = 0.18
		p.Parent = debugFolder
		return p
	end

	debugRays = {}
	for i = 1, AUTOAIM_RING_SEGMENTS do
		table.insert(debugRays, newLinePart("Ray" .. i, Color3.fromRGB(75, 220, 255)))
	end

	debugRing = {}
	for i = 1, AUTOAIM_RING_SEGMENTS do
		table.insert(debugRing, newLinePart("Ring" .. i, Color3.fromRGB(40, 150, 230)))
	end

	bombRing = {}
	for i = 1, BOMB_RING_SEGMENTS do
		table.insert(bombRing, newLinePart("BombRing" .. i, Color3.fromRGB(255, 70, 70)))
	end

	debugTargetMarker = Instance.new("Part")
	debugTargetMarker.Name = "TargetMarker"
	debugTargetMarker.Shape = Enum.PartType.Ball
	debugTargetMarker.Anchored = true
	debugTargetMarker.CanCollide = false
	debugTargetMarker.CanQuery = false
	debugTargetMarker.CanTouch = false
	debugTargetMarker.Material = Enum.Material.Neon
	debugTargetMarker.Color = Color3.fromRGB(255, 90, 90)
	debugTargetMarker.Size = Vector3.new(2.6, 2.6, 2.6)
	debugTargetMarker.Transparency = 1
	debugTargetMarker.Parent = debugFolder
end

local function setLinePart(part: BasePart, a: Vector3, b: Vector3)
	local delta = b - a
	local len = delta.Magnitude
	if len < 0.001 then
		part.Transparency = 1
		return
	end
	part.Transparency = 0.18
	part.Size = Vector3.new(0.14, 0.14, len)
	part.CFrame = CFrame.lookAt((a + b) * 0.5, b, Vector3.yAxis)
end

local function hideDebugCone()
	for _, p in ipairs(debugRays) do
		p.Transparency = 1
	end
	for _, p in ipairs(debugRing) do
		p.Transparency = 1
	end
	if debugTargetMarker then
		debugTargetMarker.Transparency = 1
	end
end

local function hideBombPreview()
	for _, p in ipairs(bombRing) do
		p.Transparency = 1
	end
end

local function updateDebugAutoAimCone(planeBody: BasePart)
	ensureDebugCone()

	local forward = planeBody.CFrame.LookVector
	local up = planeBody.CFrame.UpVector
	local right = planeBody.CFrame.RightVector
	local origin = planeBody.Position + forward * 6 + up * 1

	local coneLength = AUTOAIM_CONE_LENGTH
	local coneRadius = math.tan(math.rad(AUTOAIM_CONE_ANGLE_DEG)) * coneLength
	local center = origin + forward * coneLength

	local ringPoints: { Vector3 } = {}
	for i = 1, AUTOAIM_RING_SEGMENTS do
		local theta = ((i - 1) / AUTOAIM_RING_SEGMENTS) * math.pi * 2
		local p = center + right * (math.cos(theta) * coneRadius) + up * (math.sin(theta) * coneRadius)
		table.insert(ringPoints, p)
		setLinePart(debugRays[i], origin, p)
	end

	for i = 1, AUTOAIM_RING_SEGMENTS do
		local a = ringPoints[i]
		local b = ringPoints[(i % AUTOAIM_RING_SEGMENTS) + 1]
		setLinePart(debugRing[i], a, b)
	end

	if debugTargetMarker then
		local lockedBody = getPlaneBodyByTargetId(lockedTargetId)
		if lockedBody then
			debugTargetMarker.Transparency = 0.05
			debugTargetMarker.Position = lockedBody.Position + Vector3.new(0, 2.6, 0)
		else
			debugTargetMarker.Transparency = 1
		end
	end
end

local function findBombImpact(planeBody: BasePart): (Vector3?, Vector3?)
	local look = planeBody.CFrame.LookVector
	local lookFlat = Vector3.new(look.X, 0, look.Z)
	if lookFlat.Magnitude < 0.001 then
		lookFlat = Vector3.zAxis
	else
		lookFlat = lookFlat.Unit
	end

	local origin = planeBody.Position + lookFlat * 6 + Vector3.new(0, 1.5, 0)
	local worldVelocity = planeBody.AssemblyLinearVelocity
	local horizontalVelocity = Vector3.new(worldVelocity.X, 0, worldVelocity.Z)
	local forwardSpeed = math.max(horizontalVelocity:Dot(lookFlat), 0)
	-- Keep the marker in front of the aircraft even at very low forward speed.
	forwardSpeed = math.max(forwardSpeed, 8)
	local velocity = lookFlat * forwardSpeed + Vector3.new(0, worldVelocity.Y, 0)
	local gravity = workspace.Gravity

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = { planeBody.Parent }
	local character = player.Character
	if character then
		table.insert(exclude, character)
	end
	params.FilterDescendantsInstances = exclude

	local prev = origin
	local t = BOMB_SIM_DT
	while t <= BOMB_MAX_SIM_TIME do
		local curr = origin + velocity * t + Vector3.new(0, -0.5 * gravity * t * t, 0)
		local delta = curr - prev
		local hit = workspace:Raycast(prev, delta, params)
		if hit then
			return hit.Position, hit.Normal
		end
		prev = curr
		t += BOMB_SIM_DT
	end

	return nil, nil
end

local function updateBombPreview(planeBody: BasePart)
	ensureDebugCone()
	local impact, normal = findBombImpact(planeBody)
	if not impact or not normal then
		hideBombPreview()
		return
	end

	local n = normal.Unit
	local ref = math.abs(n:Dot(Vector3.yAxis)) > 0.98 and Vector3.xAxis or Vector3.yAxis
	local u = (ref:Cross(n)).Unit
	local v = (n:Cross(u)).Unit
	local center = impact + n * 0.18

	for i = 1, BOMB_RING_SEGMENTS do
		local a0 = ((i - 1) / BOMB_RING_SEGMENTS) * math.pi * 2
		local a1 = (i / BOMB_RING_SEGMENTS) * math.pi * 2
		local p0 = center + u * math.cos(a0) * BOMB_RING_RADIUS + v * math.sin(a0) * BOMB_RING_RADIUS
		local p1 = center + u * math.cos(a1) * BOMB_RING_RADIUS + v * math.sin(a1) * BOMB_RING_RADIUS
		setLinePart(bombRing[i], p0, p1)
	end
end

ContextActionService:BindActionAtPriority(
	"BlockSpaceJumpWhilePiloting",
	function()
		if isPiloting() then
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end,
	false,
	Enum.ContextActionPriority.High.Value,
	Enum.KeyCode.Space,
	Enum.PlayerActions.CharacterJump
)

local function updatePad(frame: Frame, knob: Frame, inputPos: Vector2): Vector2
	local absPos = frame.AbsolutePosition
	local absSize = frame.AbsoluteSize
	local center = absPos + absSize / 2
	local delta = inputPos - center
	local radius = absSize.X * 0.35

	if delta.Magnitude > radius then
		delta = delta.Unit * radius
	end

	knob.Position = UDim2.fromOffset(absSize.X / 2 + delta.X, absSize.Y / 2 + delta.Y)
	return Vector2.new(delta.X / radius, delta.Y / radius)
end

UserInputService.InputBegan:Connect(function(input, _gameProcessed)
	if not leftPad.Visible and not rightPad.Visible then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end

	local p = input.Position
	local lp = leftPad.AbsolutePosition
	local ls = leftPad.AbsoluteSize
	if p.X >= lp.X and p.X <= lp.X + ls.X and p.Y >= lp.Y and p.Y <= lp.Y + ls.Y then
		activeTouch.LeftPad = input
		local v = updatePad(leftPad, leftKnob, input.Position)
		pitch = v.Y
	end

	local rp = rightPad.AbsolutePosition
	local rs = rightPad.AbsoluteSize
	if p.X >= rp.X and p.X <= rp.X + rs.X and p.Y >= rp.Y and p.Y <= rp.Y + rs.Y then
		activeTouch.RightPad = input
		local v = updatePad(rightPad, rightKnob, input.Position)
		roll = v.X
	end
end)

UserInputService.InputChanged:Connect(function(input, _gameProcessed)
	if not leftPad.Visible and not rightPad.Visible then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end

	if activeTouch.LeftPad == input then
		local v = updatePad(leftPad, leftKnob, input.Position)
		pitch = v.Y
	end

	if activeTouch.RightPad == input then
		local v = updatePad(rightPad, rightKnob, input.Position)
		roll = v.X
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if not leftPad.Visible and not rightPad.Visible then
		return
	end
	if input == activeTouch.LeftPad then
		activeTouch.LeftPad = nil
		leftKnob.Position = UDim2.fromScale(0.5, 0.5)
		pitch = 0
	end

	if input == activeTouch.RightPad then
		activeTouch.RightPad = nil
		rightKnob.Position = UDim2.fromScale(0.5, 0.5)
		roll = 0
	end
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if input.KeyCode == Enum.KeyCode.Space and isPiloting() then
		keyThrottle = 1
		return
	end

	if (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) and isPiloting() then
		if gameProcessed then
			return
		end
		local mode = DEBUG_MODES[debugModeIndex]
		local now = os.clock()
		local cooldown = mode == "Bomb" and BOMB_CLICK_COOLDOWN or GUN_CLICK_COOLDOWN
		if now - lastCombatFire >= cooldown then
			lastCombatFire = now
			if mode == "Bomb" then
				combatEvent:FireServer("bomb")
			else
				combatEvent:FireServer("gun")
			end
		end
		if mode == "Cone" then
			mouseFireHeld = true
		end
		return
	end

	if input.KeyCode == Enum.KeyCode.Tab and isPiloting() then
		debugModeIndex = (debugModeIndex % #DEBUG_MODES) + 1
		updateWeaponUi()
		return
	end

	if isPiloting() and DEBUG_MODES[debugModeIndex] == "Cone" and (input.KeyCode == Enum.KeyCode.Q or input.UserInputType == Enum.UserInputType.MouseButton2) then
		combatEvent:FireServer("cycleTarget")
		return
	end

	if gameProcessed then
		return
	end

	if input.KeyCode == Enum.KeyCode.E then
		controlEvent:FireServer(0, 0, 0, "eject")
		return
	end

	if input.KeyCode == Enum.KeyCode.W then
		keyPitch = -1
	elseif input.KeyCode == Enum.KeyCode.S then
		keyPitch = 1
	elseif input.KeyCode == Enum.KeyCode.A then
		keyRoll = -1
	elseif input.KeyCode == Enum.KeyCode.D then
		keyRoll = 1
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		mouseFireHeld = false
	end
	if input.KeyCode == Enum.KeyCode.Space then
		keyThrottle = 0
	end
	if input.KeyCode == Enum.KeyCode.W or input.KeyCode == Enum.KeyCode.S then
		keyPitch = 0
	end
	if input.KeyCode == Enum.KeyCode.A or input.KeyCode == Enum.KeyCode.D then
		keyRoll = 0
	end
end)

ejectButton.Activated:Connect(function()
	controlEvent:FireServer(0, 0, 0, "eject")
end)

gasButton.Activated:Connect(function()
	touchGasLatched = not touchGasLatched
	touchThrottle = if touchGasLatched then 1 else 0
	setGasButtonVisual(touchGasLatched)
end)

switchWeaponButton.Activated:Connect(function()
	if not isPiloting() then
		return
	end
	debugModeIndex = (debugModeIndex % #DEBUG_MODES) + 1
	updateWeaponUi()
end)

statusEvent.OnClientEvent:Connect(function(
	speedValue,
	liftoffSpeed,
	liftoffReady,
	fuelValue,
	maxFuel,
	groundedValue,
	refueling,
	maneuverReadyValue,
	bulletsValue,
	maxBulletsValue,
	bombsValue,
	maxBombsValue,
	planeHealthValue,
	maxPlaneHealthValue,
	lockedTargetIdValue
)
	groundedState = groundedValue == true
	maneuverReady = maneuverReadyValue == true
	lockedTargetId = if typeof(lockedTargetIdValue) == "string" then lockedTargetIdValue else nil
	recomputeTouchAxes()
	updateTouchModeUi(isPiloting())
	local speedNum = math.floor((speedValue or 0) + 0.5)
	local needNum = math.floor((liftoffSpeed or 0) + 0.5)
	local fuelPct = 0
	if maxFuel and maxFuel > 0 then
		fuelPct = math.floor(math.clamp((fuelValue or 0) / maxFuel, 0, 1) * 100 + 0.5)
	end
	local fuelRatio = math.clamp(fuelPct / 100, 0, 1)
	fuelBarFill.Size = UDim2.new(fuelRatio, 0, 1, 0)
	if fuelPct > 55 then
		fuelBarFill.BackgroundColor3 = Color3.fromRGB(90, 220, 120)
	elseif fuelPct > 25 then
		fuelBarFill.BackgroundColor3 = Color3.fromRGB(235, 185, 70)
	else
		fuelBarFill.BackgroundColor3 = Color3.fromRGB(230, 80, 80)
	end
	fuelBarLabel.Text = string.format("Fuel %d%%", fuelPct)

	local bullets = math.max(0, math.floor((bulletsValue or 0) + 0.5))
	local maxBullets = math.max(1, math.floor((maxBulletsValue or 1) + 0.5))
	local bulletRatio = math.clamp(bullets / maxBullets, 0, 1)
	bulletBarFill.Size = UDim2.new(bulletRatio, 0, 1, 0)
	bulletBarLabel.Text = string.format("Bullets %d/%d", bullets, maxBullets)

	local bombs = math.max(0, math.floor((bombsValue or 0) + 0.5))
	local maxBombs = math.max(1, math.floor((maxBombsValue or 1) + 0.5))
	local bombRatio = math.clamp((bombsValue or 0) / maxBombs, 0, 1)
	bombBarFill.Size = UDim2.new(bombRatio, 0, 1, 0)
	bombBarLabel.Text = string.format("Bombs %d/%d", bombs, maxBombs)

	local planeHealth = math.max(0, math.floor((planeHealthValue or 0) + 0.5))
	local maxPlaneHealth = math.max(1, math.floor((maxPlaneHealthValue or 1) + 0.5))
	local planeRatio = math.clamp((planeHealthValue or 0) / maxPlaneHealth, 0, 1)
	planeBarFill.Size = UDim2.new(planeRatio, 0, 1, 0)
	if planeHealth > math.floor(maxPlaneHealth * 0.55) then
		planeBarFill.BackgroundColor3 = Color3.fromRGB(120, 235, 150)
	elseif planeHealth > math.floor(maxPlaneHealth * 0.25) then
		planeBarFill.BackgroundColor3 = Color3.fromRGB(235, 190, 80)
	else
		planeBarFill.BackgroundColor3 = Color3.fromRGB(230, 80, 80)
	end
	planeBarLabel.Text = string.format("Plane %d%%", math.floor((planeHealth / maxPlaneHealth) * 100 + 0.5))

	local refuelText = refueling and "  REFUELING..." or ""
	if liftoffReady then
		statusText.Text = string.format("Liftoff Speed (%d / %d)  Fuel %d%%%s", speedNum, needNum, fuelPct, refuelText)
		statusText.TextColor3 = refueling and Color3.fromRGB(120, 255, 140) or Color3.fromRGB(120, 255, 140)
	else
		statusText.Text = string.format("Grounded  (%d / %d)  Fuel %d%%%s", speedNum, needNum, fuelPct, refuelText)
		statusText.TextColor3 = refueling and Color3.fromRGB(120, 255, 140) or Color3.fromRGB(255, 255, 255)
	end
end)

RunService.RenderStepped:Connect(function(dt)
	swimStateCooldown = math.max(0, swimStateCooldown - dt)

	local piloting = isPiloting()
	hud.Visible = piloting
	updateTouchModeUi(piloting)
	setJumpButtonVisible(not piloting)

	if piloting and not pilotCameraActive then
		pilotCameraActive = true
		prevMinZoom = player.CameraMinZoomDistance
		prevMaxZoom = player.CameraMaxZoomDistance
		player.CameraMinZoomDistance = 28
		player.CameraMaxZoomDistance = 28
		camera.CameraType = Enum.CameraType.Follow
	elseif (not piloting) and pilotCameraActive then
		pilotCameraActive = false
		player.CameraMinZoomDistance = prevMinZoom
		player.CameraMaxZoomDistance = prevMaxZoom
		camera.CameraType = Enum.CameraType.Custom
		sHoldTimer = 0
		wHoldTimer = 0
		birdseyeActive = false
		birdseyeReleasePending = false
		birdseyeReleaseTimer = 0
		preBirdCameraCFrame = nil
		mouseFireHeld = false
		touchGasLatched = false
		touchThrottle = 0
		setGasButtonVisual(false)
	end

	local sendPitch = UserInputService.TouchEnabled and pitch or keyPitch
	local sendRoll = UserInputService.TouchEnabled and roll or keyRoll
	local sendThrottle = UserInputService.TouchEnabled and touchThrottle or keyThrottle

	controlEvent:FireServer(sendPitch, sendRoll, sendThrottle)

	-- Never allow HUD/indicator rendering faults to break control loop.
	local okPlaneBars = pcall(updatePlaneHealthBars)
	local okBuilding = pcall(updateBuildingIndicators)
	if not okPlaneBars or not okBuilding then
		-- Fail-open: keep flight controls functional even if UI path errors.
	end

	if piloting and mouseFireHeld and DEBUG_MODES[debugModeIndex] == "Cone" then
		local now = os.clock()
		if now - lastCombatFire >= GUN_CLICK_COOLDOWN then
			lastCombatFire = now
			combatEvent:FireServer("gun")
		end
	end

	if pilotCameraActive then
		local holdingSOnlyWithGas = sendPitch > 0.85 and math.abs(sendRoll) < 0.12 and sendThrottle > 0.1
		local holdingWOnly = sendPitch < -0.85 and math.abs(sendRoll) < 0.12 and sendThrottle > 0.1
		sHoldTimer = 0

		if holdingWOnly then
			wHoldTimer += dt
		else
			wHoldTimer = 0
		end

		if groundedState then
			sHoldTimer = 0
			wHoldTimer = 0
			birdseyeReleasePending = false
			birdseyeReleaseTimer = 0
		end

		local function exitBirdseye()
			birdseyeActive = false
			birdseyeReleasePending = false
			birdseyeReleaseTimer = 0
			if preBirdCameraCFrame then
				camera.CameraType = Enum.CameraType.Scriptable
				camera.CFrame = preBirdCameraCFrame
				preBirdCameraCFrame = nil
			end
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				camera.CameraSubject = humanoid
			end
			camera.CameraType = Enum.CameraType.Follow
		end

		local shouldBirdseye = (not groundedState) and maneuverReady and wHoldTimer >= BIRDSEYE_TRIGGER_HOLD
		if shouldBirdseye and not birdseyeActive then
			birdseyeActive = true
			birdseyeReleasePending = false
			birdseyeReleaseTimer = 0
			preBirdCameraCFrame = camera.CFrame
			camera.CameraType = Enum.CameraType.Scriptable
		elseif shouldBirdseye and birdseyeActive then
			birdseyeReleasePending = false
			birdseyeReleaseTimer = 0
		elseif (not shouldBirdseye) and birdseyeActive then
			local body = getPilotBody()
			if not birdseyeReleasePending then
				local noseDownEnough = body and body.CFrame.LookVector.Y < BIRDSEYE_RELEASE_TILT_Y
				if noseDownEnough then
					birdseyeReleasePending = true
					birdseyeReleaseTimer = 0
				else
					exitBirdseye()
				end
			end
			if birdseyeReleasePending then
				birdseyeReleaseTimer += dt
				local clearTilt = (not body) or body.CFrame.LookVector.Y >= BIRDSEYE_RELEASE_CLEAR_Y
				local timedOut = birdseyeReleaseTimer >= BIRDSEYE_RELEASE_MAX_DELAY
				if clearTilt or timedOut then
					exitBirdseye()
				end
			end
		end

		if birdseyeActive then
			local body = getPilotBody()
			if body then
				local eyePos = body.Position + Vector3.new(0, 62, 0)
				camera.CFrame = CFrame.lookAt(eyePos, body.Position, body.CFrame.LookVector)
			end
		else
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				camera.CameraSubject = humanoid
			end
			camera.CameraType = Enum.CameraType.Follow
		end
	end

	local pilotBody = getPilotBody()
	if piloting and pilotBody then
		if DEBUG_MODES[debugModeIndex] == "Cone" then
			updateDebugAutoAimCone(pilotBody)
			hideBombPreview()
		else
			hideDebugCone()
			updateBombPreview(pilotBody)
		end
	else
		hideDebugCone()
		hideBombPreview()
		lockedTargetId = nil
	end

	-- Ocean behavior: when out of plane and low over ocean, float and force swim state.
	if not ocean then
		ocean = workspace:FindFirstChild("Ocean")
	end
	local humanoid, root = getCharacterHumanoidAndRoot()
	if humanoid and root and ocean and (not piloting) then
		local half = ocean.Size * 0.5
		local localPos = ocean.CFrame:PointToObjectSpace(root.Position)
		local inOceanXY = math.abs(localPos.X) <= half.X and math.abs(localPos.Z) <= half.Z
		local waterSurfaceY = ocean.Position.Y + half.Y
		local floatTargetY = waterSurfaceY + 0.8
		local enterWater = inOceanXY and root.Position.Y <= waterSurfaceY + 2.5 and root.Position.Y >= waterSurfaceY - 12
		local exitWater = (not inOceanXY) or root.Position.Y > waterSurfaceY + 4.5 or root.Position.Y < waterSurfaceY - 14
		if enterWater then
			inWaterState = true
		elseif exitWater then
			inWaterState = false
		end

		if inWaterState then
			local currentState = humanoid:GetState()
			if currentState ~= Enum.HumanoidStateType.Swimming and swimStateCooldown <= 0 then
				humanoid:ChangeState(Enum.HumanoidStateType.Swimming)
				swimStateCooldown = 0.45
			end
			local depth = floatTargetY - root.Position.Y
			local vel = root.AssemblyLinearVelocity
			local upAccel = math.clamp(depth * 14, -10, 12)
			root.AssemblyLinearVelocity = Vector3.new(vel.X * 0.93, vel.Y * 0.7 + upAccel, vel.Z * 0.93)
		end
	else
		inWaterState = false
		swimStateCooldown = 0
	end
end)
