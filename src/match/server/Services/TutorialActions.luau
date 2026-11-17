--!strict
-- The tutorial beat runner's handlers (TutorialService, TutorialRules.Call): what each call kind in the beat script
-- (TutorialBeats) does. `checks` say whether a step's action is done, `runs` are setups, fallbacks and cleanups.
-- Each gets the tutorial's player, the call and the step's memo (fresh for each step). Beat tasks add kinds here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local BossService = require(script.Parent.BossService)
local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseService = require(script.Parent.DefenseService)
local EconomyService = require(script.Parent.EconomyService)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local EnemyService = require(script.Parent.EnemyService)
local LoadoutRules = require(ReplicatedStorage.Shared.LoadoutRules)
local LoadoutService = require(script.Parent.LoadoutService)
local MatchClock = require(ReplicatedStorage.Shared.MatchClock)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local PerkService = require(script.Parent.PerkService)
local PlayerService = require(script.Parent.PlayerService)
local RouteService = require(script.Parent.RouteService)
local TutorialHook = require(script.Parent.TutorialHook)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)
local TutorialSpots = require(script.Parent.TutorialSpots)
local Types = require(ReplicatedStorage.Shared.Types)
local WeaponService = require(ServerScriptService.Common.WeaponService)

-- Every thread the tutorial deals or lends must exist: a removed id is silently dropped from a pick.
for _, card in Config.TUTORIAL_MATCH.killBox.threads do
	assert(Config.PERKS[card.perk], `TUTORIAL_MATCH.killBox thread {card.perk} is not in Config.PERKS`)
end
for _, perk in Config.TUTORIAL_MATCH.hook.threads do
	assert(Config.PERKS[perk], `TUTORIAL_MATCH.hook thread {perk} is not in Config.PERKS`)
end

-- What the runner sees of the match (MatchService).
export type Match = TutorialHook.Match

-- A step's scratch space, fresh for each step.
export type Memo = {
	origin: Vector3?,
	-- When the step's check first ran (os.clock()).
	since: number?,
	-- A step's safety net: when it last ran (os.clock(); TutorialService), and each enemy's place then (Unstick).
	ranAt: number?,
	spots: { [Folder]: Vector3 }?,
	-- Each tally (`tally`) as the step's checks first read it: Hits, Pitted and Reacted count from there.
	counts: { [string]: number }?,
	-- The Core's HP as Patched first ran.
	core: number?,
}

type Call = TutorialRules.Call
export type Check = (player: Player, call: Call, memo: Memo) -> boolean
export type Run = (player: Player, call: Call, memo: Memo) -> ()

local TutorialActions = {}

local match: Match
local mirrorStaged: (player: Player) -> ()
-- The Lure following the player through the basics' fight (Brawl), and what moves it.
local brawl: Types.Lure? = nil
local brawlLoop: RBXScriptConnection? = nil
-- The first knock into a pit gets slow motion and its card, once a match, while `pitWatch` is on (PitWatch).
local pitWatch = false
local pitShown = false
-- Likewise the first status combo (a reaction) while `comboWatch` is on (ComboWatch).
local comboWatch = false
local comboShown = false
-- The Spring Pad shot (PadShot): what watches for the first enemy at the pad, the shot's stage and when it got there.
local shotLoop: RBXScriptConnection? = nil
local shotStage: "Waiting" | "On" | "Flung" | nil = nil
local shotAt = 0
-- The kind the shot waits for, or nil: any.
local shotEnemy: Types.EnemyKind? = nil
-- Watches (Watch): each gives the first event that matches it slow motion and its card (if any), once.
local watches: { Call } = {}
-- The dodge lesson (LogLesson): what drives the troll's logs, whether a forced one is on its way and since when
-- (os.clock()), when the next may come, and whether one missed the player (dodged). `logSeen`: the troll came.
local logLoop: RBXScriptConnection? = nil
local logPending = false
local logForcedAt = 0
local logNextAt = 0
local logDodged = false
local logSeen = false
-- Running counts for the fight lessons (TutorialRules.Step `lesson`): `hits:<UserId>` a player's weapon hits on
-- enemies, `pit:<UserId>` their weapon knocks into a pit, `pit:<form>` a trap form's, `combo` reactions.
local tally: { [string]: number } = {}
local function bump(key: string)
	tally[key] = (tally[key] or 0) + 1
