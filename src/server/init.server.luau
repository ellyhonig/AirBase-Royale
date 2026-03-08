local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")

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

local combatEvent = ReplicatedStorage:FindFirstChild("PlaneCombatEvent")
if not combatEvent then
	combatEvent = Instance.new("RemoteEvent")
	combatEvent.Name = "PlaneCombatEvent"
	combatEvent.Parent = ReplicatedStorage
end

local ocean = workspace:FindFirstChild("Ocean")
if not ocean then
	ocean = Instance.new("Part")
	ocean.Name = "Ocean"
	ocean.Parent = workspace
end
ocean.Anchored = true
ocean.Size = Vector3.new(120000, 1, 120000)
ocean.Position = Vector3.new(0, 0, 0)
ocean.TopSurface = Enum.SurfaceType.Smooth
ocean.BottomSurface = Enum.SurfaceType.Smooth
ocean.Material = Enum.Material.Glass
ocean.Color = Color3.fromRGB(45, 120, 190)
ocean.Transparency = 0.3
ocean.CanCollide = false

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
local AIR_MIN_SPEED = 5
local AIR_GLIDE_MIN_SPEED = TAKEOFF_SPEED - 1
local AIR_MAX_SPEED = 95
local AIR_TURN_RATE = math.rad(40)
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
local DIVE_SPEED_GAIN = 14
local GLIDE_SINK = 3.2
local STALL_SINK = 5.5
local LANDING_FRICTION = 10
local UNPOWERED_MAX_SINK_SPEED = -8
local MAX_FUEL = 50
local FUEL_BURN_PER_SECOND = 2 -- 100 / 50s hold
local REFUEL_SECONDS_FULL = 10
local REFUEL_PER_SECOND = MAX_FUEL / REFUEL_SECONDS_FULL
local AUTOAIM_CONE_LENGTH = 220
local AUTOAIM_CONE_COS = math.cos(math.rad(18))
local GUN_FIRE_COOLDOWN = 0.09
local GUN_DAMAGE = 10
local GUN_RANGE = 600
local AUTOLOCK_CONE_LENGTH = 220
local AUTOLOCK_CONE_HALF_ANGLE_DEG = 18
local AUTOLOCK_CONE_TAN = math.tan(math.rad(AUTOLOCK_CONE_HALF_ANGLE_DEG))
local BOMB_DROP_COOLDOWN = 0.6
local BOMB_BLAST_RADIUS = 20
local BOMB_DAMAGE = 45
local MAX_BULLETS = 25
local MAX_BOMBS = 5
local BOMB_REARM_SECONDS_FULL = 10
local BOMB_REARM_PER_SECOND = MAX_BOMBS / BOMB_REARM_SECONDS_FULL
local BULLET_REARM_SECONDS_FULL = 10
local BULLET_REARM_PER_SECOND = MAX_BULLETS / BULLET_REARM_SECONDS_FULL
local INITIAL_BASE_FUEL_SUPPLY = MAX_FUEL * 3
local INITIAL_BASE_BULLET_SUPPLY = MAX_BULLETS * 3
local INITIAL_BASE_BOMB_SUPPLY = MAX_BOMBS * 3
local GUN_SILO_DRAIN_FUEL = 6
local GUN_SILO_DRAIN_BULLETS = 2
local GUN_SILO_DRAIN_BOMBS = 0.35
local BOMB_SILO_DRAIN_FUEL = 24
local BOMB_SILO_DRAIN_BULLETS = 8
local BOMB_SILO_DRAIN_BOMBS = 1.5
local MAX_PLANE_HEALTH = 100
local GUN_PLANE_DAMAGE = 8
local BOMB_PLANE_DAMAGE = 40
local LAST_TWO_REWARD = 250
local CURRENCY_STAT_NAME = "Currency"
local GUN_SOUND_ID = "rbxassetid://2920959"
local BOMB_DROP_SOUND_ID = "rbxassetid://9118823106"
local BOMB_EXPLODE_SOUND_ID = "rbxassetid://138186576"

local ISLAND_SIZE = Vector3.new(130, 10, 130)
local TARGET_TOTAL_COMBATANTS = 16
local ARENA_CENTER = Vector3.new(0, 5, 0)
local ARENA_RADIUS = 900
local EXTRA_RING_RADIUS_STEP = 360
local LOBBY_CENTER = ARENA_CENTER + Vector3.new(0, 26, 0)

type PlaneState = {
	player: Player,
	planeType: string,
	config: any,
	slot: number,
	islandModel: Model,
	island: BasePart,
	spawnPoint: SpawnLocation,
	refuelZone: BasePart,
	model: Model,
	body: BasePart,
	seat: Seat,
	prompt: ProximityPrompt,
	raycastParams: RaycastParams,
	steerInput: number,
	targetSteerInput: number,
	pitchInput: number,
	targetPitchInput: number,
	throttleInput: number,
	speed: number,
	yaw: number,
	pitchAngle: number,
	gForceLiftCharge: number,
	gForceDiveCharge: number,
	verticalSpeed: number,
	visualBank: number,
	maneuverBlend: number,
	statusTick: number,
	fuel: number,
	grounded: boolean,
	refueling: boolean,
	airborneTime: number,
	maneuverReady: boolean,
	charConn: RBXScriptConnection?,
	charDiedConn: RBXScriptConnection?,
	lastGunShot: number,
	lastBombDrop: number,
	bullets: number,
	bombs: number,
	maxFuel: number,
	maxBullets: number,
	maxBombs: number,
	planeHealth: number,
	planeSpawnPosition: Vector3,
	destroyed: boolean,
	boostFxLeft: ParticleEmitter,
	boostFxRight: ParticleEmitter,
	lockedTargetId: string?,
	liftoffAssist: number,
	fuelSupply: number,
	bulletSupply: number,
	bombSupply: number,
	eliminated: boolean,
}

local statesByPlayer: { [Player]: PlaneState } = {}
local npcContainers: { Model } = {}
local lastTwoRewardGranted = false
local lobbyModel: Model? = nil
local lobbySpawn: SpawnLocation? = nil
local joinBattlePrompt: ProximityPrompt? = nil
local lobbyCharacterConns: { [Player]: RBXScriptConnection } = {}
local selectedPlaneByPlayer: { [Player]: string } = {}

type PlaneConfig = {
	id: string,
	label: string,
	bodySize: Vector3,
	wingSize: Vector3,
	maxFuel: number,
	maxBullets: number,
	maxBombs: number,
	airAccelMul: number,
	airTurnMul: number,
	visualBankMul: number,
	bankResponseMul: number,
	climbAccelMul: number,
	diveAccelMul: number,
	gForceBuildMul: number,
	gForceDecayMul: number,
}

local PLANE_CONFIGS: { [string]: PlaneConfig } = {
	default = {
		id = "default",
		label = "Default Plane",
		bodySize = Vector3.new(7, 2, 18),
		wingSize = Vector3.new(18, 1, 4),
		maxFuel = MAX_FUEL,
		maxBullets = MAX_BULLETS,
		maxBombs = MAX_BOMBS,
		airAccelMul = 1,
		airTurnMul = 1,
		visualBankMul = 1,
		bankResponseMul = 1,
		climbAccelMul = 1,
		diveAccelMul = 1,
		gForceBuildMul = 1,
		gForceDecayMul = 1,
	},
	heavy = {
		id = "heavy",
		label = "Heavy Plane",
		bodySize = Vector3.new(10, 2.8, 24),
		wingSize = Vector3.new(36, 1.1, 5),
		maxFuel = MAX_FUEL * 2,
		maxBullets = MAX_BULLETS * 2,
		maxBombs = MAX_BOMBS * 2,
		airAccelMul = 0.65,
		airTurnMul = 0.38,
		visualBankMul = 0.42,
		bankResponseMul = 0.35,
		climbAccelMul = 0.72,
		diveAccelMul = 0.72,
		gForceBuildMul = 1.45,
		gForceDecayMul = 1.35,
	},
}

local destroyPlane: (state: PlaneState) -> ()
local eliminatePlayerFromMatch: (state: PlaneState, reason: string) -> ()

local function getSlotPosition(slot: number): Vector3
	local slotsPerRing = TARGET_TOTAL_COMBATANTS
	local ring = math.floor(slot / slotsPerRing)
	local indexInRing = slot % slotsPerRing
	local angle = (indexInRing / slotsPerRing) * math.pi * 2
	local radius = ARENA_RADIUS + ring * EXTRA_RING_RADIUS_STEP
	return ARENA_CENTER + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
end

local function getOrCreateCurrencyStat(player: Player): IntValue
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		leaderstats = Instance.new("Folder")
		leaderstats.Name = "leaderstats"
		leaderstats.Parent = player
	end
	local stat = leaderstats:FindFirstChild(CURRENCY_STAT_NAME)
	if stat and stat:IsA("IntValue") then
		return stat
	end
	local currency = Instance.new("IntValue")
	currency.Name = CURRENCY_STAT_NAME
	currency.Value = 0
	currency.Parent = leaderstats
	return currency
end

local function getAliveStates(): { PlaneState }
	local alive: { PlaneState } = {}
	for _, st in pairs(statesByPlayer) do
		if not st.eliminated then
			table.insert(alive, st)
		end
	end
	return alive
end

local function getPlaneConfig(planeType: string?): PlaneConfig
	if planeType and PLANE_CONFIGS[planeType] then
		return PLANE_CONFIGS[planeType]
	end
	return PLANE_CONFIGS.default
