--!strict
-- The Testing menu (MatchRules.ATTR.Sandbox: the Testing Range and the Studio sandbox; or cheat mode), titled TESTING
-- RANGE in the range, else TESTING: a TESTING button under the top right bar opens it, full-screen and phone-first (Ui.fullScreen, the shop's size), tabs in the
-- header row left of the X. Dummies: picked chips for the lane (in the range: 1 to RangeLanes, or All; in the
-- Studio sandbox how many instead: 1, 5 or 10), the armor worn (with the Armor icon), Elite, the aura (the Aura
-- icon in its colour); then the enemy kinds as picture tiles (their real model, name and Caster, Ranged or Big
-- icons) and the bosses with Mini and Full. In the range also how many walk at once (PACK: the lane's own or
-- RangeRules.PACKS) and the Dares on them (a chip each, a tap adding a stack up to Config.DARE_STACKS, then none);
-- a tile sets the picked lane's dummy, which walks it on repeat, the None tile (first; user 2026-11-15) empties it
-- (bosses too) and a boss walks it once (RequestRangeDummy); Clear lane empties it and takes the player's own traps
-- off it too (RequestRangeClear); in the Studio sandbox they send
-- enemies from the portal (RequestSandboxSpawn; the server checks it's a sandbox). Go to (the range only): a chip
-- per station of the map (RangeRules spots) that moves the player there (RequestSandboxGoTo). Stats (the range only): the
-- player's damage, hits and DPS with each weapon they hit dummies with (RangeRules weapon attributes), and Start
-- over (RequestRangeReset: every lane's numbers and their own); each lane's numbers are on its sign (RangeLanes).
-- It also picks the level every form of yours counts as (RequestRangeLevel: yours, 0, 5 or the cap).
-- and the stage the range's kills pay as (RequestRangePay: a chip per stage), with that stage's kill and wave-clear
-- pay and the player's kill coins since Start over (RangeRules.ATTR.Pay, Coins).
-- Threads (the range, or cheat mode, TestRules.cheating, which opens this menu in any match with its Dummies tab
-- sending from the portal; user 2026-11-15: as cards): a filter chip for the held weapon, each trap in the slots and
-- the Boons (PerkRules.isBoon), then that one's threads as their perk cards (PerkCard, the perk pick's), Commons then
-- Rares; a tap adds one, raises a stepped one's step (I, II, III) or at its last step removes it (RequestRangePerk in
-- the range, else RequestCheatPerk; PerkRules.toggle), held ones ticked with a green rim and showing their step; holding a card reads all of it. Cheat mode outside the range also stacks the team's Dares
-- there (RequestCheatDare).
-- Cheats (cheat mode, not the sandbox, which has them all): a box per switch (TestRules.FLAGS: open slots, free
-- swaps, every form; RequestTestTool flips it) and a button topping coins up to Config.SANDBOX_COINS.
-- Cosmetics (cheat mode): wear any theme (every piece), confetti, Core skin, skin of the held weapon and the slotted
-- traps, emote (onto the wheel) or title for this session, owned or not, never saved; Back to my own ends it
-- (RequestCheatCosmetic). Worn ones are green.
-- Tabs that don't show leave no gap, and the shown ones narrow to fit beside the X.
-- Held or hovered (IconTips), every pick says what it is in numbers (user 2026-11-15: more useful for testing): an
-- enemy's base stats and traits, a boss's attacks and Mini, armor, Elite, an aura's effects, a pack, a Dare's or
-- thread's rows (PerkRows), a form level and a pay stage.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CameraController = require(ReplicatedStorage.Shared.CameraController)
local Config = require(ReplicatedStorage.Shared.Config)
local EnemyLook = require(ReplicatedStorage.Shared.EnemyLook)
local CodexRules = require(ReplicatedStorage.Shared.CodexRules)
local CosmeticRules = require(ReplicatedStorage.Shared.CosmeticRules)
local IconTips = require(ReplicatedStorage.Shared.IconTips)
local Icons = require(ReplicatedStorage.Shared.Icons)
local LoadoutMenu = require(ReplicatedStorage.Shared.LoadoutMenu)
local LoadoutRules = require(ReplicatedStorage.Shared.LoadoutRules)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local PerkCard = require(ReplicatedStorage.Shared.PerkCard)
local PerkRows = require(ReplicatedStorage.Shared.PerkRows)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local RangeRules = require(ReplicatedStorage.Shared.RangeRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local TestRules = require(ReplicatedStorage.Shared.TestRules)
local Thumbnail = require(ReplicatedStorage.Shared.Thumbnail)
local TitleRules = require(ReplicatedStorage.Shared.TitleRules)
local Types = require(ReplicatedStorage.Shared.Types)
local Ui = require(ReplicatedStorage.Shared.Ui)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

local ATTR = MatchRules.ATTR
local COLOR = Ui.COLOR
-- Over the match menu (7), under the Codex (9); the button's screen is the top right bar's (6).
local ORDER = 8
local BUTTON_ORDER = 6
-- In panel pixels: tab buttons, the TESTING button, group titles, chips (a lane's, All's, Clear lane's,
-- an armor set's, Elite's, an aura's) and their icons, enemy tiles, boss cards and their pictures.
local TAB_WIDTH = 116
local BUTTON_WIDTH = 116
local GROUP_HEIGHT = 22
local ROW = Ui.TOUCH
local LANE_CHIP = Ui.TOUCH
local ALL_CHIP = 72
local CLEAR_CHIP = 130
local ARMOR_CHIP = 156
local ELITE_CHIP = 120
local AURA_CHIP = 148
local CHIP_ICON = 24
local TILE = Vector2.new(124, 116)
local TILE_ICON = 22
-- The None tile's sign.
local NONE_ICON = 64
local BOSS_CARD = Vector2.new(270, 112)
local BOSS_PICTURE = 96
-- The Stats tab: Start over's width, a weapon line's height.
local RESET_CHIP = 150
-- The Go to tab: a station's chip.
local SPOT_CHIP = 200
-- The Threads tab: a filter chip, a card's least width (5:3, as on the perk pick) and the filter key for the Boons. The Dummies
-- tab: a pack's and a Dare's chip. The Stats tab: a level's.
local PERK_CHIP = 176
local THREAD_CARD = 260
local BOONS = "Boons"
local PACK_CHIP = 88
local DARE_CHIP = 176
local LEVEL_CHIP = 100
-- The Stats tab: a pay stage's chip, and the waves whose clear pay it shows.
local PAY_CHIP = 56
-- The Cheats tab: the coins button. The Cosmetics tab: a cosmetic's chip, a title's, Back to my own's.
local COINS_CHIP = 260
local COSMETIC_CHIP = 196
local TITLE_CHIP = 236
local RESET_COSMETICS_CHIP = 180
local PAY_WAVES = { 5, 10, 15 }
-- How long Go to waits for the character to arrive before turning the camera, in seconds.
local GO_TO_WAIT = 2
local STATS_LINE = 26
-- Where enemy pictures look from (they face -Z): the front, a little above and to the side.
local LOOK = Vector3.new(0.45, 0.3, -1).Unit
local ARMOR_SETS: { { name: string, pieces: { Types.ArmorId } } } = {
	{ name = "None", pieces = {} },
	{ name = "Helmet", pieces = { "Helmet" } },
	{ name = "Shield, Helmet", pieces = { "Shield", "Helmet" } },
	{ name = "Full", pieces = { "Shield", "Helmet", "Chestplate" } },
}
local COUNTS = { 1, 5, 10 }
local BOSS_SIZES: { Types.BossSize } = { "Mini", "Full" }

local SandboxMenu = {}

-- "Goblin Archer" for GoblinArcher.
local function nameOf(kind: string): string
	return (kind:gsub("(%l)(%u)", "%1 %2"))
end

local function number(value: unknown): number
	return if typeof(value) == "number" then value else 0
end

-- The kind icons an enemy with `stats` shows on its tile (as in the Codex's Enemies tab).
local function kindIcons(stats: Types.EnemyStats): { Icons.Kind }
	local icons: { Icons.Kind } = {}
	if stats.spells then
		table.insert(icons, "Caster")
	end
	if stats.bow then
		table.insert(icons, "Ranged")
	end
	if stats.flying then
		table.insert(icons, "Flying")
	end
	if stats.size >= Config.LARGE_ENEMY_SIZE then
		table.insert(icons, "Big")
	end
	return icons
end

-- A share as a whole percent ("40%").
local function percent(share: number): string
	return `{math.floor(share * 100 + 0.5)}%`
end

-- "x1.2", trimmed.
local function times(value: number): string
	return `x{math.floor(value * 100 + 0.5) / 100}`
end

-- Shows `title` over `lines` (an icon before it, if given) while `object` is held or hovered.
local function tip(object: GuiObject, title: string, lines: { string }, icon: string?)
	local made: IconTips.Tip = { icon = icon, title = title, lines = {} }
	for _, line in lines do
		table.insert(made.lines, { text = line })
	end
	IconTips.hold(object, function()
		return made
	end, true)
end

-- A thread's or Dare's tip, as on a perk card (PerkRows), on `object` while held or hovered.
local function perkTip(object: GuiObject, card: Types.PerkCard)
	IconTips.hold(object, function()
		local stats = Config.PERKS[card.perk]
		local rows = PerkRules.rows(card, nil, nil, nil, PerkRows.killPay())
		return PerkRows.tip(stats.kind, stats.displayName, rows, stats.line)
	end, true)
end

-- Enemy `kind`'s base numbers and traits, for its tile's tip.
local function enemyLines(kind: string): { string }
	local stats = (Config.ENEMIES :: any)[kind] :: Types.EnemyStats
	local codex = CodexRules.ENEMIES[kind]
	local lines = {}
	if codex then
		table.insert(lines, codex.text)
	end
	table.insert(lines, `HP {stats.maxHp} (before the stage's HP) · speed {stats.speed} · size {stats.size}`)
	table.insert(
		lines,
		`Hits {stats.attackDamage} every {stats.attackCooldown} s, reach {stats.attackReach} · Core damage {stats.coreDamage}`
	)
	table.insert(lines, `Pays {stats.reward} coins · knocked {times(stats.knockback)}`)
	local traits = {}
	if stats.attacksDefenses then
		table.insert(traits, if stats.sparesFloorTraps then "hits defenses, not floor traps" else "hits defenses")
	end
	if stats.bow then
		table.insert(traits, "shoots from afar")
	end
	if stats.spells then
		table.insert(traits, `casts {table.concat(stats.spells, ", ")}`)
	end
	if stats.flying then
		table.insert(traits, "flies")
	end
	if stats.smash then
		table.insert(traits, `smashes through walls ({stats.wallDamage or 0} each)`)
	end
	if stats.vehicle then
		table.insert(traits, "a vehicle: knocks slow it")
	end
	if stats.ccResist then
		table.insert(traits, `shrugs off {percent(stats.ccResist)} of crowd control`)
	end
	if #traits > 0 then
		table.insert(lines, `Also: {table.concat(traits, " · ")}`)
	end
	return lines
end

-- Enemy `kind`'s model in a picture filling `parent`.
local function picture(parent: GuiObject, kind: Types.EnemyKind)
	local stats = Config.ENEMIES[kind]
	local spell = stats.spells and (Config.SPELLS :: any)[stats.spells[1]] :: Types.SpellStats?
	local view = Thumbnail.new(parent)
	view.Size = UDim2.fromScale(1, 1)
	Thumbnail.showModel(view, EnemyLook.build(kind, kind, stats, spell and spell.color).model, LOOK)
end

function SandboxMenu.start()
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	local spawn = Remotes.get("RequestSandboxSpawn")
	local setDummy = Remotes.get("RequestRangeDummy")
	local inRange = state:GetAttribute(ATTR.Range) == true
	-- Set before the state folder replicates.
	local sandbox = state:GetAttribute(ATTR.Sandbox) == true
	-- Testers' cheat mode tabs are built (hidden) for testers only: the attribute TestTools sets as they join may land
	-- after this runs, so the same check on this side too (the server still checks every request).
	local tester = player:GetAttribute(TestRules.ATTR) == true or TestRules.isTester(player)
	local laneCount = state:GetAttribute(RangeRules.ATTR.Lanes) :: number? or 0
	local dareIds = RangeRules.dareIds()

	local kinds: { Types.EnemyKind } = {}
	for kind, stats in Config.ENEMIES do
		if not stats.boss then
			table.insert(kinds, kind :: Types.EnemyKind)
		end
	end
	table.sort(kinds, function(a, b)
		return (Config.ENEMIES :: any)[a].maxHp < (Config.ENEMIES :: any)[b].maxHp
	end)
	local auras: { string } = { "" }
	for id in Config.AURAS do
		table.insert(auras, id)
	end
	table.sort(auras)

	local screen = Ui.screen("SandboxMenu", ORDER)
	screen.Enabled = false
	local panel = Ui.menu(screen, "Sandbox", if inRange then "TESTING RANGE" else "TESTING")
	Ui.scaled(panel)
	local close = Ui.closeButton(panel)

	-- Tabs: each a button in the header row and a scrolling list of groups, each a title over its items, laid
	-- out left to right and wrapping (every item sized when made).
	type Group = { title: TextLabel, items: { GuiObject } }
	type Tab = { button: TextButton, list: ScrollingFrame, groups: { Group } }
	local tabs: { Tab } = {}
	local function addTab(name: string): Tab
		local button = Ui.button(panel, `{name}Tab`, name)
		local list = Ui.scroller(panel, `{name}List`)
		list.Position = UDim2.fromOffset(0, Ui.HEADER)
		local tab: Tab = { button = button, list = list, groups = {} }
		table.insert(tabs, tab)
		return tab
	end
	local function addGroup(tab: Tab, text: string): Group
		local title = Ui.label(tab.list, `Group{#tab.groups + 1}`, text, "Small")
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextColor3 = COLOR.Brass
		local group: Group = { title = title, items = {} }
		table.insert(tab.groups, group)
		return group
	end
	local function showTab(index: number)
		for at, tab in tabs do
			tab.list.Visible = at == index
			tab.list.CanvasPosition = Vector2.zero
			Ui.select(tab.button, at == index)
		end
	end

	-- A chip `width` wide in `group`, with `icon` before its text.
	local function chip(group: Group, name: string, text: string, width: number, icon: Icons.Kind?): TextButton
		local button = Ui.button(group.title.Parent :: Instance, name, text)
		button.Size = UDim2.fromOffset(width, ROW)
		if icon then
			local padding = button:FindFirstChildOfClass("UIPadding") :: UIPadding
			padding.PaddingLeft = UDim.new(0, 6 + CHIP_ICON + Ui.GAP)
			-- Back over the padding, near the chip's left edge.
			Icons.make(button, icon, CHIP_ICON).Position = UDim2.new(0, -CHIP_ICON / 2 - Ui.GAP, 0.5, 0)
		end
		table.insert(group.items, button)
		return button
	end
	-- Paints the picked one of `chips` green and rims it.
	local function pick(chips: { TextButton }, picked: number)
		for at, button in chips do
			Ui.select(button, at == picked)
		end
	end

	-- Dummies: what to send, then who.
	local dummies = addTab("Dummies")
	-- `lane` 0 = every lane; `pack` 0 = the lane's own; `dares` a Dare id once per stack.
	local armor, aura, elite, count, lane, pack = 1, 1, false, 1, 1, 0
	local dares: { Types.PerkId } = {}

	local where = addGroup(dummies, if inRange then "LANE" else "HOW MANY")
	local whereChips: { TextButton } = {}
	local whereValues: { number } = {}
	if inRange then
		for index = 1, laneCount do
			table.insert(whereChips, chip(where, `Lane{index}`, tostring(index), LANE_CHIP))
			table.insert(whereValues, index)
		end
		table.insert(whereChips, chip(where, "LaneAll", "All", ALL_CHIP))
		table.insert(whereValues, 0)
	else
		for _, value in COUNTS do
			table.insert(whereChips, chip(where, `Count{value}`, tostring(value), ALL_CHIP))
			table.insert(whereValues, value)
		end
	end
	local function refreshWhere()
		pick(whereChips, table.find(whereValues, if inRange then lane else COUNTS[count]) or 1)
	end
	for at, button in whereChips do
		button.Activated:Connect(function()
			if inRange then
				lane = whereValues[at]
			else
				count = at
			end
			refreshWhere()
		end)
	end
	refreshWhere()
	if inRange then
		local clear = chip(where, "Clear", "Clear lane", CLEAR_CHIP)
		tip(clear, "Clear lane", {
			"Empties the picked lane (All: every lane), bosses too",
			"and removes your traps on it (All: all of yours)",
			"The None tile empties it and leaves the traps",
		})
		clear.Activated:Connect(function()
			Remotes.get("RequestRangeClear"):FireServer(lane)
		end)
	end

	local wears = addGroup(dummies, "ARMOR")
	local armorChips: { TextButton } = {}
	for at, set in ARMOR_SETS do
		local button = chip(wears, `Armor{at}`, set.name, ARMOR_CHIP, if #set.pieces > 0 then "Armor" else nil)
		local armorLines = {}
		for _, piece in set.pieces do
			local stats = Config.ARMOR[piece]
			table.insert(
				armorLines,
				`{piece}: {percent(stats.hpShare)} of max HP on top · {percent(stats.knockResist)} less knock`
			)
		end
		if #set.pieces > 0 then
			table.insert(armorLines, "Pieces take hits first, outermost first")
		end
		tip(button, `Armor: {set.name}`, if #armorLines > 0 then armorLines else { "No armor" }, "Armor")
		button.Activated:Connect(function()
			armor = at
			pick(armorChips, armor)
		end)
		armorChips[at] = button
	end
	pick(armorChips, armor)
	local eliteCheck = Ui.check(dummies.list, "Elite", "Elite", "Body")
	eliteCheck.button.Size = UDim2.fromOffset(ELITE_CHIP, ROW)
	table.insert(wears.items, eliteCheck.button)
	do
		local traits = {}
		for _, trait in Config.ELITE_TRAITS do
			table.insert(traits, trait.displayName)
		end
		table.sort(traits)
		local elites = Config.ELITE
		tip(eliteCheck.button, "Elite", {
			`HP {times(elites.hp)} · size {times(elites.size)} · coins {times(elites.coins)} · Core damage {times(
				elites.coreDamage
			)}`,
			`Shrugs off {percent(elites.ccResist)} of crowd control`,
			`Rolls one trait: {table.concat(traits, ", ")}`,
		}, "Elite")
	end
	eliteCheck.button.Activated:Connect(function()
		elite = not elite
		eliteCheck.set(elite)
	end)

	local auraGroup = addGroup(dummies, "AURA")
	local auraChips: { TextButton } = {}
	for at, id in auras do
		local stats = (Config.AURAS :: any)[id]
		local button =
			chip(auraGroup, `Aura{at}`, if stats then stats.displayName else "None", AURA_CHIP, stats and "Aura")
		if stats then
			local auraStats = stats :: Types.AuraStats
			local auraLines = { `Radius {auraStats.radius} studs, round the enemy carrying it` }
			if auraStats.speed then
				table.insert(auraLines, `Enemies in it move {times(auraStats.speed)}`)
			end
			if auraStats.cooldown then
				table.insert(auraLines, `Defenses in it: cooldowns {times(auraStats.cooldown)}`)
			end
			if auraStats.attacksDefenses then
				table.insert(auraLines, "Its carrier hits defenses too")
			end
			if auraStats.heal then
				table.insert(auraLines, `Enemies in it heal {percent(auraStats.heal)} of max HP a second`)
			end
			if auraStats.ward then
				table.insert(auraLines, `Statuses on enemies in it last {percent(auraStats.ward)} less`)
			end
			if auraStats.playerSpeed then
				table.insert(auraLines, `Players in it move {times(auraStats.playerSpeed)}`)
			end
			if auraStats.playerDamage then
				table.insert(auraLines, `Players in it deal {times(auraStats.playerDamage)} damage`)
			end
			tip(button, auraStats.displayName, auraLines, "Aura")
		else
			tip(button, "No aura", { "The dummies carry no aura" })
		end
		local icon = button:FindFirstChild("AuraIcon")
		if stats and icon and icon:IsA("Frame") then
			-- The Aura icon in the aura's own colour (its ring and sparkles).
			local ring: Color3? = nil
			for _, part in icon:GetChildren() do
				if part:IsA("Frame") and part.ZIndex == icon.ZIndex + 1 then
					ring = ring or part.BackgroundColor3
					if part.BackgroundColor3 == ring then
						part.BackgroundColor3 = stats.color
					end
				end
			end
		end
		button.Activated:Connect(function()
			aura = at
			pick(auraChips, aura)
		end)
		auraChips[at] = button
	end
	pick(auraChips, aura)

	-- "Thick Hide ×2" for `perk` held `stacks` times.
	local function stacked(perk: Types.PerkId, stacks: number): string
		local name = Config.PERKS[perk].displayName
		return if stacks > 1 then `{name} ×{stacks}` else name
	end
	-- A chip per Dare in `group`: green while it has a stack, its name with them; a tap calls `tap`.
	local function dareChips(group: Group, tap: (perk: Types.PerkId) -> ()): (stacks: (Types.PerkId) -> number) -> ()
		local buttons: { [Types.PerkId]: TextButton } = {}
		for _, perk in dareIds do
			local button = chip(group, `Dare{perk}`, Config.PERKS[perk].displayName, DARE_CHIP, "Dare")
			perkTip(button, { perk = perk })
			button.Activated:Connect(function()
				tap(perk)
			end)
			buttons[perk] = button
		end
		return function(stacks)
			for perk, button in buttons do
				local held = stacks(perk)
				button.Text = stacked(perk, math.max(held, 1))
				Ui.paint(button, if held > 0 then COLOR.Good else nil)
				Ui.highlight(button, held > 0)
			end
		end
	end

	if inRange then
		local packs = addGroup(dummies, "PACK · how many walk at once")
		local packChips: { TextButton } = {}
		local packValues = { 0 }
		table.move(RangeRules.PACKS, 1, #RangeRules.PACKS, 2, packValues)
		for at, value in packValues do
			local button = chip(packs, `Pack{value}`, if value == 0 then "Lane's" else tostring(value), PACK_CHIP)
			tip(button, if value == 0 then "The lane's pack" else `Packs of {value}`, {
				if value == 0
					then "As many walk at once as the lane's own setting"
					else `{value} dummies walk the lane at once, on repeat`,
			})
			button.Activated:Connect(function()
				pack = value
				pick(packChips, at)
			end)
			packChips[at] = button
		end
		pick(packChips, 1)

		local dareGroup = addGroup(dummies, `DARES · tap to stack, up to {Config.DARE_STACKS}`)
		local paintDares
		paintDares = dareChips(dareGroup, function(perk)
			if PerkRules.stacks(dares, perk) < Config.DARE_STACKS then
				table.insert(dares, perk)
			else
				for at = #dares, 1, -1 do
					if dares[at] == perk then
						table.remove(dares, at)
					end
				end
			end
			paintDares(function(id)
				return PerkRules.stacks(dares, id)
			end)
		end)
		paintDares(function(id)
			return PerkRules.stacks(dares, id)
		end)
	end

	local enemies = addGroup(dummies, if inRange then "ENEMIES · walk the lane" else "ENEMIES · from the portal")
	if inRange then
		-- None: nothing walks the picked lane (All: any lane); traps stay (Clear lane takes yours too).
		local none = Ui.tile(dummies.list, "None", "None")
		none.button.Size = UDim2.fromOffset(TILE.X, TILE.Y)
		Icons.make(none.picture, "None", NONE_ICON).Position = UDim2.fromScale(0.5, 0.5)
		tip(
			none.button,
			"None",
			{ "Nothing walks the picked lane (All: every lane), bosses too", "Your traps stay" },
			"None"
		)
		none.button.Activated:Connect(function()
			setDummy:FireServer(lane, "", {}, "", false, "Full", {}, 0)
		end)
		table.insert(enemies.items, none.button)
	end
	for _, kind: Types.EnemyKind in kinds do
		local stats = Config.ENEMIES[kind]
		local tile = Ui.tile(dummies.list, kind, nameOf(kind))
		tile.button.Size = UDim2.fromOffset(TILE.X, TILE.Y)
		picture(tile.picture, kind)
		tip(tile.button, nameOf(kind), enemyLines(kind))
		for at, icon: Icons.Kind in kindIcons(stats) do
			local mark = Icons.make(tile.button, icon, TILE_ICON)
			mark.Position = UDim2.fromOffset(4 + TILE_ICON / 2 + (at - 1) * (TILE_ICON + 2), 4 + TILE_ICON / 2)
			mark.ZIndex = 2
		end
		tile.button.Activated:Connect(function()
			if inRange then
				setDummy:FireServer(lane, kind, ARMOR_SETS[armor].pieces, auras[aura], elite, "Full", dares, pack)
			else
				spawn:FireServer(kind, ARMOR_SETS[armor].pieces, auras[aura], elite, COUNTS[count], "Full")
			end
		end)
		table.insert(enemies.items, tile.button)
	end

	local bosses = addGroup(dummies, "BOSSES")
	for _, id: Types.BossId in Config.BOSS_ORDER do
		local boss = Config.BOSSES[id]
		local card = Instance.new("Frame")
		card.Name = id
		card.Size = UDim2.fromOffset(BOSS_CARD.X, BOSS_CARD.Y)
		Ui.fill(card, COLOR.WoodLight)
		card.BorderSizePixel = 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = card
		card.Parent = dummies.list
		local frame = Instance.new("Frame")
		frame.Name = "Picture"
		frame.BackgroundTransparency = 1
		frame.Position = UDim2.fromOffset(Ui.PAD, Ui.PAD)
		frame.Size = UDim2.fromOffset(BOSS_PICTURE, BOSS_PICTURE)
		frame.Parent = card
		picture(frame, boss.kind)
		local right = 2 * Ui.PAD + BOSS_PICTURE
		local rest = BOSS_CARD.X - right - Ui.PAD
		local name = Ui.label(card, "Name", boss.displayName, "Body")
		do
			local lines = enemyLines(boss.kind)
			local codex = CodexRules.ENEMIES[id]
			if codex then
				lines[1] = codex.text
			end
			table.insert(lines, `Attacks: {table.concat(boss.attacks, ", ")}`)
			local crew = boss.crew
			if crew then
				table.insert(lines, `Crew: {crew.count} {nameOf(crew.kind)} (Mini {crew.miniCount})`)
			end
			local dismount = boss.dismount
			if dismount then
				table.insert(lines, `Then fights on as {nameOf(dismount.kind)}: {table.concat(dismount.attacks, ", ")}`)
			end
			local mini = boss.mini
			table.insert(
				lines,
				`Mini ({mini.displayName}): HP {times(mini.hp)} · size {times(mini.size)} · coins {times(mini.coins)} · Core damage {times(
					mini.coreDamage
				)}`
			)
			table.insert(lines, `Mini attacks: {table.concat(mini.attacks, ", ")}`)
			tip(card, boss.displayName, lines)
		end
		name.Position = UDim2.fromOffset(right, Ui.PAD)
		name.Size = UDim2.fromOffset(rest, BOSS_CARD.Y - 2 * Ui.PAD - ROW - Ui.GAP)
		for column, size in BOSS_SIZES do
			local button = Ui.button(card, size, size)
			local each = (rest - Ui.GAP) / 2
			button.Position = UDim2.fromOffset(right + (column - 1) * (each + Ui.GAP), BOSS_CARD.Y - Ui.PAD - ROW)
			button.Size = UDim2.fromOffset(each, ROW)
			button.Activated:Connect(function()
				if inRange then
					setDummy:FireServer(lane, id, {}, "", false, size, {}, 0)
				else
					spawn:FireServer(id, {}, "", false, 1, size)
				end
			end)
		end
		table.insert(bosses.items, card)
	end

	-- Set below, once the menu can open and close.
	local setOpen: (open: boolean) -> ()
	if inRange then
		local goTo = Remotes.get("RequestSandboxGoTo")
		local places = addGroup(addTab("Go to"), "GO TO")
		for spot = 1, state:GetAttribute(RangeRules.ATTR.Spots) :: number? or 0 do
			local name = state:GetAttribute(RangeRules.spotAttr(spot, "Station"))
			local icon = state:GetAttribute(RangeRules.spotAttr(spot, "Icon"))
			if typeof(name) ~= "string" then
				continue
			end
			local kind: Icons.Kind? = if typeof(icon) == "string" and Icons.has(icon) then icon :: Icons.Kind else nil
			local button = chip(places, `Spot{spot}`, name, SPOT_CHIP, kind)
			button.Activated:Connect(function()
				goTo:FireServer(spot)
				setOpen(false)
				-- Once the server has moved the character there, face into the station.
				local at = state:GetAttribute(RangeRules.spotAttr(spot, "At"))
				if typeof(at) ~= "CFrame" then
					return
				end
				task.spawn(function()
					local started = os.clock()
					while os.clock() - started < GO_TO_WAIT do
						local character = player.Character
						local root = character and character:FindFirstChild("HumanoidRootPart")
						if root and root:IsA("BasePart") and (root.Position - at.Position).Magnitude < 4 then
							CameraController.face(at.LookVector)
							return
						end
						task.wait()
					end
				end)
			end)
		end
	end

	-- Items as wide as the list, by their height.
	local wide: { [GuiObject]: number } = {}
	local statsText: TextLabel? = nil
	-- The picked stage's pay and the player's kill coins (the pass only).
	local payText: TextLabel? = nil
	local weapons: { Types.WeaponId } = {}
	if inRange then
		for weapon in Config.WEAPONS do
			table.insert(weapons, weapon)
		end
		table.sort(weapons, function(a, b)
			return Config.WEAPONS[a].order < Config.WEAPONS[b].order
		end)
		local stats = addTab("Stats")
		local yours = addGroup(stats, "YOUR WEAPONS ON DUMMIES · each lane's numbers are on its sign")
		local reset = chip(yours, "Reset", "Start over", RESET_CHIP)
		reset.Activated:Connect(function()
			Remotes.get("RequestRangeReset"):FireServer()
		end)
		local text = Ui.label(stats.list, "Weapons", nil, "Body")
		text.TextXAlignment = Enum.TextXAlignment.Left
		text.TextYAlignment = Enum.TextYAlignment.Top
		wide[text] = STATS_LINE * #weapons
		table.insert(yours.items, text)
		statsText = text
		do
			local levels = addGroup(stats, "FORM LEVELS · every form of yours counts as")
			local levelChips: { TextButton } = {}
			local levelValues = { -1, 0, 5, Config.FORM_LEVEL.cap }
			for at, value in levelValues do
				local button = chip(
					levels,
					`Level{value}`,
					if value < 0 then "Yours" else `Lv {value}`,
					LEVEL_CHIP,
					if value < 0 then "Player" else "Level"
				)
				tip(button, if value < 0 then "Your levels" else `Level {value}`, {
					if value < 0
						then "Every form counts as the level you have it at"
						else `Every form of yours counts as level {value} here`,
				}, if value < 0 then "Player" else "Level")
				button.Activated:Connect(function()
					Remotes.get("RequestRangeLevel"):FireServer(value)
				end)
				levelChips[at] = button
			end
			local function refreshLevel()
				local level = player:GetAttribute(RangeRules.ATTR.Level)
				pick(levelChips, table.find(levelValues, if typeof(level) == "number" then level else -1) or 1)
			end
			refreshLevel()
			player:GetAttributeChangedSignal(RangeRules.ATTR.Level):Connect(refreshLevel)

			local pay = addGroup(stats, "COINS · kills here pay as on stage")
			local payChips: { TextButton } = {}
			for stage = 1, #Config.STAGES do
				local button = chip(pay, `Pay{stage}`, tostring(stage), PAY_CHIP)
				local info = MatchRules.stage(stage)
				tip(button, `Stage {stage} pay`, {
					`Kills pay x{info.killPay}, wave clears x{info.clearPay}`,
				}, "Coin")
				button.Activated:Connect(function()
					Remotes.get("RequestRangePay"):FireServer(stage)
				end)
				payChips[stage] = button
			end
			local payLines = Ui.label(stats.list, "Pay", nil, "Body")
			payLines.TextXAlignment = Enum.TextXAlignment.Left
			payLines.TextYAlignment = Enum.TextYAlignment.Top
			payLines.TextWrapped = true
			wide[payLines] = STATS_LINE * 3
			table.insert(pay.items, payLines)
			payText = payLines
			local function refreshPay()
				local stage = state:GetAttribute(RangeRules.ATTR.Pay)
				pick(payChips, if MatchRules.isStage(stage) then stage :: number else Config.DEFAULT_STAGE)
			end
			refreshPay()
			state:GetAttributeChangedSignal(RangeRules.ATTR.Pay):Connect(refreshPay)
		end
	end
	-- The range's, or shown only under cheat mode.
	local threads: Tab? = if tester or inRange then addTab("Threads") else nil
	if threads then
		threads.button.Visible = inRange
	end
	-- Cheat mode's, shown only under it; Cheats not in the sandbox.
	local cheats: Tab? = if tester and not sandbox then addTab("Cheats") else nil
	if cheats then
		cheats.button.Visible = false
		local remote = Remotes.get("RequestTestTool")
		local group = addGroup(cheats, "CHEATS · each one on its own, all off with cheat mode")
		for _, flag in TestRules.FLAGS do
			local id = TestRules.flagId(flag)
			local check = Ui.check(cheats.list, id, TestRules.FLAG_TEXT[flag], "Body")
			wide[check.button] = ROW
			table.insert(group.items, check.button)
			local function refresh()
				check.set(player:GetAttribute(id) == true)
			end
			player:GetAttributeChangedSignal(id):Connect(refresh)
			refresh()
			check.button.Activated:Connect(function()
				remote:FireServer(id)
			end)
		end
		local note =
			Ui.label(cheats.list, "Note", "A loadout changed with Open slots or Every form on isn't saved.", "Small")
		note.TextXAlignment = Enum.TextXAlignment.Left
		wide[note] = STATS_LINE
		table.insert(group.items, note)
		local top = `Coins · top up to {CosmeticRules.formatCount(Config.SANDBOX_COINS)}`
		chip(group, "Coins", top, COINS_CHIP).Activated:Connect(function()
			remote:FireServer(TestRules.COINS)
			Ui.toast(top, COLOR.Good)
		end)
	end
	local cosmetics: Tab? = if tester then addTab("Cosmetics") else nil
	if cosmetics then
		cosmetics.button.Visible = false
	end

	-- The shown tabs' buttons left to right, narrower when they'd run into the X.
	local function placeTabs(panelWidth: number)
		local shown: { Tab } = {}
		for _, tab in tabs do
			if tab.button.Visible then
				table.insert(shown, tab)
			end
		end
		local room = panelWidth - 2 * Ui.PAD - Ui.TOUCH - Ui.GAP
		local width = math.min(TAB_WIDTH, math.floor((room + Ui.GAP) / math.max(#shown, 1)) - Ui.GAP)
		for at, tab in shown do
			tab.button.Position = UDim2.fromOffset(Ui.PAD + (at - 1) * (width + Ui.GAP), Ui.PAD)
			tab.button.Size = UDim2.fromOffset(width, Ui.TOUCH)
		end
	end
	-- Empties a tab rebuilt as what it shows changes.
	local function clearTab(tab: Tab)
		for _, group in tab.groups do
			group.title:Destroy()
			for _, item in group.items do
				item:Destroy()
			end
		end
		tab.groups = {}
	end

	-- Lays it out `size` panel pixels big.
	local laidOut = LoadoutMenu.SIZE
	-- The Threads tab's cards, by their buttons.
	local threadFaces: { [GuiObject]: PerkCard.View } = {}
	local function layout(size: Vector2)
		laidOut = size
		placeTabs(size.X)
		-- Room on the right for the scroll bar.
		local width = size.X - Ui.PAD
		-- Thread cards share a row evenly, as many as are at least THREAD_CARD wide (one when even that won't fit).
		local room = width - 2 * Ui.PAD
		local columns = math.max(1, math.floor((room + Ui.GAP) / (THREAD_CARD + Ui.GAP)))
		local cardWidth = math.floor((room - (columns - 1) * Ui.GAP) / columns)
		local cardSize = UDim2.fromOffset(cardWidth, math.floor(cardWidth * PerkCard.ASPECT))
		for _, tab in tabs do
			tab.list.Size = UDim2.fromOffset(size.X, size.Y - Ui.HEADER - Ui.PAD)
			local y = 0
			for _, group in tab.groups do
				group.title.Position = UDim2.fromOffset(Ui.PAD, y)
				group.title.Size = UDim2.fromOffset(width - 2 * Ui.PAD, GROUP_HEIGHT)
				y += GROUP_HEIGHT
				local x, tallest = Ui.PAD, 0
				for _, item in group.items do
					local height = wide[item]
					if height then
						item.Size = UDim2.fromOffset(width - 2 * Ui.PAD, height)
					elseif threadFaces[item] then
						item.Size = cardSize
					end
					local itemSize = item.Size
					if x > Ui.PAD and x + itemSize.X.Offset > width - Ui.PAD then
						x, y, tallest = Ui.PAD, y + tallest + Ui.GAP, 0
					end
					item.Position = UDim2.fromOffset(x, y)
					x += itemSize.X.Offset + Ui.GAP
					tallest = math.max(tallest, itemSize.Y.Offset)
				end
				y += tallest + 2 * Ui.GAP
			end
			tab.list.CanvasSize = UDim2.fromOffset(0, y)
		end
		-- Each card's rows cut at its bottom once it has its place on screen.
		task.defer(function()
			for button, face in threadFaces do
				if button.Parent then
					PerkCard.fit(face)
				end
			end
		end)
	end
	-- Rebuilds the Threads tab when the weapon, the slots, the perks or what it's for changed.
	local threadsShown = ""
	local threadsFor = ""
	local function refreshThreads(tab: Tab)
		local attributes = player:GetAttributes()
		local weapon = WeaponRules.toWeapon(attributes[WeaponRules.ATTR.Weapon])
		local slots = LoadoutRules.readSlots(attributes)
		local forms: { Types.DefenseId } = {}
		for index = 1, Config.LOADOUT_SLOTS do
			local form = slots[index]
			if form then
				table.insert(forms, form)
			end
		end
		local perks = attributes[PerkRules.ATTR.Perks]
		-- The team's Dares: cheat mode outside the range only.
		local teamDares = if inRange then nil else state:GetAttribute(PerkRules.ATTR.Dares)
		local now = `{weapon}|{table.concat(forms, ",")}|{perks}|{teamDares}|{threadsFor}`
		if now == threadsShown then
			return
		end
		threadsShown = now
		clearTab(tab)
		local set = PerkRules.decodeSet(perks)
		local holding: PerkCard.Holding = {
			set = set,
			weapon = weapon,
			dares = if typeof(teamDares) == "string" then PerkRules.decodeIds(teamDares) else {},
		}
		-- What the cards are for: the held weapon, a slotted trap or the Boons (the weapon's first, else Boons).
		local picks: { { key: string, text: string } } = {}
		if weapon then
			table.insert(picks, { key = weapon, text = Config.WEAPONS[weapon].displayName })
		end
		for _, form in forms do
			table.insert(picks, { key = form, text = Config.DEFENSES[form].displayName })
		end
		table.insert(picks, { key = BOONS, text = "Boons" })
		local found = false
		for _, option in picks do
			found = found or option.key == threadsFor
		end
		if not found then
			threadsFor = picks[1].key
		end
		local filter =
			addGroup(tab, "THREADS FOR · tap a card to add it, raise its step or remove it, hold it to read all of it")
		for _, option in picks do
			local button = chip(filter, `For{option.key}`, option.text, PERK_CHIP)
			Ui.select(button, option.key == threadsFor)
			button.Activated:Connect(function()
				threadsFor = option.key
				threadsShown = ""
				refreshThreads(tab)
			end)
		end
		threadFaces = {}
		local function add(text: string, cards: { Types.PerkCard })
			if #cards == 0 then
				return
			end
			local group = addGroup(tab, text)
			for _, card in cards do
				local code = PerkRules.encodeCard(card)
				local face = PerkCard.make(tab.list, code)
				local owned = if card.form
					then set.specs[card.form] or {}
					elseif PerkRules.isBoon(card.perk) then set.boons
					else set.threads
				local held = PerkRules.stepIn(owned, card.perk)
				local has = held > 0
				-- A held card shows the step it holds (a tap raises it, or at the last step removes it).
				card = { perk = card.perk, form = card.form, step = math.max(held, 1) }
				local rows = PerkCard.paint(face, card, holding, if has then "✓ " else "", false)
				Ui.highlight(face.button, has)
				if has then
					local stroke = face.button:FindFirstChildOfClass("UIStroke")
					if stroke then
						Ui.rim(stroke, COLOR.Good)
					end
				end
				local stats = Config.PERKS[card.perk]
				IconTips.hold(face.button, function()
					return PerkRows.tip(stats.kind, PerkCard.name(card), rows, stats.line)
				end)
				face.button.Activated:Connect(function()
					if IconTips.wasHold() then
						return
					end
					Remotes.get(if inRange then "RequestRangePerk" else "RequestCheatPerk"):FireServer(code)
				end)
				table.insert(group.items, face.button)
				threadFaces[face.button] = face
			end
		end
		-- Commons, then Rares, of the cards fitting `fits`, each made by `make`.
		local function addKinds(name: string, fits: (Types.PerkId) -> boolean, make: (Types.PerkId) -> Types.PerkCard)
			local common: { Types.PerkCard } = {}
			local rare: { Types.PerkCard } = {}
			for _, perk in PerkRules.IDS do
				if fits(perk) then
					table.insert(if Config.PERKS[perk].kind == "Rare" then rare else common, make(perk))
				end
			end
			add(`{name} · COMMON · up to {Config.THREAD_SLOTS}`, common)
			add(`{name} · RARE`, rare)
		end
		if threadsFor == BOONS then
			local boons: { Types.PerkCard } = {}
			for _, perk in PerkRules.IDS do
				if PerkRules.isBoon(perk) then
					table.insert(boons, { perk = perk })
				end
			end
			add("BOONS · for you", boons)
		elseif weapon and threadsFor == weapon then
			addKinds(Config.WEAPONS[weapon].displayName, function(perk)
				return PerkRules.fitsWeapon(perk, weapon)
			end, function(perk)
				return { perk = perk }
			end)
		else
			local form = threadsFor :: Types.DefenseId
			addKinds(Config.DEFENSES[form].displayName, function(perk)
				return PerkRules.fitsForm(perk, form)
			end, function(perk)
				return { perk = perk, form = form }
			end)
		end
		if typeof(teamDares) == "string" then
			local held = PerkRules.decodeIds(teamDares)
			dareChips(
				addGroup(tab, `TEAM DARES · the waves · tap to stack, up to {Config.DARE_STACKS}`),
				function(perk)
					Remotes.get("RequestCheatDare"):FireServer(perk)
				end
			)(function(perk)
				return PerkRules.stacks(held, perk)
			end)
		end
		layout(laidOut)
	end

	-- Rebuilds the Cosmetics tab when the weapon, the slots or what's owned or worn changed.
	local cosmeticsShown = ""
	local themes: { string } = {}
	for theme in Config.COSMETIC_THEMES do
		table.insert(themes, theme)
	end
	table.sort(themes, function(a, b)
		return Config.COSMETIC_THEMES[a].order < Config.COSMETIC_THEMES[b].order
	end)
	local function refreshCosmetics(tab: Tab)
		local attributes = player:GetAttributes()
		local forms: { string } = {}
		local weapon = WeaponRules.toWeapon(attributes[WeaponRules.ATTR.Weapon])
		if weapon then
			table.insert(forms, weapon)
		end
		local slots = LoadoutRules.readSlots(attributes)
		for index = 1, Config.LOADOUT_SLOTS do
			local form = slots[index]
			if form then
				table.insert(forms, form)
			end
		end
		local owned = attributes[CosmeticRules.ATTR.Owned]
		local equipped = attributes[CosmeticRules.ATTR.Equipped]
		local title = attributes[TitleRules.ATTR.Equipped]
		local now = `{table.concat(forms, ",")}|{owned}|{equipped}|{title}`
		if now == cosmeticsShown then
			return
		end
		cosmeticsShown = now
		clearTab(tab)
		local remote = Remotes.get("RequestCheatCosmetic")
		local worn = CosmeticRules.decodeEquipped(equipped)
		local have = CosmeticRules.decodeOwned(owned)
		local function add(group: Group, name: string, what: string, text: string, width: number, on: boolean)
			local button = chip(group, name, text, width)
			if on then
				Ui.paint(button, COLOR.Good)
				Ui.highlight(button, true)
			end
			button.Activated:Connect(function()
				remote:FireServer(what)
			end)
		end
		local function addKind(text: string, keep: (Types.Cosmetic) -> boolean)
			local group: Group? = nil
			for _, id in CosmeticRules.IDS do
				local cosmetic = Config.COSMETICS[id]
				if keep(cosmetic) then
					local into = group or addGroup(tab, text)
					group = into
					local on = if cosmetic.kind == "Emote"
						then table.find(have, id) ~= nil
						else worn[CosmeticRules.slotOf(id) or ""] == id
					add(into, id, id, cosmetic.name, COSMETIC_CHIP, on)
				end
			end
		end
		local top = addGroup(tab, "COSMETICS · this session only, never saved · placed traps keep their skin")
		add(top, "Reset", "", "Back to my own", RESET_COSMETICS_CHIP, false)
		local themeGroup = addGroup(tab, "THEMES · every piece")
		for _, theme in themes do
			add(themeGroup, theme, TestRules.THEME .. theme, Config.COSMETIC_THEMES[theme].name, COSMETIC_CHIP, false)
		end
		for _, form in forms do
			local weaponStats = (Config.WEAPONS :: any)[form]
			local name = if weaponStats then weaponStats.displayName else (Config.DEFENSES :: any)[form].displayName
			addKind(`SKINS · {name}`, function(cosmetic)
				return cosmetic.form == form
			end)
		end
		addKind("CONFETTI", function(cosmetic)
			return cosmetic.kind == "Confetti"
		end)
		addKind("CORE SKINS", function(cosmetic)
			return cosmetic.kind == "CoreSkin"
		end)
		if Config.EMOTES_ON then
			addKind("EMOTES · onto your emote wheel", function(cosmetic)
				return cosmetic.kind == "Emote"
			end)
		end
		addKind("TITLE EFFECTS · on the worn title", function(cosmetic)
			return cosmetic.kind == "TitleLook"
		end)
		local titles = addGroup(tab, "TITLES")
		for _, id in TitleRules.IDS do
			add(titles, id, TestRules.TITLE .. id, Config.TITLES[id], TITLE_CHIP, title == id)
		end
		layout(laidOut)
	end

	layout(LoadoutMenu.SIZE)
	Ui.fullScreen(panel, layout, LoadoutMenu.SIZE)
	for at, tab in tabs do
		tab.button.Activated:Connect(function()
			showTab(at)
		end)
	end

	function setOpen(open: boolean)
		if screen.Enabled ~= open then
			screen.Enabled = open
			CameraController.setMenuOpen("Sandbox", open)
			if open then
				showTab(1)
			end
		end
	end
	close.Activated:Connect(function()
		setOpen(false)
	end)
	-- Under the top right bar (beside it, the top bar would have no room on a small phone).
	local buttonGui = Ui.screen("SandboxButton", BUTTON_ORDER)
	local button = Ui.button(buttonGui, "Sandbox", "TESTING")
	button.AnchorPoint = Vector2.new(1, 0)
	button.Size = UDim2.fromOffset(BUTTON_WIDTH, Ui.TOUCH)
	button.Visible = false
	Ui.paint(button, COLOR.Blue)
	Ui.scaled(button)
	local function place()
		button.Position = UDim2.new(1, -Ui.MARGIN, 0, Ui.underTopRightAt("Sandbox"))
	end
	place()
	Ui.onScale(place)
	buttonGui.Parent = player:WaitForChild("PlayerGui")
	button.Activated:Connect(function()
		setOpen(not screen.Enabled)
	end)

	-- Shows or hides `tab`'s button; the Dummies tab takes over from a hidden one.
	local function setTabShown(tab: Tab, on: boolean)
		if tab.button.Visible ~= on then
			tab.button.Visible = on
			if not on and tab.list.Visible then
				showTab(1)
			end
			placeTabs(laidOut.X)
		end
	end

	screen.Parent = player:WaitForChild("PlayerGui")
	RunService.Heartbeat:Connect(function()
		local phase = state:GetAttribute(ATTR.Phase)
		local cheating = TestRules.cheating(player)
		local shown = (sandbox or cheating)
			and player:GetAttribute(ATTR.InMatch) == true
			and (phase == "Build" or phase == "Combat")
		button.Visible = shown
		-- Right-edge panels (shop preview) go below it.
		Ui.setUnderTopRight("Sandbox", if shown then Ui.TOUCH + Ui.GAP else 0)
		if shown then
			-- Under Skip Tutorial when it shows too.
			place()
		end
		if not shown then
			setOpen(false)
		end
		if threads then
			local open = cheating or inRange
			setTabShown(threads, open)
			if open and screen.Enabled then
				refreshThreads(threads)
			end
		end
		if cheats then
			setTabShown(cheats, cheating)
		end
		if cosmetics then
			setTabShown(cosmetics, cheating)
			if cheating and screen.Enabled then
				refreshCosmetics(cosmetics)
			end
		end
		if statsText and screen.Enabled then
			local lines: { string } = {}
			for _, weapon in weapons do
				local damage = player:GetAttribute(RangeRules.weaponAttr(weapon, "Damage"))
				if typeof(damage) == "number" then
					local hits = number(player:GetAttribute(RangeRules.weaponAttr(weapon, "Hits")))
					local dps = string.format("%.1f", number(player:GetAttribute(RangeRules.weaponAttr(weapon, "Dps"))))
					local name = Config.WEAPONS[weapon].displayName
					table.insert(lines, `{name}: {damage} damage · {hits} hits · {dps} DPS`)
				end
			end
			statsText.Text = if #lines > 0 then table.concat(lines, "\n") else "Hit a dummy to see your numbers here."
		end
		if payText and screen.Enabled then
			local stage = state:GetAttribute(RangeRules.ATTR.Pay)
			local info = MatchRules.stage(stage)
			local clears = {}
			for _, wave in PAY_WAVES do
				table.insert(clears, `wave {wave} +{MatchRules.clearCoins(wave, stage)}`)
			end
			payText.Text = table.concat({
				`Kills pay x{info.killPay} · your kill coins since Start over: {number(
					player:GetAttribute(RangeRules.ATTR.Coins)
				)}`,
				`Wave clears pay x{info.clearPay}: {table.concat(clears, " · ")}`,
			}, "\n")
		end
	end)
end

return SandboxMenu
