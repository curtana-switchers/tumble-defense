--!strict
-- The Practice Yard (mode "Practice"; DESIGN: Practice Yard; PracticeMap, PracticeRules). Each player who arrives gets
-- the first free trap lane (their PracticeRules.ATTR.Lane, the lane's Owner on MatchState) and builds only inside it
-- (DefenseService.limitTo). The post by its mouth (a PracticeReset part; PracticeMenu puts a prompt on the owner's
-- only, client side) opens the lane menu: RequestPracticeReset removes everything they built and sends its enemies
-- again (RangeService.restartLane), RequestPracticeEnemies sets what walks it (a Config.PRACTICE kind their Codex has
-- found, in a pack, or nothing: PracticeRules.NONE; refused when the lanes together would keep more than Config.PRACTICE.maxEnemies out, and lane
-- spawns wait at that cap: RangeService.capEnemies). Leaving clears the lane, puts its enemies back to the default and
-- frees it for the next arrival. RequestPracticePrivate makes the lane private (user 2026-11-13: no one else's weapon
-- touches its enemies, `canHit`; its Private attribute) or shared again (the default; leaving makes it shared). Touching the PracticeExit pad sends a player back to the lobby. The weapon dummies
-- (the map's Still lanes, in alcoves) face the nearest player within FACE_RANGE, else the spawn (EnemyRules.ATTR.FaceAt;
-- user 2026-11-13); the button in front of each (a PracticeDummyButton's prompt, anyone's) turns it to the next of
-- Config.PRACTICE.kinds (the boss dummy's PracticeBossButton, of Config.PRACTICE.bosses), then rests Config.PRACTICE.dummyCooldown seconds (its prompt off meanwhile).
-- The lane menu's THREADS tab (user 2026-11-17) sets a player's threads and Boons through the run's perk path
-- (PerkService.openThreads: RequestRangePerk, RequestClearPerks), only those their Codex has found; they last until
-- the player leaves the yard, and nothing here counts.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Codex = require(ServerScriptService.Common.Codex)
local CodexRules = require(ReplicatedStorage.Shared.CodexRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseService = require(script.Parent.DefenseService)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local EnemyService = require(script.Parent.EnemyService)
local MapService = require(script.Parent.MapService)
local PerkService = require(script.Parent.PerkService)
local PracticeRules = require(ReplicatedStorage.Shared.PracticeRules)
local RangeRules = require(ReplicatedStorage.Shared.RangeRules)
local RangeService = require(script.Parent.RangeService)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local Teleport = require(ServerScriptService.Common.Teleport)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Validate)

local ATTR = PracticeRules.ATTR
-- The weapon dummies turn to the nearest player this close (studs), checked every FACE_EVERY seconds.
local FACE_RANGE = 48
local FACE_EVERY = 0.2

local PracticeService = {}

local state: Folder
-- Lane number to its owner.
local owners: { [number]: Player } = {}
local laneCount = 0
-- Players on their way back to the lobby (the exit pad fires on every touch).
local leaving: { [Player]: true } = {}

local function laneOf(player: Player): number?
	for lane, owner in owners do
		if owner == player then
			return lane
		end
	end
	return nil
end

-- Whether `player`'s weapon may touch enemy `instance`: always, unless it walks a private lane someone else owns.
function PracticeService.canHit(player: Player, instance: Folder): boolean
	local lane = EnemyService.spawnIndexOf(instance)
	if not lane or not state or state:GetAttribute(PracticeRules.laneAttr(lane, "Private")) ~= true then
		return true
	end
	return owners[lane] == player
end

local function setOwner(lane: number, player: Player?)
	if player then
		owners[lane] = player
	else
		owners[lane] = nil
	end
	state:SetAttribute(PracticeRules.laneAttr(lane, "Owner"), if player then player.UserId else nil)
end

-- Sets what walks lane `lane` and publishes it (and the server's planned total).
local function setEnemies(lane: number, spec: PracticeRules.Spec)
	if spec.kind == PracticeRules.NONE then
		RangeService.emptyLane(lane)
		PracticeRules.write(state, lane, spec)
		state:SetAttribute(ATTR.Planned, RangeService.planned())
		return
	end
	RangeService.setLane(
		lane,
		spec.kind :: Types.EnemyKind,
		spec.pack,
		Config.PRACTICE.armor[spec.armor].pieces,
		if spec.aura ~= "" then spec.aura :: Types.AuraId else nil,
		spec.elite
	)
	PracticeRules.write(state, lane, spec)
	state:SetAttribute(ATTR.Planned, RangeService.planned())
end

-- The lane's enemies as it starts.
local function setDefault(lane: number)
	setEnemies(lane, PracticeRules.default())
end

-- Whether `player` may send `kind`: the lane's first kind always, the rest once their Codex has found them.
local function mayUse(player: Player, kind: string): boolean
	if kind == PracticeRules.NONE or kind == Config.PRACTICE.kinds[1] then
		return true
	end
	local key = CodexRules.enemyKey(kind)
	return key ~= nil and Codex.has(player, key)
end

-- Clears lane `lane`: its owner's defenses gone, its enemies sent again.
local function clearLane(lane: number, userId: number)
	DefenseService.removeOwned(userId)
	RangeService.restartLane(lane)
end

local function assign(player: Player)
	if laneOf(player) then
		return
	end
	for lane = 1, laneCount do
		if not owners[lane] then
			setOwner(lane, player)
			player:SetAttribute(ATTR.Lane, lane)
			print(`[PracticeService] {player.Name} has lane {lane}`)
			return
		end
	end
	warn(`[PracticeService] every lane is taken; {player.Name} has none`)
end

local function release(player: Player)
	leaving[player] = nil
	local lane = laneOf(player)
	if not lane then
		return
	end
	setOwner(lane, nil)
	state:SetAttribute(PracticeRules.laneAttr(lane, "Private"), nil)
	DefenseService.removeOwned(player.UserId)
	setDefault(lane)
	-- Someone who arrived to full lanes takes the free one.
	for _, other in Players:GetPlayers() do
		if other ~= player and not laneOf(other) then
			assign(other)
			if laneOf(other) then
				break
			end
		end
	end
end

-- Runs the yard's lanes on `arena` (PracticeMap). Call once, after DefenseService and RangeService start.
function PracticeService.start(stateFolder: Folder, arena: Model)
	state = stateFolder
	state:SetAttribute(ATTR.Practice, true)
	for _, box in MapService.getTagged(arena, "PracticeLane") do
		local lane = box:GetAttribute("Lane")
		if typeof(lane) == "number" then
			state:SetAttribute(PracticeRules.laneAttr(lane, "Box"), box.CFrame)
			state:SetAttribute(PracticeRules.laneAttr(lane, "Size"), box.Size)
			laneCount = math.max(laneCount, lane)
		end
	end
	DefenseService.limitTo(function(player)
		return PracticeRules.area(state, player)
	end)
	PerkService.openThreads(function()
		return true
	end, function(player, perk)
		local key = CodexRules.threadKey(perk)
		return key ~= nil and Codex.has(player, key)
	end)
	RangeService.capEnemies(Config.PRACTICE.maxEnemies)
	EnemyService.capSplits(Config.PRACTICE.maxEnemies)
	for lane = 1, laneCount do
		setDefault(lane)
	end
	RemoteService.listen("RequestPracticePrivate", { Validate.boolean() }, function(player, private)
		local lane = laneOf(player)
		if lane then
			state:SetAttribute(PracticeRules.laneAttr(lane, "Private"), if private then true else nil)
			print(`[PracticeService] {player.Name} made lane {lane} {if private then "private" else "shared"}`)
		end
	end)
	RemoteService.listen("RequestPracticeReset", {}, function(player)
		local lane = laneOf(player)
		if lane then
			print(`[PracticeService] {player.Name} reset lane {lane}`)
			clearLane(lane, player.UserId)
		end
	end)
	local kindIds = table.clone(Config.PRACTICE.kinds)
	table.insert(kindIds, PracticeRules.NONE)
	RemoteService.listen("RequestPracticeEnemies", {
		Validate.oneOf(kindIds),
		Validate.integer(1, Config.PRACTICE.maxEnemies),
		Validate.integer(1, #Config.PRACTICE.armor),
		Validate.oneOf(Config.PRACTICE.auras),
		Validate.boolean(),
	}, function(player, kind, pack, armor, aura, elite)
		local lane = laneOf(player)
		local spec: PracticeRules.Spec = {
			kind = kind :: string,
			pack = pack :: number,
			armor = armor :: number,
			aura = aura :: string,
			elite = elite :: boolean,
		}
		if not lane or not PracticeRules.valid(spec) or not mayUse(player, spec.kind) then
			return
		end
		if not PracticeRules.fits(RangeService.planned(), RangeService.packOf(lane), PracticeRules.walking(spec)) then
			return
		end
		setEnemies(lane, spec)
		local dummy = state:GetAttribute(RangeRules.laneAttr(lane, "Dummy"))
		print(`[PracticeService] {player.Name} set lane {lane}: {dummy or "no enemies"}`)
	end)

	for _, pad in MapService.getTagged(arena, "PracticeExit") do
		pad.Touched:Connect(function(hit)
			local character = hit.Parent
			local player = if character and character:IsA("Model")
				then Players:GetPlayerFromCharacter(character)
				else nil
			if not player or leaving[player] then
				return
			end
			leaving[player] = true
			player:SetAttribute(ATTR.Leaving, true)
			print(`[PracticeService] {player.Name} took the elevator back to the lobby`)
			task.spawn(function()
				if not Teleport.toLobby({ player }) then
					-- Studio, or a failed call: they may try again after stepping off.
					task.wait(3)
					leaving[player] = nil
					if player.Parent then
						player:SetAttribute(ATTR.Leaving, nil)
					end
				end
			end)
		end)
	end

	-- A dummy's button (anyone's): turns it to the next of `count` choices (`name`d on the prompt, `apply`d to the
	-- lane), starting from `first`, then rests Config.PRACTICE.dummyCooldown with its prompt off.
	local function cycler(
		button: BasePart,
		count: number,
		first: number,
		name: (index: number) -> string,
		apply: (index: number) -> ()
	)
		local at = first
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "DummyPrompt"
		prompt.ActionText = "Next enemy"
		prompt.HoldDuration = 0
		prompt.RequiresLineOfSight = false
		prompt.MaxActivationDistance = 10
		prompt.ObjectText = name(at % count + 1)
		prompt.Parent = button
		prompt.Triggered:Connect(function(player)
			if not prompt.Enabled then
				return
			end
			at = at % count + 1
			apply(at)
			print(`[PracticeService] {player.Name} turned {button.Name} to {name(at)}`)
			prompt.Enabled = false
			task.delay(Config.PRACTICE.dummyCooldown, function()
				prompt.ObjectText = name(at % count + 1)
				prompt.Enabled = true
			end)
		end)
	end
	-- The weapon dummies' buttons: the next enemy kind.
	local kinds = Config.PRACTICE.kinds
	for _, button in MapService.getTagged(arena, "PracticeDummyButton") do
		local lane = button:GetAttribute("Lane")
		local first = button:GetAttribute("Kind")
		if typeof(lane) == "number" then
			cycler(button, #kinds, if typeof(first) == "string" then table.find(kinds, first) or 1 else 1, function(i)
				return CodexRules.ENEMIES[kinds[i]].name
			end, function(i)
				RangeService.setLane(lane, kinds[i] :: Types.EnemyKind, 1, {}, nil, false)
			end)
		end
	end
	-- The boss dummy's button: the next boss, Mini then Full.
	local bosses = Config.PRACTICE.bosses
	for _, button in MapService.getTagged(arena, "PracticeBossButton") do
		local lane = button:GetAttribute("Lane")
		local first = button:GetAttribute("Index")
		if typeof(lane) == "number" then
			cycler(button, #bosses, if typeof(first) == "number" then first else 1, function(i)
				return RangeRules.bossName(bosses[i].kind, bosses[i].size)
			end, function(i)
				RangeService.setBoss(lane, bosses[i].kind :: Types.EnemyKind, bosses[i].size)
			end)
		end
	end

	-- The weapon dummies face the nearest player, else the spawn.
	local spawnPoints = MapService.getTagged(arena, "PlayerSpawn")
	local idle = if spawnPoints[1] then spawnPoints[1].Position else Vector3.zero
	task.spawn(function()
		while true do
			task.wait(FACE_EVERY)
			local roots = {}
			for _, player in Players:GetPlayers() do
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") then
					table.insert(roots, root.Position)
				end
			end
			for _, dummy in RangeService.stillDummies() do
				local from = EnemyService.getPosition(dummy) or idle
				local target, best = idle, FACE_RANGE
				for _, root in roots do
					local gap = (root - from) * Vector3.new(1, 0, 1)
					if gap.Magnitude < best then
						target, best = root, gap.Magnitude
					end
				end
				local shown = dummy:GetAttribute(EnemyRules.ATTR.FaceAt)
				if typeof(shown) ~= "Vector3" or (shown - target).Magnitude > 1 then
					dummy:SetAttribute(EnemyRules.ATTR.FaceAt, Vector3.new(target.X, 0, target.Z))
				end
			end
		end
	end)

	Players.PlayerAdded:Connect(assign)
	Players.PlayerRemoving:Connect(release)
	for _, player in Players:GetPlayers() do
		assign(player)
	end
end

return PracticeService