end

local function checkLastTwoRewards()
	if lastTwoRewardGranted then
		return
	end
	local totalContenders = 0
	for _ in pairs(statesByPlayer) do
		totalContenders += 1
	end
	if totalContenders < 3 then
		return
	end
	local alive = getAliveStates()
	if #alive ~= 2 then
		return
	end
	lastTwoRewardGranted = true
	for _, st in ipairs(alive) do
		local currency = getOrCreateCurrencyStat(st.player)
		currency.Value += LAST_TWO_REWARD
	end
end

local function teleportCharacterToLobby(player: Player, character: Model)
	local spawn = lobbySpawn
	if not spawn then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart") or character:WaitForChild("HumanoidRootPart", 5)
	if root and root:IsA("BasePart") then
		root.CFrame = spawn.CFrame + Vector3.new(0, 3, 0)
	end
end

local function bindPlayerToLobbySpawn(player: Player)
	if lobbyCharacterConns[player] then
		lobbyCharacterConns[player]:Disconnect()
		lobbyCharacterConns[player] = nil
	end
	lobbyCharacterConns[player] = player.CharacterAdded:Connect(function(character)
		task.defer(function()
			if statesByPlayer[player] then
				return
			end
			teleportCharacterToLobby(player, character)
		end)
	end)
	if player.Character and not statesByPlayer[player] then
		task.defer(function()
			if player.Character then
				teleportCharacterToLobby(player, player.Character)
			end
		end)
	end
end

local function createShopSlot(parent: Instance, slotIndex: number, planeType: string?, label: string, color: Color3, isOwned: boolean): BasePart
	local cfg = getPlaneConfig(planeType)
	local slot = Instance.new("Part")
	slot.Name = "PlaneSlot" .. tostring(slotIndex)
	slot.Anchored = true
	slot.Size = Vector3.new(18, 8, 18)
	slot.Material = Enum.Material.SmoothPlastic
	slot.Color = color
	slot.TopSurface = Enum.SurfaceType.Smooth
	slot.BottomSurface = Enum.SurfaceType.Smooth
	slot.Position = LOBBY_CENTER + Vector3.new((slotIndex - 2) * 24, -3, 34)
	slot.Parent = parent

	local sign = Instance.new("Part")
	sign.Name = "Sign"
	sign.Anchored = true
	sign.Size = Vector3.new(16, 9, 1)
	sign.Material = Enum.Material.SmoothPlastic
	sign.Color = Color3.fromRGB(20, 20, 20)
	sign.Position = slot.Position + Vector3.new(0, 7.5, 9.5)
	sign.Parent = parent

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.Parent = sign

	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.TextScaled = true
	text.Font = Enum.Font.GothamBold
	text.TextColor3 = Color3.fromRGB(240, 240, 240)
	text.Text = if isOwned then (label .. "\nOwned - Tap To Select") else (label .. "\nEmpty Slot")
	text.Parent = gui

	if isOwned then
		local planeModel = Instance.new("Model")
		planeModel.Name = "DisplayPlane" .. tostring(slotIndex)
		planeModel.Parent = parent

		local body = Instance.new("Part")
		body.Name = "Body"
		body.Anchored = true
		body.Size = cfg.bodySize * 0.8
		body.Material = Enum.Material.Metal
		body.Color = Color3.fromRGB(70, 70, 70)
		body.TopSurface = Enum.SurfaceType.Smooth
		body.BottomSurface = Enum.SurfaceType.Smooth
		body.CanCollide = false
		body.CanTouch = false
		body.CanQuery = false
		body.CFrame = CFrame.new(slot.Position + Vector3.new(0, slot.Size.Y * 0.5 + body.Size.Y * 0.5 + 0.2, 0)) * CFrame.Angles(0, math.rad(180), 0)
		body.Parent = planeModel

		local wing = Instance.new("Part")
		wing.Name = "Wing"
		wing.Anchored = true
		wing.Size = cfg.wingSize * 0.8
		wing.Material = Enum.Material.Metal
		wing.Color = Color3.fromRGB(85, 85, 85)
		wing.TopSurface = Enum.SurfaceType.Smooth
		wing.BottomSurface = Enum.SurfaceType.Smooth
		wing.CanCollide = false
		wing.CanTouch = false
		wing.CanQuery = false
		wing.CFrame = body.CFrame
		wing.Parent = planeModel

		local function addDisplayDecor(name: string, size: Vector3, offset: Vector3, partColor: Color3, shape: Enum.PartType?)
			local p = Instance.new("Part")
			p.Name = name
			p.Anchored = true
			p.Size = size
			p.Shape = shape or Enum.PartType.Block
			p.Material = Enum.Material.Metal
			p.Color = partColor
			p.TopSurface = Enum.SurfaceType.Smooth
			p.BottomSurface = Enum.SurfaceType.Smooth
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.CFrame = body.CFrame * CFrame.new(offset)
			p.Parent = planeModel
		end

		addDisplayDecor("NoseCone", Vector3.new(2.2, 1.8, 2.2), Vector3.new(0, 0, -8.2), Color3.fromRGB(95, 95, 95), Enum.PartType.Ball)
		addDisplayDecor("TailFin", Vector3.new(0.6, 3.2, 2.2), Vector3.new(0, 1.8, 6.2), Color3.fromRGB(86, 86, 86), nil)
		addDisplayDecor("TailWingL", Vector3.new(4.2, 0.3, 1.6), Vector3.new(-3, 0.35, 6), Color3.fromRGB(86, 86, 86), nil)
		addDisplayDecor("TailWingR", Vector3.new(4.2, 0.3, 1.6), Vector3.new(3, 0.35, 6), Color3.fromRGB(86, 86, 86), nil)
	end
	return slot
end

local function createLobby()
	if lobbyModel and lobbyModel.Parent then
		return
	end
	lobbyModel = Instance.new("Model")
	lobbyModel.Name = "Lobby"
	lobbyModel.Parent = workspace

	local platform = Instance.new("Part")
	platform.Name = "LobbyPlatform"
	platform.Anchored = true
	platform.Size = Vector3.new(180, 6, 130)
	platform.Material = Enum.Material.Concrete
	platform.Color = Color3.fromRGB(120, 120, 120)
	platform.Position = LOBBY_CENTER + Vector3.new(0, -6, 0)
	platform.TopSurface = Enum.SurfaceType.Smooth
	platform.BottomSurface = Enum.SurfaceType.Smooth
	platform.Parent = lobbyModel

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Neutral = true
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.Material = Enum.Material.Neon
	spawn.Transparency = 0.2
	spawn.Color = Color3.fromRGB(255, 235, 120)
	spawn.Position = platform.Position + Vector3.new(0, platform.Size.Y * 0.5 + 1.2, -34)
	spawn.Parent = lobbyModel
	lobbySpawn = spawn

	local joinPad = Instance.new("Part")
	joinPad.Name = "JoinPad"
	joinPad.Anchored = true
	joinPad.Size = Vector3.new(26, 2, 26)
	joinPad.Material = Enum.Material.Neon
	joinPad.Color = Color3.fromRGB(70, 220, 110)
	joinPad.Position = platform.Position + Vector3.new(0, platform.Size.Y * 0.5 + 1.1, 2)
	joinPad.Parent = lobbyModel

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Enter Battle"
	prompt.ObjectText = "Match Queue"
	prompt.MaxActivationDistance = 12
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.Parent = joinPad
	joinBattlePrompt = prompt

	local defaultSlot = createShopSlot(lobbyModel, 1, "default", "Default Plane", Color3.fromRGB(65, 65, 65), true)
	local heavySlot = createShopSlot(lobbyModel, 2, "heavy", "Heavy Plane", Color3.fromRGB(80, 80, 90), true)
	createShopSlot(lobbyModel, 3, "default", "Plane Slot 3", Color3.fromRGB(95, 95, 95), false)

	local function makeSelectPrompt(slotPart: BasePart, planeType: string, displayName: string)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Select Plane"
		prompt.ObjectText = displayName
		prompt.MaxActivationDistance = 12
		prompt.HoldDuration = 0
		prompt.RequiresLineOfSight = false
		prompt.Parent = slotPart
		prompt.Triggered:Connect(function(player)
			if statesByPlayer[player] then
				return
			end
			selectedPlaneByPlayer[player] = planeType
		end)
	end

	makeSelectPrompt(defaultSlot, "default", "Default Plane")
	makeSelectPrompt(heavySlot, "heavy", "Heavy Plane")
end

local function getUsedPlayerSlots(): { [number]: boolean }
	local used: { [number]: boolean } = {}
	for _, st in pairs(statesByPlayer) do
		used[st.slot] = true
	end
	return used
end

local function acquirePlayerSlot(): number
	local used = getUsedPlayerSlots()
	for slot = 0, TARGET_TOTAL_COMBATANTS - 1 do
		if not used[slot] then
			return slot
		end
	end
	local slot = TARGET_TOTAL_COMBATANTS
	while used[slot] do
		slot += 1
	end
	return slot
end

local function getGroundY(state: PlaneState, worldPos: Vector3): number
	local exclude = { state.model }
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character then
			table.insert(exclude, plr.Character)
		end
	end
	state.raycastParams.FilterDescendantsInstances = exclude
	local result = workspace:Raycast(worldPos + Vector3.new(0, 60, 0), Vector3.new(0, -500, 0), state.raycastParams)
	return result and result.Position.Y or 0
end

