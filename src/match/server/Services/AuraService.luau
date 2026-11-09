--!strict
-- The Support family (kind "Aura", DefenseService tags them): every Config.AURA_TICK each standing aura that isn't
-- switched off works on what is in its zone. Healing Flower heals players, War Banner buffs them (BuffService; the
-- strongest Flower and Banner in reach count, they don't stack), Mana Crystal cuts the cooldown of the traps and
-- towers in it ("ManaCrystal" defense modifier, ModifierRules.crystal; never other auras), and Bounty Board puts
-- Bounties on the first enemies near it each wave (its `bounties`, within Config.SUPPORT.bountyWaveCap for the team;
-- EnemyService.bounty, paid by MatchService). FiredAt, at most once per `cooldown`, tells clients to draw a pulse.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local BuffService = require(script.Parent.BuffService)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseRules = require(ReplicatedStorage.Shared.DefenseRules)
local DefenseService = require(script.Parent.DefenseService)
local EnemyService = require(script.Parent.EnemyService)
local ModifierRules = require(ReplicatedStorage.Shared.ModifierRules)
local PlayerService = require(script.Parent.PlayerService)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTR = BuildRules.ATTR
local AuraService = {}

-- Long enough to reach the next tick, so a buff never blinks off while its player stays in reach.
local BUFF_HOLD = Config.AURA_TICK * 2

local nextPulse: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
-- Bounties each Board has given this wave and the team's total.
local given: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local givenTotal = 0
local lastWave: number? = nil

local function pulse(defense: Model, stats: Types.DefenseStats, time: number)
	if time >= (nextPulse[defense] or 0) then
		nextPulse[defense] = time + stats.cooldown
		defense:SetAttribute(ATTR.FiredAt, time)
	end
end

type Hero = {
	player: Player,
	humanoid: Humanoid,
	position: Vector3,
	heal: number,
	speed: number,
	resist: number,
	damage: number,
}

local function heroes(): { Hero }
	local list = {}
	for _, player in Players:GetPlayers() do
		local humanoid, root = PlayerService.getAlive(player)
		if humanoid and root then
			table.insert(list, {
				player = player,
				humanoid = humanoid,
				position = root.Position,
				heal = 0,
				speed = 1,
				resist = 0,
				damage = 1,
			})
		end
	end
	return list
end

local function postBounties(defense: Model, stats: Types.DefenseStats, zone: Types.Zone, time: number)
	local most = stats.bounties or 0
	for _, enemy in EnemyService.snapshot() do
		local used = given[defense] or 0
		if used >= most or givenTotal >= Config.SUPPORT.bountyWaveCap then
			return
		end
		if
			DefenseRules.contains(zone, enemy.position, enemy.radius)
			and EnemyService.bounty(enemy.instance, stats.bountyCoins or 0)
		then
			given[defense] = used + 1
			givenTotal += 1
			pulse(defense, stats, time)
		end
	end
end

local function step(wave: number, time: number)
	if wave ~= lastWave then
		lastWave = wave
		table.clear(given)
		givenTotal = 0
	end
	local list = heroes()
	local crystals: { { zone: Types.Zone, cut: number, power: number? } } = {}
	local bodies = DefenseService.bodies()
	for _, body in bodies do
		local defense = body.instance
		local stats = if defense:HasTag("Aura") then DefenseService.statsOf(defense) else nil
		local zone = DefenseRules.readZone(defense:GetAttributes())
		if not stats or not zone or DefenseService.off(defense, time) then
			continue
		end
		if stats.cooldownCut then
			table.insert(crystals, { zone = zone, cut = stats.cooldownCut, power = stats.crystalPower })
		elseif stats.bounties then
			postBounties(defense, stats, zone, time)
		end
		for _, hero in list do
			if DefenseRules.touches(zone, hero.position, 0) then
				if stats.heal then
					hero.heal = math.max(hero.heal, stats.heal)
					if hero.humanoid.Health < hero.humanoid.MaxHealth then
						pulse(defense, stats, time)
					end
				end
				if stats.speedBuff then
					hero.speed = math.max(hero.speed, stats.speedBuff)
					pulse(defense, stats, time)
				end
				if stats.resistBuff then
					hero.resist = math.max(hero.resist, stats.resistBuff)
				end
				if stats.damageBuff then
					hero.damage = math.max(hero.damage, stats.damageBuff)
				end
			end
		end
	end
	for _, hero in list do
		if hero.heal > 0 then
			local humanoid = hero.humanoid
			humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + hero.heal * Config.AURA_TICK)
		end
		if hero.speed > 1 then
			BuffService.add(hero.player, "WarBannerSpeed", "Speed", hero.speed, BUFF_HOLD)
		end
		if hero.resist > 0 then
			BuffService.add(hero.player, "WarBannerResistance", "Resistance", hero.resist, BUFF_HOLD)
		end
		if hero.damage > 1 then
			BuffService.add(hero.player, "WarBannerDamage", "Damage", hero.damage, BUFF_HOLD)
		end
	end
	for _, body in bodies do
		local defense = body.instance
		if defense:HasTag("Trap") or defense:HasTag("Tower") then
			local cuts = {}
			local power = 1
			for _, crystal in crystals do
				if DefenseRules.touches(crystal.zone, body.cframe.Position, 0) then
					table.insert(cuts, crystal.cut)
					power = math.max(power, crystal.power or 1)
				end
			end
			DefenseService.modify(
				defense,
				"ManaCrystal",
				if #cuts > 0 then { cooldown = ModifierRules.crystal(cuts), power = power } else nil
			)
		end
	end
end

-- Starts the auras; `wave` gives the current wave (Bounties are counted per wave).
function AuraService.start(wave: () -> number)
	local nextTick = 0
	RunService.Heartbeat:Connect(function()
		local time = workspace:GetServerTimeNow()
		if time >= nextTick then
			nextTick = time + Config.AURA_TICK
			step(wave(), time)
		end
	end)
end

return AuraService
