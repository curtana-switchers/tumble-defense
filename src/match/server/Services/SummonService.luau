--!strict
-- The Summoning family (kind "Summon", DefenseService tags them). A Gnome Hut sends out its Contract's gnomes every
-- `cooldown` while enemies are about (at most one batch per Hut, Config.SUMMON.playerCap per Hut owner, the Hut
-- that has waited longest first, so no Hut keeps the others' gnomes in); they are plain
-- data here, drawn by clients from attributes (SummonRules). A gnome stays near its Hut's zone, ends after
-- `gnomeLife` seconds, at 0 HP or with its Hut. A Hut's owner picks the Contract once (RequestSetContract, the
-- ContractCard), or it becomes Brawlers after Config.SUMMON.contractWait. Gnomes and Decoy Dummies are Lures to the
-- enemies (EnemyService.setLures), so they can be attacked; bosses only stop for them briefly.
-- In Studio, the Workspace attribute TestGnomeCap (number) replaces playerCap, so one tester can field a full
-- party's gnomes (tests/PerfStress.luau).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseModel = require(ReplicatedStorage.Shared.DefenseModel)
local DefenseRules = require(ReplicatedStorage.Shared.DefenseRules)
local DefenseService = require(script.Parent.DefenseService)
local EnemyService = require(script.Parent.EnemyService)
local MatchClock = require(ReplicatedStorage.Shared.MatchClock)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local RouteService = require(script.Parent.RouteService)
local SummonRules = require(ReplicatedStorage.Shared.SummonRules)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Validate)

local ATTR = BuildRules.ATTR
local GNOME = SummonRules.ATTR
local SUMMON = Config.SUMMON
local SummonService = {}

-- How high over a gnome's feet its body is, for sight and for what hits it; and the biggest floor step it takes.
local WAIST = Vector3.new(0, 1.5, 0)
local MAX_STEP = 3

type Gnome = {
	instance: Folder,
	hut: Model,
	kind: Types.ContractId,
	contract: Types.ContractStats,
	zone: Types.Zone,
	credit: Types.Credit,
	damage: number,
	home: Vector3,
	position: Vector3,
	hp: number,
	maxHp: number,
	-- Lucky Charm on it: the share of damage it is spared until `wardUntil`.
	ward: number,
	wardUntil: number,
	endsAt: number,
	nextAttackAt: number,
	turn: number,
	lure: Types.Lure,
	-- Threads on its Hut (Types.DefenseStats): armor share, damage per nearby gnome, a status, a blast when it falls.
	armor: number,
	aura: number,
	status: Types.StatusId?,
	blast: Types.PerkDeathBlast?,
	-- Contract threads: a Jinxer's blessing, a Slingshot's shatter and sharp pebbles (each nil on other contracts).
	charm: Types.PerkCharm?,
	scatter: Types.PerkScatter?,
	crit: Types.PerkNth?,
}

-- A Hut ready to send a batch this step.
type Ready = { body: Types.DefenseBody, stats: Types.DefenseStats, contractId: Types.ContractId, zone: Types.Zone }

local folder = Instance.new("Folder")
folder.Name = SummonRules.FOLDER
local gnomes: { [Folder]: Gnome } = {}
local lures: { Types.Lure } = {}
local decoys: { [Model]: Types.Lure } = setmetatable({}, { __mode = "k" }) :: any
local nextSpawn: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local placedAt: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local nextPulse: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

-- Sets a Hut's Contract, its roof taking that contract's colour.
local function setContract(hut: Model, contractId: Types.ContractId)
	hut:SetAttribute(ATTR.Contract, contractId)
	DefenseModel.tintHut(hut, Config.CONTRACTS[contractId].color)
end

local function blastAt(position: Vector3, blast: Types.PerkDeathBlast, damage: number, credit: Types.Credit)
	local count = 0
	for _, enemy in EnemyService.snapshot() do
		local offset = enemy.position - position
		local gap = Vector3.new(offset.X, 0, offset.Z).Magnitude - enemy.radius
		if gap <= blast.radius and count < Config.THREAD_BLAST_MAX then
			count += 1
			EnemyService.hit(enemy.instance, damage, "Physical", nil, credit)
		end
	end
end

local function remove(gnome: Gnome)
	gnome.lure.dead = true
	gnomes[gnome.instance] = nil
	gnome.instance:Destroy()