local function isInRefuelZone(state: PlaneState, worldPos: Vector3): boolean
	-- Entire island is a refuel zone. Use horizontal radius check around island center.
	local delta = worldPos - state.island.Position
	local radius = math.min(state.island.Size.Y, state.island.Size.Z) * 0.5
	return (delta.X * delta.X + delta.Z * delta.Z) <= (radius * radius)
end

local function resetGroundState(state: PlaneState)
	state.steerInput = 0
	state.targetSteerInput = 0
	state.pitchInput = 0
	state.targetPitchInput = 0
	state.throttleInput = 0
	state.speed = 0
	state.pitchAngle = 0
	state.gForceLiftCharge = 0
	state.gForceDiveCharge = 0
	state.verticalSpeed = 0
	state.visualBank = 0
	state.maneuverBlend = 0
	state.grounded = true
	state.refueling = false
	state.airborneTime = 0
	state.maneuverReady = false
	state.liftoffAssist = 0

	local look = state.body.CFrame.LookVector
	state.yaw = math.atan2(look.X, -look.Z)

	local halfHeight = state.body.Size.Y * 0.5
	local groundY = getGroundY(state, state.body.Position)
	local position = Vector3.new(state.body.Position.X, groundY + halfHeight, state.body.Position.Z)
	local forward = Vector3.new(math.sin(state.yaw), 0, -math.cos(state.yaw))
	state.model:PivotTo(CFrame.lookAt(position, position + forward, Vector3.yAxis))
end

local function isPilotingOwnPlane(state: PlaneState): boolean
	local character = state.player.Character
	if not character then
		return false
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return false
	end
	return state.seat.Occupant == humanoid
end

local function updatePromptAction(state: PlaneState)
	if state.eliminated then
		state.prompt.Enabled = false
		state.prompt.ActionText = "Out"
		return
	end
	if state.destroyed then
		state.prompt.Enabled = false
		state.prompt.ActionText = "Destroyed"
		return
	end
	if state.seat.Occupant then
		state.prompt.Enabled = false
		state.prompt.ActionText = "Enter Plane"
		return
	end
	state.prompt.Enabled = true
	state.prompt.ActionText = "Enter Plane"
end

local function createIslandAndPlane(player: Player, slot: number, planeType: string): PlaneState
	local config = getPlaneConfig(planeType)
	local baseFuelSupply = config.maxFuel * 3
	local baseBulletSupply = config.maxBullets * 3
	local baseBombSupply = config.maxBombs * 3
	local islandCenter = getSlotPosition(slot)

	local islandModel = Instance.new("Model")
	islandModel.Name = player.Name .. "_Island"
	islandModel.Parent = workspace

	local island = Instance.new("Part")
	island.Name = "Island"
	island.Anchored = true
	island.Shape = Enum.PartType.Cylinder
	island.Size = Vector3.new(ISLAND_SIZE.Y, 240, 240)
	island.Position = islandCenter + Vector3.new(0, 1.5, 0)
	island.CFrame = CFrame.new(island.Position) * CFrame.Angles(0, 0, math.rad(90))
	island.TopSurface = Enum.SurfaceType.Smooth
	island.BottomSurface = Enum.SurfaceType.Smooth
	island.Material = Enum.Material.Grass
	island.Color = Color3.fromRGB(96, 140, 84)
	island:SetAttribute("FuelSupply", baseFuelSupply)
	island:SetAttribute("BulletSupply", baseBulletSupply)
	island:SetAttribute("BombSupply", baseBombSupply)
	island.Parent = islandModel

	local topY = island.Position.Y + island.Size.X * 0.5

	local spawnPoint = Instance.new("SpawnLocation")
	spawnPoint.Name = "SpawnPoint"
	spawnPoint.Neutral = true
	spawnPoint.Anchored = true
	spawnPoint.Size = Vector3.new(8, 1, 8)
	spawnPoint.CanCollide = false
	spawnPoint.Transparency = 0.25
	spawnPoint.Material = Enum.Material.Neon
	spawnPoint.Color = Color3.fromRGB(255, 235, 120)
	spawnPoint.Position = Vector3.new(island.Position.X, topY + 1.5, island.Position.Z - 52)
	spawnPoint.Parent = islandModel

	local refuelZone = Instance.new("Part")
	refuelZone.Name = "RefuelZone"
	refuelZone.Shape = Enum.PartType.Cylinder
	refuelZone.Size = Vector3.new(0.2, island.Size.Y, island.Size.Z)
	refuelZone.Position = Vector3.new(island.Position.X, topY + 0.12, island.Position.Z)
	refuelZone.CFrame = CFrame.new(refuelZone.Position) * CFrame.Angles(0, 0, math.rad(90))
	refuelZone.Anchored = true
	refuelZone.CanCollide = false
	refuelZone.CanTouch = false
	refuelZone.CanQuery = false
	refuelZone.Material = Enum.Material.Neon
	refuelZone.Color = Color3.fromRGB(70, 255, 90)
	refuelZone.Transparency = 0.72
	refuelZone.Parent = islandModel

	local function addSilo(name: string, color: Color3, offset: Vector3)
		local silo = Instance.new("Part")
		silo.Name = name
		silo.Shape = Enum.PartType.Cylinder
		silo.Anchored = true
		silo.Size = Vector3.new(40, 20, 20)
		silo.CFrame = CFrame.new(island.Position + offset) * CFrame.Angles(0, 0, math.rad(90))
		silo.Material = Enum.Material.Metal
		silo.Color = color
		silo.TopSurface = Enum.SurfaceType.Smooth
		silo.BottomSurface = Enum.SurfaceType.Smooth
		silo:SetAttribute("OwnerUserId", player.UserId)
		if name == "BlackSilo" then
			silo:SetAttribute("SupplyAttr", "FuelSupply")
			silo:SetAttribute("MaxSupply", baseFuelSupply)
			silo:SetAttribute("DisplayName", "Fuel")
		elseif name == "RedSilo" then
			silo:SetAttribute("SupplyAttr", "BombSupply")
			silo:SetAttribute("MaxSupply", baseBombSupply)
			silo:SetAttribute("DisplayName", "Bombs")
		elseif name == "SilverSilo" then
			silo:SetAttribute("SupplyAttr", "BulletSupply")
			silo:SetAttribute("MaxSupply", baseBulletSupply)
			silo:SetAttribute("DisplayName", "Bullets")
		end
		silo:SetAttribute("LastHitAt", 0)
		silo.Parent = islandModel
	end

	addSilo("BlackSilo", Color3.fromRGB(22, 22, 22), Vector3.new(-55, 20, -35))
	addSilo("RedSilo", Color3.fromRGB(170, 38, 38), Vector3.new(-30, 20, -55))
	addSilo("SilverSilo", Color3.fromRGB(175, 182, 190), Vector3.new(-58, 20, -10))

	local planeModel = Instance.new("Model")
	planeModel.Name = player.Name .. "_Plane"
	planeModel.Parent = workspace

	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = config.bodySize
	body.Color = Color3.fromRGB(70, 70, 70)
	body.TopSurface = Enum.SurfaceType.Smooth
	body.BottomSurface = Enum.SurfaceType.Smooth
	body.CanCollide = true
	body.Anchored = true
	body.Position = Vector3.new(island.Position.X + 14, topY + body.Size.Y * 0.5, island.Position.Z - 30)
	body:SetAttribute("TargetId", "P_" .. tostring(player.UserId))
	body:SetAttribute("PlaneHealth", MAX_PLANE_HEALTH)
	body:SetAttribute("Destroyed", false)
	body.Parent = planeModel

	local wing = Instance.new("Part")
	wing.Name = "Wing"
	wing.Size = config.wingSize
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
	seat.CFrame = body.CFrame * CFrame.new(0, body.Size.Y * 0.5 + 1, 0)
	seat.CanCollide = false
	seat.Anchored = true
	seat:SetAttribute("OwnerUserId", player.UserId)
	seat.Parent = planeModel

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = body
	weld.Part1 = seat
	weld.Parent = body

	local rearLeft = Instance.new("Attachment")
	rearLeft.Name = "BoostLeft"
	rearLeft.Position = Vector3.new(-1.1, 0, body.Size.Z * 0.5)
	rearLeft.Parent = body

	local rearRight = Instance.new("Attachment")
	rearRight.Name = "BoostRight"
	rearRight.Position = Vector3.new(1.1, 0, body.Size.Z * 0.5)
	rearRight.Parent = body

	local function makeBoostFx(att: Attachment): ParticleEmitter
		local fx = Instance.new("ParticleEmitter")
		fx.Name = "BoostFx"
		fx.Enabled = false
		fx.Rate = 70
		fx.Lifetime = NumberRange.new(0.08, 0.16)
		fx.Speed = NumberRange.new(24, 40)
		fx.Rotation = NumberRange.new(-8, 8)
		fx.RotSpeed = NumberRange.new(-35, 35)
		fx.SpreadAngle = Vector2.new(8, 8)
		fx.Acceleration = Vector3.new(0, 3, 0)
		fx.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.8),
			NumberSequenceKeypoint.new(0.25, 1.3),
			NumberSequenceKeypoint.new(1, 0),
		})
		fx.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(0.6, 0.3),
			NumberSequenceKeypoint.new(1, 1),
		})
		fx.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 245, 170)),
			ColorSequenceKeypoint.new(0.3, Color3.fromRGB(255, 150, 70)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 120, 120)),
		})
		fx.EmissionDirection = Enum.NormalId.Back
		fx.Parent = att
		return fx
	end

	local boostFxLeft = makeBoostFx(rearLeft)
	local boostFxRight = makeBoostFx(rearRight)

	planeModel.PrimaryPart = body

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Enter Plane"
	prompt.ObjectText = player.Name .. "'s Plane"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.Parent = body

	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	raycastParams.FilterDescendantsInstances = { planeModel }

	local state: PlaneState = {
		player = player,
		planeType = planeType,
		config = config,
		slot = slot,
		islandModel = islandModel,
		island = island,
		spawnPoint = spawnPoint,
		refuelZone = refuelZone,
		model = planeModel,
		body = body,
		seat = seat,
		prompt = prompt,
		raycastParams = raycastParams,
		steerInput = 0,
		targetSteerInput = 0,
		pitchInput = 0,
		targetPitchInput = 0,
		throttleInput = 0,
		speed = 0,
		yaw = 0,
		pitchAngle = 0,
		gForceLiftCharge = 0,
		gForceDiveCharge = 0,
		verticalSpeed = 0,
		visualBank = 0,
		maneuverBlend = 0,
		statusTick = 0,
		fuel = config.maxFuel,
		grounded = true,
		refueling = false,
		airborneTime = 0,
		maneuverReady = false,
		charConn = nil,
		charDiedConn = nil,
		lastGunShot = 0,
		lastBombDrop = 0,
		bullets = config.maxBullets,
		bombs = config.maxBombs,
		maxFuel = config.maxFuel,
		maxBullets = config.maxBullets,
		maxBombs = config.maxBombs,
		planeHealth = MAX_PLANE_HEALTH,
		planeSpawnPosition = body.Position,
		destroyed = false,
		boostFxLeft = boostFxLeft,
		boostFxRight = boostFxRight,
		lockedTargetId = nil,
		liftoffAssist = 0,
		fuelSupply = baseFuelSupply,
		bulletSupply = baseBulletSupply,
		bombSupply = baseBombSupply,
		eliminated = false,
	}

	prompt.Triggered:Connect(function(triggerPlayer)
		if state.destroyed then
			return
		end
		if triggerPlayer ~= player then
			return
		end
		local character = player.Character
		if not character then
			return
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			return
		end

		if seat.Occupant == humanoid then
			humanoid.Sit = false
			humanoid.Jump = true
			updatePromptAction(state)
			return
		end

		if seat.Occupant then
			return
		end

		seat:Sit(humanoid)
		updatePromptAction(state)
	end)

	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		if seat.Occupant then
			resetGroundState(state)
			updatePromptAction(state)
			return
		end
		statusEvent:FireClient(
			player,
			0,
			TAKEOFF_SPEED,
			false,
			0,
			state.maxFuel,
			true,
			false,
			false,
			state.bullets,
			state.maxBullets,
			state.bombs,
			state.maxBombs,
			state.planeHealth,
			MAX_PLANE_HEALTH,
			state.lockedTargetId
		)
		resetGroundState(state)
		updatePromptAction(state)
	end)

	resetGroundState(state)
	-- Extra initial snap: ensure new planes start touching terrain before first interaction.
	do
		local groundY = getGroundY(state, state.body.Position)
		local halfHeight = state.body.Size.Y * 0.5
		local look = state.body.CFrame.LookVector
		local forwardFlat = Vector3.new(look.X, 0, look.Z)
		if forwardFlat.Magnitude < 0.001 then
			forwardFlat = Vector3.new(0, 0, -1)
		else
			forwardFlat = forwardFlat.Unit
		end
		local pos = Vector3.new(state.body.Position.X, groundY + halfHeight - 0.02, state.body.Position.Z)
		state.model:PivotTo(CFrame.lookAt(pos, pos + forwardFlat, Vector3.yAxis))
	end
	updatePromptAction(state)

	state.charConn = player.CharacterAdded:Connect(function(character)
		task.defer(function()
			local hrp = character:FindFirstChild("HumanoidRootPart") or character:WaitForChild("HumanoidRootPart", 5)
			if hrp and hrp:IsA("BasePart") and statesByPlayer[player] == state then
				hrp.CFrame = state.spawnPoint.CFrame + Vector3.new(0, 3, 0)
			end
		end)
		local humanoid = character:FindFirstChildOfClass("Humanoid") or character:WaitForChild("Humanoid", 5)
		if state.charDiedConn then
			state.charDiedConn:Disconnect()
			state.charDiedConn = nil
		end
		if humanoid and humanoid:IsA("Humanoid") then
			state.charDiedConn = humanoid.Died:Connect(function()
				eliminatePlayerFromMatch(state, "player")
			end)
		end
	end)

	if player.Character then
		local hrp = player.Character:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			hrp.CFrame = state.spawnPoint.CFrame + Vector3.new(0, 3, 0)
		end
		local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			state.charDiedConn = humanoid.Died:Connect(function()
				eliminatePlayerFromMatch(state, "player")
			end)
		end
	end

	return state
