--!strict
-- The Practice Yard (mode "Practice"; DESIGN: Practice Yard; PracticeMap, PracticeRules). Each player who arrives gets
-- the first free trap lane (their PracticeRules.ATTR.Lane, the lane's Owner on MatchState) and builds only inside it
-- (DefenseService.limitTo). The post by its mouth (a PracticeReset part; PracticeMenu puts a prompt on the owner's
-- only, client side) opens the lane menu: RequestPracticeReset removes everything they built and sends its enemies
-- again (RangeService.restartLane), RequestPracticeEnemies sets what walks it (a Config.PRACTICE kind their Codex has
-- found, in a pack; refused when the lanes together would keep more than Config.PRACTICE.maxEnemies out, and lane
-- spawns wait at that cap: RangeService.capEnemies). Leaving clears the lane, puts its enemies back to the default and
-- frees it for the next arrival. Touching the PracticeExit pad sends a player back to the lobby.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Codex = require(ServerScriptService.Common.Codex)
local CodexRules = require(ReplicatedStorage.Shared.CodexRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseService = require(script.Parent.DefenseService)
local MapService = require(script.Parent.MapService)
local PracticeRules = require(ReplicatedStorage.Shared.PracticeRules)
local RangeService = require(script.Parent.RangeService)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local Teleport = require(ServerScriptService.Common.Teleport)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Validate)

local ATTR = PracticeRules.ATTR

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

local function setOwner(lane: number, player: Player?)
	if player then
		owners[lane] = player
	else
		owners[lane] = nil
	end
	state:SetAttribute(PracticeRules.laneAttr(lane, "Owner"), if player then player.UserId else nil)
end

-- Sets what walks lane `lane` and publishes it (and the server's planned total).
local function setEnemies(lane: number, kind: Types.EnemyKind, pack: number)
	RangeService.setLane(lane, kind, pack)
	state:SetAttribute(PracticeRules.laneAttr(lane, "Kind"), kind)
	state:SetAttribute(PracticeRules.laneAttr(lane, "Pack"), pack)
	state:SetAttribute(ATTR.Planned, RangeService.planned())
end

-- The lane's enemies as it starts.
local function setDefault(lane: number)
	setEnemies(lane, Config.PRACTICE.kinds[1] :: Types.EnemyKind, Config.PRACTICE.pack)
end

-- Whether `player` may send `kind`: the lane's first kind always, the rest once their Codex has found them.
local function mayUse(player: Player, kind: string): boolean
	local key = CodexRules.enemyKey(kind)
	return kind == Config.PRACTICE.kinds[1] or key ~= nil and Codex.has(player, key)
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
	RangeService.capEnemies(Config.PRACTICE.maxEnemies)
	for lane = 1, laneCount do
		setDefault(lane)
	end
	RemoteService.listen("RequestPracticeReset", {}, function(player)
		local lane = laneOf(player)
		if lane then
			print(`[PracticeService] {player.Name} reset lane {lane}`)
			clearLane(lane, player.UserId)
		end
	end)
	RemoteService.listen(
		"RequestPracticeEnemies",
		{ Validate.oneOf(Config.PRACTICE.kinds), Validate.integer(1, Config.PRACTICE.maxEnemies) },
		function(player, kind, pack)
			local lane = laneOf(player)
			if not lane or not PracticeRules.isPack(pack) or not mayUse(player, kind :: string) then
				return
			end
			if not PracticeRules.fits(RangeService.planned(), RangeService.packOf(lane), pack :: number) then
				return
			end
			print(`[PracticeService] {player.Name} sends {pack} x {kind} down lane {lane}`)
			setEnemies(lane, kind :: Types.EnemyKind, pack :: number)
		end
	)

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
			print(`[PracticeService] {player.Name} took the stairs back to the lobby`)
			task.spawn(function()
				if not Teleport.toLobby({ player }) then
					-- Studio, or a failed call: they may try again after stepping off.
					task.wait(3)
					leaving[player] = nil
				end
			end)
		end)
	end

	Players.PlayerAdded:Connect(assign)
	Players.PlayerRemoving:Connect(release)
	for _, player in Players:GetPlayers() do
		assign(player)
	end
end

return PracticeService