end
-- How far `key` has counted since the step's checks first read it.
local function counted(memo: Memo, key: string): number
	local counts = memo.counts or {}
	memo.counts = counts
	local now = tally[key] or 0
	counts[key] = counts[key] or now
	return now - counts[key]
end
-- The shop lesson's forms still locked, with their Cog prices, and the Cogs left to unlock them with (Lock; staged:
-- the save is untouched).
local staged: { [string]: number } = {}
local stagedCogs = 0
-- The funnel's pit card: a knock, into the pit, pays coins.
local PIT_CARD = TutorialRules.encodeCard({ "Knockback", "→", "Pit", "=", "Coin" })
-- A key moment: slow motion, and icon card `card` for every player.
local function moment(card: string)
	local slow = Config.TUTORIAL_MATCH.slow
	MatchClock.slow(slow.scale, slow.seconds)
	for _, player in match.players() do
		player:SetAttribute(TutorialRules.ATTR.Card, card)
		player:SetAttribute(TutorialRules.ATTR.CardAt, workspace:GetServerTimeNow())
	end
end
-- Watches (Watch) matching event `on` on an enemy of `kind` by `credit`, in the air or armored: the first match of
-- each gets slow motion and its card, and goes.
local function watched(on: string, kind: Types.EnemyKind, credit: Types.Credit?, air: boolean, armored: boolean)
	for index = #watches, 1, -1 do
		local watch = watches[index]
		local form = credit and credit.form
		local byForm = watch.form == nil
			or (watch.form == "Weapon" and form ~= nil and Config.WEAPONS[form] ~= nil)
			or watch.form == form
		if
			watch.on == on
			and byForm
			and (watch.enemy == nil or watch.enemy == kind)
			and (not watch.air or air)
			and (not watch.armored or armored)
		then
			table.remove(watches, index)
			if watch.card then
				moment(watch.card)
			else
				local slow = Config.TUTORIAL_MATCH.slow
				MatchClock.slow(slow.scale, slow.seconds)
			end
		end
	end
end
-- The camera shot every player's camera holds (TutorialRules.ATTR.Shot; nil: none).
local function setShot(shot: CFrame?)
	for _, player in match.players() do
		player:SetAttribute(TutorialRules.ATTR.Shot, shot)
	end
end
local function stopShot()
	if shotLoop then
		shotLoop:Disconnect()
		shotLoop = nil
	end
	if shotStage == "On" or shotStage == "Flung" then
		setShot(nil)
	end
	shotStage = nil
end
-- Where a Lure waits while its player has no body: far below everything, so no enemy is held by it.
local NOWHERE = Vector3.new(0, -10000, 0)
-- Studs past the Brawl Lure's stop distance an enemy still counts as standing at the player (an attack's reach).
local BRAWL_SLACK = 2.5
-- Seconds between the dodge lesson's looks at the troll (LogLesson).
local LOG_CHECK = 0.2
-- Damage that defeats anything (Unstick).
local STUCK_DAMAGE = 1e9

-- The staged locks and Cogs on `player` (TutorialRules.ATTR Locked and Cogs; nil once none are left).
function mirrorStaged(player: Player)
	local any = next(staged) ~= nil
	player:SetAttribute(TutorialRules.ATTR.Locked, if any then TutorialRules.encodeStaged(staged) else nil)
	player:SetAttribute(TutorialRules.ATTR.Cogs, if any or stagedCogs > 0 then stagedCogs else nil)
end

local function placed(player: Player, id: string?): boolean
	return id ~= nil and table.find(DefenseService.formsOf(player), id :: Types.DefenseId) ~= nil
end

-- The flat distance from `player` to map spot `name`, or nil (no body, or no such spot on the map).
local function spotGap(player: Player, name: string?): number?
	local spot = if name then TutorialSpots.spot(name) else nil
	local position = PlayerService.position(player)
	if not spot or not position then
		return nil
	end
	local offset = position - spot.Position
	return Vector3.new(offset.X, 0, offset.Z).Magnitude
end

-- The basics' fight is over: its Lure goes.
local function calm()
	if brawl then
		brawl.dead = true
		brawl = nil
	end
	if brawlLoop then
		brawlLoop:Disconnect()
		brawlLoop = nil
	end
end

