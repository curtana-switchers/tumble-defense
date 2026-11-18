--!strict
-- The tutorial's hook (storyboard beat 1, docs/tutorial-storyboard.md; Config.TUTORIAL_MATCH.hook), called by the
-- beat script's Hook steps through TutorialActions. `stage` builds the island as a top-tier kill box (placed free,
-- tiered at once) with the Barricade line across the Short-cut. `arm` lends the player the Flail's threads and
-- stands them at the kill box's exit (TutorialSpots "Stand") behind an invisible ForceField, attacks turning to the
-- nearest enemy whichever way it is (WeaponRules.ATTR.AnyWay). While it runs, the match's wave 1 is the horde (TutorialService.waveOf). `troll`
-- sends the Siege Troll `trollDelay` seconds into the fight, scripted (BossService.script): it walks the Short-cut,
-- smashing the Barricades, is held `slamRange` studs from the Core and slams it `slams` times (BossService.force),
-- each strike taking an even share of the Core's HP, the last in slow motion. The Core falls (ATTR.Fall; MatchService
-- waits Config.TUTORIAL_MATCH.hook.fall seconds under the grey screen before resetting the wave, then `onFell`).
-- `rewind` takes the kill box down newest first over `rewind` seconds (UNBUILD_ATTR: clients shrink each first,
-- TutorialRewind) and `unstage` puts it all back: the player's own weapon, no threads or coins, at the spawn.
local CollectionService = game:GetService("CollectionService")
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
local MatchClock = require(ReplicatedStorage.Shared.MatchClock)
local PerkService = require(script.Parent.PerkService)
local PlayerService = require(script.Parent.PlayerService)
local RouteService = require(script.Parent.RouteService)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)
local TutorialSpots = require(script.Parent.TutorialSpots)
local Types = require(ReplicatedStorage.Shared.Types)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)
local WeaponService = require(ServerScriptService.Common.WeaponService)

-- What the tutorial sees of the match (MatchService).
export type Match = {
	phase: () -> Types.MatchPhase,
	wave: () -> number,
	players: () -> { Player },
	-- Readies `player` for the coming wave (as their Ready button).
	setReady: (player: Player) -> (),
	-- Starts the coming wave now, no countdown.
	startWave: () -> (),
	coreHp: () -> number,
	-- Hits the Core for `damage` as an enemy reaching it would.
	hitCore: (damage: number) -> (),
	-- Enemies still to come and alive this wave (MatchRules.ATTR.EnemiesLeft).
	enemiesLeft: () -> number,
}

local HOOK = Config.TUTORIAL_MATCH.hook
local ATTR = TutorialRules.ATTR
local ENEMY = EnemyRules.ATTR
-- Seconds `arm` waits for the player's character before standing them.
local CHARACTER_WAIT = 10

local TutorialHook = {}

local match: Match
local running = false
local fell = false
-- The fall is showing (ATTR.Fall set) this staging.
local fallShown = false
-- The troll is in slam range (the horde part is over).
local slamming = false
local troll: Folder? = nil
-- `arm` has stood the player at the kill box's exit.
local stood = false
-- The stand's Lure while the horde comes.
local lure: Types.Lure? = nil
-- The staged defenses, in the order placed.
local staged: { Model } = {}
-- The weapon each armed player had before the hook's, and their ForceField.
local lent: { [Player]: Types.WeaponId } = {}
local fields: { [Player]: ForceField } = {}
local slamLoop: RBXScriptConnection? = nil
-- The troll slams wherever it is (`force`: it never reached the Core).
local forced = false
-- The troll has left the Dock: the player attacked `attacks` times since `arm` (attacksAt: their count then).
local released = false
local attacksAt = 0
-- When it was released (os.clock()): the horde step's safety net counts from then.
local releasedAt = 0
-- Each armed player's respawn watch: a new character is stood back at the stand (a Reset in the Roblox menu).
local respawns: { [Player]: RBXScriptConnection } = {}

local function arenaPart(tag: string): BasePart?
	local arenas = workspace:FindFirstChild("Arenas")
	for _, item in CollectionService:GetTagged(tag) do
		if item:IsA("BasePart") and arenas and item:IsDescendantOf(arenas) then
			return item
		end
	end
	return nil
end

-- The quarter turns whose footprint looks most along `face` (any without one).
local function facing(grid: Types.Grid, x: number, z: number, size: number, face: Vector3?): number
	return if face then BuildRules.facing(grid, x, z, size, face) else 0
end

