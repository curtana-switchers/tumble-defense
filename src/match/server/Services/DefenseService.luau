--!strict
-- Placing and selling defenses on the arena's grids (BuildRules), in the build phase only. Placing spends
-- coins (EconomyService); selling refunds part of what was spent, to the owner or, once they left, anyone.
-- Grids reach clients as ReplicatedStorage[BuildRules.FOLDER] attributes; placed defenses are Models in
-- Workspace[BuildRules.DEFENSES_FOLDER] with BuildRules.ATTR. Behavior arrives in 0.1.13.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseModel = require(ReplicatedStorage.Shared.DefenseModel)
local EconomyService = require(script.Parent.EconomyService)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Validate)

local ATTR = BuildRules.ATTR

local DefenseService = {}

local folder = Instance.new("Folder")
folder.Name = BuildRules.DEFENSES_FOLDER

local grids: { Types.Grid } = {}
-- Cell key -> the defense covering it.
local occupied: { [string]: Model } = {}

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function cellsOf(defense: Model): { string }
	local stats = Config.DEFENSES[defense:GetAttribute(ATTR.Defense) :: string]
	return BuildRules.cellKeys(
		defense:GetAttribute(ATTR.Grid) :: number,
		defense:GetAttribute(ATTR.X) :: number,
		defense:GetAttribute(ATTR.Z) :: number,
		stats.size
	)
end

-- Places `id` for `player` if it fits and they can pay. Returns the new defense, or nil.
function DefenseService.place(
	player: Player,
	id: Types.DefenseId,
	gridIndex: number,
	x: number,
	z: number,
	rotation: number
): Model?
	local stats = Config.DEFENSES[id]
	local root = rootOf(player)
	if not stats or not root then
		return nil
	end
	local problem =
		BuildRules.canPlace(grids, occupied, stats, gridIndex, x, z, EconomyService.get(player), root.Position)
	if problem or not EconomyService.spend(player, stats.cost) then
		return nil
	end
	local cframe, size = BuildRules.bodyOf(grids[gridIndex], stats, x, z, rotation)
	local defense = DefenseModel.build(stats, cframe, size)
	defense:SetAttribute(ATTR.Defense, id)
	defense:SetAttribute(ATTR.Owner, player.UserId)
	defense:SetAttribute(ATTR.Grid, gridIndex)
	defense:SetAttribute(ATTR.X, x)
	defense:SetAttribute(ATTR.Z, z)
	defense:SetAttribute(ATTR.Rotation, rotation)
	defense:SetAttribute(ATTR.Spent, stats.cost)
	for _, key in cellsOf(defense) do
		occupied[key] = defense
	end
	defense.Parent = folder
	return defense
end

-- Sells `defense` for `player` (its owner, or anyone once the owner left). True when sold.
function DefenseService.sell(player: Player, defense: Model): boolean
	if defense.Parent ~= folder then
		return false
	end
	local owner = defense:GetAttribute(ATTR.Owner)
	if owner ~= player.UserId and Players:GetPlayerByUserId(owner :: number) then
		return false
	end
	for _, key in cellsOf(defense) do
		occupied[key] = nil
	end
	EconomyService.give(player, BuildRules.refund(defense:GetAttribute(ATTR.Spent) :: number))
	defense:Destroy()
	return true
end

-- Removes every defense (the match ended).
function DefenseService.clear()
	table.clear(occupied)
	folder:ClearAllChildren()
end

-- Uses `arenaGrids` for placement. `canBuild(player)` says whether that player may build right now (build
-- phase, in the match). Call once.
function DefenseService.start(arenaGrids: { Types.Grid }, canBuild: (player: Player) -> boolean)
	grids = arenaGrids
	local state = Instance.new("Folder")
	state.Name = BuildRules.FOLDER
	for index, grid in grids do
		state:SetAttribute(BuildRules.gridAttr(index), grid.cframe)
		state:SetAttribute(BuildRules.gridSizeAttr(index), grid.size)
	end
	state.Parent = ReplicatedStorage
	folder.Parent = workspace

	RemoteService.listen("RequestPlaceDefense", {
		Validate.oneOf(BuildRules.IDS),
		Validate.integer(1, BuildRules.MAX_GRIDS),
		Validate.integer(0, BuildRules.MAX_CELLS),
		Validate.integer(0, BuildRules.MAX_CELLS),
		Validate.integer(0, 3),
	}, function(player, id, gridIndex, x, z, rotation)
		if canBuild(player) then
			DefenseService.place(
				player,
				id :: string,
				gridIndex :: number,
				x :: number,
				z :: number,
				rotation :: number
			)
		end
	end)

	RemoteService.listen("RequestSellDefense", { Validate.instance("Model", folder) }, function(player, defense)
		if canBuild(player) then
			DefenseService.sell(player, defense :: Model)
		end
	end)
end

return DefenseService
