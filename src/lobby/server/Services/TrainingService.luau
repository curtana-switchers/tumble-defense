--!strict
-- The lobby's training yard (LobbyMap): a player standing in its TrainingYard zone holds their loadout weapon
-- (Common.WeaponService, swapped when the loadout changes; taken away on leaving) and the TRAINING attribute is set
-- on them, for the client's shoulder camera and attack input (TrainingController). The tagged TrainingDummy models
-- are what strikes hit: they never fall or move, every hit pops for all clients (TrainingHit, a crit marked by the
-- `showCrit` before it) and counts in the hitter's weapon readout (Common.WeaponReadout; RequestRangeReset clears
-- it); statuses last their duration (so combos and threads that need them work) but deal no damage over time, and
-- knocks only wobble them. Weapon threads and buffs don't exist here: none, x1. In Studio, a player's
-- DebugTrainingWeapon attribute (a weapon id, set on the server) is held instead of their loadout's, for tests.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local LoadoutService = require(script.Parent.LoadoutService)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local Types = require(ReplicatedStorage.Shared.Types)
local WeaponReadout = require(ServerScriptService.Common.WeaponReadout)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)
local WeaponService = require(ServerScriptService.Common.WeaponService)

-- Seconds between checks of who stands in the yard.
local CHECK_EVERY = 0.2

local TrainingService = {}

-- The Player attribute (boolean) set while they stand in the yard.
TrainingService.ATTR = "Training"

type Dummy = {
	model: Model,
	-- Its feet (a Body's position), its hit ball's radius.
	position: Vector3,
	radius: number,
	-- Server time each status on it ends.
	statuses: { [Types.StatusId]: number },
	-- `showCrit` came before the next hit.
	crit: boolean,
}

local dummies: { [Folder]: Dummy } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

-- `credit` = whose hit this is (a weapon's: its clients play its hit sound, WeaponSounds).
local function pop(
	dummy: Dummy,
	amount: number,
	element: Types.Element?,
	status: Types.StatusId?,
	knocked: boolean,
	credit: Types.Credit?
)
	local weapon = credit and Config.WEAPONS[credit.form] and credit.form
	local by = if weapon and credit then credit.userId else nil
	RemoteService.fireAllClients("TrainingHit", dummy.model, amount, element, dummy.crit, status, knocked, weapon, by)
end

local targets: WeaponService.Targets = {
	bodies = function(_time)
		local bodies = {}
		for instance, dummy in dummies do
			-- Full HP always: a dummy never falls.
			table.insert(
				bodies,
				{ instance = instance, position = dummy.position, radius = dummy.radius, hp = 1, maxHp = 1 }
			)
		end
		return bodies
	end,
	hit = function(instance, amount, element, _piercesArmor, credit)
		local dummy = dummies[instance]
		if dummy and amount > 0 then
			pop(dummy, amount, element, nil, false, credit)
			dummy.crit = false
			WeaponReadout.record(credit, amount)
		end
		return false
	end,
	applyStatus = function(instance, status, _credit)
		local dummy = dummies[instance]
		local stats = Config.STATUSES[status]
		if dummy and stats then
			dummy.statuses[status] = now() + stats.duration
			pop(dummy, 0, nil, status, false)
		end
	end,
	hasStatus = function(instance, status)
		local dummy = dummies[instance]
		return dummy ~= nil and now() < (dummy.statuses[status] or 0)
	end,
	isKnocked = function(_instance)
		return false
	end,
	showCrit = function(instance)
		local dummy = dummies[instance]
		if dummy then
			dummy.crit = true
		end
	end,
	showEcho = function(_instance) end,
	mark = function(_instance, _seconds) end,
	primeKillbox = function(_instance, _seconds, _bonus) end,
	interrupt = function(_instance)
		return false
	end,
	delayAttack = function(_instance) end,
	knock = function(instance, _velocity, _credit)
		local dummy = dummies[instance]
		if dummy then
			pop(dummy, 0, nil, nil, true)
		end
		return false
	end,
}

-- True when `position` is inside one of the yard's zones.
local function inYard(position: Vector3): boolean
	for _, zone in CollectionService:GetTagged("TrainingYard") do
		if zone:IsA("BasePart") then
			local offset = zone.CFrame:PointToObjectSpace(position)
			local half = zone.Size / 2
			if math.abs(offset.X) <= half.X and math.abs(offset.Y) <= half.Y and math.abs(offset.Z) <= half.Z then
				return true
			end
		end
	end
	return false
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

-- Hands out or takes back each player's weapon as they enter or leave the yard, and swaps it to their loadout's.
local function check()
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		local inside = root ~= nil and inYard(root.Position)
		local holding = WeaponService.weaponOf(player)
		if inside then
			local forced = if RunService:IsStudio()
				then WeaponRules.toWeapon(player:GetAttribute("DebugTrainingWeapon"))
				else nil
			local weapon = forced or LoadoutService.getWeapon(player)
			if not holding then
				WeaponService.add(player, weapon)
			elseif holding ~= weapon then
				WeaponService.equip(player, weapon)
			end
		elseif holding then
			WeaponService.remove(player)
		end
		player:SetAttribute(TrainingService.ATTR, inside)
	end
end

function TrainingService.start()
	for _, model in CollectionService:GetTagged("TrainingDummy") do
		local target = model:FindFirstChild("HitKey")
		local radius = model:GetAttribute(WeaponRules.RADIUS_ATTR)
		local body = if model:IsA("Model") then model.PrimaryPart else nil
		if model:IsA("Model") and target and target:IsA("Folder") and typeof(radius) == "number" and body then
			dummies[target] = {
				model = model,
				position = body.Position - Vector3.new(0, radius, 0),
				radius = radius,
				statuses = {},
				crit = false,
			}
		end
	end
	WeaponService.start({
		targets = targets,
		threads = function(_player, _weapon)
			return {}
		end,
		buff = function(_player, _kind)
			return 1
		end,
		position = function(player)
			local root = rootOf(player)
			return root and root.Position
		end,
	})
	RemoteService.listen("RequestRangeReset", {}, function(player)
		WeaponReadout.reset(player)
	end)
	Players.PlayerRemoving:Connect(WeaponService.remove)
	local waited = 0
	RunService.Heartbeat:Connect(function(dt)
		waited += dt
		if waited >= CHECK_EVERY then
			waited = 0
			check()
		end
	end)
end

return TrainingService
