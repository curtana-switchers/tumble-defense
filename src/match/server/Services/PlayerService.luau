--!strict
-- Match players' characters: puts each new character on the arena's PlayerSpawn markers, owns player HP
-- (the Humanoid's, Config.PLAYER_MAX_HP; Resistance buffs lower damage taken; after Config.PLAYER_REGEN_DELAY
-- seconds unhurt it regenerates Config.PLAYER_REGEN of max HP per second times the Regen buff), sets walk
-- speed (Config.PLAYER_WALK_SPEED times the Speed buff, BuffService) and respawns downed players after
-- Config.PLAYER_RESPAWN_TIME. A player whose root part drops into a Tumble Pit volume, or falls Config.PLAYER_FALL_DEPTH
-- under the arena's lowest floor (off a flying island's edge: no invisible walls, ROBLOX.md Maps), goes down at once. Each down
-- tells the `onDown` callbacks (MatchService: death costs score).
-- While a melee weapon is in hand a shield over HP soaks damage first (Config.MELEE_SHIELD, WeaponRules.shieldStep;
-- mirrored in the player's MeleeShield attributes): full on spawn and at each wave's heal, empty when a melee weapon
-- comes out mid-fight (swapping isn't a free refill), gone with any other weapon.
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
local TestRules = require(ReplicatedStorage.Shared.TestRules)
local MapService = require(script.Parent.MapService)
local MoveRules = require(ReplicatedStorage.Shared.MoveRules)
local StatsService = require(script.Parent.StatsService)
local Types = require(ReplicatedStorage.Shared.Types)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

-- Seconds between pit checks.
local PIT_CHECK_INTERVAL = 0.1

-- A living match player and their trusted position.
export type Target = { player: Player, position: Vector3 }

local PlayerService = {}

local arena: Model
local pits: { Types.Pit } = {}
-- How low a player's root part may fall before they go down (the lowest floor less PLAYER_FALL_DEPTH).
local fallLimit = -math.huge
local players: { Player } = {}
local connections: { [Player]: RBXScriptConnection } = {}
-- Each player's trusted position, for the character it was set on. Set when the server places a character.
local trusted: { [Player]: { character: Model, shadow: MoveRules.Shadow } } = {}
local hurtCallbacks: { (Player, number, number) -> () } = {}
local hitCallbacks: { (Player) -> () } = {}
local downCallbacks: { (Player) -> () } = {}
-- Server time each player last lost HP, for regen.
local hurtAt: { [Player]: number } = {}
-- Each player's melee shield: HP left, the weapon it was last checked with, and the server time it was last hit or
-- a melee weapon came out (its refill waits from then).
local shields: { [Player]: { hp: number, weapon: Types.WeaponId?, quietFrom: number } } = {}
-- Players who can't walk (the tutorial's `still` steps).
local stills: { [Player]: true } = {}

-- Locks (`still`) or frees `player`'s walking; the camera stays free.
function PlayerService.setStill(player: Player, still: boolean)
	if still then
		stills[player] = true
	else
		stills[player] = nil
	end
end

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

-- Calls `callback` with the player each time `damage` hits them, even when their shield soaks it all (Riposte).
function PlayerService.onHit(callback: (player: Player) -> ())
	table.insert(hitCallbacks, callback)
end

-- Calls `callback` with the player each time they go down: HP to 0 from `damage`, or a Tumble Pit (death costs score).
function PlayerService.onDown(callback: (player: Player) -> ())
	table.insert(downCallbacks, callback)
end

-- Counts a down in `player`'s stats and tells the `onDown` callbacks.
local function wentDown(player: Player)
	StatsService.add(player, "downs", 1)
	for _, callback in downCallbacks do
		task.spawn(callback, player)
	end
end

-- The weapon in a player's hand.
local function weaponOf(player: Player): Types.WeaponId?
	return WeaponRules.toWeapon(player:GetAttribute(WeaponRules.ATTR.Weapon))
end

-- Sets a player's melee shield HP and mirrors it: the attributes go while there is no melee weapon in hand.
local function setShield(player: Player, hp: number)
	local weapon = weaponOf(player)
	local entry = shields[player]
	if entry then
		entry.hp = hp
		entry.weapon = weapon
	else
		shields[player] = { hp = hp, weapon = weapon, quietFrom = -math.huge }
	end
	local melee = WeaponRules.isMelee(weapon)
	player:SetAttribute(WeaponRules.ATTR.Shield, if melee then hp else nil)
	player:SetAttribute(WeaponRules.ATTR.ShieldMax, if melee then Config.MELEE_SHIELD.max else nil)
end

-- Fills a player's melee shield (spawning, a wave's heal); none without a melee weapon.
local function fillShield(player: Player)
	setShield(player, if WeaponRules.isMelee(weaponOf(player)) then Config.MELEE_SHIELD.max else 0)