-- Whether wave `wave`'s combat is over (its perk pick, the next build or the end).
local function cleared(wave: number): boolean
	local now, phase = match.wave(), match.phase()
	return now > wave or (now == wave and (phase == "Perk" or phase == "Ended"))
end

TutorialActions.checks = {
	-- Walked `studs` from where they stood as the step came up.
	Moved = function(player, call, memo)
		local position = PlayerService.position(player)
		if not position then
			return false
		end
		local origin = memo.origin or position
		memo.origin = origin
		return (position - origin).Magnitude >= (call.studs or 0)
	end,
	-- Within `studs` (flat) of map spot `spot`, or of any of `spots` (further along the walk); passes on a map
	-- without `spot`.
	Near = function(player, call)
		local further: { string } = call.spots or {}
		for _, name in further do
			local gap = spotGap(player, name)
			if gap and gap <= (call.studs or 0) then
				return true
			end
		end
		local gap = spotGap(player, call.spot)
		if gap == nil then
			return TutorialSpots.spot(call.spot or "") == nil
		end
		return gap <= (call.studs or 0)
	end,
	-- Every cell of the line between map spots `spots[1]` and `spots[2]` holds form `form`; passes on a map without
	-- the line.
	Lined = function(_player, call)
		local spots = call.spots or {}
		local stats = Config.DEFENSES[call.form or ""]
		local grid, cells = TutorialSpots.lineOf(spots[1] or "", spots[2] or "", stats and stats.size)
		if not grid or not cells then
			return true
		end
		for _, cell in cells do
			local defense = DefenseService.at(grid, cell[1], cell[2])
			if not defense or defense:GetAttribute(BuildRules.ATTR.Defense) ~= call.form then
				return false
			end
		end
		return true
	end,
	-- Placed form `form`.
	Placed = function(player, call)
		return placed(player, call.form)
	end,
	-- Readied up, or the wave already started.
	Ready = function(player)
		return player:GetAttribute(MatchRules.ATTR.Ready) == true or match.phase() == "Combat"
	end,
	-- Wave `wave` is fought.
	Cleared = function(_player, call)
		return cleared(call.wave or 0)
	end,
	-- Fight lessons (TutorialRules.Step `lesson`), counted from the step's start: the player has hit enemies with
	-- their weapon `count` times (not swings at the air).
	Hits = function(player, call, memo)
		return counted(memo, `hits:{player.UserId}`) >= (call.count or 1)
	end,
	-- `count` enemies knocked into a pit by the trap form `form`, or by the player's weapon without one.
	Pitted = function(player, call, memo)
		local key = if call.form then `pit:{call.form}` else `pit:{player.UserId}`
		return counted(memo, key) >= (call.count or 1)
	end,
	-- `count` reactions (status combos), anyone's.
	Reacted = function(_player, call, memo)
		return counted(memo, "combo") >= (call.count or 1)
	end,
	-- `count` knocks by trap form `form` that moved an enemy of kind `enemy` (an Ogre shrugging off the pad).
	Knocked = function(_player, call, memo)
		return counted(memo, `knock:{call.form}:{call.enemy}`) >= (call.count or 1)
	end,
	-- `count` of the player's weapon hits on a flyer in the air (grounding it).
	Grounded = function(player, call, memo)
		return counted(memo, `air:{player.UserId}`) >= (call.count or 1)
	end,
	-- `count` of the player's weapon hits on an enemy wearing armor.
	Sparked = function(player, call, memo)
		return counted(memo, `armor:{player.UserId}`) >= (call.count or 1)
	end,
	-- The troll is winding up (or has rolled) a forced log at the player (LogLesson), or the dodge is done.
	LogUp = function()
		return logPending or logDodged
	end,
	-- A forced log rolled past without hitting the player; or the troll is gone without one (nothing left to dodge).
	Dodged = function()
		if logDodged then
			return true
		end
		if not logSeen then
			return false
		end
		for _, body in EnemyService.snapshot() do
			if body.instance:GetAttribute(EnemyRules.ATTR.Boss) ~= nil then
				return false
			end
		end
		return true
	end,
	-- A `short` step's placement was tried and refused for coins (RequestTutorial Short).
	Tried = function(_player, _call, memo)
		return counted(memo, "short") >= 1
	end,
	-- None of the player's form `form` stands any more (sold).
	Sold = function(player, call)
		return not placed(player, call.form)
	end,
	-- The Core healed since the step came up (a Core Patch), or it's whole (nothing to patch).
	Patched = function(_player, _call, memo)
		local hp = match.coreHp()
		local from = memo.core or hp
		memo.core = from
		return hp > from or hp >= Config.CORE_MAX_HP
	end,
	-- Wave `wave`'s build phase (or later) is on: the perk pick before it is over.
	Building = function(_player, call)
		local wave = call.wave or 0
		local phase = match.phase()
		return phase == "Ended" or match.wave() > wave or (match.wave() == wave and phase == "Build")
	end,
	Upgraded = function(player)
		return DefenseService.upgradedBy(player)
	end,
	-- Form `form` unlocked in the shop lesson (no longer staged-locked).
	Bought = function(_player, call)
		return call.form ~= nil and staged[call.form] == nil
	end,
	-- Rented a trap at the shop.
	Rented = function(player)
		return next(LoadoutRules.readRented(player:GetAttributes())) ~= nil
	end,
	-- The step has been up `seconds` (real).
	Elapsed = function(_player, call, memo)
		local since = memo.since or os.clock()
		memo.since = since
		return os.clock() - since >= (call.seconds or 0)
	end,
	-- The hook's horde part is over: its troll is at the Core (TutorialHook).
	HordeDown = function()
		return TutorialHook.hordeDown()
	end,
	-- The hook's Core fell and its wave was reset.
	CoreFell = function()
		return TutorialHook.fell()
	end,
} :: { [string]: Check }