end

local function spawnBatch(
	hut: Model,
	body: Types.DefenseBody,
	stats: Types.DefenseStats,
	contractId: Types.ContractId,
	zone: Types.Zone,
	time: number
)
	local contract = Config.CONTRACTS[contractId]
	local hp = (stats.gnomeHp or 1) * contract.hp
	local center = body.cframe.Position
	local count = contract.count + (stats.gnomeExtra or 0)
	for index = 1, count do
		local spot = SummonRules.spot(center, index, count, body.size.X / 2 + SUMMON.spawnGap)
		local at = Vector3.new(spot.X, RouteService.groundAt(spot), spot.Z)
		local instance = Instance.new("Folder")
		instance.Name = contractId
		instance:SetAttribute(GNOME.Contract, contractId)
		instance:SetAttribute(GNOME.Position, at)
		instance:SetAttribute(GNOME.Hp, hp)
		instance:SetAttribute(GNOME.MaxHp, hp)
		if (stats.gnomeArmor or 0) > 0 then
			instance:SetAttribute(GNOME.Armor, stats.gnomeArmor)
		end
		if (stats.gnomeAura or 0) > 0 then
			instance:SetAttribute(GNOME.Beat, 0)
		end
		local charm = if contractId == "Jinxer" then stats.gnomeCharm else nil
		local scatter = if contractId == "Slingshot" then stats.gnomeScatter else nil
		if charm then
			instance:SetAttribute(GNOME.CharmRadius, charm.radius)
		end
		if scatter then
			instance:SetAttribute(GNOME.Scatter, scatter.radius)
		end
		local gnome: Gnome
		local lure: Types.Lure = {
			position = at + WAIST,
			radius = SUMMON.gnomeRadius,
			decoy = false,
			stops = contract.stops,
			dead = false,
			hit = function(damage: number)
				if gnome.lure.dead then
					return
				end
				local ward = if MatchClock.now() < gnome.wardUntil then gnome.ward else 0
				gnome.hp -= math.max(damage - SUMMON.block, math.min(damage, SUMMON.blockFloor)) * (1 - gnome.armor) * (1 - ward)
				instance:SetAttribute(GNOME.Hp, math.max(gnome.hp, 0))
				if gnome.hp <= 0 then
					local blast = gnome.blast
					if blast then
						RemoteService.fireAllClients("ThreadBlast", gnome.position, blast.radius, "Heavy")
						blastAt(gnome.position, blast, gnome.damage * blast.damage, gnome.credit)
					end
					remove(gnome)
				end
			end,
		}
		gnome = {
			instance = instance,
			hut = hut,
			kind = contractId,
			contract = contract,
			zone = zone,
			credit = DefenseService.credit(hut),
			damage = stats.damage * contract.damage,
			home = at,
			position = at,
			hp = hp,
			maxHp = hp,
			ward = 0,
			wardUntil = 0,
			endsAt = time + (stats.gnomeLife or 0),
			nextAttackAt = time + contract.interval / 2,
			turn = 0,
			lure = lure,
			armor = stats.gnomeArmor or 0,
			aura = stats.gnomeAura or 0,
			status = stats.gnomeStatus,
			blast = stats.gnomeBlast,
			charm = charm,
			scatter = scatter,
			crit = if contractId == "Slingshot" then stats.gnomeCrit else nil,
		}
		gnomes[instance] = gnome
		instance:AddTag(SummonRules.TAG)
		instance.Parent = folder
	end
	hut:SetAttribute(ATTR.FiredAt, time)
end

-- Walks a gnome toward `to`, unless something is in the way or the floor there is out of its step.
local function walk(gnome: Gnome, to: Vector3, stopAt: number)
	local step = SummonRules.step(gnome.position, to, SUMMON.speed * SUMMON.tick, stopAt)
	if step == gnome.position then
		return
	end
	local ground = RouteService.groundAt(step + Vector3.new(0, MAX_STEP, 0))
	local moved = Vector3.new(step.X, ground, step.Z)
	if
		math.abs(ground - gnome.position.Y) <= MAX_STEP and EnemyService.inSight(gnome.position + WAIST, moved + WAIST)
	then
		gnome.position = moved
		gnome.lure.position = moved + WAIST
		gnome.instance:SetAttribute(GNOME.Position, moved)
	end
end

