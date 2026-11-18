--!strict
-- Types shared across modules.

-- Undoes everything a component set up.
export type Cleanup = () -> ()

-- Runs when its tag is added to an instance. See Binder.
export type Component = (instance: Instance) -> Cleanup

-- Returns true when a remote argument has the right type and is in range. See Validate.
export type Checker = (value: unknown) -> boolean

-- Token bucket: refills `perSecond` tokens per second, holds at most `burst`.
export type RateLimit = { perSecond: number, burst: number }

-- Idle = waiting for the first player, Ended = players are being sent back to the lobby. See MatchService.
-- BuyIn: the Core fell and the defeat buy-in is on offer. Perk: a won round's perk card pick (PerkService).
export type MatchPhase = "Idle" | "Build" | "Combat" | "Perk" | "BuyIn" | "Ended"

-- "Range": the test range (RangeService), no waves. "Tutorial": the tutorial match (TutorialRules), solo on Config.TUTORIAL_MATCH.map.
-- "Practice": the Practice Yard (PracticeService), a public Match server's lanes to try your own traps in.
export type MatchMode = "Survival" | "Range" | "Tutorial" | "Practice"

-- A Survival map (Config.SURVIVAL_MAPS, MapRules).
export type MapInfo = {
	id: string,
	title: string,
	-- A test level (its pad in the Test Levels spoke's right bay), not one of the map spokes' maps.
	test: boolean?,
	-- Its group (Config.MAP_GROUPS).
	group: MapGroup,
	-- Its pad's colour (hex).
	color: string,
	-- A time of day the map always has (its own Lighting attributes set it), e.g. Night Market's "Night".
	time: MapTime?,
	-- The scenery round the map (Scenery): "Spooky" for dead trees and crows, "Sky" for a sea of clouds round a
	-- flying island; else the leafy default.
	scenery: SceneryStyle?,
	-- Its waves' enemy counts times this (SurvivalWaves; default 1), for maps whose lanes share them.
	crowd: number?,
	-- Every stage's enemy HP times this (MatchRules.stageHp; default 1), for a map that runs harder than its group.
	hp: number?,
	-- The Config.WAVE_TYPES its runs lean on (SurvivalWaves; content evaluation E1): brought in early, more of them.
	leans: { string }?,
}
export type SceneryStyle = "Spooky" | "Sky"

-- A match's look (VariantRules, 0.5.14.2): the time of day and weather rolled per match, the season from the calendar.
-- Look only: the waves never change.
export type MapTime = "Morning" | "Afternoon" | "Dusk" | "Night"
export type MapWeather = "Clear" | "Rain" | "Fog" | "Snow"
export type MapSeason = "Summer" | "Autumn" | "Winter"
export type MapVariant = { time: MapTime, weather: MapWeather, season: MapSeason }
-- Lighting (and its Atmosphere, ColorCorrection) property values a variant part sets; `brightness` scales Brightness.
export type VariantLook = {
	lighting: { [string]: any }?,
	atmosphere: { [string]: any }?,
	correction: { [string]: any }?,
	brightness: number?,
}

-- A Survival map's group (Config.MAP_GROUPS, user 2026-11-11): easy maps have one lane, normal several, hard ones
-- are larger with sub-cores.
export type MapGroup = "Easy" | "Normal" | "Hard"
-- A Survival stage (Config.STAGES, 1 to its count): enemy max HP times `hp` and wave counts times `count`, and the
-- Dares always on (score only, no coins: PerkService). Kills pay `killPay` times their coins and each cleared wave
-- `clearPay` times its coins (MatchRules.killCoins, clearCoins).
export type StageInfo = { hp: number, count: number, dares: { PerkId }, killPay: number, clearPay: number }
-- A map group's run (Config.MAP_GROUP_RUNS): every stage plays `rounds` waves, the map's first enemy spawn open from
-- wave `lanes[1]`, the next from the next, the last of them opening every spawn left; `bosses[stage]` ends the stage.
export type GroupRun = { extra: number, rounds: number, lanes: { number }, bosses: { BossId }, hp: { number } }

export type MatchResult = "Won" | "Lost" | "Surrendered"

-- Small, medium and large. See DESIGN.md, Enemies.
export type EnemyKind =
	"Goblin"
	| "Orc"
	| "Ogre"
	| "GoblinArcher"
	| "OrcShaman"
	| "GliderGoblin"
	| "SiegeTroll"
	| "WarBoar"
	| "GoblinWarchief"
	| "SiegeEngine"

-- `speed` in studs per second, `size` = body diameter in studs.
-- `knockback` scales every launch: above 1 flies further, below 1 resists.
-- Walking enemies hit the nearest player within `attackReach` studs of their body for `attackDamage`,
-- at most once every `attackCooldown` seconds. `buildUp` scales the stacks a status needs to turn into
-- another (Chilled to Frozen); above 1 takes longer.
export type EnemyStats = {
	maxHp: number,
	speed: number,
	coreDamage: number,
	size: number,
	knockback: number,
	attackDamage: number,
	attackReach: number,
	attackCooldown: number,
	buildUp: number,
	-- Coins a kill pays, split equally between the players in the match.
	reward: number,
	color: Color3,
	-- Also hits defenses in reach (Dazing them), not just players.
	attacksDefenses: boolean?,
	-- Of those it leaves floor traps alone (Ogres: Snares and tiles under its feet don't provoke it).
	sparesFloorTraps: boolean?,
	-- Ranged: shoots players with a bow instead of hitting them (it still hits walls it stops at).
	bow: EnemyBow?,
	-- Caster: each one rolls one of these schools at spawn and casts it instead of hitting players.
	spells: { SpellId }?,
	-- Share of every crowd control it shrugs off for good (Elites), on top of the short-term resistance.
	ccResist: number?,
	-- A boss (Config.BOSSES): its id. `smash` = it walks through blocking defenses (Barricades too), hitting
	-- each it stops at for `wallDamage`.
	boss: BossId?,
	smash: boolean?,
	wallDamage: number?,
	-- A vehicle (the Siege Engine): knocks don't move it (each Slows it instead), so it is never pitted, and
	-- statuses never slow it below Config.VEHICLE_MIN_SPEED (stuns and roots only slow it).
	vehicle: boolean?,
	-- Flying (Config.FLYING): flies its own air lane until a hit or knock grounds it for a while.
	flying: boolean?,
}

-- The bosses (Config.BOSSES; DESIGN: Bosses).
export type BossId = "SiegeTroll" | "GoblinWarchief" | "OgreSiegeEngine"

-- A boss attack (Config.BOSS_ATTACKS).
export type BossAttack = "Slam" | "Roar" | "Boulder" | "Summon" | "LogRoll" | "Charge" | "Mortar"

-- Which version of the run's boss a wave sends: the weaker Mini at the halfway wave, the Full one at the last.
export type BossSize = "Mini" | "Full"

-- A boss attack (BossService), shown as `displayName` when it winds up. It stands still for `windUp` seconds over
-- its telegraph, then strikes, and tries it again `cooldown` seconds later. Slam: players within `radius` studs of
-- its center take `damage`, defenses `defenseDamage` (DefenseService.blast, `edge` of it at the rim) and other
-- enemies are knocked out at `knock` studs per second. Roar: other enemies within `radius` walk `speed` times
-- faster for `time` seconds, once at least `needs` are near. Boulder: a rock at the nearest player in sight
-- within `range`, landing `flight` seconds after the throw where they stood when it wound up: `damage` to players
-- within `radius`, `defenseDamage` to defenses there. Summon: `count` enemies of `kind` from the portal each
-- time its HP falls below one of the `at` shares. LogRoll: a log down a `width` wide lane toward the nearest
-- player in sight within `range` (to the arena's walls, at most `range` long), rolling `speed` studs per
-- second: `damage` to players it rolls over, `defenseDamage` to defenses. Charge: once a player or defense is
-- near its route's next `range` studs, it runs them at `speed` times its speed, trampling players (`damage`) and
-- defenses (`defenseDamage`) within `width` studs of its body and knocking other enemies aside at `knock`.
-- Mortar: `count` shells at the players within `range` (no sight needed), one at each, nearest first, the rest
-- 3/4 to all of `spread` studs around them; each lands like a boulder, `flight` seconds after the shot.
export type BossAttackStats = {
	displayName: string,
	windUp: number,
	cooldown: number,
	color: Color3,
	radius: number?,
	damage: number?,
	defenseDamage: number?,
	edge: number?,
	knock: number?,
	speed: number?,
	time: number?,
	needs: number?,
	range: number?,
	flight: number?,
	kind: EnemyKind?,
	count: number?,
	at: { number }?,
	width: number?,
	spread: number?,
}

-- A boss (Config.BOSSES): the enemy `kind` it is, its `attacks` (in the order it prefers them) and its Mini
-- version, `mini.hp` times the HP (and `size`, `coins`, `coreDamage` likewise), fewer attacks and no smashing
-- (BossRules.stats), colored `mini.color` in its first phase. With a `dismount`, its defeat isn't the end: it
-- comes back as that `kind` where it fell, with those `attacks` (`miniAttacks` for the Mini). With a `crew`,
-- `count` (`miniCount`) ordinary enemies of that `kind` tumble out where it fell.
export type BossStats = {
	displayName: string,
	kind: EnemyKind,
	attacks: { BossAttack },
	dismount: { kind: EnemyKind, attacks: { BossAttack }, miniAttacks: { BossAttack } }?,
	crew: { kind: EnemyKind, count: number, miniCount: number }?,
	mini: {
		displayName: string,
		hp: number,
		size: number,
		coins: number,
		coreDamage: number,
		color: Color3,
		attacks: { BossAttack },
	},
}

-- The trait each Elite rolls at spawn (Config.ELITE_TRAITS).
export type EliteTrait = "Enrage" | "Splitter" | "Bouncer" | "Regenerating" | "Rally" | "Vampiric"

-- An Elite trait (EnemyService), shown in `color` after "Elite" on its label. Enrage: below `below` of its max HP
-- it walks `speed` times faster for good. Splitter: on death it splits into `count` normal copies of its kind,
-- `size` times smaller and paying `coins` of the reward (EnemyRules.split). Bouncer: knocks reach it at `knock`
-- strength, and once one ends it walks `speed` times faster for `time` seconds. Regenerating: `delay` seconds
-- after its last damage it heals `heal` of its max HP per second, never above the next of `steps` equal HP steps
-- above the lowest it has been (EnemyRules.regenCap). Rally: other enemies within `radius` walk `speed` times
-- faster. Vampiric: heals `drain` of the damage it deals to players and defenses.
export type EliteTraitStats = {
	displayName: string,
	color: Color3,
	below: number?,
	speed: number?,
	count: number?,
	size: number?,
	coins: number?,
	knock: number?,
	time: number?,
	delay: number?,
	heal: number?,
	steps: number?,
	radius: number?,
	drain: number?,
}

-- A Caster's school (Config.SPELLS): Hex Dazes a trap, Ward shields enemies, Curse fires a bolt at a player.
export type SpellId = "Hex" | "Ward" | "Curse"

-- A Caster's spell (EnemyService). With a target in `range` studs (Hex: a non-blocking defense not already
-- Dazed; Ward: another enemy without a shield within `radius`; Curse: a living player in sight) it stops and
-- casts for `cast` seconds, then releases it and walks on, casting again `cooldown` seconds after. Hex sends a
-- bolt at `boltSpeed` that Dazes the defense when it lands. Ward gives every enemy within `radius` (itself too)
-- a shield of `shield` times its max HP for `shieldTime` seconds, taking damage before armor and HP. Curse
-- looses a bolt like an arrow (`boltSpeed`, `boltRadius`, `reach`): the player hit takes `damage` and is
-- slowed to `slow` and weakened to `weaken` (BuffService) for `curseTime` seconds. Hushed casters can't cast.
export type SpellStats = {
	displayName: string,
	color: Color3,
	range: number,
	cast: number,
	cooldown: number,
	boltSpeed: number?,
	boltRadius: number?,
	reach: number?,
	radius: number?,
	shield: number?,
	shieldTime: number?,
	damage: number?,
	slow: number?,
	weaken: number?,
	curseTime: number?,
}

-- A Ranged enemy's bow (EnemyService): with a living player in sight within `range` studs of its middle, it
-- stops and draws for `draw` seconds, then looses one arrow straight at where that player is then, flying
-- `arrowSpeed` studs per second for up to `reach` studs; the first player within `arrowRadius` of its line
-- takes `damage`. Arrows stop at walls. It walks on and draws again `cooldown` seconds after the shot.
export type EnemyBow = {
	range: number,
	draw: number,
	cooldown: number,
	damage: number,
	arrowSpeed: number,
	arrowRadius: number,
	reach: number,
}

-- A key of Config.AURAS ("Swift", "Mending"), the aura of an Enchanted enemy. Plain string, like StatusId.
export type AuraId = string

-- An aura's signature particles (AuraLook): wisps streaming upward, crackling sparks, slow rising motes, a
-- shimmering shell, or dark smoke sinking.
export type AuraLook = "Gust" | "Static" | "Mend" | "Ward" | "Gloom"

-- An Enchanted enemy's aura (AuraRules). It reaches `radius` studs along the ground from the enemy's middle, the
-- enemy itself included, and glows `color`. Every optional effect is off when nil; where auras overlap, the
-- strongest of each effect wins (they don't stack).
export type AuraStats = {
	displayName: string,
	color: Color3,
	look: AuraLook,
	radius: number,
	-- Move speed multiplier for enemies in it.
	speed: number?,
	-- Cooldown multiplier for defenses in it.
	cooldown: number?,
	-- The enemy carrying it also hits defenses in reach (Dazing them).
	attacksDefenses: boolean?,
	-- Share of their max HP per second enemies in it heal.
	heal: number?,
	-- Share cut off the duration of statuses landing on enemies in it.
	ward: number?,
	-- Move speed and damage multipliers (below 1) for players in it, as debuffs (BuffService).
	playerSpeed: number?,
	playerDamage: number?,
}

-- A key of Config.ARMOR ("Helmet", "Shield"), an armor piece of an Armored enemy. Plain string, like StatusId.
export type ArmorId = string

-- `mount` = the EnemyLook mount point it sits on, `hpShare` = its HP as a share of the enemy's max HP,
-- `color` its metal color. Damage goes to the pieces in `order` (lowest first).
-- `knockResist`: share of every knock it takes off while worn (ArmorRules.knockResist).
export type ArmorStats = { mount: string, hpShare: number, order: number, color: Color3, knockResist: number }

-- An enemy's pieces left and their HP, outermost first.
export type ArmorState = { { id: ArmorId, hp: number } }

-- See DESIGN.md, Elements.
export type Element = "Physical" | "Heavy" | "Water" | "Fire" | "Ice" | "Shock" | "Goo" | "Rust" | "Magic"

-- Who a hit counts for in the match stats (StatsService): the player by UserId (outlasting a leave), the form
-- that dealt it (a WeaponId or DefenseId) and the placed defense, if one. `player` is set for weapon hits only.
export type Credit = { userId: number, form: string, defense: Model?, player: Player? }

-- A key of Config.STATUSES ("Wet", "Chilled"). Plain string, like WeaponId.
export type StatusId = string
-- Frozen = holds still, Jitter = shakes, Slowed = small stiff moves, Wobble = dizzy sway, Struggle = tugs at
-- its feet.
export type StatusPose = "Frozen" | "Jitter" | "Slowed" | "Wobble" | "Struggle"

-- Crowd control that builds short-term resistance to itself (StatusRules.resist). See DESIGN.md, Crowd-control
-- diminishing returns. Knockback = sideways part of a knock, Launch = upward part.
export type CcKind = "Frozen" | "Shocked" | "Rooted" | "Staggered" | "Knockback" | "Launch"

-- Each time it lands, an effect gains `step` resistance (0-1), which wears off at `decay` per second. It lands
-- at (1 - resistance) strength: shorter for statuses, weaker for knocks; not at all at full resistance.
export type CcStats = { step: number, decay: number }

-- One enemy's resistance to each crowd-control effect: its level when it last landed, and when.
export type CcState = { [CcKind]: { level: number, at: number } }

-- What a status does while an enemy has it. See DESIGN.md, Statuses, and StatusRules.
-- `order` = which look wins on the enemy (lowest first). Applying it again adds a stack, up to `stacks`, and
-- restarts `duration` seconds. A status that `becomes` another turns into it on reaching `stacks` (times the
-- enemy's buildUp). Every optional effect is off when nil.
export type StatusStats = {
	displayName: string,
	order: number,
	color: Color3,
	duration: number,
	stacks: number,
	-- Move speed multiplier when full; partial stacks slow partway.
	speed: number?,
	-- Can't move or attack.
	stun: boolean?,
	-- Can't move, can still attack.
	root: boolean?,
	-- Restarts the enemy's attack when it lands (Staggered).
	interrupts: boolean?,
	-- Switches the enemy's aura off (Hushed).
	hushes: boolean?,
	-- Crowd control: lands shorter as the enemy builds resistance (Config.CC).
	cc: CcKind?,
	-- Damage per second of `dotElement`, per stack.
	dot: number?,
	dotElement: Element?,
	-- Damage taken multiplier when full (partial stacks scale it), only from `damageTakenFrom` when set.
	-- All statuses together raise damage taken by at most Config.DAMAGE_TAKEN_MAX.
	damageTaken: number?,
	damageTakenFrom: { Element }?,
	-- Multiplier on the damage its armor pieces take (Rusted).
	armorDamage: number?,
	-- Multiplier on the damage its attacks deal (Weakened).
	damageDealt: number?,
	knockback: number?,
	becomes: StatusId?,
	-- Statuses it ends when applied.
	removes: { StatusId }?,
	-- Statuses that stop it: applying it ends them instead (Fire dries off Wet).
	blockedBy: { StatusId }?,
	material: Enum.Material?,
	-- How the enemy's body moves while it has it (EnemyAnimator).
	pose: StatusPose?,
	-- Played (Config.SOUNDS) when an enemy gets it.
	sound: string?,
}

-- An enemy with `status` hit by `element`: the status ends, the hit deals `damage` extra and adds `apply`.
-- With `spread`, enemies within that many studs also get `apply`; with `spreadNeeds`, only ones that have that
-- status (which ends), and it chains on from each of them.
export type StatusCombo = {
	displayName: string,
	status: StatusId,
	element: Element,
	damage: number,
	apply: StatusId?,
	-- Stacks of `apply` it adds (1 if nil; Tar Blaze fills Burning).
	applyStacks: number?,
	spread: number?,
	spreadNeeds: StatusId?,
	-- Also knocks off the enemy's outermost armor piece (Shatter).
	knocksArmor: boolean?,
}

-- One enemy's statuses: stacks held, the stacks that fill it, and the server time it ends.
export type StatusState = { [StatusId]: { stacks: number, cap: number, expires: number } }

-- A key of Config.SURFACES ("Puddle", "IcePatch"). Plain string, like StatusId.
export type SurfaceKind = string

-- A floor-cell surface. See DESIGN.md, Surfaces, and SurfaceRules. Enemies standing on it get a stack of
-- each of `statuses` every Config.SURFACE_TICK; it lasts `duration` seconds and fades out over the last
-- Config.SURFACE_FADE.
export type SurfaceStats = {
	displayName: string,
	statuses: { StatusId },
	duration: number,
	color: Color3,
	material: Enum.Material,
	transparency: number,
	-- Particles per second rising from it (0 = none).
	particles: number,
}

-- A cell with `surface` that is hit by `element` (or gets `placed` put on it) turns into `becomes`.
-- With `spread`, the change carries on to connected cells of the same surface, one step at a time.
-- `displayName` pops over the cell when set.
export type SurfaceCombo = {
	surface: SurfaceKind,
	element: Element?,
	placed: SurfaceKind?,
	becomes: SurfaceKind,
	spread: boolean?,
	displayName: string?,
}

-- An upward GridSurface: its CFrame and size. Cells are Config.GRID_CELL_SIZE squares on its top face.
export type Floor = { cframe: CFrame, size: Vector3 }

-- Which way a GridSurface's +Y face points: up, sideways or down. See BuildRules.
export type GridSurface = "Floor" | "Wall" | "Ceiling"

-- Any GridSurface: its CFrame, size and kind. Defenses snap to Config.GRID_CELL_SIZE cells on its +Y face.
-- `blocked` = cells nothing may be placed on ("x_z" keys, BuildRules.block), from NoBuild markers.
-- `holes`: a merged grid's cells under none of its pieces (BuildRules.merge), also in `blocked`.
-- `top`: a Stone Wall's roof (BuildRules.mountFaces), for Config.WALL_TOP_FAMILIES only, whatever their surfaces.
export type Grid = {
	cframe: CFrame,
	size: Vector3,
	surface: GridSurface,
	blocked: { [string]: true }?,
	holes: { [string]: true }?,
	top: boolean?,
}

-- A box volume in the world, such as a NoBuild marker.
export type Box = { cframe: CFrame, size: Vector3 }

-- A map part as a convex shape (BuildRules.solidOf): its corners, the ways its faces point and its edges run, and a
-- sphere around it. `slack`: dressing, which a mount may reach into a little (BuildRules.hitsMap).
export type Solid = {
	center: Vector3,
	radius: number,
	corners: { Vector3 },
	normals: { Vector3 },
	edges: { Vector3 },
	slack: boolean?,
}

-- The map's solids bucketed by XZ chunk (BuildRules.solidIndex).
export type SolidIndex = { buckets: { [string]: { Solid } } }

-- A key of Config.DEFENSES ("SpringPad"). Plain string, like WeaponId.
export type DefenseId = string

-- See DESIGN.md, Defenses. A trap fires on enemies in its trigger zone; a tower picks a target in range; a
-- block only stands in the way (Barricade, Thorn Hedge).
-- An aura works on whoever is in its zone all the time (AuraService).
-- A summon sends out gnomes or draws enemies' attention (SummonService).
export type DefenseKind = "Trap" | "Tower" | "Block" | "Aura" | "Summon"

-- A Gnome Hut's job (Config.CONTRACTS): `count` gnomes each batch, with `hp` and `damage` times the Hut's and an
-- attack every `interval`. `reach` (nil: the Hut's whole zone) is how close they must be, `walks` lets them go to
-- an enemy, `stops` makes a melee enemy that reaches one stand and fight it, `statuses` are given in turn.
export type ContractId = "Brawlers" | "Slingshot" | "Jinxer"
export type ContractStats = {
	displayName: string,
	line: string,
	count: number,
	hp: number,
	damage: number,
	interval: number,
	reach: number?,
	walks: boolean,
	stops: boolean,
	statuses: { string }?,
	-- Its gnomes' coat, and the Hut's roof once picked.
	color: Color3,
	-- Brawlers: every `every`th blow knocks back up to `most` grounded, non-boss enemies in its reach, away from it
	-- at `speed` studs per second sideways and `lift` up (before each enemy's knock resistances).
	bonk: { every: number, speed: number, lift: number, most: number }?,
}

-- Something enemies go for instead of players (SummonService): where it is, how wide, whether Ranged enemies aim
-- at it (`decoy`), whether melee enemies stop for it (`stops`), and what a blow does to it. Shared and changing.
-- A `box` (half its size across X and Z, a map's sub-core, SubCoreService) is measured to its sides instead of
-- `radius`, and `reach` (studs) stops enemies that far further out than their attack reach.
export type Lure = {
	position: Vector3,
	radius: number,
	decoy: boolean,
	stops: boolean,
	dead: boolean,
	hit: (damage: number) -> (),
	box: Vector3?,
	reach: number?,
}

-- Which enemy in range a tower attacks: the one furthest along the path, the one with the most HP, or the
-- nearest.
export type TargetMode = "First" | "Strongest" | "Closest"

-- What a player buff changes (ModifierRules): Speed, Damage and Regen (HP regen rate) are multipliers,
-- Resistance the share of incoming damage taken off.
export type BuffKind = "Speed" | "Damage" | "Resistance" | "Regen"

-- A shop good (Config.GOODS, ShopRules): a Potion or Kit goes into the tray to use later, a Patch works on buying.
-- `icon` is an Icons kind; `heal`, `buff` (lasting a round or the run), `repair` (own or the team's defenses) and
-- `barricades` say what using it does.
export type GoodKind = "Potion" | "Kit" | "Patch"
export type Good = {
	displayName: string,
	kind: GoodKind,
	order: number,
	icon: string,
	color: Color3,
	cost: number,
	text: string,
	heal: number?,
	buff: { kind: BuffKind, value: number, lasts: "Round" | "Run" }?,
	repair: ("Own" | "Team")?,
	barricades: number?,
	cogs: number?,
	stockOnly: boolean?,
	autoRepair: boolean?,
	helper: string?,
	secondChance: boolean?,
}

-- Which way a defense's hit launches enemies: along its arrow, straight out of its surface, away from its
-- zone's middle, in to its zone's middle (skidding to a stop there, `knockback` the fastest), or not at all.
export type PushMode = "Facing" | "Outward" | "Radial" | "Inward" | "None"

-- How a defense looks when it fires (the client's Defense component): a plate pushed out of its face across
-- the zone, a blob dropped to the floor, a straight beam, droplets raining across the zone, a zigzag bolt
-- that jumps along its chain, puffs bursting up across the zone (patches on the floor), puffs streaming out
-- of its face and spreading across the zone (sprays and breath), arrows flying to its target and the rest of its
-- volley, a ball on a rope swinging across the zone along its facing, or a claw shooting out across the zone,
-- snapping shut and yanking back (its own model, DefenseModel).
-- Ball: a ball flying to its target and bouncing on along its Chain (the Ricochet family).
-- Wheel: its wheel spins all the time and sparks when it cuts (Thornwheel). Chakram: a blade flies to the zone's
-- end and back (Chakram Launcher). Pulse: a ring spreads over its zone (auras).
export type ShotStyle =
	"Striker"
	| "Drop"
	| "Beam"
	| "Shower"
	| "Bolt"
	| "Flare"
	| "Spray"
	| "Arrow"
	| "Swing"
	| "Claw"
	| "Ball"
	| "Wheel"
	| "Chakram"
	| "Pulse"

-- See DESIGN.md, Defenses: each family keeps its identity.
-- A stat's icon (Icons, the Codex's STATS group): Damage, Clock (cooldown, attack interval, seconds), Range,
-- Knockback, Launch (height), Heart (health), Swing (width), Pierce (enemies per shot), Bounces, Area (blast or
-- puddle size), Chain (lightning reach, hits passed on), Stacks (status stacks per hit), Volley (arrows per
-- volley). Perk rows also use Coin and Trophy (score).
export type StatId =
	"Damage"
	| "Clock"
	| "Range"
	| "Knockback"
	| "Launch"
	| "Heart"
	| "Swing"
	| "Pierce"
	| "Bounces"
	| "Area"
	| "Chain"
	| "Stacks"
	| "Volley"
	| "Coin"
	| "Trophy"
	| "Speed"
	| "Shield"
	| "Skull"

-- What a perk row's ▸ "when" icons (PerkRules.rows, Icons, the Codex) stand for besides statuses and traits: an
-- enemy under a share of its HP, a large enemy, one flying or skidding from a knock, a critical hit, a trap, move
-- speed, damage taken (Shield), spellcasters, enemy archers, shot at first, stopping attacks and spells.
export type ConditionId =
	"LowHp"
	| "Big"
	| "Airborne"
	| "Crit"
	| "Trap"
	| "Speed"
	| "Shield"
	| "Caster"
	| "Ranged"
	| "AimFirst"
	| "Stop"

-- An enemy's traits as icons (over its head, perk rows, the Codex).
export type TraitId = "Elite" | "Boss" | "Armor" | "Aura" | "Marked" | "Bounty"

-- Any icon a perk row shows (an Icons kind): a StatId, ConditionId, TraitId or StatusId, Skull (enemies, a kill),
-- Wave or Synergy (Pairs with). A string, as StatusId is.
export type RowIcon = string

export type DefenseFamily =
	"Barricade"
	| "Kinetic"
	| "Sentry"
	| "Ricochet"
	| "Elemental"
	| "Rune"
	| "Mechanical"
	| "Support"
	| "Summoning"

-- Where a defense's effect lands. A box (`size` along `cframe`'s axes, centered on it), or with `round` a
-- cylinder standing along `cframe`'s Y axis, `size.X` across and `size.Y` tall. See DefenseRules.zone.
export type Zone = { cframe: CFrame, size: Vector3, round: boolean }

-- `order` sorts the build menu. A defense mounts on any of its `surfaces` and covers `size` x `size` cells;
-- `height` = how far it stands off the surface and `reach` = how far its effect reaches sideways (ignoring
-- height) from the footprint's middle, in studs. Placing it costs `cost` coins.
-- A trap fires once an enemy touches its zone; a tower once one is in range, at the `target` it picks. Either
-- then waits `cooldown` seconds. Its hit lands `windup` seconds after firing (the animation), on every enemy
-- in the zone (traps) or on the target (towers): `damage` of its element, a stack of `status` if set, and a
-- launch at `knockback` studs per second the `push` way plus `lift` upward. It plays `sound` (Config.SOUNDS).
-- Optional extras: a tower's hit also lands on every enemy within `splash` studs of its target, and jumps on
-- to enemies within `chain` studs (that have `chainNeeds`), one hop at a time. Each hit leaves the surface
-- `leaves` on the floor cells within `leavesRadius` studs (traps: under the zone's middle; towers: under the
-- target).
export type DefenseStats = {
	displayName: string,
	order: number,
	starter: boolean,
	-- Coins to buy it in the shop (ShopRules).
	price: number,
	family: DefenseFamily,
	surfaces: { GridSurface },
	kind: DefenseKind,
	element: Element,
	cost: number,
	size: number,
	height: number,
	reach: number,
	color: Color3,
	cooldown: number,
	windup: number,
	damage: number,
	knockback: number,
	lift: number,
	push: PushMode,
	-- "Inward" only: share of the pull lost at the edge of its reach, less toward the middle (Lodestone Rune).
	pullFalloff: number?,
	-- "Inward" only: when a firing pulls two or more enemies, they bump together (DefenseService.crunch): each
	-- takes this share of `damage` per other one pulled (at most Config.CRUNCH.max others) and is Staggered.
	crunch: number?,
	-- A Setup form: it slows, holds, pulls or weakens enemies for the damage forms rather than killing them
	-- itself (the Codex and form cards tag it).
	setup: boolean?,
	status: StatusId?,
	-- Instead of `status`: each enemy hit gets the next of these in turn (Jinx Sigil).
	statusCycle: { StatusId }?,
	-- Large enemies (Config.LARGE_ENEMY_SIZE) get these instead of `status` (Snare: Staggered, not Rooted).
	largeStatuses: { StatusId }?,
	-- Scales how long the statuses it gives last (Snare: its Root holds longer than Bramble Bed's).
	statusLength: number?,
	-- Stacks of its element's status (Config.ELEMENT_STATUS) each hit adds; 1 when nil (Icicle Tiles: 2, since a 2x2
	-- line is crossed in half as many tiles).
	elementStacks: number?,
	-- Smaller enemies take this share of `damage` (Iron Claw: weak vs small ones); all of it when nil.
	smallDamage: number?,
	-- Traps only: hits at most this many enemies, those nearest the zone's middle; all of them when nil.
	targets: number?,
	-- With `targets`: large enemies in the zone are picked before smaller ones.
	prefersLarge: boolean?,
	-- A grabbing wall trap (Iron Claw): each enemy it hits is dragged to the foot of its wall (EnemyService.knock,
	-- dragged); a large one (and every boss) is instead held still for `grip` seconds (EnemyService.grip), then
	-- dragged `nudge` studs toward the wall and let go. With `dragsLarge`, large enemies but bosses are dragged too.
	grip: number?,
	nudge: number?,
	dragsLarge: boolean?,
	-- Never targets airborne flyers, nor fires for them alone.
	skipsFlyers: boolean?,
	-- Traps only: each enemy on it is hit on its own every cooldown while it stays on, instead of the trap firing
	-- once per cooldown at whoever is on it then.
	contact: boolean?,
	-- Contact traps only: each hit in a row on an enemy that stays on deals this share of `damage` more (0.5 =
	-- +50%), up to `heatMax` times `damage` (full heat); stepping off starts it over (Hot Coals).
	heat: number?,
	heatMax: number?,
	-- With `heat`: each hit at full heat also gives Burning to enemies within this many studs of the target.
	wildfire: number?,
	-- Thread behaviours (Types.PerkStats): a knock's wall slam deals `wallSlam` times as much; a launched enemy
	-- lands with a `crash`; enemies smaller than large are Rooted for `pin` seconds; a Snare's `snapback` yanks its
	-- enemy that many studs back along its path; `rootsLarge` gives large enemies but bosses its `status`, not its
	-- `largeStatuses`; `hover` (a chakram), `hotFeet` (a contact trap's leavers) and `shardBurst` as their types say.
	wallSlam: number?,
	crash: PerkCrash?,
	pin: number?,
	snapback: number?,
	rootsLarge: boolean?,
	hover: PerkHover?,
	hotFeet: PerkFootprints?,
	shardBurst: PerkShards?,
	-- Traps only: hits whoever is in its zone a second time, its windup after the first hit (the way back).
	returns: boolean?,
	-- Traps only: checks its zone every frame, not every Config.DEFENSE_TICK, so it fires the instant an enemy
	-- touches it (Snare, Chakram Launcher).
	quick: boolean?,
	-- Wall traps only: its zone reaches this many cells past its footprint on each side along the wall
	-- (Thornwheel), so quick enemies stay in it longer.
	zonePad: number?,
	-- Auras only (AuraService); `cooldown` is how often it pulses. HP per second to players in it (Healing Flower).
	heal: number?,
	-- Walk speed multiplier and share of damage taken off for players in it (War Banner).
	speedBuff: number?,
	resistBuff: number?,
	-- Draws its zone on the ground all the time, for players to see where its effect ends: "Players" for an aura on
	-- players (War Banner, a solid rim in its colour), "Defenses" for one on other traps (Mana Crystal, a dashed rim
	-- in Config.DEFENSE_AREA_COLOR).
	showsArea: ("Players" | "Defenses")?,
	-- Share of the cooldown of traps and towers in it cut (Mana Crystal).
	cooldownCut: number?,
	-- Enemies it tags per wave, and the coins each pays when killed (Bounty Board).
	bounties: number?,
	bountyCoins: number?,
	-- Summons only (SummonService). Gnome Hut: picks a Contract; `cooldown` between batches, `damage` per gnome hit.
	contracts: boolean?,
	gnomeHp: number?,
	gnomeLife: number?,
	-- Decoy Dummy: enemies go for it (give it `smashable` and `hp`).
	decoy: boolean?,
	-- Towers only; "First" when nil.
	target: TargetMode?,
	-- Towers only: each shot also hits this many enemies in range in all, the next ones by its `target` mode.
	volley: number?,
	-- Its hits skip armor and go straight to HP (Ballista).
	piercesArmor: boolean?,
	-- Towers only: each shot goes on through this many enemies behind the one it hits (DefenseRules.pierce).
	pierce: number?,
	-- Towers only (Ricochet): each shot is a ball flying straight through enemies (hitting each once per leg) and
	-- bouncing off walls and Barricades this many times (DefenseRules.ricochetLegs), each leg doing
	-- `bounceFalloff` of the one before. `ballSpeed` = studs per second (Config.RICOCHET.speed if unset); with
	-- `ballHop` it follows the floor, dropping off ledges and into pits: each wall bounce kicks it this many studs
	-- up, falling with the gravity that makes that hop `hopLength` long (DefenseRules.ballTracks; Boulder Cannon).
	bounces: number?,
	bounceFalloff: number?,
	ballSpeed: number?,
	ballHop: number?,
	hopLength: number?,
	-- Ricochet (Magnet Core): each wall bounce pulls enemies near it in, at this many studs per second.
	magnet: number?,
	-- Ricochet (Split Shot): after its last bounce the ball splits into this many fragments fanning out.
	split: number?,
	-- One more status every hit gives, on top of `status` or `largeStatuses` (Barbed).
	extraStatus: StatusId?,
	-- More stacks of each status a hit gives, element ones too (Potent).
	stacks: number?,
	-- Towers only: the enemies it shoots first, and its damage to them and others (Mage Hunter, Boss Hunter).
	prey: { PerkPrey }?,
	-- Towers only: studs its zone reaches above Config.TOWER_ZONE_HEADROOM (Skyhunter).
	headroom: number?,
	sound: string,
	-- Played when it is placed; Config.SOUNDS.PlaceSet when nil.
	placeSound: string?,
	shot: ShotStyle,
	splash: number?,
	chain: number?,
	chainNeeds: StatusId?,
	leaves: SurfaceKind?,
	leavesRadius: number?,
	-- Seconds its surface lasts, when not the surface's own Config.SURFACES duration (Lava Cauldron's short pool).
	leavesFor: number?,
	-- Traps only: every `boltEvery` times it fires, `boltDamage` of Shock strikes the Wet enemy in its zone with
	-- the most HP, Config.BOLT_DELAY after its hit (Storm Cloud). It waits for the next one when none is Wet.
	boltEvery: number?,
	boltDamage: number?,
	-- Floor defenses only: enemies can't walk through it and route around it (FlowField); it may not seal
	-- every route. A `smashable` one can be smashed: routes may go through it at Config.HEDGE_ROUTE_COST per
	-- cell (always when there is no way around, so it may seal), and enemies that walk into it stop and attack
	-- it until it falls (DefenseService). One with `damage` is also a trap whose zone (`reach`) hugs its body: it
	-- hits every enemy touching it each `cooldown` (thorns).
	blocks: boolean?,
	-- Max HP (Durability). Unset in Config: UpgradeRules fills it from Config.DEFENSE_HP for its tier.
	hp: number?,
	-- Enemies attack it with their hits (Thorn Hedge); others are only Dazed by attacks (DefenseService).
	smashable: boolean?,
	-- In every loadout without a slot (Barricade): never a starter pick or a shop offer.
	always: boolean?,
	-- Shares the build bar tile of that `always` defense: its key cycles through them (Wall Block, Canopy).
	under: DefenseId?,
	-- A mount: a piece that gives traps this surface where the map has none (BuildRules.mountFaces). "Wall": its
	-- four sides; "Ceiling": the underside of a roof `height` up on corner posts, over floor cells it leaves free.
	mount: GridSurface?,
	-- May be placed as a line of copies in one go (dragging, RequestPlaceLine).
	line: boolean?,
	-- The player picks its facing (Config.DEFENSES); otherwise BuildRules.placedRotation fixes it.
	turns: boolean?,
	-- Threads (PerkRules.specialize). Bonus damage on some hits (PerkRules.bonusFor), and a kill's burst.
	bonuses: { PerkBonus }?,
	killBlast: PerkBlast?,
	-- War Banner: damage multiplier for players in it. Mana Crystal: power multiplier for traps in it.
	damageBuff: number?,
	crystalPower: number?,
	-- Gnome Hut: share of damage armor takes off a gnome, extra gnomes per batch, damage per nearby gnome, a status
	-- its gnomes give, and a gnome's blast when it falls. Decoy Dummy: its pulse and its blast when it breaks.
	gnomeArmor: number?,
	gnomeExtra: number?,
	gnomeAura: number?,
	gnomeStatus: StatusId?,
	gnomeBlast: PerkDeathBlast?,
	-- Lucky Charm (Jinxers), Scatter Shot and Sharp Stones (Slingshots).
	gnomeCharm: PerkCharm?,
	gnomeScatter: PerkScatter?,
	gnomeCrit: PerkNth?,
	-- Every pulse its threads give it, each on its own.
	decoyPulses: { PerkPulse }?,
	decoyBlast: PerkDeathBlast?,
	-- Exactly UpgradeRules.MAX_TIER, in order, or none (never upgrades).
	upgrades: { DefenseTier },
}

-- One upgrade of a defense (UpgradeRules): what it costs and the stats it changes. The rest carry over.
export type DefenseTier = {
	cost: number,
	damage: number?,
	cooldown: number?,
	reach: number?,
	knockback: number?,
	lift: number?,
	splash: number?,
	chain: number?,
	volley: number?,
	bounces: number?,
	pierce: number?,
	leavesRadius: number?,
	boltDamage: number?,
	hp: number?,
	heal: number?,
	speedBuff: number?,
	resistBuff: number?,
	cooldownCut: number?,
	bounties: number?,
	bountyCoins: number?,
	gnomeHp: number?,
	gnomeLife: number?,
}

-- A placed defense's body (BuildRules.bodyOf), for enemies that attack defenses.
export type DefenseBody = { instance: Model, cframe: CFrame, size: Vector3, floorTrap: boolean? }

-- Why a placement fails (nil = it fits). See BuildRules.canPlace.
export type PlaceProblem =
	"WrongSurface"
	| "Blocked"
	| "TooFar"
	| "TooPoor"
	| "Seals"
	| "PlayerInside"
	| "NotYourLane"
	| "NotTheTile"
	| "NotTheForm"
	| "MapInWay"
	| "OffTop"

-- A floor cell: the index of its floor and its column and row on that floor (0-based).
export type Cell = { floor: number, x: number, z: number }

-- A key of Config.WEAPONS ("RepeaterCrossbow", "WarHammer"). Plain string: the checker widens singleton keys,
-- so check unknown values with WeaponRules.toWeapon.
export type WeaponId = string

-- The shared system a weapon form is built on (Config.WEAPON_FRAMEWORKS; DESIGN: Weapons).
export type WeaponFramework = "Blade" | "Polearm" | "Blunt" | "Bow" | "Crossbow" | "Wand" | "Thrown" | "Unarmed"

-- How a framework finds its hits. Arc: every enemy within `range` studs and `arc` degrees of the level aim (a form with `thrust`: on a straight line instead).
-- Ray: the first enemy along the aim ray (within `width` studs of it), up to `range` studs. Thrown: flies out
-- along the aim at `speed` up to `range` studs (or a wall); the first enemy within `width` of it is hit, and it
-- bounces on to the nearest enemy in sight within `bounceReach` studs it hasn't hit, `bounces` times, then flies
-- back to the thrower (WeaponRules.boomerangStep), who throws again once it's back. Missile: a
-- homing bolt at `speed` studs per second that locks onto the enemy nearest the aim, flies off at a random angle
-- and curves onto it (WeaponRules.missileHeading), hitting the first enemy within `width` of it, up to `range`
-- studs of flight or a wall. Arrow: an arrow at `speed` studs per second, lofted so it comes down on what the aim
-- points at (WeaponRules.arrowLoft): straight for its first ARROW_STRAIGHT studs, then falling; it hits the first
-- enemy within `width` of it, until a wall, the floor or `range` + ARROW_OVERFLY studs of flight. Every framework
-- but Arc gets the aim camera.
export type WeaponHitShape = "Arc" | "Ray" | "Thrown" | "Missile" | "Arrow"

-- What the hand holds (WeaponService) and how the arms move (WeaponAnimator).
export type WeaponModel =
	"Hammer"
	| "Crossbow"
	| "Fists"
	| "Sword"
	| "Wand"
	| "Bow"
	| "Boomerang"
	| "Bomb"
	| "Spear"
	| "Halberd"
	| "Greatsword"
	| "Daggers"
	| "Maul"
	| "Flail"
	| "Staff"
	| "Book"
export type WeaponMotion =
	"Overhead"
	| "Shoot"
	| "Punch"
	| "Slash"
	| "Throw"
	| "Cast"
	| "Draw"
	| "Thrust"
	| "Sweep"
	| "HalberdSweep"
	| "Stab"
	| "Slam"
	| "Channel"
	| "GreatSweep"

export type FrameworkStats = {
	displayName: string,
	hit: WeaponHitShape,
	model: WeaponModel,
	motion: WeaponMotion,
}

-- A sound effect: Roblox audio asset id ("" = silent for now), volume and base pitch (PlaybackSpeed).
export type SoundEffect = { id: string, volume: number, pitch: number }

-- A Robux developer product or game pass (Marketplace): its id (0 = not created yet) and shown name. The
-- price comes from Roblox (Products).
export type Product = { id: number, name: string }

-- How long a contextual offer shows and how soon it may show again (Offers), in seconds.
export type OfferTiming = { duration: number, cooldown: number, products: { string }? }

-- One player's contextual offers (OfferRules): the one showing and until when, and when each last showed.
export type OfferState = { current: string?, endsAt: number, shownAt: { [string]: number } }

-- The team's Overclock timer (OfferRules): `left` seconds of it remain while paused; while it runs (in combat),
-- it ends at server time `endsAt` instead.
export type OverclockTimer = { left: number, endsAt: number? }

-- One hit of an attack, `at` seconds after it starts (the swing's windup or a burst's later shots). `status`
-- adds one stack to each enemy it hits.
export type WeaponStrike = { at: number, status: StatusId? }

-- One attack's timing, reach and force (WeaponRules.link): the form's numbers, or a chain step's where it sets
-- them. `interval` = seconds until the next attack may start.
export type WeaponLink = {
	interval: number,
	strikes: { WeaponStrike },
	damage: number,
	range: number,
	arc: number,
	knockback: number,
	lift: number,
	element: Element,
	-- Pulling (negative knockback): see WeaponStats.pullStop.
	pullStop: number?,
}

-- A step of a chained form (`chain`): the numbers it changes for that attack (nil keeps the form's).
export type WeaponChainStep = {
	interval: number?,
	strikes: { WeaponStrike }?,
	damage: number?,
	range: number?,
	arc: number?,
	knockback: number?,
	lift: number?,
	element: Element?,
	-- Pulling (negative knockback): enemies within this many studs of the player aren't pulled (Halberd's hook).
	pullStop: number?,
}

-- A weapon form: its framework plus its own numbers. `order` sorts the picker. An attack (one tap, repeated
-- while held) runs every strike in `strikes`; the next may start `interval` seconds after it. Each hit launches
-- the enemy away from the player at `knockback` studs per second, plus `lift` upward (both 0 = no knock).
export type WeaponBomb = { flight: number, fuse: number, radius: number, sound: string }
export type WeaponBurst = { radius: number, share: number, max: number, sound: string? }
export type WeaponStats = {
	displayName: string,
	order: number,
	starter: boolean,
	-- Coins to buy it in the shop (ShopRules).
	price: number,
	framework: WeaponFramework,
	element: Element,
	damage: number,
	interval: number,
	range: number,
	arc: number,
	knockback: number,
	lift: number,
	strikes: { WeaponStrike },
	-- Attacks in a row cycle through these steps (WeaponRules.chainStep); nil = every attack the same.
	chain: { WeaponChainStep }?,
	-- Ray, Thrown, Missile and Arrow: studs beside the ray or the flying weapon a body may be and still be hit (default 0).
	width: number?,
	-- Missile, Arrow and Thrown: studs per second it flies.
	speed: number?,
	-- Thrown: a lobbed bomb instead of a returning throw: `flight` seconds in the air, `fuse` seconds where it lands,
	-- then a blast hitting every enemy in sight within `radius` studs, `sound` playing at it (WeaponRules.bombPoint).
	bomb: WeaponBomb?,
	-- Thrown: times it bounces on to another enemy after the first hit, and how far (studs) it looks for one.
	bounces: number?,
	bounceReach: number?,
	-- Arc: hits every enemy within this many studs of a straight line along the aim, `range` long, instead of the `arc`.
	thrust: number?,
	-- Arc: hits only the nearest enemy in the arc.
	single: boolean?,
	-- Seconds before its first strike that the arm finishes its swing (a flail's ball lands after the arm).
	strikeLag: number?,
	-- True when large enemies (DefenseRules.isLarge) shrug off its knockback.
	knocksSmallOnly: boolean?,
	-- Override the framework's held model and arm moves for this form.
	model: WeaponModel?,
	motion: WeaponMotion?,
	-- Arrow: looses `count` arrows at once, evenly over `spread` degrees (WeaponRules.fanAims).
	fan: { count: number, spread: number }?,
	-- Bow model: length of each limb, nil = the standard bow's.
	bowLimb: number?,
	-- More enemies each shot goes through, added to Penetration's. Ray only.
	pierce: number?,
	-- Pulling (negative knockback): enemies within this many studs of the player aren't pulled, so none overshoot.
	pullStop: number?,
	-- Pulling: seconds added before the next attack after pulling a large enemy (DefenseRules.isLarge).
	largePullReload: number?,
	-- Crossbow model: fittings in place of the Repeater's magazine and lever.
	crossbowKit: ("Arbalest" | "Hook")?,
	-- Ray: thickness of the shot's tracer, nil = the standard 0.25.
	tracerWidth: number?,
	-- Missile: leaves straight along the aim and turns toward its target at most this many degrees per second,
	-- nil = the Spark Wand's wide launch and full homing.
	turnRate: number?,
	-- Missile: diameter of the glowing bolt, nil = the standard 0.7.
	boltSize: number?,
	-- Missile: instead of flying, each strike lands at once along the aim, drawn as one held beam (Sunbeam Staff).
	beam: boolean?,
	-- Missile: bursts where it stops on an enemy or a wall, hitting up to `max` other enemies in sight within `radius`
	-- studs for `share` of the damage, nearest first; `sound` plays at the burst.
	burst: WeaponBurst?,
	-- Momentum (Greatsword): each strike in a row that hits adds `per` damage, up to `max` strikes; a strike that
	-- hits nothing, or `lapse` seconds without a hit, starts it over (WeaponRules.streakBoost).
	streak: { per: number, max: number, lapse: number }?,
	-- `per` more damage for each status on the enemy, up to `cap` more (WeaponRules.debuffMultiplier).
	debuffBonus: { per: number, cap: number }?,
	-- A direct hit on an enemy that already has `status` deals `multiplier` times (WeaponRules.statusBonus).
	statusBonus: { status: StatusId, multiplier: number }?,
	-- A pulled enemy whose flight or skid touches a wall or another enemy takes a slam of this share of the hit's
	-- damage and is Staggered (EnemyService.pullSlam).
	pullSlam: number?,
	-- Seconds each hit Marks the enemy (a tag towers prefer; EnemyService.mark), nil = none.
	marks: number?,
	color: Color3,
	-- Camera kick per strike for the attacker, in degrees.
	recoil: number,
	-- Config.SOUNDS keys: as the attack starts and with each strike (nil = none), and where it hurts an enemy or a
	-- training dummy (HitWeapon; in place of EnemyHit). Played through WeaponSounds (a skin may swap them).
	startSound: string?,
	strikeSound: string?,
	hitSound: string,
}

-- `count` enemies of `kind`, the first `delay` seconds into the wave (default 0), then one every `interval` seconds.
-- `armor` = the pieces each one wears (Armored), if any; `aura` = its aura (Enchanted), if any; `elite` = they
-- are Elites (Config.ELITE).
export type WaveGroup = {
	kind: EnemyKind,
	count: number,
	interval: number,
	delay: number?,
	armor: { ArmorId }?,
	aura: AuraId?,
	elite: boolean?,
}

-- One combat phase. Its groups spawn side by side.
export type Wave = { WaveGroup }

-- One account level's new player hints (Config.NEW_PLAYER_HINTS). `only`: just for players who never won the
-- tutorial (Skipped) or just for those who did (Taught); everyone without it.
export type HintAudience = "Skipped" | "Taught"
export type TutorialHint = { wave: number, phase: MatchPhase, icon: string, text: string, only: HintAudience? }
export type NewPlayerHints = { hints: { TutorialHint } }
export type TutorialCard = { icon: string, text: string, only: HintAudience? }

-- One enemy due `at` seconds after the combat phase starts. See WaveRules.
export type WaveSpawn = {
	at: number,
	kind: EnemyKind,
	armor: { ArmorId }?,
	aura: AuraId?,
	elite: boolean?,
	-- The run's boss, in this size (WaveRules.withBoss); `kind` is its enemy kind.
	boss: BossSize?,
}

-- A walkable polyline. `starts[i]` = distance along the path at `points[i]`; `widths[i]` = the free half-width
-- there (FlowField; lanes narrow where it is under Config.ENEMY_LANE_HALF_WIDTH). See EnemyRules.
export type EnemyPath = { points: { Vector3 }, starts: { number }, length: number, widths: { number }? }

-- A Tumble Pit volume. Enemies whose center drops over its footprint fall in and are defeated.
export type Pit = { cframe: CFrame, size: Vector3 }

-- Everything enemy motion needs to know about the arena. `routes` are the ways from the spawns to the Core
-- (see FlowField); each enemy walks one. `min`/`max` bound the floor (X and Z only); the floor is flat at
-- the path's height. `walls` = the walk grid (FlowField.Grid has these fields too): knocked enemies bounce off
-- its closed cells, its edge and the `blocked` cells (standing blocking defenses and checkpoint gates, BuildRules.blockedCells, set
-- just before each plan). See EnemyRules.
export type EnemyField = {
	routes: { EnemyPath },
	pits: { Pit },
	min: Vector3,
	max: Vector3,
	walls: WalkGrid?,
	blocked: { [number]: true }?,
	-- Knock tuning (the lobby's; a match leaves them nil): a hit on one of `propCells` (a prop) never slams and
	-- bounces keeping `propKeep`; any other solid slams at `slamSpeed` or more.
	propCells: { [number]: true }?,
	slamSpeed: number?,
	propKeep: number?,
	-- Seconds a body slammed in the air sticks to the wall, turning upright and sliding down it (nil: it falls).
	slamSlide: number?,
	-- A knocked body keeps its whole radius from walls (a fine grid; a match's coarse one caps it, WALL_REACH).
	fullReach: boolean?,
	-- The Stone Walls airborne flyers climb over (EnemyRules.lift).
	overfly: { Overfly }?,
}

-- A Stone Wall's body as flyers see it (EnemyRules.overflyAt): `cframe` at the middle of its roof, `size` its body.
export type Overfly = { cframe: CFrame, size: Vector3 }

-- A walk grid's cells (FlowField): numbered column + (row - 1) * columns from the cell at `min`.
-- `height`/`slope`/`below`: the floor heights (FlowField.Grid), when known.
export type WalkGrid = {
	min: Vector3,
	cell: number,
	columns: number,
	rows: number,
	open: { [number]: true },
	height: { [number]: number }?,
	slope: { [number]: Vector2 }?,
	below: { [number]: { number } }?,
}

-- A launch: from `origin` (ground position, may be in the air) with `velocity` at server time `at`.
-- `rejoinMax` = the furthest path distance the enemy may walk back onto, so knocks never move it forward.
-- `speed`: how fast it walks back to the path.
export type Knock = { origin: Vector3, velocity: Vector3, at: number, rejoinMax: number, speed: number }

-- One straight stretch of a knock's flight or skid: from ground point `start` at server time `at` with
-- horizontal `velocity` (a skid slows by Config.KNOCK_FRICTION). `bounce` = it starts at a wall bounce.
-- A leg of a knock. `bounce` when it starts off a wall; `slam` the impact speed when that wall stopped it.
export type KnockLeg = { at: number, start: Vector3, velocity: Vector3, bounce: boolean, slam: number? }

-- Air: flying. Slide: skidding to a stop. Return: walking back to the path. Fall: dropping into a pit.
export type KnockPhase = "Air" | "Slide" | "Return" | "Fall" | "Walk"

-- A knock worked out end to end. Times are server times. After `endsAt` the enemy walks from
-- `rejoinDistance`, or is defeated if `pitted`. See EnemyRules.plan.
export type KnockPlan = {
	knock: Knock,
	-- The enemy's route, which it walks back onto.
	path: EnemyPath,
	radius: number,
	speed: number,
	landAt: number,
	-- The flight's legs (height comes from the launch alone) and the skid's, each ending where the next starts.
	flight: { KnockLeg },
	slide: { KnockLeg },
	returnAt: number,
	-- The walk back: from where the skid stopped, around walls, to `rejoinDistance` on `path`.
	returnPath: { Vector3 },
	rejoinDistance: number,
	-- Set when the enemy falls into a pit: where and when it starts dropping, and the pit it drops into.
	fallAt: number?,
	fallStart: Vector3?,
	fallVelocity: Vector3?,
	pit: Pit?,
	pitted: boolean,
	endsAt: number,
	-- A slam in the air on a field with slamSlide: when it hit, the height it stuck at, and when it would have
	-- landed without sliding (the flight's spin keeps that pace).
	slamAt: number?,
	slamHeight: number?,
	airEnd: number?,
}

-- What a match place runs. The lobby notes it server to server (Common.Teleport). `party` lists the user IDs allowed in;
-- nil lets anyone in (a test match started straight in the match place). `weapons` maps
-- tostring(userId) to the weapon picked in the lobby (string keys survive the note); missing entries
-- get Config.DEFAULT_WEAPON. `traps` maps it the same way to the starter traps picked there (LoadoutRules.pickTraps).
export type MatchSetup = {
	mode: MatchMode,
	map: string,
	party: { number }?,
	weapons: { [string]: WeaponId }?,
	traps: { [string]: { DefenseId } }?,
	-- Survival only: the stage (Config.STAGES); nil plays Config.DEFAULT_STAGE.
	stage: number?,
	-- Survival only: the Daily or Weekly Challenge this run plays (nil for a map pad's run). Its map, stage, loadout
	-- and Dares come from ChallengeRules.roll(challenge.kind, challenge.period), whatever the other fields say.
	challenge: ChallengeRef?,
	-- Survival only: a Competitive run (no Robux in the run, Competitive boards; MatchRules.kindOf); nil or false is
	-- Casual. A Challenge run is always Competitive, whatever this says.
	competitive: boolean?,
}

-- A run's kind (MatchRules.kindOf): Casual allows every Robux product and the stock; Competitive none of them.
export type RunKind = "Casual" | "Competitive"

-- The Challenges (ChallengeRules): the Daily (one run a UTC day) and the Weekly (one a UTC week, from Monday).
export type ChallengeKind = "Daily" | "Weekly"

-- A challenge as a match setup names it: its kind and its period (the UTC day or week, ChallengeRules.period).
export type ChallengeRef = { kind: ChallengeKind, period: number }

-- A curated Weekly Challenge (Config.WEEKLY_CHALLENGES): its name, map, stage, loadout (weapon, then traps in any
-- order) and the Dares on besides the stage's.
export type ChallengeEntry = {
	title: string,
	map: string,
	stage: number,
	weapon: WeaponId,
	traps: { DefenseId },
	dares: { PerkId },
}

-- A challenge's run (ChallengeRules.roll): the same for everyone that day or week. `dares` are on all run besides
-- the stage's own; every player plays `weapon` and `traps` (build menu order) at form level Config.CHALLENGE.level.
export type ChallengeRun = {
	kind: ChallengeKind,
	period: number,
	-- The Weekly's name (Config.WEEKLY_CHALLENGES); nil for a Daily.
	title: string?,
	map: string,
	stage: number,
	weapon: WeaponId,
	traps: { DefenseId },
	dares: { PerkId },
}

-- A key of Config.PERKS ("Cleave", "HairTrigger"). Plain string, like WeaponId.
export type PerkId = string

-- A thread is Common or Rare (DESIGN: Threads and perk cards): each trap form and the held weapon hold
-- Config.THREAD_SLOTS of them; `You` Commons belong to the player and Dares to the team.
-- What a hunter thread looks for (Types.EnemyTag; EnemyRules.tags).
export type EnemyTag = "Caster" | "Ranged" | "Elite" | "Boss" | "Flying"

-- Mage Hunter and Boss Hunter: the tower shoots enemies with any of `tags` first (before Marked ones), dealing
-- them `damage` times its damage and others `otherwise` times.
export type PerkPrey = { tags: { EnemyTag }, damage: number, otherwise: number }

-- Spellbreaker: a weapon hit on an enemy drawing a bow or casting cuts it short, at most once every `cooldown`
-- seconds per player.
export type PerkSpellbreak = { cooldown: number }

export type PerkKind = "Common" | "Rare" | "Dare"

-- What a Common goes on: a trap form, the held weapon, either, or the player.
export type PerkApplies = "Trap" | "Weapon" | "Both" | "You"

-- What a weapon thread's bonus damage needs from the enemy it hits (PerkRules.hitBonus): HP at most
-- `threshold` of its max (LowHp), any of `statuses`, flying or skidding from a knock (Knocked), or being a large
-- enemy (Large, Config.LARGE_ENEMY_SIZE). Hits that don't qualify are multiplied by `otherwise` (default 1).
export type PerkBonus = {
	against: "LowHp" | "Status" | "Knocked" | "Large",
	value: number,
	threshold: number?,
	statuses: { StatusId }?,
	otherwise: number?,
}

-- Precision: `chance` added to the crit chance (Config.CRIT), crits deal `damage` times (instead of the usual),
-- other hits `otherwise` times.
export type PerkCrit = { chance: number, damage: number, otherwise: number }

-- Livewire and Ricochet: hitting an enemy (one with `needs`, if set) arcs `share` of the hit as `element` damage
-- (the weapon's when nil) to the nearest other enemy within `radius` studs, at most once every `cooldown` seconds
-- per player.
export type PerkArc = {
	needs: StatusId?,
	share: number,
	radius: number,
	cooldown: number,
	element: Element?,
	-- How many enemies it jumps to (default 1): Split Arrow and the like.
	count: number?,
}

-- Hit and kill blasts: `share` of the hit to every other enemy within `radius` studs (Config.THREAD_BLAST_MAX at
-- most), at most once every `cooldown` seconds per player for a weapon's hit blast.
export type PerkBlast = { radius: number, share: number, cooldown: number? }

-- A weapon's hit lands again `delay` seconds later for `share` of its damage.
export type PerkEcho = { share: number, delay: number }

-- Every `count`th attack deals `damage` times as much.
export type PerkNth = { count: number, damage: number }

-- A weapon leaves `surface` of `radius` studs under what it hits, at most once every `cooldown` seconds.
export type PerkTrail = { surface: SurfaceKind, radius: number, cooldown: number }

-- Crash Landing: an enemy the trap launches lands on the others within `radius` studs of where it comes down,
-- hitting each for `damage` times the trap's damage and Staggering it.
export type PerkCrash = { radius: number, damage: number }

-- Hover Blade: the blade stops at its flight's end for `seconds`, hitting every enemy within `radius` studs of it
-- `ticks` times, each for `share` of the trap's damage, before it comes back.
export type PerkHover = { seconds: number, radius: number, ticks: number, share: number }

-- Hot Feet: an enemy that steps off leaves Lava under it every `every` seconds for `seconds`, each lasting `lasts`.
export type PerkFootprints = { seconds: number, every: number, lasts: number }

-- Shard Burst: an enemy the trap freezes gives `stacks` of Chilled to the others within `radius` studs.
export type PerkShards = { radius: number, stacks: number }

-- Shrapnel: every hit gives `share` of it to the others within `radius` studs, `armorShare` when it broke armor.
export type PerkShrapnel = { radius: number, share: number, armorShare: number }

-- Full Swing: at full Momentum a swing also hits the enemies in a `width`-stud line up to `length` studs past its
-- reach, for `share` of its damage.
export type PerkWave = { length: number, width: number, share: number }

-- Bowling Blow: the chain's hardest blow knocks its target through the enemies within `length` studs behind it,
-- each hit for `share` of the blow and Staggered.
export type PerkBowl = { length: number, share: number }

-- A gnome's or decoy's blast on death: `damage` (a gnome's: times its own hit) to enemies within `radius`.
export type PerkDeathBlast = { radius: number, damage: number }

-- Lucky Charm: each Jinxer cast blesses every gnome within `radius` studs (any Hut's, itself too): heals `heal` of
-- its max HP and cuts the damage it takes by `ward` for `time` seconds.
export type PerkCharm = { radius: number, heal: number, ward: number, time: number }

-- Scatter Shot: a Slingshot pebble also hits up to `count` other enemies within `radius` studs of its target, for
-- `damage` times its hit.
export type PerkScatter = { count: number, radius: number, damage: number }

-- A decoy's pulse every Config.THREAD_DECOY_PULSE seconds: `damage` and `status` to enemies within `radius`.
export type PerkPulse = { radius: number, damage: number, status: StatusId? }

-- Killbox Mark: weapon hits Mark the enemy for `seconds`; the next defense hit on it while that lasts deals
-- `bonus` times its damage and uses it up (EnemyService.primeKillbox).
export type PerkKillbox = { seconds: number, bonus: number }

-- Finisher's Momentum: a weapon kill within `radius` studs of a working trap makes attacks take `interval` times
-- as long for `seconds`.
export type PerkMomentum = { radius: number, interval: number, seconds: number }

-- What the team's Dares do to one spawn (PerkRules.dareSpawn): its speed and max HP multipliers.
export type DareBoost = { speed: number, hp: number }

-- A Dare that brings a kind forward (PerkRules.dareBrings): each spawn brings one `kind` with chance `chance`;
-- `icon` (Icons) shows the kind on its card.
export type DareBrings = { kind: EnemyKind, chance: number, icon: RowIcon }

-- One perk card (Config.PERKS, PerkRules): `big` and `line` say what it does in plain words (Dares have only `line`
-- and show their rows); PerkRules.rows adds the numbers for the item it goes on.
-- What it fits: a Common has `applies` (and optional weapon `frameworks`), and only goes on an item it can change
-- (PerkRules.fitsForm, fitsWeapon); a Rare lists its `forms` or `weapons`. Effects (nil = none):
-- On weapons: `damage` and `interval` multiply (`cooldown` too, for Commons on traps and weapons), `reach` multiplies
-- range, `arc` adds degrees to Arc weapons, `knockback` multiplies then `knockbackAdd` and `lift` add, `status` adds
-- a stack with every strike, `element` makes the attack's last strike also hit with that element, `bonus`, `arcs`,
-- `killbox`, `momentum`, `spellbreak`, `blast`, `killBlast`, `echo`, `everyNth`, `trail` and `killHeal` (HP per kill)
-- as above, `shrapnel`, `fullSwing` and `bowl` as their types say, `riposte` multiplies the next hit after an enemy
-- hurt the player; `pierce` lets a shot go through that many more enemies; `bounces` (Thrown) adds bounces.
-- On traps: `damage`, `cooldown`, `reach`, `hp` multiply, `knockback` multiplies knockback and lift, `status` replaces
-- the hit's status (and its `statusCycle`), `extraStatus` adds one more on every hit, `stacks` adds that many more
-- stacks of each status, `leavesRadius`, `chain` and `pierce` add, `leaves` sets its surface, `element` its element,
-- `chainAny` lets a chain jump to anyone, `volley`, `splash`, `targets`, `bounces`, `boltEvery` and `magnet` add,
-- `split` adds, `boltDamage` multiplies, `returns` fires it twice, `fullSmall` removes its small-enemy penalty,
-- `grabsFlyers` and `dragsLarge` widen an Iron Claw's grab,
-- `wildfire` sets its full-heat Burning spread, `wallSlam`, `crash`, `pin`, `snapback`, `rootsLarge`, `hover`,
-- `hotFeet` and `shardBurst` set those (DefenseStats; the form-specific Rares),
-- `bonus` and `killBlast` work as on weapons, `prey` (towers) adds to the tower's list. Auras: `heal`, `bountyCoins`
-- multiply, `resistBuff`, `cooldownCut`, `bounties` add, `damageBuff`, `crystalPower` set. Summons: `gnomeArmor` and
-- `gnomeExtra` add, `gnomeLife` adds seconds, `gnomeAura` is damage per nearby gnome, `gnomeStatus`, `gnomeBlast`,
-- `gnomeCharm`, `gnomeScatter`, `gnomeCrit` (Sharp Stones: every `count`th Slingshot pebble deals `damage` times
-- and ignores armor), `decoyBlast` as above; each `decoyPulse` joins the decoy's `decoyPulses`. `contract`: works
-- only on that contract's gnomes, so it isn't dealt before the player has a Hut on it (PerkRules.unmet).
-- You: `buff` (permanent, BuffService) or `coins` once; `repeats` can be taken any number of times and is dealt only
-- to fill a short hand (PerkRules.hand).
-- Dares (whole team): enemies without armor get `armor` with chance `armorChance`, ones without an aura one of
-- `auras` with chance `auraChance`, ones that aren't Elites become Elites with chance `eliteChance`; every
-- enemy moves `speed` times as fast and has `hp` times its HP, and each spawn brings another copy with chance
-- `extraChance`, and one of `brings.kind` with `brings.chance` (shown with `brings.icon`). Killing an armored
-- (Ironclad), enchanted (Glowing) or Elite (Crowned) enemy, one of `brings.kind` (Sky Raid), or any enemy for a
-- Dare without `armor`, `auras`, `eliteChance` or `brings`, pays `coins` (shared like kill coins) and adds `score`;
-- `waveCoins` are paid to everyone for each wave cleared.
export type PerkStats = {
	displayName: string,
	kind: PerkKind,
	-- Plain words for the card, and its headline number (Dares have no `big`).
	line: string,
	big: string?,
	-- Taken in steps (Config.THREAD_STEPS; PerkRules.stepped): only plain numbers a step can scale.
	steps: boolean?,
	applies: PerkApplies?,
	weapons: { WeaponId }?,
	frameworks: { WeaponFramework }?,
	families: { DefenseFamily }?,
	forms: { DefenseId }?,
	damage: number?,
	interval: number?,
	cooldown: number?,
	arc: number?,
	knockback: number?,
	knockbackAdd: number?,
	lift: number?,
	status: StatusId?,
	element: Element?,
	bonus: PerkBonus?,
	crit: PerkCrit?,
	arcs: PerkArc?,
	leavesRadius: number?,
	chain: number?,
	reach: number?,
	hp: number?,
	extraStatus: StatusId?,
	leaves: SurfaceKind?,
	chainAny: boolean?,
	volley: number?,
	splash: number?,
	targets: number?,
	returns: boolean?,
	boltEvery: number?,
	boltDamage: number?,
	fullSmall: boolean?,
	-- Iron Claw: `grabsFlyers` lifts its `skipsFlyers`, `dragsLarge` sets its own (DefenseStats).
	grabsFlyers: boolean?,
	dragsLarge: boolean?,
	-- Share of hands it is in the draw for at all (a seldom-dealt Rare); always when nil.
	dealChance: number?,
	wildfire: number?,
	wallSlam: number?,
	crash: PerkCrash?,
	pin: number?,
	snapback: number?,
	rootsLarge: boolean?,
	hover: PerkHover?,
	hotFeet: PerkFootprints?,
	shardBurst: PerkShards?,
	shrapnel: PerkShrapnel?,
	fullSwing: PerkWave?,
	bowl: PerkBowl?,
	riposte: number?,
	killBlast: PerkBlast?,
	blast: PerkBlast?,
	echo: PerkEcho?,
	everyNth: PerkNth?,
	trail: PerkTrail?,
	killHeal: number?,
	-- Share of the damage a hit deals that heals the player.
	lifesteal: number?,
	heal: number?,
	resistBuff: number?,
	damageBuff: number?,
	cooldownCut: number?,
	crystalPower: number?,
	bounties: number?,
	bountyCoins: number?,
	gnomeArmor: number?,
	gnomeExtra: number?,
	gnomeLife: number?,
	gnomeAura: number?,
	gnomeStatus: StatusId?,
	gnomeBlast: PerkDeathBlast?,
	gnomeCharm: PerkCharm?,
	gnomeScatter: PerkScatter?,
	gnomeCrit: PerkNth?,
	contract: ContractId?,
	decoyPulse: PerkPulse?,
	decoyBlast: PerkDeathBlast?,
	stacks: number?,
	pierce: number?,
	pierceFalloff: number?,
	bounces: number?,
	-- Ricochet threads: see DefenseStats.magnet and DefenseStats.split. `ballHop` and `hopLength` scale a hopping
	-- ball's hops (DefenseStats.ballHop, hopLength).
	magnet: number?,
	ballHop: number?,
	hopLength: number?,
	split: number?,
	killbox: PerkKillbox?,
	momentum: PerkMomentum?,
	spellbreak: PerkSpellbreak?,
	prey: PerkPrey?,
	-- Skyhunter: studs a tower's zone reaches higher.
	headroom: number?,
	buff: { kind: BuffKind, value: number }?,
	coins: number?,
	repeats: boolean?,
	armor: { ArmorId }?,
	armorChance: number?,
	auras: { AuraId }?,
	auraChance: number?,
	eliteChance: number?,
	speed: number?,
	extraChance: number?,
	brings: DareBrings?,
	waveCoins: number?,
	score: number?,
}

-- A perk card on offer: the perk and, for a thread on a trap, the trap form it goes on.
-- `step`: the step (Config.THREAD_STEPS) a card shows, for a thread with `steps`; 1 when nil (PerkRules.nextStep).
export type PerkCard = { perk: PerkId, form: DefenseId?, step: number? }

-- One player's perks for the run (PerkRules): weapon threads (kept across weapon swaps, dormant when the
-- weapon doesn't fit them), threads per trap form (`specs`), and the player's own Commons (`boons`). A thread with
-- `steps` is in its list once per step held, side by side (PerkRules.collapse).
export type PerkSet = { threads: { PerkId }, specs: { [DefenseId]: { PerkId } }, boons: { PerkId } }

-- A key of Config.COSMETICS ("BrassConfetti", "GoldArrowTower"). Plain string, like WeaponId.
export type CosmeticId = string
-- Confetti = the poof of enemies you defeat; TrapSkin / WeaponSkin = one form's look; CoreSkin = the team's Core;
-- TitleLook = how the worn title over your head is drawn (any title).
export type CosmeticKind = "Confetti" | "TrapSkin" | "WeaponSkin" | "CoreSkin" | "Emote" | "TitleLook"
-- A title effect's look (TitleLook): one `color`, or a left-to-right `gradient`; `glow` lights the text's outline
-- in that colour, pulsing; `motion` animates it ("Shimmer": a white glint sweeps across; "Rainbow": the hues run).
export type TitleStyle = {
	color: Color3?,
	gradient: { Color3 }?,
	glow: Color3?,
	motion: ("Shimmer" | "Rainbow")?,
}
-- A colour swap a skin makes on the built model: every part coloured `from` (exactly) turns `to`, and `material`
-- when given.
export type ColorSwap = { from: Color3, to: Color3, material: Enum.Material? }
-- Every part a skin doesn't swap leans `amount` (0-1) of the way toward `color`.
export type SkinTint = { color: Color3, amount: number }
-- One cosmetic (CosmeticRules). A skin is for one `form`; `stars` makes it a mastery skin, owned once that form has
-- that many mastery stars (not saved); `pass` makes it a pass's, owned while the player owns that Config.PASSES key. A skin builds the form with `main` in place of its colour (`mainMaterial`
-- on those parts), then makes its `swaps` and its `tint`. Confetti bursts in `colors`; `glow` lights it up. A Core skin colours
-- the Core `core.color` in `core.material`.
export type Cosmetic = {
	name: string,
	kind: CosmeticKind,
	form: string?,
	stars: number?,
	pass: string?,
	main: Color3?,
	mainMaterial: Enum.Material?,
	swaps: { ColorSwap }?,
	tint: SkinTint?,
	colors: { Color3 }?,
	glow: boolean?,
	core: { color: Color3, material: Enum.Material }?,
	-- A Config.COSMETIC_THEMES key: sold in the Shop (0.4.17.0), owned once bought (saved).
	theme: string?,
	-- A Champion skin: owned once its `form` has this many lifetime kills (not saved).
	kills: number?,
	-- An achievement's (Config.ACHIEVEMENTS id): owned once it's earned (not saved).
	achievement: string?,
	-- A Config.SKIN_PARTICLES key: the skin's model, the confetti's burst or the Core gives off these.
	particle: string?,
	-- An emote's Config.EMOTES id (kind Emote; its move is EmoteMoves.MOVES[emote]).
	emote: string?,
	-- Owned by everyone (not saved).
	free: boolean?,
	-- The Config.PRODUCTS key that sells it on its own (saved once bought).
	product: string?,
	-- The Tumble Pass's (Config.TUMBLE_PASS): earned on its tracks (saved), never sold.
	tumblePass: boolean?,
	-- The daily box's (Config.DAILY_BOX.set): owned (saved) once this many of its pieces came out of boxes.
	box: number?,
	-- A weapon skin's own sounds (Config.SOUNDS keys, "" = silent) in place of the weapon's (WeaponSounds).
	sounds: { start: string?, strike: string?, hit: string? }?,
	-- Its price in Cogs on the Shop's Cog Shelf (Common.CogShelf; saved once bought; nil while the shelf is hidden).
	cogs: number?,
	-- A title effect's look (kind TitleLook).
	look: TitleStyle?,
}
-- A cosmetic's particles (Config.SKIN_PARTICLES): `rate` a second from the part, living `lifetime` s, `size` studs,
-- drifting out at `speed` and rising `rise` studs/s² (negative falls); `light` is the LightEmission. `surface` ones
-- start on the part's skin and drift outward (not hidden inside it).
export type SkinParticle = {
	texture: string,
	surface: boolean?,
	colors: { Color3 },
	size: number,
	rate: number,
	lifetime: number,
	speed: number,
	rise: number,
	light: number,
}
-- A cosmetic theme (Config.COSMETIC_THEMES), after a status: its skins' `main` colour (and `mainMaterial`),
-- `swaps` and `tint` (as a Types.Cosmetic's), their `particle`, the confetti's `confetti` colours and the Core's
-- `core` look.
export type CosmeticTheme = {
	name: string,
	status: string,
	order: number,
	main: Color3,
	mainMaterial: Enum.Material,
	swaps: { ColorSwap },
	tint: SkinTint,
	particle: string,
	confetti: { Color3 },
	core: { color: Color3, material: Enum.Material },
	-- The Tumble Pass's theme (Config.TUMBLE_PASS): not sold in the Shop.
	tumblePass: boolean?,
}
-- One tier of a Tumble Pass track (Config.TUMBLE_PASS): Cogs, maybe a TitleId, and CosmeticIds.
export type PassTier = { cogs: number, title: string?, cosmetics: { string } }

return {}