TutorialActions.runs = {
	-- Slow motion: the fight's clock at `scale` for `seconds` (Config.TUTORIAL_MATCH.slow's by default).
	Slow = function(_player, call)
		local slow = Config.TUTORIAL_MATCH.slow
		MatchClock.slow(call.scale or slow.scale, call.seconds or slow.seconds)
	end,
	-- An icon card (`card`, TutorialRules.encodeCard's text), held Config.TUTORIAL_MATCH.card seconds on screen.
	Card = function(player, call)
		player:SetAttribute(TutorialRules.ATTR.Card, call.card)
		player:SetAttribute(TutorialRules.ATTR.CardAt, workspace:GetServerTimeNow())
	end,
	-- Hands the player trap `form` (LoadoutService.give): the next slot opens holding it.
	Give = function(player, call)
		if call.form then
			LoadoutService.give(player, call.form)
		end
	end,
	-- Through a fight enemies stop and fight `player` once they're in reach (a Lure that follows them, or that stays on
	-- map spot `spot`, where they wait for the player), at most `count` at a time (Config.TUTORIAL_MATCH.basics.brawl's
	-- `most` by default), so the punch lesson has a target; Calm ends it.
	Brawl = function(player, call)
		calm()
		local settings = Config.TUTORIAL_MATCH.basics.brawl
		local held: Types.Lure = {
			position = NOWHERE,
			radius = settings.radius,
			reach = settings.reach,
			decoy = false,
			stops = true,
			dead = false,
			hit = function() end,
		}
		brawl = held
		EnemyService.addLure(held)
		brawlLoop = RunService.Heartbeat:Connect(function()
			-- On map spot `spot` when given (enemies wait there for the player, even while they're away or dead),
			-- else following the player.
			local anchor = if call.spot then TutorialSpots.spot(call.spot) else nil
			local position = if anchor then anchor.Position else PlayerService.position(player)
			held.position = if position
				then Vector3.new(position.X, RouteService.heightAt(position), position.Z)
				else NOWHERE
			-- At most `most` stand at the player: the Lure stops holding new ones while that many are in reach.
			local standing = 0
			for _, body in EnemyService.snapshot() do
				local offset = body.position - held.position
				if Vector3.new(offset.X, 0, offset.Z).Magnitude - body.radius <= settings.reach + BRAWL_SLACK then
					standing += 1
				end
			end
			held.stops = standing < (call.count or settings.most)
		end)
	end,
	Calm = function()
		calm()
	end,
	-- The shop lesson (Config.TUTORIAL_MATCH.shop): its forms locked, the Cogs to unlock them handed out, the player
	-- fighting with its `start` weapon meanwhile.
	Lock = function(player)
		local shop = Config.TUTORIAL_MATCH.shop
		table.clear(staged)
		stagedCogs = 0
		for _, id in shop.forms do
			staged[id] = TutorialRules.stagedPrice(id)
			stagedCogs += staged[id]
		end
		mirrorStaged(player)
		WeaponService.equip(player, shop.start)
	end,
	-- The first knock into a pit from now on gets slow motion and the pit card (once a match); PitStop ends it.
	PitWatch = function()
		pitWatch = true
	end,
	PitStop = function()
		pitWatch = false
	end,
	-- The first reaction from now on gets slow motion and its card, the status it hit plus the hit's own makes what
	-- it made (`[Wet] + [Shocked] = [Electrocuted]`; once a match); ComboStop ends it.
	ComboWatch = function()
		comboWatch = true
	end,
	ComboStop = function()
		comboWatch = false
	end,
	-- Every perk hand from now on is Config.TUTORIAL_MATCH.killBox's `threads`, one for each trap (PerkService.feature,
	-- before the deal at the wave's end); Unfeature stops it.
	Feature = function()
		PerkService.feature(Config.TUTORIAL_MATCH.killBox.threads)
	end,
	Unfeature = function()
		PerkService.feature(nil)
	end,
	-- The funnel's trick (Config.TUTORIAL_MATCH.funnel.bend): a weapon's knocks on enemies by the ring go over the
	-- drop's edge; Unbend ends it.
	Bend = function()
		local funnel = Config.TUTORIAL_MATCH.funnel
		local bend = funnel.bend
		EnemyService.setKnockBend(function(position, velocity, credit)
			local ring = TutorialSpots.spot(funnel.ring)
			if not credit or not Config.WEAPONS[credit.form] or not ring then
				return velocity
			end
			local offset = position - ring.Position
			if Vector3.new(offset.X, 0, offset.Z).Magnitude > bend.reach then
				return velocity
			end
			local flat = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
			return bend.toward.Unit * math.max(flat, bend.speed) + Vector3.new(0, velocity.Y, 0)
		end)
	end,
	Unbend = function()
		EnemyService.setKnockBend(nil)
	end,
	-- Enemies spawned from now on walk lanes over the Spring Pad's tile (Config.TUTORIAL_MATCH.funnel.spring), within
	-- `padLane` studs of its middle, so none walks past it out of its reach; Wide puts lanes back to random.
	OverPad = function()
		local funnel = Config.TUTORIAL_MATCH.funnel
		EnemyService.setLanePick(function(route, widest)
			local pad = TutorialSpots.spot(funnel.spring)
			local jitter = (math.random() * 2 - 1) * funnel.padLane
			if not pad then
				return (math.random() * 2 - 1) * widest
			end
			-- The sideways offset of the pad's middle from the route where it passes nearest (lanePath's sign).
			local center = Vector3.new(pad.Position.X, 0, pad.Position.Z)
			local best, offset = math.huge, 0
			local points = route.points
			for i = 1, #points - 1 do
				local a = Vector3.new(points[i].X, 0, points[i].Z)
				local b = Vector3.new(points[i + 1].X, 0, points[i + 1].Z)
				local along = b - a
				if along.Magnitude < 1e-6 then
					continue
				end
				local t = math.clamp((center - a):Dot(along) / along:Dot(along), 0, 1)
				local closest = a + along * t
				local gap = (center - closest).Magnitude
				if gap < best then
					best, offset = gap, (center - closest):Dot(along.Unit:Cross(Vector3.yAxis))
				end
			end
			return offset + jitter
		end)
	end,
	Wide = function()
		EnemyService.setLanePick(nil)
	end,
	-- The Spring Pad lesson can't be missed (user 2026-11-14): as the first enemy (of kind `enemy` when given) comes
	-- within `shot.lead` studs of the pad, every camera cuts to a fixed shot of it (ATTR.Shot: the pad's middle,
	-- facing the way it throws), the pad's knock on it gets slow motion, and the camera cuts back `shot.after` real
	-- seconds after (or `shot.most` after the cut with no knock). Once; ShotStop ends it.
	PadShot = function(_player, call)
		stopShot()
		local funnel = Config.TUTORIAL_MATCH.funnel
		local pad = TutorialSpots.spot(funnel.spring)
		if not pad then
			return
		end
		local center = pad.Position
		shotStage, shotEnemy = "Waiting", call.enemy
		shotLoop = RunService.Heartbeat:Connect(function()
			local shot = funnel.shot
			if shotStage == "Waiting" then
				for _, body in EnemyService.snapshot() do
					if shotEnemy and body.instance:GetAttribute(EnemyRules.ATTR.Kind) ~= shotEnemy then
						continue
					end
					local offset = body.position - center
					if Vector3.new(offset.X, 0, offset.Z).Magnitude <= shot.lead then
						shotStage, shotAt = "On", os.clock()
						setShot(CFrame.lookAt(center, center + funnel.face))
						break
					end
				end
			elseif
				(shotStage == "On" and os.clock() - shotAt >= shot.most)
				or (shotStage == "Flung" and os.clock() - shotAt >= shot.after)
			then
				stopShot()
			end
		end)
	end,
	ShotStop = function()
		stopShot()
	end,
	-- Gives the first event matching the call (TutorialRules.Call `on`, `form`, `enemy`, `air`, `armored`) slow
	-- motion and its `card` (if any), once; Unwatch drops them all.
	Watch = function(_player, call)
		table.insert(watches, call)
	end,
	Unwatch = function()
		table.clear(watches)
	end,
	-- Bosses spawned from now on walk the long way (EnemyService.setBossesSmash): the Barricade line holds.
	BossWalks = function()
		EnemyService.setBossesSmash(false)
	end,
	-- The dodge lesson (Config.TUTORIAL_MATCH.boss): the troll only rolls logs (BossService.script); once it is
	-- within `logRange` studs of the player it winds one up at them (BossService.force; slow motion as the red lane
	-- shows), again `retry` seconds after one that hit them, until one misses them. LogStop ends it.
	LogLesson = function(player)
		if logLoop then
			logLoop:Disconnect()
		end
		local boss = Config.TUTORIAL_MATCH.boss
		local scripted: { [Folder]: true } = {}
		local slowed, parked = false, false
		local stand = TutorialSpots.spot(boss.stand)
		local checkedAt = 0
		logPending, logDodged, logSeen, logNextAt = false, false, false, 0
		logLoop = RunService.Heartbeat:Connect(function()
			local now = os.clock()
			if now - checkedAt < LOG_CHECK then
				return
			end
			checkedAt = now
			local troll = nil
			for _, body in EnemyService.snapshot() do
				if body.instance:GetAttribute(EnemyRules.ATTR.Boss) ~= nil then
					troll = body
					break
				end
			end
			if not troll then
				return
			end
			logSeen = true
			if not scripted[troll.instance] then
				scripted[troll.instance] = true
				BossService.script(troll.instance, true)
			end
			local winding = troll.instance:GetAttribute(EnemyRules.ATTR.BossAttack) == "LogRoll"
			-- Until a log has missed the player it can't fall (1 HP left at worst: the kill box) and it waits on its
			-- way to the Hall's exit (the stand) or short of the Core, so a player who walked off finds it there: the
			-- tutorial waits for them (code review 2026-11-14).
			if not logDodged then
				EnemyService.setHpFloor(troll.instance, 1)
				local offset = if stand then troll.position - stand.Position else nil
				local near = offset and Vector3.new(offset.X, 0, offset.Z).Magnitude <= boss.waitRadius
				if (near or troll.left <= boss.waitLeft) and not winding then
					EnemyService.hold(troll.instance, math.huge)
					parked = true
				end
			else
				EnemyService.setHpFloor(troll.instance, nil)
				if parked then
					parked = false
					EnemyService.hold(troll.instance, 0)
				end
			end
			if winding and not slowed then
				slowed = true
				local slow = Config.TUTORIAL_MATCH.slow
				MatchClock.slow(slow.scale, slow.seconds)
			end
			-- A wind-up that came to nothing (stunned or knocked out of it): free to try again.
			if logPending and not winding and now - logForcedAt >= boss.stale then
				logPending = false
			end
			local position = PlayerService.position(player)
			if logDodged or logPending or now < logNextAt or not position then
				return
			end
			local offset = troll.position - position
			if Vector3.new(offset.X, 0, offset.Z).Magnitude <= boss.logRange then
				BossService.force(troll.instance, "LogRoll")
				logPending, logForcedAt, slowed = true, now, false
			end
		end)
	end,
	LogStop = function()
		if logLoop then
			logLoop:Disconnect()
			logLoop = nil
		end
	end,
	-- The player's coins set to exactly `coins` (the coins lesson: short of its form on purpose).
	Purse = function(player, call)
		local want = call.coins or 0
		local have = EconomyService.get(player)
		if have > want then
			EconomyService.spend(player, have - want, Enum.AnalyticsEconomyTransactionType.Gameplay, "TutorialPurse")
		elseif have < want then
			EconomyService.give(player, want - have, "Tutorial")
		end
	end,
	-- A fight's safety net, every Config.TUTORIAL_MATCH.stuck.every seconds (its step's `after`): an enemy that hasn't
	-- moved since the last check and stands farther than `studs` (stuck.reach by default) from every player and map
	-- spot `spot` is stuck (wedged somewhere, or out of a held player's reach), so it's defeated (its coins paid as
	-- usual). Enemies stopped to fight the player wait for them (the tutorial waits for the player).
	Unstick = function(_player, call, memo)
		local stuck = Config.TUTORIAL_MATCH.stuck
		local spots: { [Folder]: Vector3 } = memo.spots or {}
		local now: { [Folder]: Vector3 } = {}
		local players = {}
		-- Enemies waiting at map spot `spot` (Brawl's) wait for the player.
		local anchor = if call.spot then TutorialSpots.spot(call.spot) else nil
		if anchor then
			table.insert(players, anchor.Position)
		end
		for _, player in match.players() do
			local position = PlayerService.position(player)
			if position then
				table.insert(players, position)
			end
		end
		for _, body in EnemyService.snapshot() do
			local was = spots[body.instance]
			now[body.instance] = body.position
			-- The troll waiting for the dodge lesson (LogLesson) waits for the player too.
			if logLoop and not logDodged and body.instance:GetAttribute(EnemyRules.ATTR.Boss) ~= nil then
				continue
			end
			if match.phase() ~= "Combat" or not was or (body.position - was).Magnitude > stuck.moved then
				continue
			end
			local near = false
			for _, position in players do
				near = near or (body.position - position).Magnitude <= (call.studs or stuck.reach)
			end
			if not near then
				warn(`[TutorialActions] an enemy stuck at {body.position} on wave {match.wave()}: popping it`)
				EnemyService.damage(body.instance, STUCK_DAMAGE, "Physical", true, nil)
			end
		end
		memo.spots = now
	end,
	-- The hook's safety nets (TutorialHook): the slams forced, and the Core dropped.
	ForceTroll = function()
		TutorialHook.force()
	end,
	FallNow = function()
		TutorialHook.fallNow()
	end,
	-- The hook (TutorialHook): the kill box staged, the player armed and stood at its exit, the troll on its way,
	-- the rewind and putting it all back.
	Stage = function(player)
		TutorialHook.stage(player)
	end,
	Arm = function(player)
		TutorialHook.arm(player)
	end,
	Fight = function()
		TutorialHook.fight()
	end,
	Troll = function()
		TutorialHook.troll()
	end,
	Rewind = function(player)
		TutorialHook.rewind(player)
	end,
	Unstage = function(player)
		TutorialHook.unstage(player)
	end,
} :: { [string]: Run }

-- A fight lesson that isn't done yet with no enemy left (TutorialService): so there's always a target, one of its
-- `enemy` (wearing its `armor`), or Config.TUTORIAL_MATCH.reinforce's goblins, comes down the lane toward its `spot`
-- (else `hold`, the step's), its `studs` (else `back`) before it; a flyer from the spawn, on its air lane.
function TutorialActions.reinforce(lesson: Call, hold: string)
	local reinforce = Config.TUTORIAL_MATCH.reinforce
	local kind: Types.EnemyKind = lesson.enemy or reinforce.kind
	local count = if lesson.enemy then 1 else reinforce.count
	if Config.ENEMIES[kind].flying then
		for _ = 1, count do
			EnemyService.spawn(kind, lesson.armor)
		end
		return
	end
	local at = TutorialSpots.spot(lesson.spot or hold)
	if not at then
		return
	end
	for i = 1, count do
		EnemyService.spawnAt(
			kind,
			nil,
			at.Position,
			(lesson.studs or reinforce.back) + (i - 1) * reinforce.gap,
			lesson.armor
		)
	end
end

-- A `short` step's placement was refused for coins (RequestTutorial Short).
function TutorialActions.noteShort()
	bump("short")
end

-- Whether form `id` is still locked by the shop lesson (so it can't be equipped or set).
function TutorialActions.isStaged(id: unknown): boolean
	return type(id) == "string" and staged[id] ~= nil
end

-- RequestBuyUnlock for a staged form (ShopService.onStaged): pays its price from the lesson's Cogs and hands it
-- over, a weapon into hand, a trap into the next slot (LoadoutService.give). True when `id` is staged (handled, even
-- when short).
function TutorialActions.buyStaged(player: Player, id: string): boolean
	local price = staged[id]
	if not price then
		return false
	elseif stagedCogs < price then
		return true
	end
	stagedCogs -= price
	staged[id] = nil
	mirrorStaged(player)
	if Config.WEAPONS[id] then
		WeaponService.equip(player, id :: Types.WeaponId)
	else
		LoadoutService.give(player, id :: Types.DefenseId)
	end
	return true
end

-- Every kind `beats` calls has a handler. Returns the problem, or nil.
function TutorialActions.problem(beats: { TutorialRules.Beat }): string?
	for _, beat in beats do
		for _, step in beat.steps do
			if not TutorialActions.checks[step.check.kind] then
				return `step {step.id}: no check {step.check.kind}`
			end
			for _, lesson in step.lessons or {} :: { TutorialRules.Call } do
				if not TutorialActions.checks[lesson.kind] then
					return `step {step.id}: no lesson check {lesson.kind}`
				end
			end
			local runs = table.clone(step.setup or {})
			table.move(step.cleanup or {}, 1, #(step.cleanup or {}), #runs + 1, runs)
			if step.fallback then
				table.insert(runs, step.fallback)
			end
			for _, call in runs do
				if not TutorialActions.runs[call.kind] then
					return `step {step.id}: no handler {call.kind}`
				end
			end
		end
	end
	return nil
end

function TutorialActions.start(given: Match)
	match = given
	TutorialHook.start(given)
	-- The dodge lesson's log reached its lane's end: missed the player (dodged), or another after `retry`.
	BossService.onLogDone(function(hit)
		if not logLoop or not logPending then
			return
		end
		logPending = false
		local player = match.players()[1]
		if player and hit[player] then
			logNextAt = os.clock() + Config.TUTORIAL_MATCH.boss.retry
		else
			logDodged = true
		end
	end)
	EnemyService.onWeaponHit(function(credit)
		bump(`hits:{credit.userId}`)
	end)
	EnemyService.onPitted(function(_instance, credit)
		if credit then
			bump(if Config.WEAPONS[credit.form] then `pit:{credit.userId}` else `pit:{credit.form}`)
		end
		if not pitWatch or pitShown then
			return
		end
		pitShown = true
		moment(PIT_CARD)
	end)
	EnemyService.onKnocked(function(_instance, kind, credit)
		if not credit then
			return
		end
		bump(`knock:{credit.form}:{kind}`)
		-- The pad shot's knock: slow motion while the camera is on it.
		if
			shotStage == "On"
			and credit.form == Config.TUTORIAL_MATCH.funnel.padForm
			and (shotEnemy == nil or kind == shotEnemy)
		then
			shotStage, shotAt = "Flung", os.clock()
			local slow = Config.TUTORIAL_MATCH.slow
			MatchClock.slow(slow.scale, slow.seconds)
		end
		watched("Knock", kind, credit, false, false)
	end)
	EnemyService.onStrike(function(_instance, strike)
		local credit = strike.credit
		if credit and strike.weapon then
			if strike.airborne then
				bump(`air:{credit.userId}`)
			end
			if strike.armored then
				bump(`armor:{credit.userId}`)
			end
		end
		watched("Strike", strike.kind, credit, strike.airborne, strike.armored)
	end)
	EnemyService.onCombo(function(_instance, combo, element)
		bump("combo")
		if not comboWatch or comboShown then
			return
		end
		comboShown = true
		local made: string = combo.apply or "Combo"
		moment(TutorialRules.encodeCard({ combo.status, "+", Config.ELEMENT_STATUS[element] or "Damage", "=", made }))
	end)
end

return TutorialActions
