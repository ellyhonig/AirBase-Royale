local Players = game:GetService("Players")
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local controlEvent = ReplicatedStorage:WaitForChild("PlaneControlEvent")
local statusEvent = ReplicatedStorage:WaitForChild("PlaneStatusEvent")
local camera = workspace.CurrentCamera

local pitch = 0
local roll = 0
local keyPitch = 0
local keyRoll = 0
local keyThrottle = 0
local touchThrottle = 0
local pilotCameraActive = false
local prevMinZoom = player.CameraMinZoomDistance
local prevMaxZoom = player.CameraMaxZoomDistance
local sHoldTimer = 0
local wHoldTimer = 0
local birdseyeActive = false
local preBirdCameraCFrame: CFrame? = nil
local groundedState = true
local maneuverReady = false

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

local ejectButton = Instance.new("TextButton")
ejectButton.Name = "EjectButton"
ejectButton.AnchorPoint = Vector2.new(0.5, 0.5)
ejectButton.Position = UDim2.new(0.5, 0, 0.82, 0)
ejectButton.Size = UDim2.new(0, 120, 0, 48)
ejectButton.BackgroundColor3 = Color3.fromRGB(170, 45, 45)
ejectButton.TextColor3 = Color3.fromRGB(255, 255, 255)
ejectButton.Text = "EJECT"
ejectButton.TextScaled = true
ejectButton.Visible = UserInputService.TouchEnabled
ejectButton.Parent = gui

local gasButton = Instance.new("TextButton")
gasButton.Name = "GasButton"
gasButton.AnchorPoint = Vector2.new(0.5, 0.5)
gasButton.Position = UDim2.new(0.5, 0, 0.92, 0)
gasButton.Size = UDim2.new(0, 150, 0, 52)
gasButton.BackgroundColor3 = Color3.fromRGB(45, 120, 55)
gasButton.TextColor3 = Color3.fromRGB(255, 255, 255)
gasButton.Text = "GAS"
gasButton.TextScaled = true
gasButton.Visible = UserInputService.TouchEnabled
gasButton.Parent = gui

local hud = Instance.new("Frame")
hud.Name = "FlightHud"
hud.AnchorPoint = Vector2.new(0.5, 0)
hud.Position = UDim2.new(0.5, 0, 0.03, 0)
hud.Size = UDim2.new(0, 360, 0, 52)
hud.BackgroundColor3 = Color3.fromRGB(12, 12, 12)
hud.BackgroundTransparency = 0.25
hud.BorderSizePixel = 0
hud.Parent = gui

local statusText = Instance.new("TextLabel")
statusText.Name = "StatusText"
statusText.BackgroundTransparency = 1
statusText.Position = UDim2.new(0, 12, 0, 8)
statusText.Size = UDim2.new(1, -24, 0, 34)
statusText.TextXAlignment = Enum.TextXAlignment.Left
statusText.TextColor3 = Color3.fromRGB(255, 255, 255)
statusText.TextSize = 18
statusText.Text = "Grounded"
statusText.Parent = hud

local activeTouch = {
	LeftPad = nil :: InputObject?,
	RightPad = nil :: InputObject?,
}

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

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed or input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end

	local p = input.Position
	local lp = leftPad.AbsolutePosition
	local ls = leftPad.AbsoluteSize
	if p.X >= lp.X and p.X <= lp.X + ls.X and p.Y >= lp.Y and p.Y <= lp.Y + ls.Y then
		activeTouch.LeftPad = input
	end

	local rp = rightPad.AbsolutePosition
	local rs = rightPad.AbsoluteSize
	if p.X >= rp.X and p.X <= rp.X + rs.X and p.Y >= rp.Y and p.Y <= rp.Y + rs.Y then
		activeTouch.RightPad = input
	end
end)

UserInputService.InputChanged:Connect(function(input, gameProcessed)
	if gameProcessed or input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end

	if activeTouch.LeftPad == input then
		local v = updatePad(leftPad, leftKnob, input.Position)
		pitch = -v.Y
	end

	if activeTouch.RightPad == input then
		local v = updatePad(rightPad, rightKnob, input.Position)
		roll = v.X
	end
end)

UserInputService.InputEnded:Connect(function(input)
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

gasButton.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		touchThrottle = 1
	end
end)

gasButton.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		touchThrottle = 0
	end
end)

statusEvent.OnClientEvent:Connect(function(speedValue, liftoffSpeed, liftoffReady, fuelValue, maxFuel, groundedValue, refueling, maneuverReadyValue)
	groundedState = groundedValue == true
	maneuverReady = maneuverReadyValue == true
	local speedNum = math.floor((speedValue or 0) + 0.5)
	local needNum = math.floor((liftoffSpeed or 0) + 0.5)
	local fuelPct = 0
	if maxFuel and maxFuel > 0 then
		fuelPct = math.floor(math.clamp((fuelValue or 0) / maxFuel, 0, 1) * 100 + 0.5)
	end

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
	local piloting = isPiloting()
	hud.Visible = piloting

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
		preBirdCameraCFrame = nil
	end

	local sendPitch = UserInputService.TouchEnabled and pitch or keyPitch
	local sendRoll = UserInputService.TouchEnabled and roll or keyRoll
	local sendThrottle = UserInputService.TouchEnabled and touchThrottle or keyThrottle

	if pilotCameraActive then
		local holdingSOnlyWithGas = sendPitch > 0.85 and math.abs(sendRoll) < 0.12 and sendThrottle > 0.1
		local holdingWOnly = sendPitch < -0.85 and math.abs(sendRoll) < 0.12
		sHoldTimer = 0

		if holdingWOnly then
			wHoldTimer += dt
		else
			wHoldTimer = 0
		end

		if groundedState then
			sHoldTimer = 0
			wHoldTimer = 0
		end

		local shouldBirdseye = (not groundedState) and maneuverReady and wHoldTimer >= 1
		if shouldBirdseye and not birdseyeActive then
			birdseyeActive = true
			preBirdCameraCFrame = camera.CFrame
			camera.CameraType = Enum.CameraType.Scriptable
		elseif (not shouldBirdseye) and birdseyeActive then
			birdseyeActive = false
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

	controlEvent:FireServer(sendPitch, sendRoll, sendThrottle)
end)