local function statusOf(gnome: Gnome): Types.StatusId?
	local statuses = gnome.contract.statuses
	return if statuses then statuses[gnome.turn % #statuses + 1] else nil
end

-- The nearest grounded enemy in its Hut's zone. A caster prefers one without the status it would give.
local function targetOf(gnome: Gnome): (EnemyService.EnemyBody?, number)
	local status = statusOf(gnome)
	local best: EnemyService.EnemyBody?, bestScore, bestGap = nil, math.huge, math.huge
	for _, enemy in EnemyService.snapshot() do
		if not enemy.flying and DefenseRules.contains(gnome.zone, enemy.position, enemy.radius) then
			local offset = enemy.position - gnome.position
			local gap = Vector3.new(offset.X, 0, offset.Z).Magnitude - enemy.radius
			local score = gap
				+ (if status and EnemyService.hasStatus(enemy.instance, status) then SUMMON.jinxedAfter else 0)
			if score < bestScore then
				best, bestScore, bestGap = enemy, score, gap
			end
		end
	end
	return best, bestGap
end

-- War Drums: how many other gnomes are close enough to boost it (at most 4).
local function nearCount(gnome: Gnome): number
	local near = 0
	for _, other in gnomes do
		if other ~= gnome and (other.position - gnome.position).Magnitude <= Config.THREAD_GNOME_AURA_RADIUS then
			near += 1
		end
	end
	return math.min(near, 4)
end

-- Lucky Charm: blesses every gnome within the charm's reach of a Jinxer, itself too.
local function bless(jinxer: Gnome, charm: Types.PerkCharm, time: number)
	for _, gnome in gnomes do
		if not gnome.lure.dead and (gnome.position - jinxer.position).Magnitude <= charm.radius then
			gnome.hp = math.min(gnome.hp + gnome.maxHp * charm.heal, gnome.maxHp)
			gnome.ward = math.max(if time < gnome.wardUntil then gnome.ward else 0, charm.ward)
			gnome.wardUntil = time + charm.time
			gnome.instance:SetAttribute(GNOME.Hp, gnome.hp)
			gnome.instance:SetAttribute(GNOME.CharmUntil, gnome.wardUntil)
		end
	end
	jinxer.instance:SetAttribute(GNOME.CharmAt, time)
end

-- Scatter Shot: the pebble's shards hit up to `scatter.count` other enemies near the one it hit.
local function scatterFrom(gnome: Gnome, scatter: Types.PerkScatter, target: Folder, at: Vector3, damage: number)
	local near: { { enemy: EnemyService.EnemyBody, gap: number } } = {}
	for _, enemy in EnemyService.snapshot() do
		local offset = enemy.position - at
		local gap = Vector3.new(offset.X, 0, offset.Z).Magnitude - enemy.radius
		if enemy.instance ~= target and not enemy.flying and gap <= scatter.radius then
			table.insert(near, { enemy = enemy, gap = gap })
		end
	end
	table.sort(near, function(a, b)
		return a.gap < b.gap
	end)
	for i = 1, math.min(#near, scatter.count) do
		EnemyService.hit(near[i].enemy.instance, damage * scatter.damage, "Physical", nil, gnome.credit)
	end
end

-- Brawlers: knocks back the nearest grounded, non-boss enemies in its reach, away from it.
local function bonkAround(
	gnome: Gnome,
	bonk: { every: number, speed: number, lift: number, most: number },
	reach: number,
	time: number
)
	local near: { { enemy: EnemyService.EnemyBody, gap: number } } = {}
	for _, enemy in EnemyService.snapshot() do
		local offset = enemy.position - gnome.position
		local gap = Vector3.new(offset.X, 0, offset.Z).Magnitude - enemy.radius
		if not enemy.flying and not enemy.tags["Boss" :: Types.EnemyTag] and gap <= reach then
			table.insert(near, { enemy = enemy, gap = gap })
		end
	end
	table.sort(near, function(a, b)
		return a.gap < b.gap
	end)
	for i = 1, math.min(#near, bonk.most) do
		local enemy = near[i].enemy
		local offset = enemy.position - gnome.position
		local flat = Vector3.new(offset.X, 0, offset.Z)
		local away = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis
		EnemyService.knock(enemy.instance, away * bonk.speed + Vector3.new(0, bonk.lift, 0), gnome.credit)
	end
	gnome.instance:SetAttribute(GNOME.BonkAt, time)
end

local function act(gnome: Gnome, time: number)
	local contract = gnome.contract
	local enemy, gap = targetOf(gnome)
	if not enemy then
		if contract.walks then
			walk(gnome, gnome.home, 0.5)
		end
		return
	end
	local reach = contract.reach
	if contract.walks and reach and gap > reach then
		walk(gnome, enemy.position, enemy.radius + reach * 0.7)
		return
	end
	if
		time < gnome.nextAttackAt
		or (reach and gap > reach)
		or not EnemyService.inSight(gnome.position + WAIST, enemy.position)
	then
		return
	end
	gnome.nextAttackAt = time + contract.interval
	local status = statusOf(gnome)
	gnome.turn += 1
	-- War Drums: more damage per other gnome close by.
	local damage = gnome.damage
	if gnome.aura > 0 then
		damage *= 1 + gnome.aura * nearCount(gnome)
	end
	-- Sharp Stones: every Nth pebble hits harder, through armor.
	local crit = gnome.crit
	local sharp = crit ~= nil and gnome.turn % crit.count == 0
	if crit and sharp then
		gnome.instance:SetAttribute(GNOME.CritAt, time)
	end
	gnome.instance:SetAttribute(GNOME.AimAt, enemy.position)
	gnome.instance:SetAttribute(GNOME.AttackAt, time)
	local hitDamage = if crit and sharp then damage * crit.damage else damage
	local scatter = gnome.scatter
	if scatter then
		scatterFrom(gnome, scatter, enemy.instance, enemy.position, damage)
	end
	if gnome.charm then
		bless(gnome, gnome.charm, time)
	end
	if not EnemyService.hit(enemy.instance, hitDamage, "Physical", if sharp then true else nil, gnome.credit) then
		if status then
			EnemyService.applyStatus(enemy.instance, status, gnome.credit)
		end
		if gnome.status then
			EnemyService.applyStatus(enemy.instance, gnome.status, gnome.credit)
		end
	end
	local bonk = contract.bonk
	if bonk and reach and gnome.turn % bonk.every == 0 then
		bonkAround(gnome, bonk, reach, time)
	end
end

local function step(time: number)
	-- Gnomes first: the batches below count only those still out, per Hut and per Hut owner.
	local perHut: { [Model]: number } = {}
	local perOwner: { [any]: number } = {}
	for _, gnome in gnomes do
		if time >= gnome.endsAt or not gnome.hut.Parent then
			remove(gnome)
		else
			act(gnome, time)
			if not gnome.lure.dead then
				perHut[gnome.hut] = (perHut[gnome.hut] or 0) + 1
				local owner = gnome.hut:GetAttribute(ATTR.Owner) or 0
				perOwner[owner] = (perOwner[owner] or 0) + 1
			end
		end
	end
	-- Huts ready to send a batch, sent below the one that has waited longest first.
	local ready: { Ready } = {}
	table.clear(lures)
	for _, gnome in gnomes do
		table.insert(lures, gnome.lure)
		if gnome.aura > 0 then
			gnome.instance:SetAttribute(GNOME.Beat, nearCount(gnome))
		end
	end
	for _, lure in decoys do
		lure.dead = true
	end
	local active = EnemyService.count() > 0
	for _, body in DefenseService.bodies() do
		local defense = body.instance
		local stats = if defense:HasTag("Summon") then DefenseService.statsOf(defense) else nil
		if stats and stats.decoy then
			local lure = decoys[defense]
			if not lure then
				lure = {
					position = body.cframe.Position,
					radius = body.size.X / 2,
					decoy = true,
					stops = true,
					dead = false,
					hit = function(damage: number)
						local was = DefenseService.off(defense, MatchClock.now())
						DefenseService.attacked(defense, damage)
						-- Boom Dummy: it broke with this blow.
						local current = DefenseService.statsOf(defense)
						local blast = current and current.decoyBlast
						if blast and not was and DefenseService.off(defense, MatchClock.now()) then
							defense:SetAttribute(ATTR.BlastRadius, blast.radius)
							defense:SetAttribute(ATTR.BlastAt, MatchClock.now())
							blastAt(body.cframe.Position, blast, blast.damage, DefenseService.credit(defense))
						end
					end,
				}
				decoys[defense] = lure
			end
			lure.dead = false
			table.insert(lures, lure)
			-- Every pulse works on its own: statuses first, so a Jinxed Doll's Exposed is on before its spikes land.
			local pulses = table.clone(stats.decoyPulses or {})
			table.sort(pulses, function(a, b)
				return a.status ~= nil and b.status == nil
			end)
			local looks = {}
			for _, pulse in pulses do
				if pulse.status then
					table.insert(looks, `Jinxed:{pulse.radius}`)
				end
				if pulse.damage > 0 then
					table.insert(looks, `Spiked:{pulse.radius}`)
				end
			end
			if stats.decoyBlast then
				table.insert(looks, "Boom")
			end
			defense:SetAttribute(ATTR.DecoyLook, table.concat(looks, ","))
			if #pulses > 0 and time >= (nextPulse[defense] or 0) and not DefenseService.off(defense, time) then
				nextPulse[defense] = time + Config.THREAD_DECOY_PULSE
				-- Drawn only while enemies are about, so a quiet build phase stays quiet.
				if active then
					defense:SetAttribute(ATTR.PulseAt, time)
				end
				local credit = DefenseService.credit(defense)
				for _, enemy in EnemyService.snapshot() do
					local offset = enemy.position - body.cframe.Position
					local gap = Vector3.new(offset.X, 0, offset.Z).Magnitude - enemy.radius
					for _, pulse in pulses do
						if gap <= pulse.radius then
							local killed = pulse.damage > 0
								and EnemyService.hit(enemy.instance, pulse.damage, "Physical", nil, credit)
							if killed then
								break
							elseif pulse.status then
								EnemyService.applyStatus(enemy.instance, pulse.status, credit)
							end
						end
					end
				end
			end
		elseif stats and stats.contracts then
			placedAt[defense] = placedAt[defense] or time
			local contractId = defense:GetAttribute(ATTR.Contract)
			if contractId == nil and time >= placedAt[defense] + SUMMON.contractWait then
				contractId = SUMMON.defaultContract
				setContract(defense, SUMMON.defaultContract)
			end
			local zone = DefenseRules.readZone(defense:GetAttributes())
			if
				typeof(contractId) == "string"
				and zone
				and active
				and time >= (nextSpawn[defense] or 0)
				and not perHut[defense]
				and not DefenseService.off(defense, time)
			then
				table.insert(ready, {
					body = body,
					stats = stats,
					contractId = contractId :: Types.ContractId,
					zone = zone :: Types.Zone,
				})
			end
		end
	end
	table.sort(ready, function(a, b)
		return (nextSpawn[a.body.instance] or 0) < (nextSpawn[b.body.instance] or 0)
	end)
	for _, entry in ready do
		local hut, stats = entry.body.instance, entry.stats
		local owner = hut:GetAttribute(ATTR.Owner) or 0
		local count = Config.CONTRACTS[entry.contractId].count + (stats.gnomeExtra or 0)
		local cap = if RunService:IsStudio() then workspace:GetAttribute("TestGnomeCap") else nil
		if (perOwner[owner] or 0) + count <= (if typeof(cap) == "number" then cap else SUMMON.playerCap) then
			nextSpawn[hut] = time + DefenseService.cooldown(hut, stats)
			spawnBatch(hut, entry.body, stats, entry.contractId, entry.zone, time)
			perOwner[owner] = (perOwner[owner] or 0) + count
		end
	end
end

-- Starts the summons. Call after DefenseService.start.
function SummonService.start()
	folder.Parent = ReplicatedStorage
	EnemyService.setLures(function()
		return lures
	end)
	RemoteService.listen("RequestSetContract", {
		Validate.instance("Model", workspace:WaitForChild(BuildRules.DEFENSES_FOLDER)),
		Validate.oneOf(SUMMON.contractIds),
	}, function(player, defense, contract)
		local hut = defense :: Model
		local stats = DefenseService.statsOf(hut)
		if
			stats
			and stats.contracts
			and hut:GetAttribute(ATTR.Owner) == player.UserId
			and hut:GetAttribute(ATTR.Contract) == nil
		then
			setContract(hut, contract :: Types.ContractId)
		end
	end)
	local nextTick = 0
	RunService.Heartbeat:Connect(function()
		local time = MatchClock.now()
		if time >= nextTick then
			nextTick = time + SUMMON.tick
			step(time)
		end
	end)
end

return SummonService
