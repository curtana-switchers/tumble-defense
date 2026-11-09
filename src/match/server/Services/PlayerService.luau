--!strict
-- Match players' characters: puts each new character on the arena's PlayerSpawn markers, owns player HP
-- (the Humanoid's, Config.PLAYER_MAX_HP; Resistance buffs lower damage taken; after Config.PLAYER_REGEN_DELAY
-- seconds unhurt it regenerates Config.PLAYER_REGEN of max HP per second times the Regen buff), sets walk
-- speed (Config.PLAYER_WALK_SPEED times the Speed buff, BuffService) and respawns downed players after
-- Config.PLAYER_RESPAWN_TIME. A player whose root part drops into a Tumble Pit volume goes down at once.
-- Gameplay reads each player's server-trusted position (`position`, MoveRules), not their client-owned root part;
-- a character that strays too far from it for too long is snapped back to it.
-- MatchService adds and removes players.
-- In Studio, ServerStorage.DebugDamagePlayer (BindableEvent: player, amount) calls `damage`, for tests;
-- ServerStorage.DebugTeleportPlayer (BindableEvent: player, CFrame) calls `teleport` (moves the trusted shadow too).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local BuffService = require(script.Parent.BuffService)
local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local MapService = require(script.Parent.MapService)
local MoveRules = require(ReplicatedStorage.Shared.MoveRules)
local StatsService = require(script.Parent.StatsService)
local Types = require(ReplicatedStorage.Shared.Types)

-- Seconds between pit checks.
local PIT_CHECK_INTERVAL = 0.1

-- A living match player and their trusted position.
export type Target = { player: Player, position: Vector3 }

local PlayerService = {}

local arena: Model
local pits: { Types.Pit } = {}
local players: { Player } = {}
local connections: { [Player]: RBXScriptConnection } = {}
-- Each player's trusted position, for the character it was set on. Set when the server places a character.
local trusted: { [Player]: { character: Model, shadow: MoveRules.Shadow } } = {}
local hurtCallbacks: { (Player, number, number) -> () } = {}
-- Server time each player last lost HP, for regen.
local hurtAt: { [Player]: number } = {}