end

local function createNpcDummy(name: string, worldPosition: Vector3): Model
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = workspace

	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.Size = Vector3.new(2, 2, 1)
	hrp.Transparency = 1
	hrp.CanCollide = false
	hrp.Anchored = false
	hrp.Position = worldPosition
	hrp.Parent = model

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(2, 1, 1)
	head.Color = Color3.fromRGB(236, 195, 165)
	head.CanCollide = false
	head.Anchored = false
	head.Position = worldPosition + Vector3.new(0, 2, 0)
	head.Parent = model

	local torso = Instance.new("Part")
	torso.Name = "Torso"
	torso.Size = Vector3.new(2, 2, 1)
	torso.Color = Color3.fromRGB(40, 120, 180)
	torso.CanCollide = false
	torso.Anchored = false
	torso.Position = worldPosition + Vector3.new(0, 0.5, 0)
	torso.Parent = model

	local function weld(a: BasePart, b: BasePart, c0: CFrame)
		local m = Instance.new("Motor6D")
		m.Part0 = a
		m.Part1 = b
		m.C0 = c0
		m.Parent = a
	end

	weld(torso, head, CFrame.new(0, 1.5, 0))
	weld(hrp, torso, CFrame.new(0, 0, 0))

	local humanoid = Instance.new("Humanoid")
	humanoid.Name = "Humanoid"
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = model

	model.PrimaryPart = hrp
	model:PivotTo(CFrame.new(worldPosition))
	return model
end

local function createNpcIslandAndPlane(slot: number, npcIndex: number): Model
	local islandCenter = getSlotPosition(slot)
	local container = Instance.new("Model")
	container.Name = string.format("NPC_%02d", npcIndex)
	container.Parent = workspace

	local island = Instance.new("Part")
	island.Name = "Island"
	island.Anchored = true
	island.Shape = Enum.PartType.Cylinder
	island.Size = Vector3.new(ISLAND_SIZE.Y, 240, 240)
	island.Position = islandCenter + Vector3.new(0, 1.5, 0)
	island.CFrame = CFrame.new(island.Position) * CFrame.Angles(0, 0, math.rad(90))
	island.TopSurface = Enum.SurfaceType.Smooth
	island.BottomSurface = Enum.SurfaceType.Smooth
	island.Material = Enum.Material.Grass
	island.Color = Color3.fromRGB(96, 140, 84)
	island:SetAttribute("FuelSupply", INITIAL_BASE_FUEL_SUPPLY)
	island:SetAttribute("BulletSupply", INITIAL_BASE_BULLET_SUPPLY)
	island:SetAttribute("BombSupply", INITIAL_BASE_BOMB_SUPPLY)
	island.Parent = container

	local topY = island.Position.Y + island.Size.X * 0.5

	local function addSilo(name: string, color: Color3, offset: Vector3)
		local silo = Instance.new("Part")
		silo.Name = name
		silo.Shape = Enum.PartType.Cylinder
		silo.Anchored = true
		silo.Size = Vector3.new(40, 20, 20)
		silo.CFrame = CFrame.new(island.Position + offset) * CFrame.Angles(0, 0, math.rad(90))
		silo.Material = Enum.Material.Metal
		silo.Color = color
		silo.TopSurface = Enum.SurfaceType.Smooth
		silo.BottomSurface = Enum.SurfaceType.Smooth
		silo:SetAttribute("OwnerUserId", -1)
		if name == "BlackSilo" then
			silo:SetAttribute("SupplyAttr", "FuelSupply")
			silo:SetAttribute("MaxSupply", INITIAL_BASE_FUEL_SUPPLY)
			silo:SetAttribute("DisplayName", "Fuel")
		elseif name == "RedSilo" then
			silo:SetAttribute("SupplyAttr", "BombSupply")
			silo:SetAttribute("MaxSupply", INITIAL_BASE_BOMB_SUPPLY)
			silo:SetAttribute("DisplayName", "Bombs")
		elseif name == "SilverSilo" then
			silo:SetAttribute("SupplyAttr", "BulletSupply")
			silo:SetAttribute("MaxSupply", INITIAL_BASE_BULLET_SUPPLY)
			silo:SetAttribute("DisplayName", "Bullets")
		end
		silo:SetAttribute("LastHitAt", 0)
		silo.Parent = container
	end

	addSilo("BlackSilo", Color3.fromRGB(22, 22, 22), Vector3.new(-55, 20, -35))
	addSilo("RedSilo", Color3.fromRGB(170, 38, 38), Vector3.new(-30, 20, -55))
	addSilo("SilverSilo", Color3.fromRGB(175, 182, 190), Vector3.new(-58, 20, -10))

	local planeModel = Instance.new("Model")
	planeModel.Name = "Plane"
	planeModel.Parent = container

	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = Vector3.new(7, 2, 18)
	body.Color = Color3.fromRGB(70, 70, 70)
	body.TopSurface = Enum.SurfaceType.Smooth
	body.BottomSurface = Enum.SurfaceType.Smooth
	body.CanCollide = true
	body.Anchored = true
	body.Position = Vector3.new(island.Position.X + 14, topY + 1, island.Position.Z - 30)
	body:SetAttribute("TargetId", "N_" .. tostring(npcIndex))
	body:SetAttribute("PlaneHealth", MAX_PLANE_HEALTH)
	body:SetAttribute("Destroyed", false)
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

	local weldSeat = Instance.new("WeldConstraint")
	weldSeat.Part0 = body
	weldSeat.Part1 = seat
	weldSeat.Parent = body

	planeModel.PrimaryPart = body

	local npc = createNpcDummy(string.format("NPCPilot_%02d", npcIndex), seat.Position + Vector3.new(0, 3, 0))
	npc.Parent = container
	local hum = npc:FindFirstChildOfClass("Humanoid")
	if hum then
		seat:Sit(hum)
	end

	return container