-- Whether the hook is on (staged and not yet unstaged): wave 1 is its horde.
function TutorialHook.running(): boolean
	return running
end

-- Builds the kill box and the Barricade line for `player`, free and at their tiers.
-- The Core is falling in the hook, however it broke (the last slam, the troll at the Core's end, the horde first,
-- the safety net): the shatter, grey screen and loss banner show (ATTR.Fall), once a staging.
function TutorialHook.showFall()
	if not running or fallShown then
		return
	end
	fallShown = true
	for _, player in match.players() do
		player:SetAttribute(ATTR.Fall, workspace:GetServerTimeNow())
	end
end

function TutorialHook.stage(player: Player)
	fallShown = false
	running, fell, slamming, troll, stood, forced, released = true, false, false, nil, false, false, false
	local grids = DefenseService.grids()
	for _, entry in HOOK.killBox do
		local size = Config.DEFENSES[entry.form].size
		local grid, x, z = TutorialSpots.tileOf(entry.spot, size)
		if not grid or not x or not z then
			warn(`[TutorialHook] no spot {entry.spot} on a grid for {entry.form}`)
			continue
		end
		local rotation = facing(grids[grid], x, z, size, entry.face)
		local defense = DefenseService.place(player, entry.form, grid, x, z, rotation, true)
		if not defense then
			warn(`[TutorialHook] {entry.form} doesn't fit on {entry.spot}`)
			continue
		end
		for _ = 1, entry.tier do
			DefenseService.upgrade(player, defense, true)
		end
		table.insert(staged, defense)
	end
	local fromGrid, cells, rotation =
		TutorialSpots.lineOf(HOOK.barricade[1], HOOK.barricade[2], Config.DEFENSES.Barricade.size)
	if not fromGrid or not cells or not rotation then
		warn("[TutorialHook] the Barricade line's spots aren't on one grid")
		return
	end
	RouteService.batch(function()
		for _, cell in cells do
			local defense = DefenseService.place(player, "Barricade", fromGrid, cell[1], cell[2], rotation, true)
			if defense then
				table.insert(staged, defense)
			end
		end
	end)
end

-- Waits until `player`'s character is placed in the arena (PlayerService's trusted position: that placing would
-- undo a teleport) and holds a weapon (LoadoutService.add: a lend before it does nothing, playtest 2026-11-13: fists).
-- Returns their character, or nil when the hook ended or it took too long.
local function placed(player: Player): Model?
	local waited = 0
	while
		running
		and not (PlayerService.position(player) and WeaponService.weaponOf(player))
		and waited < CHARACTER_WAIT
	do
		waited += task.wait(0.1)
	end
	if not running or not WeaponService.weaponOf(player) or not PlayerService.position(player) then
		return nil
	end
	return player.Character
end

-- Shields `character` (an invisible ForceField) and stands `player` at the kill box's exit.
local function standUp(player: Player, character: Model)
	local old = fields[player]
	if old then
		old:Destroy()
	end
	local field = Instance.new("ForceField")
	field.Visible = false
	field.Parent = character
	fields[player] = field
	local stand = TutorialSpots.spot(HOOK.stand)
	if stand then
		PlayerService.teleport(player, stand.CFrame)
	end
end

-- Lends `player` the hook's weapon and its threads, shields them and stands them at the kill box's exit; a new
-- character (a Reset) is stood back there while the hook runs.
function TutorialHook.arm(player: Player)
	player:SetAttribute(WeaponRules.ATTR.AnyWay, true)
	task.spawn(function()
		local character = placed(player)
		if not character then
			return
		end
		local own = WeaponService.weaponOf(player)
		if own and not lent[player] then
			lent[player] = own
		end
		WeaponService.equip(player, HOOK.weapon)
		PerkService.lendThreads(player, HOOK.threads)
		attacksAt = WeaponService.attacksOf(player)
		standUp(player, character)
		stood = true
		if respawns[player] then
			respawns[player]:Disconnect()
		end
		respawns[player] = player.CharacterAdded:Connect(function(new)
			local again = placed(player)
			if again == new then
				standUp(player, new)
			end
		end)
	end)
end