-- The Humanoid and root part of a match player's living character, or nil.
function PlayerService.getAlive(player: Player): (Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if
		not table.find(players, player)
		or not humanoid
		or humanoid.Health <= 0
		or not root
		or not root:IsA("BasePart")
	then
		return nil, nil
	end
	return humanoid, root
end

-- Where a living match player is, as far as the server trusts, or nil.
function PlayerService.position(player: Player): Vector3?
	local entry = trusted[player]
	if entry and entry.character == player.Character and PlayerService.getAlive(player) then
		return entry.shadow.position
	end
	return nil
end

-- Every living match player.
function PlayerService.targets(): { Target }
	local result = {}
	for _, player in players do
		local position = PlayerService.position(player)
		if position then
			table.insert(result, { player = player, position = position })
		end
	end
	return result
end

-- Calls `callback` with the player, their HP and max HP each time `damage` lowers it (Regen Tonic offer).
function PlayerService.onHurt(callback: (player: Player, hp: number, maxHp: number) -> ())
	table.insert(hurtCallbacks, callback)
end

-- Lowers a living player's HP by `amount`, less their Resistance buff. A spawn ForceField blocks it.
function PlayerService.damage(player: Player, amount: number)
	local humanoid = PlayerService.getAlive(player)
	if humanoid and amount > 0 then
		local before = humanoid.Health
		humanoid:TakeDamage(amount * (1 - BuffService.get(player, "Resistance")))
		if humanoid.Health < before then
			hurtAt[player] = workspace:GetServerTimeNow()
			StatsService.add(player, "damageTaken", before - humanoid.Health)
			if humanoid.Health <= 0 then
				StatsService.add(player, "downs", 1)
			end
			for _, callback in hurtCallbacks do
				task.spawn(callback, player, humanoid.Health, humanoid.MaxHealth)
			end
		end
	end
end

-- Fills every living player's HP.
function PlayerService.healAll()
	for _, player in players do
		local humanoid = PlayerService.getAlive(player)
		if humanoid then
			humanoid.Health = humanoid.MaxHealth
		end
	end
end

-- Moves a match player's character onto the arena's PlayerSpawn markers, spread out in rows of 3.
local function placeInArena(player: Player)
	local character = player.Character
	local index = table.find(players, player)
	if not character or not index then
		return
	end
	local spawns = MapService.getTagged(arena, "PlayerSpawn")
	local spawn = spawns[(index - 1) % #spawns + 1]
	local slot = index - 1
	character:PivotTo(spawn.CFrame * CFrame.new((slot % 3 - 1) * 4, 3, slot // 3 * 4))
	trusted[player] = { character = character, shadow = MoveRules.new(character:GetPivot().Position) }
end

-- Moves a match player's character to `cframe` (the test range's Go to), its trusted position with it.
function PlayerService.teleport(player: Player, cframe: CFrame)
	local entry = trusted[player]
	if entry and entry.character == player.Character and PlayerService.getAlive(player) then
		entry.character:PivotTo(cframe)
		entry.shadow = MoveRules.new(cframe.Position)
	end
end

-- Roblox moves a new character to a SpawnLocation after CharacterAdded, so wait until it is in the
-- workspace and one frame more before placing it.
local function setUpCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") or not character:WaitForChild("HumanoidRootPart", 10) then
		return
	end
	humanoid.MaxHealth = Config.PLAYER_MAX_HP
	humanoid.Health = Config.PLAYER_MAX_HP
	humanoid.WalkSpeed = Config.PLAYER_WALK_SPEED
	-- Roblox's default regen script; ours runs in the Heartbeat loop.
	local regen = character:WaitForChild("Health", 5)
	if regen then
		regen:Destroy()
	end
	-- Polled: a character destroyed before it got there never changes ancestry again.
	while not character:IsDescendantOf(workspace) do
		if player.Character ~= character or player.Parent == nil then
			return
		end
		task.wait()
	end
	task.wait()
	if player.Character == character then
		placeInArena(player)
	end
end

function PlayerService.add(player: Player)
	if table.find(players, player) then
		return
	end
	table.insert(players, player)
	connections[player] = player.CharacterAdded:Connect(function(character)
		setUpCharacter(player, character)
	end)
	if player.Character then
		task.spawn(setUpCharacter, player, player.Character)
	end
end

function PlayerService.remove(player: Player)
	local index = table.find(players, player)
	if index then
		table.remove(players, index)
	end
	local connection = connections[player]
	if connection then
		connection:Disconnect()
		connections[player] = nil
	end
	trusted[player] = nil
	hurtAt[player] = nil
	BuffService.clear(player)
end

-- Lets go of every player, such as when they head back to the lobby.
function PlayerService.removeAll()
	for _, player in table.clone(players) do
		PlayerService.remove(player)
	end
end

local function inPit(position: Vector3): boolean
	for _, pit in pits do
		local offset = pit.cframe:PointToObjectSpace(position)
		if
			math.abs(offset.X) <= pit.size.X / 2
			and math.abs(offset.Y) <= pit.size.Y / 2
			and math.abs(offset.Z) <= pit.size.Z / 2
		then
			return true
		end
	end
	return false
end

-- Uses `matchArena`'s PlayerSpawn markers and Tumble Pits. Call once.
function PlayerService.start(matchArena: Model)
	arena = matchArena
	pits = MapService.getPits(matchArena)
	Players.RespawnTime = Config.PLAYER_RESPAWN_TIME
	-- Trusted positions collide with the arena and placed defenses.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.RespectCanCollide = true
	local function cast(origin: Vector3, direction: Vector3): Vector3?
		local result = workspace:Raycast(origin, direction, params)
		return result and result.Position
	end
	RunService.Heartbeat:Connect(function(dt)
		local defenses = workspace:FindFirstChild(BuildRules.DEFENSES_FOLDER)
		params.FilterDescendantsInstances = if defenses then { arena, defenses } else { arena }
		for player, entry in trusted do
			local humanoid, root = PlayerService.getAlive(player)
			if humanoid and root and entry.character == player.Character then
				local speed = Config.PLAYER_WALK_SPEED * BuffService.get(player, "Speed")
				if humanoid.WalkSpeed ~= speed then
					humanoid.WalkSpeed = speed
				end
				if MoveRules.step(entry.shadow, root.Position, dt, speed, cast) then
					if Config.TEST_BUILD then
						-- For the next report of a fall through a floor: F9 shows whether a snap caused it.
						print(`[Move] {player.Name} snapped from {root.Position} to {entry.shadow.position}`)
					end
					root.AssemblyLinearVelocity = Vector3.zero
					entry.character:PivotTo(root.CFrame.Rotation + entry.shadow.position)
				end
			end
		end
		local time = workspace:GetServerTimeNow()
		for _, player in players do
			local humanoid = PlayerService.getAlive(player)
			if
				humanoid
				and humanoid.Health < humanoid.MaxHealth
				and time - (hurtAt[player] or -math.huge) >= Config.PLAYER_REGEN_DELAY
			then
				local heal = humanoid.MaxHealth * Config.PLAYER_REGEN * BuffService.get(player, "Regen") * dt
				humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + heal)
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(PIT_CHECK_INTERVAL)
			for _, player in players do
				local humanoid, root = PlayerService.getAlive(player)
				if humanoid and root and inPit(root.Position) then
					humanoid.Health = 0
					StatsService.add(player, "downs", 1)
				end
			end
		end
	end)
end

if RunService:IsStudio() then
	local debugDamage = Instance.new("BindableEvent")
	debugDamage.Name = "DebugDamagePlayer"
	debugDamage.Event:Connect(function(player: unknown, amount: unknown)
		if typeof(player) == "Instance" and player:IsA("Player") and typeof(amount) == "number" then
			PlayerService.damage(player, amount)
		end
	end)
	debugDamage.Parent = ServerStorage
	local debugTeleport = Instance.new("BindableEvent")
	debugTeleport.Name = "DebugTeleportPlayer"
	debugTeleport.Event:Connect(function(player: unknown, cframe: unknown)
		if typeof(player) == "Instance" and player:IsA("Player") and typeof(cframe) == "CFrame" then
			PlayerService.teleport(player, cframe)
		end
	end)
	debugTeleport.Parent = ServerStorage
end

return PlayerService