end

local function refreshNpcFill()
	for _, model in ipairs(npcContainers) do
		if model and model.Parent then
			model:Destroy()
		end
	end
	npcContainers = {}

	local activeHumanCount = 0
	for _ in pairs(statesByPlayer) do
		activeHumanCount += 1
	end
	local desiredNpcCount = math.max(0, TARGET_TOTAL_COMBATANTS - activeHumanCount)
	if desiredNpcCount <= 0 then
		return
	end

	local used = getUsedPlayerSlots()
	local spawned = 0
	for slot = 0, TARGET_TOTAL_COMBATANTS - 1 do
		if not used[slot] then
			spawned += 1
			table.insert(npcContainers, createNpcIslandAndPlane(slot, spawned))
			if spawned >= desiredNpcCount then
				break
			end
		end
	end
end

local function createTracer(a: Vector3, b: Vector3, color: Color3)
	local delta = b - a
	local len = delta.Magnitude
	if len <= 0.01 then
		return
	end
	local part = Instance.new("Part")
	part.Name = "GunTracer"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = 0.12
	part.Size = Vector3.new(0.16, 0.16, len)
	part.CFrame = CFrame.lookAt((a + b) * 0.5, b, Vector3.yAxis)
	part.Parent = workspace
	Debris:AddItem(part, 0.08)
end

local function createImpactFx(position: Vector3, color: Color3, scale: number, lifetime: number)
	local p = Instance.new("Part")
	p.Name = "CombatImpactFx"
	p.Shape = Enum.PartType.Ball
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = Vector3.new(scale, scale, scale)
	p.Transparency = 0.08
	p.Position = position
	p.Parent = workspace
	Debris:AddItem(p, lifetime)
end

local function playSoundAt(position: Vector3, soundId: string, volume: number, playbackSpeed: number?, rollOffMaxDistance: number?)
	local anchor = Instance.new("Part")
	anchor.Name = "SfxAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.5, 0.5, 0.5)
	anchor.Position = position
	anchor.Parent = workspace

	local s = Instance.new("Sound")
	s.SoundId = soundId
	s.Volume = volume
	s.RollOffMode = Enum.RollOffMode.Inverse
	s.RollOffMaxDistance = rollOffMaxDistance or 220
	if playbackSpeed then
		s.PlaybackSpeed = playbackSpeed
	end
	s.Parent = anchor
	s:Play()

	Debris:AddItem(anchor, math.max(1.2, (s.TimeLength > 0 and s.TimeLength + 0.3 or 2)))
end

local function getAutoAimTarget(state: PlaneState, origin: Vector3, forward: Vector3): BasePart?
	local bestRoot: BasePart? = nil
	local bestDot = AUTOAIM_CONE_COS
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= state.player then
			local ch = other.Character
			local root = ch and ch:FindFirstChild("HumanoidRootPart")
			local hum = ch and ch:FindFirstChildOfClass("Humanoid")
			if root and root:IsA("BasePart") and hum and hum.Health > 0 then
				local toTarget = root.Position - origin
				local dist = toTarget.Magnitude
				if dist > 0 and dist <= AUTOAIM_CONE_LENGTH then
					local dir = toTarget / dist
					local dot = forward:Dot(dir)
					if dot >= AUTOAIM_CONE_COS and dot >= bestDot then
						bestDot = dot
						bestRoot = root
					end
				end
			end
		end
	end
	return bestRoot
end

local function damageHumanoidFromHit(hit: BasePart, damage: number)
	local model = hit:FindFirstAncestorOfClass("Model")
	if not model then
		return
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then
		hum:TakeDamage(damage)
	end
end

local function getStateByPlaneModel(model: Model?): PlaneState?
	if not model then
		return nil
	end
	for _, st in pairs(statesByPlayer) do
		if st.model == model then
			return st
		end
	end
	return nil
end

local function getStateByIslandPart(part: BasePart): PlaneState?
	for _, st in pairs(statesByPlayer) do
		if part:IsDescendantOf(st.islandModel) then
			return st
		end
	end
	return nil
end

local function getIslandRootFromPart(part: BasePart): BasePart?
	local model = part:FindFirstAncestorOfClass("Model")
	if not model then
		return nil
	end
	local island = model:FindFirstChild("Island")
	if island and island:IsA("BasePart") then
		return island
	end
	return nil
end

local function applySiloDrain(shooter: PlaneState?, targetBase: PlaneState?, targetIsland: BasePart?, resource: string, amount: number)
	if amount <= 0 then
		return
	end
	local drained = 0
	if resource == "fuel" then
		if targetBase then
			local before = targetBase.fuelSupply
			targetBase.fuelSupply = math.max(0, targetBase.fuelSupply - amount)
			drained = before - targetBase.fuelSupply
			if targetIsland then
				targetIsland:SetAttribute("FuelSupply", targetBase.fuelSupply)
			end
		elseif targetIsland then
			local before = tonumber(targetIsland:GetAttribute("FuelSupply")) or 0
			local after = math.max(0, before - amount)
			targetIsland:SetAttribute("FuelSupply", after)
			drained = before - after
		end
	elseif resource == "bullets" then
		if targetBase then
			local before = targetBase.bulletSupply
			targetBase.bulletSupply = math.max(0, targetBase.bulletSupply - amount)
			drained = before - targetBase.bulletSupply
			if targetIsland then
				targetIsland:SetAttribute("BulletSupply", targetBase.bulletSupply)
			end
		elseif targetIsland then
			local before = tonumber(targetIsland:GetAttribute("BulletSupply")) or 0
			local after = math.max(0, before - amount)
			targetIsland:SetAttribute("BulletSupply", after)
			drained = before - after
		end
	elseif resource == "bombs" then
		if targetBase then
			local before = targetBase.bombSupply
			targetBase.bombSupply = math.max(0, targetBase.bombSupply - amount)
			drained = before - targetBase.bombSupply
			if targetIsland then
				targetIsland:SetAttribute("BombSupply", targetBase.bombSupply)
			end
		elseif targetIsland then
			local before = tonumber(targetIsland:GetAttribute("BombSupply")) or 0
			local after = math.max(0, before - amount)
			targetIsland:SetAttribute("BombSupply", after)
			drained = before - after
		end
	end
	if drained <= 0 then
		return
	end
	if shooter and shooter ~= targetBase then
		if resource == "fuel" then
			shooter.fuelSupply += drained
			shooter.island:SetAttribute("FuelSupply", shooter.fuelSupply)
		elseif resource == "bullets" then
			shooter.bulletSupply += drained
			shooter.island:SetAttribute("BulletSupply", shooter.bulletSupply)
		elseif resource == "bombs" then
			shooter.bombSupply += drained
			shooter.island:SetAttribute("BombSupply", shooter.bombSupply)
		end
	end
end

local function handleSiloHit(shooter: PlaneState?, hitPart: BasePart, isBombHit: boolean)
	local targetBase = getStateByIslandPart(hitPart)
	local targetIsland = getIslandRootFromPart(hitPart)
	if not targetBase and not targetIsland then
		return
	end
	local name = hitPart.Name
	if name ~= "BlackSilo" and name ~= "RedSilo" and name ~= "SilverSilo" then
		return
	end
	hitPart:SetAttribute("LastHitAt", workspace:GetServerTimeNow())
	local drainFuel = isBombHit and BOMB_SILO_DRAIN_FUEL or GUN_SILO_DRAIN_FUEL
	local drainBullets = isBombHit and BOMB_SILO_DRAIN_BULLETS or GUN_SILO_DRAIN_BULLETS
	local drainBombs = isBombHit and BOMB_SILO_DRAIN_BOMBS or GUN_SILO_DRAIN_BOMBS
	if name == "BlackSilo" then
		applySiloDrain(shooter, targetBase, targetIsland, "fuel", drainFuel)
	elseif name == "RedSilo" then
		applySiloDrain(shooter, targetBase, targetIsland, "bombs", drainBombs)
	elseif name == "SilverSilo" then
		applySiloDrain(shooter, targetBase, targetIsland, "bullets", drainBullets)
	end
end

