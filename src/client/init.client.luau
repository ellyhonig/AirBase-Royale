local Players = game:GetService("Players")
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local controlEvent = ReplicatedStorage:WaitForChild("PlaneControlEvent")
local statusEvent = ReplicatedStorage:WaitForChild("PlaneStatusEvent")

local pitch = 0
local roll = 0
local keyPitch = 0
local keyRoll = 0
local keyThrottle = 0
local touchThrottle = 0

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
hud.Size = UDim2.new(0, 340, 0, 56)
hud.BackgroundColor3 = Color3.fromRGB(12, 12, 12)
hud.BackgroundTransparency = 0.25
hud.BorderSizePixel = 0
hud.Parent = gui

local fuelBack = Instance.new("Frame")
fuelBack.Name = "FuelBack"
fuelBack.Position = UDim2.new(0, 12, 0, 12)
fuelBack.Size = UDim2.new(0, 210, 0, 20)
fuelBack.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
fuelBack.BorderSizePixel = 0
fuelBack.Parent = hud

local fuelFill = Instance.new("Frame")
fuelFill.Name = "FuelFill"
fuelFill.Position = UDim2.fromOffset(0, 0)
fuelFill.Size = UDim2.new(1, 0, 1, 0)
fuelFill.BackgroundColor3 = Color3.fromRGB(65, 180, 80)
fuelFill.BorderSizePixel = 0
fuelFill.Parent = fuelBack

local fuelText = Instance.new("TextLabel")
fuelText.Name = "FuelText"
fuelText.BackgroundTransparency = 1
fuelText.Position = UDim2.new(0, 12, 0, 34)
fuelText.Size = UDim2.new(0, 210, 0, 18)
fuelText.TextXAlignment = Enum.TextXAlignment.Left
fuelText.TextColor3 = Color3.fromRGB(240, 240, 240)
fuelText.TextSize = 14
fuelText.Text = "Fuel: 100%"
fuelText.Parent = hud

local statusText = Instance.new("TextLabel")
statusText.Name = "StatusText"
statusText.BackgroundTransparency = 1
statusText.Position = UDim2.new(0, 230, 0, 8)
statusText.Size = UDim2.new(0, 98, 0, 40)
statusText.TextWrapped = true
statusText.TextColor3 = Color3.fromRGB(255, 255, 255)
statusText.TextSize = 14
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

	return seatPart.Name == "PilotSeat"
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
		keyPitch = -1 -- W pulls down
	elseif input.KeyCode == Enum.KeyCode.S then
		keyPitch = 1 -- S pulls up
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

statusEvent.OnClientEvent:Connect(function(currentFuel, maxFuel, speedValue, groundedValue, refueling)
	local fuelRatio = 0
	if maxFuel and maxFuel > 0 then
		fuelRatio = math.clamp((currentFuel or 0) / maxFuel, 0, 1)
	end
	fuelFill.Size = UDim2.new(fuelRatio, 0, 1, 0)
	fuelText.Text = string.format("Fuel: %d%%", math.floor(fuelRatio * 100 + 0.5))
	statusText.Text = string.format("%s\nSPD %d%s", groundedValue and "Grounded" or "Airborne", math.floor(speedValue or 0), refueling and "\nRefueling" or "")
end)

RunService.RenderStepped:Connect(function()
	hud.Visible = isPiloting()

	local sendPitch = UserInputService.TouchEnabled and pitch or keyPitch
	local sendRoll = UserInputService.TouchEnabled and roll or keyRoll
	local sendThrottle = UserInputService.TouchEnabled and touchThrottle or keyThrottle
	controlEvent:FireServer(sendPitch, sendRoll, sendThrottle)
end)
