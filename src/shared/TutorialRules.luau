--!strict
-- The tutorial match's beat runner, its shared rules (M7; storyboard: docs/tutorial-storyboard.md). The match is
-- solo, so the runner (TutorialService) plays one script for the whole match: beats (TutorialBeats) of steps, in
-- order. Each step teaches one forced action: `setup` calls run as it starts, only its `check` passes it (at once
-- when the player already did it: a replay; the tutorial waits for the player, user 2026-11-13), `cleanup` runs as
-- it ends. A `fallback` is a safety net for what the player can't fix (a stuck troll or enemy), run every `after`
-- seconds while the step is up. Only the inputs in
-- its `live` work (RemoteService's gate on the server, greyed out on the client); movement too unless `still`.
-- The Core never drops under Config.TUTORIAL_MATCH.coreFloor of its HP, except in a `mayLose` step (the hook's
-- scripted loss). Calls are data: a handler kind (TutorialActions on the server) and its arguments. Pure data and
-- logic, no Instances.
local CogPrices = require(script.Parent.CogPrices)
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

-- An input the runner can lock. Camera is always free.
export type Action =
	"Attack"
	| "Place"
	| "Barricade"
	| "Ready"
	| "Upgrade"
	| "Sell"
	| "Repair"
	| "Shop"
	| "Loadout"
	| "Goods"
	| "Perk"

-- A handler call: `kind` names it (TutorialActions), the rest are its arguments.
export type Call = {
	kind: string,
	form: Types.DefenseId?,
	wave: number?,
	-- Brawl: how many enemies stand at the player at once; Hits, Pitted, Reacted: how many it takes.
	count: number?,
	coins: number?,
	-- Moved/Near: how far; a lesson: how far up the lane from its spot its reinforcements come; Unstick: within how
	-- far of a player a still enemy is left alone (Config.TUTORIAL_MATCH.stuck.reach when nil).
	studs: number?,
	phase: Types.MatchPhase?,
	-- Slow: the fight's clock scale (MatchClock) and how long, in real seconds.
	scale: number?,
	seconds: number?,
	-- Card: an icon card (encodeCard's tokens: Icons kinds and CARD_SIGNS, space separated).
	card: string?,
	-- A map spot (SPOT_TAG, named by SPOT_ATTR): Near's target.
	spot: string?,
	-- Map spots: Lined's line, from the first's cell to the second's.
	spots: { string }?,
	-- An enemy kind: what a lesson or a watch is about (and the lesson's reinforcements), or what PadShot waits for.
	enemy: Types.EnemyKind?,
	-- A lesson's reinforcements wear these armor pieces.
	armor: { Types.ArmorId }?,
	-- Watch: which event ("Knock": a knock that moves an enemy, "Strike": a hit landing), only one by trap or weapon
	-- `form` ("Weapon": any player's weapon), on an `enemy` kind, a flyer in the air (`air`) or one wearing armor
	-- (`armored`).
	on: ("Knock" | "Strike")?,
	air: boolean?,
	armored: boolean?,
}

-- What the guidance kit (TutorialGuide) shows for a step: `arrow` a map tag (CollectionService) a world arrow
-- points at (over it on screen, at the screen's edge toward it off screen), or `spot` a map spot it points at, `glyph` the input it teaches (an
-- Action, "Move" or "Jump": a key on PC, a hand on the button on touch), `icon` an Icons kind on the glyph, `glow`
-- a map tag whose first part in the arena glows, pulsing (the Core as the basics start).
export type Cue = {
	-- The player's own placed traps glow, the arrow on the nearest (an upgrade); only those of form `ownForm` when
	-- given (the one to sell).
	own: boolean?,
	ownForm: string?,
	-- Taps through a menu: GUI element names ("Screen/Name" for one in ScreenGui Screen), in order; the glyph taps
	-- or clicks the last one showing (the deepest the player has got to).
	path: { string }?,
	arrow: string?,
	glyph: Glyph?,
	icon: string?,
	spot: string?,
	glow: string?,
}

-- An input a glyph shows: an Action, or movement and the jump (never locked).
export type Glyph = Action | "Move" | "Jump"

export type Step = {
	-- Unique in the script, for analytics and the client.
	id: string,
	live: { Action },
	-- Movement locked too (the hook).
	still: boolean?,
	-- Place (and Barricade) only this form.
	form: Types.DefenseId?,
	-- The one valid tile: a map spot (a part tagged SPOT_TAG with this SPOT_ATTR in the arena). Place works only
	-- on a footprint covering its cell; it glows and the world arrow points at it (also before Place is live: the
	-- walk to it).
	tile: string?,
	-- Or a line of valid tiles (a ghost line, Barricades): from map spot `line[1]`'s cell to `line[2]`'s; each cell
	-- glows until something stands on it, and only those left take a placement.
	line: { string }?,
	-- The step's form goes down facing this world way (a Spring Pad toward the drop): the client presets it and
	-- the server refuses another turn.
	face: Vector3?,
	-- Coins kept topped up to this while the step is up, so its lesson is always affordable.
	coins: number?,
	setup: { Call }?,
	check: Call,
	-- A safety net, run every `after` seconds while the step is up (it never passes the step; never the player's own
	-- action: user 2026-11-13, the tutorial waits for them): a stuck troll or enemy. The clock stops while the
	-- player is away (the Roblox menu open or the window unfocused: RequestTutorial Away/Back).
	fallback: Call?,
	after: number?,
	cleanup: { Call }?,
	-- A map spot the player stays on: once within Config.TUTORIAL_MATCH.hold studs of it they're stood on it and
	-- held still (camera and attacks stay free) until a step without this spot.
	hold: string?,
	-- A fight step's lessons (user 2026-11-14: the player must do the task to progress): checks that must all pass
	-- before the wave may end (the punches land, a knock into the pit, the trap's fling, a reaction). Until they
	-- have, the wave can't clear, and while no enemy is out reinforcements come for the first one still to pass: one
	-- of its `enemy` (wearing its `armor`) or Config.TUTORIAL_MATCH.reinforce's goblins, down the lane toward its
	-- `spot` or the step's `hold` spot (a flyer from the spawn, on its air lane).
	lessons: { Call }?,
	-- Coins short on purpose (the coins lesson): placing its form is refused for coins with SHORT_TEXT, and the
	-- client tells the server it was tried (RequestTutorial "Short"; check Tried).
	short: boolean?,
	-- The Core may fall: the hook's scripted loss (check CoreFell), else the runner goes back to the wave's Ready
	-- step before it (`readyBefore`), as MatchService retries the wave from its build phase.
	mayLose: boolean?,
	cue: Cue?,
}

export type Beat = {
	id: string,
	steps: { Step },
}

local TutorialRules = {}

TutorialRules.ACTIONS = table.freeze({
	"Attack",
	"Place",
	"Barricade",
	"Ready",
	"Upgrade",
	"Sell",
	"Repair",
	"Shop",
	"Loadout",
	"Goods",
	"Perk",
} :: { Action })

-- Player attributes (TutorialService): the current beat and step ids ("" once done), when the step came up (server
-- time, for the client's cue escalation at Config.TUTORIAL_MATCH.cueGrow), its live inputs (encodeLive) and the only form it lets them place;
-- Offer: on the end screen of their first real match after the tutorial, lost: true, offering to play it again.
-- Tile: the step's valid cells (encodeTile), TileAt the first's face middle (CFrame, +Y off the surface) for the
-- glow; Face: the way its form must face (Step `face`);
-- Card: the icon card showing (encodeCard's text), CardAt when it came up (server time); Shot: a camera shot.
-- The hook (TutorialHook): Fall when the troll's last slam broke the Core and Rewind when the rewind began (server
-- times; nil once over).
TutorialRules.ATTR = table.freeze({
	Fall = "TutorialFall",
	Rewind = "TutorialRewind",
	Tile = "TutorialTile",
	TileAt = "TutorialTileAt",
	Face = "TutorialFace",
	-- The shop lesson's forms still locked in the tutorial, with their Cog prices (encodeStaged), and the Cogs it has
	-- handed out to unlock them.
	Locked = "TutorialLocked",
	Cogs = "TutorialCogs",
	Card = "TutorialCard",
	CardAt = "TutorialCardAt",
	-- A fixed camera shot every camera cuts to while it's set (TutorialRewind): its point, facing the way to watch
	-- (the Spring Pad's middle and its throw).
	Shot = "TutorialShot",
	Beat = "TutorialBeat",
	Step = "TutorialStep",
	StepAt = "TutorialStepAt",
	Live = "TutorialLive",
	Form = "TutorialForm",
	Offer = "TutorialOffer",
})

-- Map spots for `tile` (the map module places them): tagged SPOT_TAG, named by attribute SPOT_ATTR.
TutorialRules.SPOT_TAG = "TutorialSpot"
TutorialRules.SPOT_ATTR = "Spot"

-- A defense's attribute in the hook's rewind: when it starts shrinking away (server time; the server takes it down
-- Config.TUTORIAL_MATCH.hook.shrink seconds later).
TutorialRules.UNBUILD_ATTR = "TutorialUnbuildAt"

-- An icon card's signs between its icons.
TutorialRules.CARD_SIGNS = table.freeze({ "+", "=", "→", "✗" })

-- The match state's attribute: true in the tutorial match.
TutorialRules.MATCH_ATTR = "TutorialMatch"

-- RequestTutorial's actions: Skip (leave the tutorial for good), Away and Back (the player's Roblox menu or, outside
-- Studio, window focus: fallback clocks stop while away), Short (a `short` step's placement was refused for coins).
TutorialRules.REQUESTS = table.freeze({ "Skip", "Away", "Back", "Short" })

-- The input each remote is (the gate locks it); remotes not here are always open, but for BLOCKED.
local REMOTE_ACTION: { [string]: Action } = {
	RequestAttack = "Attack",
	RequestPlaceDefense = "Place",
	RequestSetContract = "Place",
	RequestPlaceLine = "Barricade",
	RequestSetReady = "Ready",
	RequestUpgradeDefense = "Upgrade",
	RequestSellDefense = "Sell",
	RequestRepairDefense = "Repair",
	RequestRentOffer = "Shop",
	RequestDiscardRental = "Shop",
	RequestRerollShop = "Shop",
	RequestBuyGood = "Shop",
	RequestBuyUnlock = "Shop",
	RequestEquipWeapon = "Loadout",
	RequestSetTrap = "Loadout",
	RequestUseGood = "Goods",
	RequestPickPerk = "Perk",
}
-- Never in the tutorial: it only loses in its scripted loss.
local BLOCKED: { [string]: true } = { RequestSurrender = true, RequestBuyIn = true }

-- The input remote `name` is: an Action, "Blocked" or nil (always open). A Barricade placed on its own is a
-- Barricade, and a line of anything else is a Place.
function TutorialRules.actionOf(name: string, first: unknown): (Action | "Blocked")?
	if BLOCKED[name] then
		return "Blocked"
	end
	local action: Action? = REMOTE_ACTION[name]
	if action == "Place" and first == "Barricade" then
		return "Barricade"
	elseif action == "Barricade" and first ~= "Barricade" then
		return "Place"
	end
	return action
end

-- `live` as an attribute value: the actions joined by commas.
function TutorialRules.encodeLive(live: { Action }): string
	return table.concat(live, ",")
end

-- Whether `action` is live for a player with attributes `attributes`: always outside the tutorial (no Live
-- attribute), else when the current step lists it.
function TutorialRules.isLive(attributes: { [string]: unknown }, action: Action): boolean
	local live = attributes[TutorialRules.ATTR.Live]
	if type(live) ~= "string" then
		return true
	end
	return table.find(string.split(live, ","), action) ~= nil
end

-- Whether a player with attributes `attributes` may place form `form` now: Place (Barricade for the Barricade) is
-- live and the step names no other form (ATTR.Form).
function TutorialRules.mayPlace(attributes: { [string]: unknown }, form: string): boolean
	local action: Action = if form == "Barricade" then "Barricade" else "Place"
	if not TutorialRules.isLive(attributes, action) then
		return false
	end
	local only = attributes[TutorialRules.ATTR.Form]
	return type(only) ~= "string" or only == "" or only == form
end

-- Whether a player with attributes `attributes` may step through `pieces` (a shared tile's, the Barricade's and
-- its mounts) to the step's form: the step places one of them (the mount lesson: G to the Canopy).
function TutorialRules.mayCycle(attributes: { [string]: unknown }, pieces: { string }): boolean
	local only = attributes[TutorialRules.ATTR.Form]
	return type(only) == "string" and table.find(pieces, only) ~= nil and TutorialRules.mayPlace(attributes, only)
end

-- What a refused tutorial input says (user 2026-11-13: hand-hold, words where they help): a locked input, a form the
-- step doesn't place, a spot off the glowing tile, a piece on the way to the step's form (mayCycle).
TutorialRules.LOCKED_TEXT = "Not yet · follow the hint first"
TutorialRules.TILE_TEXT = "Place it on the glowing tile"
TutorialRules.CYCLE_TEXT = "Not this one · follow the hint"
-- A `short` step's refusal (user 2026-11-14: the coins lesson).
TutorialRules.SHORT_TEXT = "Not enough coins · sell a trap to afford it"
function TutorialRules.formText(name: string): string
	return `Place the {name} for now`
end

-- What refusing input `action` says now (nil when it's live, or outside the tutorial).
function TutorialRules.lockedText(attributes: { [string]: unknown }, action: Action): string?
	return if TutorialRules.isLive(attributes, action) then nil else TutorialRules.LOCKED_TEXT
end

-- What refusing to let a player with `attributes` place `form` says (nil when they may): the step's own form when
-- it names another one, else that placing is locked.
function TutorialRules.placeText(
	attributes: { [string]: unknown },
	form: string,
	nameOf: (id: string) -> string
): string?
	if TutorialRules.mayPlace(attributes, form) then
		return nil
	end
	local only = attributes[TutorialRules.ATTR.Form]
	if type(only) == "string" and only ~= "" and only ~= form then
		return TutorialRules.formText(nameOf(only))
	end
	return TutorialRules.LOCKED_TEXT
end

-- Valid cells as an attribute value: "grid,x,z,x,z,...".
function TutorialRules.encodeTile(grid: number, cells: { { number } }): string
	local parts = { tostring(grid) }
	for _, cell in cells do
		table.insert(parts, `{cell[1]},{cell[2]}`)
	end
	return table.concat(parts, ",")
end

-- The valid cells in `attributes`: their grid and cells ({ x, z }), or nil when the step has none.
function TutorialRules.tileCells(attributes: { [string]: unknown }): (number?, { { number } })
	local value = attributes[TutorialRules.ATTR.Tile]
	if type(value) ~= "string" then
		return nil, {}
	end
	local parts = string.split(value, ",")
	local grid = tonumber(parts[1])
	local cells = {}
	for i = 2, #parts - 1, 2 do
		local x, z = tonumber(parts[i]), tonumber(parts[i + 1])
		if x and z then
			table.insert(cells, { x, z })
		end
	end
	if not grid or #cells == 0 then
		return nil, {}
	end
	return grid, cells
end

-- Whether a `size` footprint at (x, z) on grid `grid` covers one of the step's valid cells (always without any).
function TutorialRules.onTile(
	attributes: { [string]: unknown },
	grid: number,
	x: number,
	z: number,
	size: number
): boolean
	local tileGrid, cells = TutorialRules.tileCells(attributes)
	if not tileGrid then
		return true
	elseif grid ~= tileGrid then
		return false
	end
	for _, cell in cells do
		if cell[1] >= x and cell[1] < x + size and cell[2] >= z and cell[2] < z + size then
			return true
		end
	end
	return false
end

-- What unlocking form `id` costs in the tutorial's shop lesson: its first unlock's price (UnlockRules.price's
-- formula at the first scale), as if it were locked.
function TutorialRules.stagedPrice(id: string): number
	local stats: { price: number }? = Config.WEAPONS[id] or Config.DEFENSES[id]
	return if stats then CogPrices.rounded(CogPrices.base(id) * CogPrices.scales()[1]) else 0
end

-- Staged locks as an attribute value: "id:price,id:price".
function TutorialRules.encodeStaged(locked: { [string]: number }): string
	local parts = {}
	for id, price in locked do
		table.insert(parts, `{id}:{price}`)
	end
	table.sort(parts)
	return table.concat(parts, ",")
end

-- The forms still locked in the tutorial for a player with `attributes`, with their Cog prices (empty outside it).
function TutorialRules.staged(attributes: { [string]: unknown }): { [string]: number }
	local value = attributes[TutorialRules.ATTR.Locked]
	local locked: { [string]: number } = {}
	if type(value) ~= "string" or value == "" then
		return locked
	end
	for _, part in string.split(value, ",") do
		local id, price = string.match(part, "^(%w+):(%d+)$")
		if id and price then
			locked[id] = tonumber(price) :: number
		end
	end
	return locked
end

-- An icon card's tokens as an attribute value ({ "Wet", "+", "Shock", "=", "Electrocuted" }).
function TutorialRules.encodeCard(tokens: { string }): string
	return table.concat(tokens, " ")
end

function TutorialRules.decodeCard(value: unknown): { string }
	if type(value) ~= "string" or value == "" then
		return {}
	end
	return string.split(value, " ")
end

-- Whether card token `token` is a sign (else an Icons kind).
function TutorialRules.isSign(token: string): boolean
	return table.find(TutorialRules.CARD_SIGNS, token) ~= nil
end

-- Checks a script: ids unique and every Action known. Returns the problem, or nil.
function TutorialRules.problem(beats: { Beat }): string?
	local seen: { [string]: true } = {}
	for _, beat in beats do
		if seen[beat.id] then
			return `id {beat.id} twice`
		end
		seen[beat.id] = true
		for _, step in beat.steps do
			if seen[step.id] then
				return `id {step.id} twice`
			end
			seen[step.id] = true
			for _, action in step.live do
				if not table.find(TutorialRules.ACTIONS, action) then
					return `step {step.id}: unknown input {action}`
				end
			end
			if (step.after == nil) ~= (step.fallback == nil) then
				return `step {step.id}: a fallback needs an \`after\` and an \`after\` a fallback`
			elseif step.lessons and not step.hold then
				return `step {step.id}: lessons need a \`hold\` spot for their reinforcements`
			end
		end
	end
	for beatAt, beat in beats do
		for stepAt, step in beat.steps do
			if
				step.mayLose
				and step.check.kind ~= "CoreFell"
				and not TutorialRules.readyBefore(beats, beatAt, stepAt)
			then
				return `step {step.id}: may lose without a Ready step before it to go back to`
			end
		end
	end
	return nil
end

-- The last Ready step (check "Ready") before beat `beat`'s step `step`: its beat and step numbers, or nil. A Core
-- fall in a `mayLose` step goes back to it.
function TutorialRules.readyBefore(beats: { Beat }, beat: number, step: number): (number?, number?)
	local atBeat, atStep = beat, step - 1
	while atBeat >= 1 do
		local steps = beats[atBeat].steps
		while atStep >= 1 do
			if steps[atStep].check.kind == "Ready" then
				return atBeat, atStep
			end
			atStep -= 1
		end
		atBeat -= 1
		atStep = if beats[atBeat] then #beats[atBeat].steps else 0
	end
	return nil, nil
end

-- The step after beat `beat`'s step `step` (1-based): its beat and step numbers, or nil past the last.
function TutorialRules.after(beats: { Beat }, beat: number, step: number): (number?, number?)
	local nextBeat, nextStep = beat, step + 1
	while beats[nextBeat] and not beats[nextBeat].steps[nextStep] do
		nextBeat, nextStep = nextBeat + 1, 1
	end
	if not beats[nextBeat] then
		return nil, nil
	end
	return nextBeat, nextStep
end

return TutorialRules