local function isPlaneBodyInAutolockCone(shooter: PlaneState, targetBody: BasePart): boolean
	if targetBody == shooter.body then
		return false
	end
	if targetBody:GetAttribute("Destroyed") == true then
		return false
	end
	local body = shooter.body
	local origin = body.Position + body.CFrame.LookVector * 8 + body.CFrame.UpVector * 1.2
	local forward = body.CFrame.LookVector

	local center = targetBody.Position
	local ext = targetBody.Size * 0.5
	local radius = math.sqrt(ext.X * ext.X + ext.Y * ext.Y + ext.Z * ext.Z)
	local toCenter = center - origin
	local along = toCenter:Dot(forward)
	if along < -radius or along > AUTOLOCK_CONE_LENGTH + radius then
		return false
	end
	local radial = (toCenter - forward * along).Magnitude
	local coneRadius = math.max(0, along) * AUTOLOCK_CONE_TAN
	return radial <= coneRadius + radius
end

type LockCandidate = { id: string, body: BasePart, distance: number }

local function getAutolockCandidates(shooter: PlaneState): { LockCandidate }
	local candidates: { LockCandidate } = {}
	for _, st in pairs(statesByPlayer) do
		if st ~= shooter and not st.destroyed and isPlaneBodyInAutolockCone(shooter, st.body) then
			local id = st.body:GetAttribute("TargetId")
			if typeof(id) == "string" then
				table.insert(candidates, { id = id, body = st.body, distance = (st.body.Position - shooter.body.Position).Magnitude })
			end
		end
	end
	for _, npcModel in ipairs(npcContainers) do
		local plane = npcModel:FindFirstChild("Plane")
		local body = plane and plane:FindFirstChild("Body")
		if body and body:IsA("BasePart") and isPlaneBodyInAutolockCone(shooter, body) then
			local id = body:GetAttribute("TargetId")
			if typeof(id) == "string" then
				table.insert(candidates, { id = id, body = body, distance = (body.Position - shooter.body.Position).Magnitude })
			end
		end
	end
	table.sort(candidates, function(a, b)
		return a.distance < b.distance
	end)
	return candidates
end

local function getLockBodyById(targetId: string?): BasePart?
	if not targetId then
		return nil
	end
	for _, st in pairs(statesByPlayer) do
		if st.body:GetAttribute("TargetId") == targetId then
			return st.body
		end
	end
	for _, npcModel in ipairs(npcContainers) do
		local plane = npcModel:FindFirstChild("Plane")
		local body = plane and plane:FindFirstChild("Body")
		if body and body:IsA("BasePart") and body:GetAttribute("TargetId") == targetId then
			return body
		end
	end
	return nil
end

local function refreshAutolockTarget(shooter: PlaneState, cycleForward: boolean?): BasePart?
	local candidates = getAutolockCandidates(shooter)
	if #candidates == 0 then
		shooter.lockedTargetId = nil
		return nil
	end
	if not cycleForward then
		if shooter.lockedTargetId then
			for _, c in ipairs(candidates) do
				if c.id == shooter.lockedTargetId then
					return c.body
				end
			end
		end
		shooter.lockedTargetId = candidates[1].id
		return candidates[1].body
	end

	local idx = 1
	if shooter.lockedTargetId then
		for i, c in ipairs(candidates) do
			if c.id == shooter.lockedTargetId then
				idx = i + 1
				break
			end
		end
	end
	if idx > #candidates then
		idx = 1
	end
	shooter.lockedTargetId = candidates[idx].id
	return candidates[idx].body
end

destroyPlane = function(state: PlaneState)
	if state.destroyed then
		return
	end
	state.destroyed = true
	if state.seat.Occupant then
		state.seat.Occupant.Sit = false
	end
	state.seat.Disabled = true
	state.planeHealth = 0
	state.targetPitchInput = 0
	state.targetSteerInput = 0
	state.throttleInput = 0
	state.bullets = 0
	state.bombs = 0
	state.lockedTargetId = nil
	state.body.Color = Color3.fromRGB(40, 40, 40)
	state.body:SetAttribute("Destroyed", true)
	state.body:SetAttribute("PlaneHealth", 0)
	state.boostFxLeft.Enabled = false
	state.boostFxRight.Enabled = false
	resetGroundState(state)
	updatePromptAction(state)
end

eliminatePlayerFromMatch = function(state: PlaneState, reason: string)
	if state.eliminated then
		return
	end
	state.eliminated = true
	destroyPlane(state)

	local character = state.player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 and reason ~= "player" then
		humanoid.Health = 0
	end

	checkLastTwoRewards()
	if #getAliveStates() <= 1 then
		lastTwoRewardGranted = false
	end
end

local function damagePlaneFromPart(hit: BasePart, damage: number)
	local model = hit:FindFirstAncestorOfClass("Model")
	local target = getStateByPlaneModel(model)
	if target then
		target.planeHealth = math.max(0, target.planeHealth - damage)
		target.body:SetAttribute("PlaneHealth", target.planeHealth)
		if target.planeHealth <= 0 then
			local boomPos = target.body.Position + Vector3.new(0, 1.5, 0)
			local explosion = Instance.new("Explosion")
			explosion.Position = boomPos
			explosion.BlastRadius = 10
			explosion.BlastPressure = 0
			explosion.DestroyJointRadiusPercent = 0
			explosion.ExplosionType = Enum.ExplosionType.NoCraters
			explosion.Parent = workspace
			createImpactFx(boomPos, Color3.fromRGB(255, 90, 70), 4.5, 0.25)
			playSoundAt(boomPos, BOMB_EXPLODE_SOUND_ID, 0.9, 1, 320)
			eliminatePlayerFromMatch(target, "plane")
		end
		return
	end

	local body = if hit:IsA("BasePart") then hit else nil
	if not body then
		return
	end
	local planeHealthAttr = body:GetAttribute("PlaneHealth")
	if typeof(planeHealthAttr) ~= "number" then
		return
	end
	local newHealth = math.max(0, (planeHealthAttr :: number) - damage)
	body:SetAttribute("PlaneHealth", newHealth)
	if newHealth <= 0 then
		body:SetAttribute("Destroyed", true)
		body.Color = Color3.fromRGB(40, 40, 40)
		local seat = model and model:FindFirstChild("PilotSeat")
		if seat and seat:IsA("Seat") then
			seat.Disabled = true
			if seat.Occupant then
				seat.Occupant.Sit = false
			end
		end
	end
end

local function fireGun(state: PlaneState)
	if state.destroyed then
		return
	end
	if state.eliminated then
		return
	end
	if state.bullets < 1 then
		return
	end
	local now = os.clock()
	if now - state.lastGunShot < GUN_FIRE_COOLDOWN then
		return
	end
	state.lastGunShot = now
	state.bullets = math.max(0, state.bullets - 1)

	local body = state.body
	local origin = body.Position + body.CFrame.LookVector * 8 + body.CFrame.UpVector * 1.2
	local forward = body.CFrame.LookVector
	local lockBody = refreshAutolockTarget(state, false)
	if lockBody then
		local hitPos = lockBody.Position + Vector3.new(0, 1.2, 0)
		createTracer(origin, hitPos, Color3.fromRGB(255, 245, 120))
		createImpactFx(origin, Color3.fromRGB(255, 230, 90), 0.9, 0.06)
		createImpactFx(hitPos, Color3.fromRGB(255, 180, 70), 1.2, 0.1)
		damagePlaneFromPart(lockBody, GUN_PLANE_DAMAGE)
		playSoundAt(origin, GUN_SOUND_ID, 0.3, 1.1, 170)
		return
	end

	local targetRoot = getAutoAimTarget(state, origin, forward)
	local shootDir = if targetRoot then (targetRoot.Position - origin).Unit else forward

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = { state.model }
	if state.player.Character then
		table.insert(exclude, state.player.Character)
	end
	rayParams.FilterDescendantsInstances = exclude

	local cast = workspace:Raycast(origin, shootDir * GUN_RANGE, rayParams)
	local endPos = origin + shootDir * GUN_RANGE
	if cast then
		endPos = cast.Position
		damageHumanoidFromHit(cast.Instance, GUN_DAMAGE)
		damagePlaneFromPart(cast.Instance, GUN_PLANE_DAMAGE)
		if cast.Instance:IsA("BasePart") then
			handleSiloHit(state, cast.Instance, false)
		end
		createImpactFx(cast.Position, Color3.fromRGB(255, 180, 70), 1.2, 0.1)
	end

	createTracer(origin, endPos, Color3.fromRGB(255, 245, 120))
	createImpactFx(origin, Color3.fromRGB(255, 230, 90), 0.9, 0.06)
	playSoundAt(origin, GUN_SOUND_ID, 0.3, 1.1, 170)
end

local function doBombExplosion(position: Vector3, shooter: PlaneState?)
	local explosion = Instance.new("Explosion")
	explosion.Position = position
	explosion.BlastRadius = 10
	explosion.BlastPressure = 0
	explosion.DestroyJointRadiusPercent = 0
	explosion.ExplosionType = Enum.ExplosionType.NoCraters
	explosion.Parent = workspace
	createImpactFx(position, Color3.fromRGB(255, 90, 70), 4.5, 0.25)
	playSoundAt(position, BOMB_EXPLODE_SOUND_ID, 0.9, 1, 320)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local parts = workspace:GetPartBoundsInRadius(position, BOMB_BLAST_RADIUS, params)
	local damagedModels: { [Model]: boolean } = {}
	local damagedPlaneStates: { [Player]: boolean } = {}
	for _, part in ipairs(parts) do
		local model = part:FindFirstAncestorOfClass("Model")
		if model and not damagedModels[model] then
			local hum = model:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				damagedModels[model] = true
				hum:TakeDamage(BOMB_DAMAGE)
			end
		end
		local planeState = getStateByPlaneModel(model)
		if planeState and not damagedPlaneStates[planeState.player] then
			damagedPlaneStates[planeState.player] = true
			planeState.planeHealth = math.max(0, planeState.planeHealth - BOMB_PLANE_DAMAGE)
			if planeState.planeHealth <= 0 then
				eliminatePlayerFromMatch(planeState, "plane")
			end
		end
		if part:IsA("BasePart") then
			handleSiloHit(shooter, part, true)
		end
	end