-- Once the player has stood at the kill box's exit (`arm`) for `calm` seconds, starts the horde's wave with a pack
-- already in the Hall's exit walking into them, then packs entering the Hall (`packs`).
function TutorialHook.fight()
	task.spawn(function()
		local waited = 0
		while running and not stood and waited < CHARACTER_WAIT do
			waited += task.wait(0.1)
		end
		task.wait(HOOK.calm)
		if not running then
			return
		end
		match.startWave()
		local stand = TutorialSpots.spot(HOOK.stand)
		if not stand or match.phase() ~= "Combat" then
			return
		end
		local ground = Vector3.new(stand.Position.X, RouteService.heightAt(stand.Position), stand.Position.Z)
		local held: Types.Lure = {
			position = ground,
			radius = HOOK.lure.radius,
			reach = HOOK.lure.reach,
			decoy = false,
			stops = true,
			dead = false,
			hit = function() end,
		}
		lure = held
		EnemyService.addLure(held)
		local pack = HOOK.opening
		for i = 1, pack.count do
			EnemyService.spawnAt(pack.kind, nil, stand.Position, pack.from + (i - 1) * pack.gap)
		end
		-- `count` packs, and more while the troll waits for the player's attacks (fewer than `packCap` enemies out),
		-- so there's always something to hit.
		local packs = HOOK.packs
		local n = 0
		while n < packs.count or not released do
			task.wait(packs.every)
			if not running or match.phase() ~= "Combat" then
				return
			end
			if n >= packs.count and EnemyService.count() >= HOOK.packCap then
				continue
			end
			n += 1
			local kind: Types.EnemyKind = packs.kinds[(n - 1) % #packs.kinds + 1]
			for i = 1, packs.size do
				EnemyService.spawnAt(kind, nil, stand.Position, packs.back + (i - 1) * packs.gap)
			end
		end
	end)
end

-- Holds the troll where it stands and winds up its next slam.
local function slamNext(boss: Folder)
	EnemyService.hold(boss, math.huge)
	BossService.force(boss, "Slam")
end

-- Runs the troll from the moment it spawns: held in slam range of the Core, then `slams` slams.
local function runTroll(boss: Folder)
	local core = arenaPart("Core")
	local corePosition = if core then core.Position else Vector3.zero
	local done, held, slowed = 0, false, false
	local lastShot = boss:GetAttribute(ENEMY.ShotAt)
	local windUp = Config.BOSS_ATTACKS["Slam" :: Types.BossAttack].windUp
	local function stop()
		if slamLoop then
			slamLoop:Disconnect()
			slamLoop = nil
		end
	end
	stop()
	slamLoop = RunService.Heartbeat:Connect(function()
		if not running or fell then
			stop()
			return
		end
		if not boss.Parent then
			-- It reached the Core's end on its own: the Core falls anyway.
			stop()
			if match.phase() == "Combat" and match.coreHp() > 0 then
				TutorialHook.showFall()
				match.hitCore(match.coreHp())
			end
			return
		end
		if not held then
			local position = EnemyService.getPosition(boss)
			local gap = position and Vector3.new(position.X - corePosition.X, 0, position.Z - corePosition.Z).Magnitude
			if (gap and gap <= HOOK.slamRange) or forced then
				held, slamming = true, true
				slamNext(boss)
			end
			return
		end
		-- The last slam lands in slow motion.
		local drawAt = boss:GetAttribute(ENEMY.DrawAt)
		if
			done == HOOK.slams - 1
			and not slowed
			and typeof(drawAt) == "number"
			and MatchClock.now() >= drawAt + windUp - HOOK.slowLead
		then
			slowed = true
			MatchClock.slow(Config.TUTORIAL_MATCH.slow.scale, Config.TUTORIAL_MATCH.slow.seconds)
		end
		local shot = boss:GetAttribute(ENEMY.ShotAt)
		if shot == lastShot then
			return
		end
		lastShot = shot
		done += 1
		local share = math.ceil(match.coreHp() / math.max(HOOK.slams - done + 1, 1))
		if done >= HOOK.slams then
			stop()
			TutorialHook.showFall()
			match.hitCore(match.coreHp())
		else
			match.hitCore(share)
			slamNext(boss)
		end
	end)
end

-- Sends the scripted troll `trollDelay` seconds into the fight, held at the Dock (it keeps the wave going) until
-- the player has attacked `attacks` times since `arm`, then on its way. If it can't spawn, the horde part ends once
-- they have.
function TutorialHook.troll()
	task.spawn(function()
		while running and match.phase() ~= "Combat" do
			task.wait(0.1)
		end
		task.wait(HOOK.trollDelay)
		if not running or match.phase() ~= "Combat" then
			return
		end
		-- Only this troll smashes (EnemyService.setBossesSmash): through the Barricade line, as the hook shows.
		EnemyService.setBossesSmash(true)
		local boss = BossService.spawn(HOOK.troll, "Full")
		EnemyService.setBossesSmash(false)
		if boss then
			BossService.script(boss, true)
			EnemyService.hold(boss, math.huge)
			troll = boss
		end
		local player = match.players()[1]
		while running and player and WeaponService.attacksOf(player) - attacksAt < HOOK.attacks do
			task.wait(0.1)
		end
		if not running then
			return
		end
		released, releasedAt = true, os.clock()
		if boss and boss.Parent then
			EnemyService.hold(boss, 0)
			runTroll(boss)
		else
			slamming = true
		end
	end)
end

-- The horde step's safety net (Config.TUTORIAL_MATCH.hook.watchdog): a troll that hasn't reached the Core slams
-- wherever it is; without one (it never spawned) the horde part ends anyway.
function TutorialHook.force()
	-- Not before the troll has had `watchdog` seconds since its release (which waits for the player's attacks).
	if not running or fell or slamming or not released or os.clock() - releasedAt < HOOK.watchdog then
		return
	end
	warn("[TutorialHook] the troll didn't reach the Core in time: forcing its slams")
	if troll and troll.Parent then
		forced = true
	else
		slamming = true
	end
end

-- The troll step's safety net (`fallWatchdog`): the Core falls now, slams or not (a `mayLose` step, so it can).
function TutorialHook.fallNow()
	-- (A Core at 0 is already falling: MatchService waits `fall` seconds before the reset.)
	if not running or fell or match.phase() ~= "Combat" or match.coreHp() <= 0 then
		return
	end
	warn("[TutorialHook] the Core hasn't fallen: dropping it")
	if slamLoop then
		slamLoop:Disconnect()
		slamLoop = nil
	end
	TutorialHook.showFall()
	match.hitCore(match.coreHp())
end

-- The horde part is over: the troll is at the Core (slamming). The stand's Lure goes.
function TutorialHook.hordeDown(): boolean
	-- Only once the troll is at the Core: the troll step (and its camera, and its safety net) is its slams.
	local down = released and slamming
	if down and lure then
		lure.dead = true
		lure = nil
	end
	return down
end

-- The Core fell in the hook (TutorialService.coreFell, after MatchService reset the wave).
function TutorialHook.onFell()
	if running then
		fell = true
	end
end

function TutorialHook.fell(): boolean
	return fell
end

-- Starts the rewind for `player`: the staged defenses shrink away newest first over `rewind` seconds.
function TutorialHook.rewind(player: Player)
	local now = workspace:GetServerTimeNow()
	player:SetAttribute(ATTR.Rewind, now)
	local count = #staged
	local span = math.max(HOOK.rewind - HOOK.shrink, 0)
	for i = count, 1, -1 do
		local defense = staged[i]
		local at = (count - i) / math.max(count - 1, 1) * span
		if defense.Parent then
			defense:SetAttribute(TutorialRules.UNBUILD_ATTR, now + at)
		end
		task.delay(at + HOOK.shrink, function()
			if running then
				DefenseService.unbuild(defense)
			end
		end)
	end
end

-- Ends the hook for `player`: whatever is still staged goes, their own weapon back, no threads, shield or coins,
-- standing at the spawn.
function TutorialHook.unstage(player: Player)
	running, slamming, troll, stood, forced, released = false, false, nil, false, false, false
	local respawn = respawns[player]
	if respawn then
		respawn:Disconnect()
		respawns[player] = nil
	end
	if lure then
		lure.dead = true
		lure = nil
	end
	if slamLoop then
		slamLoop:Disconnect()
		slamLoop = nil
	end
	for _, defense in staged do
		DefenseService.unbuild(defense)
	end
	table.clear(staged)
	WeaponService.equip(player, lent[player] or Config.DEFAULT_WEAPON)
	lent[player] = nil
	PerkService.lendThreads(player, {})
	local field = fields[player]
	if field then
		field:Destroy()
		fields[player] = nil
	end
	local coins = EconomyService.get(player)
	if coins > 0 then
		EconomyService.spend(player, coins, Enum.AnalyticsEconomyTransactionType.Gameplay, "TutorialRewind")
	end
	player:SetAttribute(WeaponRules.ATTR.AnyWay, nil)
	player:SetAttribute(ATTR.Fall, nil)
	player:SetAttribute(ATTR.Rewind, nil)
	local spawn = arenaPart("PlayerSpawn")
	if spawn then
		PlayerService.teleport(player, spawn.CFrame + Vector3.new(0, 3, 0))
	end
end

function TutorialHook.start(given: Match)
	match = given
end

return TutorialHook