end

-- Lowers a living player's HP by `amount`, less their Resistance buff; a melee shield soaks it first. A spawn
-- ForceField blocks it.
function PlayerService.damage(player: Player, amount: number)
	local humanoid = PlayerService.getAlive(player)
	local character = player.Character
	if humanoid and character and amount > 0 and not character:FindFirstChildOfClass("ForceField") then
		local before = humanoid.Health
		local taken = amount * (1 - BuffService.get(player, "Resistance"))
		local time = workspace:GetServerTimeNow()
		local shield = shields[player]
		if shield and shield.hp > 0 and WeaponRules.isMelee(weaponOf(player)) then
			local left, rest = WeaponRules.absorb(shield.hp, taken)
			setShield(player, left)
			taken = rest
		end
		if shield then
			shield.quietFrom = time
		end
		-- A hit the shield soaked whole is still a hit: HP regen waits on it too.
		hurtAt[player] = time
		for _, callback in hitCallbacks do
			task.spawn(callback, player)
		end
		if taken > 0 then
			humanoid:TakeDamage(taken)
		end
		if humanoid.Health < before then
			StatsService.add(player, "damageTaken", before - humanoid.Health)
			if humanoid.Health <= 0 then
				wentDown(player)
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
			fillShield(player)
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
	fillShield(player)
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
	shields[player] = nil
	stills[player] = nil
	player:SetAttribute(WeaponRules.ATTR.Shield, nil)
	player:SetAttribute(WeaponRules.ATTR.ShieldMax, nil)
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
	local lowest = math.huge
	for _, floor in MapService.getFloors(matchArena) do
		lowest = math.min(lowest, floor.cframe.Position.Y + floor.size.Y / 2)
	end
	if lowest < math.huge then
		fallLimit = lowest - Config.PLAYER_FALL_DEPTH
	end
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
				local speed = if stills[player] then 0 else Config.PLAYER_WALK_SPEED * BuffService.get(player, "Speed")
				if humanoid.WalkSpeed ~= speed then
					humanoid.WalkSpeed = speed
				end
				if MoveRules.step(entry.shadow, root.Position, dt, speed, cast) then
					if player:GetAttribute(TestRules.ATTR) == true then
						-- Testers: for the next report of a fall through a floor: F9 shows whether a snap caused it.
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
			local shield = shields[player]
			if shield then
				local weapon = weaponOf(player)
				if not humanoid then
					if shield.hp > 0 then
						setShield(player, 0)
					end
				elseif weapon ~= shield.weapon and shield.weapon == nil then
					-- The first weapon handed out, after the character was placed.
					fillShield(player)
				elseif weapon ~= shield.weapon then
					-- A weapon swapped in mid-fight: a melee one starts empty and waits out the delay.
					shield.quietFrom = time
					setShield(player, 0)
				elseif WeaponRules.isMelee(weapon) then
					local hp = WeaponRules.shieldStep(shield.hp, dt, time - shield.quietFrom)
					if hp ~= shield.hp then
						setShield(player, hp)
					end
				end
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(PIT_CHECK_INTERVAL)
			for _, player in players do
				local humanoid, root = PlayerService.getAlive(player)
				if humanoid and root and (inPit(root.Position) or root.Position.Y < fallLimit) then
					humanoid.Health = 0
					wentDown(player)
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
