--!strict
-- Keeps the match stats (StatsRules): every hit, kill, status, knock and the rest credited to a player's form
-- (Types.Credit, from EnemyService), their coins (EconomyService), the damage they take and their downs
-- (PlayerService), and the team's Core damage, waves and run time (MatchService). Records are by UserId, so a
-- player who leaves and rejoins keeps theirs. Each placed defense also carries its own damage and kills as
-- attributes (StatsRules.ATTR), written at most every FLUSH seconds. A client asks with RequestStats and gets the
-- snapshot back on the same remote.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local RemoteService = require(ServerScriptService.Common.RemoteService)
local StatsRules = require(ReplicatedStorage.Shared.StatsRules)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTR = StatsRules.ATTR
-- Seconds between writes of the defenses' stat attributes.
local FLUSH = 0.5

local StatsService = {}

local records: { [number]: StatsRules.PlayerRecord } = {}
local names: { [number]: string } = {}
-- Join order, for the snapshot.
local order: { number } = {}
local team = StatsRules.newTeam()
-- Each placed defense's own damage and kills, and the ones changed since the last flush.
local defenses: { [Model]: { damage: number, kills: number } } = setmetatable({}, { __mode = "k" }) :: any
local dirty: { [Model]: true } = {}
local nextFlush = 0
-- Told each form a player's record gains (the first time they use it this match).
local formListener: ((userId: number, form: string) -> ())?

local function recordOf(userId: number): StatsRules.PlayerRecord
	local record = records[userId]
	if not record then
		record = StatsRules.newPlayer()
		records[userId] = record
		table.insert(order, userId)
		local player = Players:GetPlayerByUserId(userId)
		names[userId] = if player then player.DisplayName else `Player {userId}`
	end
	return record
end

local function formOf(userId: number, form: string): StatsRules.FormRecord
	local record = recordOf(userId)
	local formRecord = record.forms[form]
	if not formRecord then
		formRecord = StatsRules.newForm()
		record.forms[form] = formRecord
		if formListener then
			formListener(userId, form)
		end
	end
	return formRecord
end

-- Sets the one listener told each form a player's record gains: the first hit, kill, status, placing and the like
-- it is credited with this match.
function StatsService.onForm(listener: (userId: number, form: string) -> ())
	formListener = listener
end

-- Starts `player`'s record (they show in the team table from now on, even with nothing done yet).
function StatsService.join(player: Player)
	recordOf(player.UserId)
	names[player.UserId] = player.DisplayName
end

-- Adds `amount` damage of `element` for `credit`.
function StatsService.damage(credit: Types.Credit, amount: number, element: Types.Element)
	local damage = formOf(credit.userId, credit.form).damage
	damage[element] = (damage[element] or 0) + amount
	local defense = credit.defense
	if defense then
		local own = defenses[defense] or { damage = 0, kills = 0 }
		defenses[defense] = own
		own.damage += amount
		dirty[defense] = true
	end
end

-- Adds `amount` (1 when nil) to `stat` of `credit`'s form.
function StatsService.count(credit: Types.Credit, stat: StatsRules.FormStat, amount: number?)
	local record = formOf(credit.userId, credit.form) :: any
	record[stat] += amount or 1
	local defense = credit.defense
	if stat == "kills" and defense then
		local own = defenses[defense] or { damage = 0, kills = 0 }
		defenses[defense] = own
		own.kills += amount or 1
		dirty[defense] = true
	end
end

-- Adds 1 to `stat` (placed, sold) of `player`'s `form`, by UserId.
function StatsService.form(userId: number, form: string, stat: StatsRules.FormStat)
	local record = formOf(userId, form) :: any
	record[stat] += 1
end

-- Adds `amount` to `player`'s own `stat` (coins, damage taken, downs).
function StatsService.add(player: Player, stat: StatsRules.PlayerStat, amount: number)
	local record = recordOf(player.UserId) :: any
	record[stat] += amount
end

function StatsService.coreHit(damage: number)
	team.coreDamage += damage
end

function StatsService.waveCleared()
	team.waves += 1
end

-- The run's clock starts at the first combat (later calls do nothing) and stops at `finish`.
function StatsService.begin()
	if team.startedAt == 0 then
		team.startedAt = workspace:GetServerTimeNow()
	end
end

function StatsService.finish()
	if team.startedAt > 0 and team.endedAt == 0 then
		team.endedAt = workspace:GetServerTimeNow()
	end
end

-- The player with `userId`'s record, or nil when they have none. Read only.
function StatsService.record(userId: number): StatsRules.PlayerRecord?
	return records[userId]
end

function StatsService.snapshot(): StatsRules.Snapshot
	local players = {}
	for _, userId in order do
		table.insert(players, { userId = userId, name = names[userId], record = records[userId] })
	end
	return { players = players, team = team }
end

local function flush()
	for defense in dirty do
		local own = defenses[defense]
		if own and defense.Parent then
			defense:SetAttribute(ATTR.Damage, math.round(own.damage))
			defense:SetAttribute(ATTR.Kills, own.kills)
		end
	end
	table.clear(dirty)
end

function StatsService.start()
	RemoteService.listen("RequestStats", {}, function(player)
		RemoteService.fireClient("RequestStats", player, StatsService.snapshot())
	end)
	RunService.Heartbeat:Connect(function()
		local time = os.clock()
		if time >= nextFlush and next(dirty) then
			nextFlush = time + FLUSH
			flush()
		end
	end)
end

return StatsService
