--!strict
-- The Practice Yard (mode "Practice"; DESIGN: Practice Yard; PracticeMap, PracticeRules). Each player who arrives gets
-- the first free trap lane (their PracticeRules.ATTR.Lane, the lane's Owner on MatchState) and builds only inside it
-- (DefenseService.limitTo). The lane's reset button (a PracticeReset part's prompt; PracticeView shows it to the
-- owner only) removes everything they built and sends its goblins again (RangeService.restartLane); leaving does the
-- same and frees the lane for the next arrival. Touching the PracticeExit pad sends a player back to the lobby.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local DefenseService = require(script.Parent.DefenseService)
local MapService = require(script.Parent.MapService)
local PracticeRules = require(ReplicatedStorage.Shared.PracticeRules)
local RangeService = require(script.Parent.RangeService)
local Teleport = require(ServerScriptService.Common.Teleport)

local ATTR = PracticeRules.ATTR
local PROMPT_DISTANCE = 10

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

-- Clears lane `lane`: its owner's defenses gone, its goblins sent again.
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
	clearLane(lane, player.UserId)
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

	for _, button in MapService.getTagged(arena, "PracticeReset") do
		local lane = button:GetAttribute("Lane")
		if typeof(lane) ~= "number" then
			continue
		end
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "ResetPrompt"
		prompt.ActionText = "Reset lane"
		prompt.ObjectText = `Lane {lane}`
		prompt.HoldDuration = 0
		prompt.RequiresLineOfSight = false
		prompt.MaxActivationDistance = PROMPT_DISTANCE
		prompt.Parent = button
		prompt.Triggered:Connect(function(player)
			if owners[lane] == player then
				print(`[PracticeService] {player.Name} reset lane {lane}`)
				clearLane(lane, player.UserId)
			end
		end)
	end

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