end

local function dropBomb(state: PlaneState)
	if state.destroyed then
		return
	end
	if state.eliminated then
		return
	end
	if state.bombs < 1 then
		return
	end
	local now = os.clock()
	if now - state.lastBombDrop < BOMB_DROP_COOLDOWN then
		return
	end
	state.lastBombDrop = now
	state.bombs = math.max(0, state.bombs - 1)

	local body = state.body
	local bomb = Instance.new("Part")
	bomb.Name = "Bomb"
	bomb.Shape = Enum.PartType.Ball
	bomb.Size = Vector3.new(1.4, 1.4, 1.4)
	bomb.Material = Enum.Material.Metal
	bomb.Color = Color3.fromRGB(40, 40, 40)
	bomb.Position = body.Position + body.CFrame.LookVector * 3 - body.CFrame.UpVector * 2
	bomb.Anchored = false
	bomb.CanCollide = true
	bomb.CanQuery = true
	bomb.CanTouch = true
	bomb.Parent = workspace
	bomb.AssemblyLinearVelocity = body.AssemblyLinearVelocity + body.CFrame.LookVector * 8
	bomb:SetAttribute("SpawnClock", now)
	bomb:SetAttribute("OwnerUserId", state.player.UserId)
	playSoundAt(bomb.Position, BOMB_DROP_SOUND_ID, 0.4, 0.92, 150)

	local exploded = false
	local function explodeAt(pos: Vector3)
		if exploded then
			return
		end
		exploded = true
		doBombExplosion(pos, state)
		bomb:Destroy()
	end

	bomb.Touched:Connect(function(hit)
		if exploded then
			return
		end
		local armed = (os.clock() - (bomb:GetAttribute("SpawnClock") or now)) > 0.2
		if not armed then
			return
		end
		if hit:IsDescendantOf(state.model) then
			return
		end
		explodeAt(bomb.Position)
	end)

	task.delay(7, function()
		if bomb and bomb.Parent and not exploded then
			explodeAt(bomb.Position)
		end
	end)
	Debris:AddItem(bomb, 8)
end

local function addPlayer(player: Player)
	if statesByPlayer[player] then
		return
	end
	getOrCreateCurrencyStat(player)
	local selectedPlaneType = selectedPlaneByPlayer[player] or "default"
	if lobbyCharacterConns[player] then
		lobbyCharacterConns[player]:Disconnect()
		lobbyCharacterConns[player] = nil
	end
	local slot = acquirePlayerSlot()
	local state = createIslandAndPlane(player, slot, selectedPlaneType)
	statesByPlayer[player] = state
	refreshNpcFill()
end

local function removePlayer(player: Player)
	local state = statesByPlayer[player]
	if not state then
		if lobbyCharacterConns[player] then
			lobbyCharacterConns[player]:Disconnect()
			lobbyCharacterConns[player] = nil
		end
		selectedPlaneByPlayer[player] = nil
		return
	end
	if state.model then
		state.model:Destroy()
	end
	if state.islandModel then
		state.islandModel:Destroy()
	end
	if state.charConn then
		state.charConn:Disconnect()
	end
	if state.charDiedConn then
		state.charDiedConn:Disconnect()
	end
	statesByPlayer[player] = nil
	bindPlayerToLobbySpawn(player)
	if #getAliveStates() <= 1 then
		lastTwoRewardGranted = false
	end
	checkLastTwoRewards()
	refreshNpcFill()
	if lobbyCharacterConns[player] then
		lobbyCharacterConns[player]:Disconnect()
		lobbyCharacterConns[player] = nil
	end
	selectedPlaneByPlayer[player] = nil
end

Players.PlayerAdded:Connect(function(player)
	getOrCreateCurrencyStat(player)
	selectedPlaneByPlayer[player] = "default"
	bindPlayerToLobbySpawn(player)
end)
Players.PlayerRemoving:Connect(removePlayer)
for _, player in ipairs(Players:GetPlayers()) do
	getOrCreateCurrencyStat(player)
	selectedPlaneByPlayer[player] = "default"
	bindPlayerToLobbySpawn(player)
end
createLobby()
for _, player in ipairs(Players:GetPlayers()) do
	if player.Character and not statesByPlayer[player] then
		teleportCharacterToLobby(player, player.Character)
	end
end
if joinBattlePrompt then
	joinBattlePrompt.Triggered:Connect(function(player)
		addPlayer(player)
	end)
end
refreshNpcFill()

controlEvent.OnServerEvent:Connect(function(player, pitch, roll, throttle, action)
	local state = statesByPlayer[player]
	if not state then
		return
	end
	if state.destroyed then
		return
	end
	if state.eliminated then
		return
	end

	if not isPilotingOwnPlane(state) then
		return
	end

	if action == "eject" then
		local humanoid = state.seat.Occupant
		if humanoid then
			humanoid.Sit = false
			humanoid.Jump = true
		end
		return
	end

	state.targetPitchInput = math.clamp(tonumber(pitch) or 0, -1, 1)
	state.targetSteerInput = math.clamp(tonumber(roll) or 0, -1, 1)
	state.throttleInput = math.clamp(tonumber(throttle) or 0, 0, 1)
end)

combatEvent.OnServerEvent:Connect(function(player, action)
	local state = statesByPlayer[player]
	if not state then
		return
	end
	if state.destroyed then
		return
	end
	if state.eliminated then
		return
	end
	if not isPilotingOwnPlane(state) then
		return
	end

	if action == "gun" then
		fireGun(state)
	elseif action == "bomb" then
		dropBomb(state)
	elseif action == "cycleTarget" then
		refreshAutolockTarget(state, true)
	end
end)

RunService.Heartbeat:Connect(function(dt)
	for _, state in pairs(statesByPlayer) do
		if not state.seat.Occupant then
			state.boostFxLeft.Enabled = false
			state.boostFxRight.Enabled = false
			continue
		end

		if not isPilotingOwnPlane(state) then
			local occupant = state.seat.Occupant
			if occupant then
				occupant.Sit = false
			end
			state.boostFxLeft.Enabled = false
			state.boostFxRight.Enabled = false
			continue
		end

		local alpha = math.min(1, dt * INPUT_SMOOTHING)
		state.steerInput += (state.targetSteerInput - state.steerInput) * alpha
		state.pitchInput += (state.targetPitchInput - state.pitchInput) * alpha

		if state.grounded then
			state.visualBank = 0
		else
			local targetVisualBank = -state.steerInput * MAX_VISUAL_BANK * state.config.visualBankMul
			state.visualBank += (targetVisualBank - state.visualBank) * math.min(1, dt * BANK_SMOOTHING * state.config.bankResponseMul)
		end

		local canThrottle = state.throttleInput > 0.01 and state.fuel > 0
		state.refueling = false

		if state.grounded then
			state.maneuverReady = false
			local forwardCommand = state.pitchInput < -0.2
			local reverseCommand = state.pitchInput > 0.2
			if canThrottle then
				state.speed = math.min(MAX_GROUND_SPEED, state.speed + GROUND_ACCEL * dt)
				state.fuel = math.max(0, state.fuel - FUEL_BURN_PER_SECOND * dt)
			elseif reverseCommand then
				state.speed = math.max(-MAX_REVERSE_SPEED, state.speed - GROUND_REVERSE_ACCEL * dt)
			elseif forwardCommand then
				state.speed = math.min(TAXI_W_MAX_SPEED, state.speed + (GROUND_ACCEL * 0.22) * dt)
			elseif state.speed > 0 then
				state.speed = math.max(0, state.speed - GROUND_DRAG * dt)
			elseif state.speed < 0 then
				state.speed = math.min(0, state.speed + GROUND_DRAG * dt)
			else
				state.speed = 0
			end

			local steerScale = 0.2 + 0.8 * math.clamp(math.abs(state.speed) / MAX_GROUND_SPEED, 0, 1)
			state.yaw += state.steerInput * STEER_RATE * steerScale * dt

			local forward = Vector3.new(math.sin(state.yaw), 0, -math.cos(state.yaw))
			local position = state.body.Position + forward * state.speed * dt
			local groundY = getGroundY(state, position)
			local halfHeight = state.body.Size.Y * 0.5
			position = Vector3.new(position.X, groundY + halfHeight, position.Z)
			local baseCFrame = CFrame.lookAt(position, position + forward, Vector3.yAxis)
			state.model:PivotTo(baseCFrame)

			local canRefuelHere = state.speed < 4 and isInRefuelZone(state, position) and state.fuel < state.maxFuel
			if canRefuelHere then
				local needFuel = state.maxFuel - state.fuel
				local transferFuel = math.min(needFuel, (state.maxFuel / REFUEL_SECONDS_FULL) * dt, state.fuelSupply)
				if transferFuel > 0 then
					state.refueling = true
					state.fuel += transferFuel
					state.fuelSupply -= transferFuel
					state.island:SetAttribute("FuelSupply", state.fuelSupply)
				end
			end
			local canRearmBombs = state.speed < 4 and isInRefuelZone(state, position) and state.bombs < state.maxBombs
			if canRearmBombs then
				local needBombs = state.maxBombs - state.bombs
				local transferBombs = math.min(needBombs, (state.maxBombs / BOMB_REARM_SECONDS_FULL) * dt, state.bombSupply)
				if transferBombs > 0 then
					state.refueling = true
					state.bombs += transferBombs
					state.bombSupply -= transferBombs
					state.island:SetAttribute("BombSupply", state.bombSupply)
				end
			end
			local canRearmBullets = state.speed < 4 and isInRefuelZone(state, position) and state.bullets < state.maxBullets
			if canRearmBullets then
				local needBullets = state.maxBullets - state.bullets
				local transferBullets = math.min(needBullets, (state.maxBullets / BULLET_REARM_SECONDS_FULL) * dt, state.bulletSupply)
				if transferBullets > 0 then
					state.refueling = true
					state.bullets += transferBullets
					state.bulletSupply -= transferBullets
					state.island:SetAttribute("BulletSupply", state.bulletSupply)
				end
			end

			if state.speed >= TAKEOFF_SPEED and canThrottle then
				state.grounded = false
				state.verticalSpeed = math.max(0, state.verticalSpeed)
				state.pitchAngle = math.max(state.pitchAngle, math.rad(1.5))
				state.liftoffAssist = 1
				state.airborneTime = 0
			end
		else
			state.airborneTime += dt
			local effectivePitchInput = state.pitchInput
			if state.airborneTime < TAKEOFF_PITCHDOWN_LOCKOUT and effectivePitchInput < 0 then
				effectivePitchInput = 0
			end
			if canThrottle then
				state.speed = math.min(AIR_MAX_SPEED, state.speed + AIR_ACCEL * state.config.airAccelMul * dt)
				state.fuel = math.max(0, state.fuel - FUEL_BURN_PER_SECOND * dt)
			else
				local divingUnpowered = effectivePitchInput < -0.05
				local glideFloor = if divingUnpowered then AIR_MIN_SPEED else AIR_GLIDE_MIN_SPEED
				state.speed = math.max(glideFloor, state.speed - AIR_DRAG * dt)
			end

			local currentGroundY = getGroundY(state, state.body.Position)
			local halfHeight = state.body.Size.Y * 0.5
			local heightAboveGround = state.body.Position.Y - (currentGroundY + halfHeight)
			local canManeuver = heightAboveGround >= MIN_MANEUVER_HEIGHT
			state.maneuverReady = canManeuver
			if canManeuver then
				state.maneuverBlend = math.min(1, state.maneuverBlend + dt * 2.8)
			else
				state.maneuverBlend = math.max(0, state.maneuverBlend - dt * 5)
			end
			local effectiveSteerInput = state.steerInput * state.maneuverBlend
			if not canManeuver and effectivePitchInput < 0 then
				effectivePitchInput = 0
			end

			local speedRatio = math.clamp(state.speed / AIR_MAX_SPEED, 0, 1)
			state.yaw += effectiveSteerInput * AIR_TURN_RATE * state.config.airTurnMul * math.clamp(speedRatio, 0.3, 1) * dt
			if state.liftoffAssist > 0 then
				-- Smooth initial climb impulse after liftoff instead of abrupt jump.
				state.verticalSpeed += 7 * state.liftoffAssist * dt
				state.liftoffAssist = math.max(0, state.liftoffAssist - dt * 2.4)
			end

			local liftEngaged = canThrottle and effectivePitchInput > 0.1 and state.speed >= TAKEOFF_SPEED
			if liftEngaged then
				state.gForceLiftCharge = math.min(1, state.gForceLiftCharge + (dt / (GFORCE_BUILD_TIME * state.config.gForceBuildMul)))
			else
				state.gForceLiftCharge = math.max(0, state.gForceLiftCharge - (dt / (GFORCE_DECAY_TIME * state.config.gForceDecayMul)))
			end

			local straightDive = canThrottle and effectivePitchInput < -0.1 and math.abs(effectiveSteerInput) < 0.15 and state.speed >= TAKEOFF_SPEED
			if straightDive then
				state.gForceDiveCharge = math.min(1, state.gForceDiveCharge + (dt / (GFORCE_BUILD_TIME * state.config.gForceBuildMul)))
			else
				state.gForceDiveCharge = math.max(0, state.gForceDiveCharge - (dt / (GFORCE_DECAY_TIME * state.config.gForceDecayMul)))
			end

			local effectiveMaxPitchUp = NORMAL_MAX_PITCH_UP + (POWERED_MAX_PITCH_UP - NORMAL_MAX_PITCH_UP) * state.gForceLiftCharge
			local effectiveMaxDivePitch = MAX_DIVE_PITCH + (MAX_DIVEBOMB_PITCH - MAX_DIVE_PITCH) * state.gForceDiveCharge

			if state.speed < TAKEOFF_SPEED then
				local canDiveBelowLiftoff = effectivePitchInput < -0.05
				local targetPitch = 0
				if canDiveBelowLiftoff then
					targetPitch = effectivePitchInput * MAX_DIVE_PITCH
				end
				state.pitchAngle += (targetPitch - state.pitchAngle) * math.min(1, dt * 3.5)
				state.gForceLiftCharge = math.max(0, state.gForceLiftCharge - (dt / (GFORCE_DECAY_TIME * state.config.gForceDecayMul)))
				state.gForceDiveCharge = math.max(0, state.gForceDiveCharge - (dt / (GFORCE_DECAY_TIME * state.config.gForceDecayMul)))
				state.verticalSpeed -= (GLIDE_SINK + STALL_SINK * (1 - state.speed / TAKEOFF_SPEED)) * dt
				if canDiveBelowLiftoff then
					-- Diving converts altitude into airspeed while below lift speed.
					state.verticalSpeed += effectivePitchInput * DIVE_ACCEL * state.config.diveAccelMul * 0.8 * dt
					state.speed = math.min(AIR_MAX_SPEED, state.speed + (-effectivePitchInput) * DIVE_SPEED_GAIN * state.config.diveAccelMul * dt)
				end
			else
				local targetPitch = 0
				if effectivePitchInput >= 0 then
					targetPitch = effectivePitchInput * effectiveMaxPitchUp
				else
					local diveLimit = straightDive and effectiveMaxDivePitch or MAX_DIVE_PITCH
					targetPitch = effectivePitchInput * diveLimit
				end
				targetPitch = math.clamp(targetPitch, -effectiveMaxDivePitch, effectiveMaxPitchUp)
				state.pitchAngle += (targetPitch - state.pitchAngle) * math.min(1, dt * 3)
				if effectivePitchInput >= 0 then
					state.verticalSpeed += effectivePitchInput * CLIMB_ACCEL * state.config.climbAccelMul * speedRatio * dt
				else
					state.verticalSpeed += effectivePitchInput * DIVE_ACCEL * state.config.diveAccelMul * dt
				end
				if not canThrottle then
					state.verticalSpeed -= GLIDE_SINK * dt
					if effectivePitchInput < -0.05 then
						state.speed = math.min(AIR_MAX_SPEED, state.speed + (-effectivePitchInput) * DIVE_SPEED_GAIN * state.config.diveAccelMul * dt)
					end
				end
			end

			state.verticalSpeed = math.clamp(state.verticalSpeed, -26, 16)
			if not canThrottle then
				state.verticalSpeed = math.max(state.verticalSpeed, UNPOWERED_MAX_SINK_SPEED)
			end

			local forward = Vector3.new(
				math.sin(state.yaw) * math.cos(state.pitchAngle),
				math.sin(state.pitchAngle),
				-math.cos(state.yaw) * math.cos(state.pitchAngle)
			).Unit

			local position = state.body.Position + forward * state.speed * dt + Vector3.new(0, state.verticalSpeed * dt, 0)
			local groundY = getGroundY(state, position)
			local minY = groundY + halfHeight
			if position.Y <= minY then
				position = Vector3.new(position.X, minY, position.Z)
				state.grounded = true
				state.pitchAngle = 0
				state.verticalSpeed = 0
				state.airborneTime = 0
				state.maneuverReady = false
				state.speed = math.max(0, state.speed - LANDING_FRICTION * dt)
				forward = Vector3.new(math.sin(state.yaw), 0, -math.cos(state.yaw))
			end

			local baseCFrame = CFrame.lookAt(position, position + forward, Vector3.yAxis)
			local rollVisual = state.visualBank * state.maneuverBlend
			state.model:PivotTo(baseCFrame * CFrame.Angles(0, 0, rollVisual))
		end

		local boostActive = (not state.destroyed) and state.throttleInput > 0.05 and state.fuel > 0
		state.boostFxLeft.Enabled = boostActive
		state.boostFxRight.Enabled = boostActive
		refreshAutolockTarget(state, false)

		local liftoffReady = state.speed >= TAKEOFF_SPEED
		state.statusTick += dt
		if state.statusTick >= 0.1 then
			state.statusTick = 0
			statusEvent:FireClient(
				state.player,
				state.speed,
				TAKEOFF_SPEED,
				liftoffReady,
				state.fuel,
				state.maxFuel,
				state.grounded,
				state.refueling,
				state.maneuverReady,
				state.bullets,
				state.maxBullets,
				state.bombs,
				state.maxBombs,
				state.planeHealth,
				MAX_PLANE_HEALTH,
				state.lockedTargetId
			)
		end
	end
end)
