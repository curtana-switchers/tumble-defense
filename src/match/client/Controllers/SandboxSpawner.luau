--!strict
-- The Studio sandbox's Spawn panel (MatchRules.ATTR.Sandbox only): at the right edge of the screen while the
-- loadout menu is open. Pick what the next spawns wear (Armor: none, a Helmet, Shield and Helmet, all three),
-- their aura, Elite and how many (1, 5 or 10), then tap an enemy kind to send them from the portal, or a boss's
-- Mini or Full button to send it (RequestSandboxSpawn; the server checks it's the sandbox).
-- In the test range (MatchRules.ATTR.Range) it picks lane dummies instead: pick a lane (or all) in place of the
-- count, then an enemy kind walks that lane on repeat, Clear empties it, and a boss walks it once
-- (RequestRangeDummy).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local LoadoutMenu = require(ReplicatedStorage.Shared.LoadoutMenu)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local RangeRules = require(ReplicatedStorage.Shared.RangeRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
local WIDTH = 260
local ROW = 32
local ARMOR_SETS: { { name: string, pieces: { Types.ArmorId } } } = {
	{ name = "None", pieces = {} },
	{ name = "Helmet", pieces = { "Helmet" } },
	{ name = "Shield, Helmet", pieces = { "Shield", "Helmet" } },
	{ name = "Full", pieces = { "Shield", "Helmet", "Chestplate" } },
}
local COUNTS = { 1, 5, 10 }

local SandboxSpawner = {}

function SandboxSpawner.start()
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	local spawn = Remotes.get("RequestSandboxSpawn")
	local setDummy = Remotes.get("RequestRangeDummy")
	local inRange = state:GetAttribute(MatchRules.ATTR.Range) == true
	local laneCount = state:GetAttribute(RangeRules.ATTR.Lanes) :: number? or 0

	local kinds: { Types.EnemyKind } = {}
	for kind, stats in Config.ENEMIES do
		if not stats.boss then
			table.insert(kinds, kind :: Types.EnemyKind)
		end
	end
	table.sort(kinds)
	local auras: { string } = { "" }
	for id in Config.AURAS do
		table.insert(auras, id)
	end
	table.sort(auras)
	local bosses: { Types.BossId } = table.clone(Config.BOSS_ORDER)

	local screen = Ui.screen("SandboxSpawner", 5)
	screen.Enabled = false
	local panel = Ui.menu(screen, "Spawn", "SPAWN")
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.Position = UDim2.new(1, -Ui.MARGIN, 0.5, 0)
	Ui.legacyScaled(panel)

	-- `lane` 0 = every lane.
	local armor, aura, elite, count, lane = 1, 1, false, 1, 1
	local y = 28
	local note = Ui.line(
		panel,
		"Note",
		y,
		16,
		if inRange then "Test range · walks its lane" else "Studio sandbox · from the portal",
		"Small"
	)
	note.TextColor3 = COLOR.Brass
	y += 22

	-- What the next spawns wear, two per row.
	local armorButton = Ui.rowButton(panel, "Armor", WIDTH, 1, 2, y, ROW)
	local auraButton = Ui.rowButton(panel, "Aura", WIDTH, 2, 2, y, ROW)
	y += ROW + Ui.GAP
	local eliteButton = Ui.rowButton(panel, "Elite", WIDTH, 1, 2, y, ROW)
	local countButton = Ui.rowButton(panel, "Count", WIDTH, 2, 2, y, ROW)
	y += ROW + Ui.GAP + 4
	local function refresh()
		armorButton.Text = `Armor: {ARMOR_SETS[armor].name}`
		local auraId = auras[aura]
		auraButton.Text = if auraId == "" then "Aura: None" else `Aura: {(Config.AURAS :: any)[auraId].displayName}`
		eliteButton.Text = if elite then "Elite: On" else "Elite: Off"
		Ui.paint(eliteButton, if elite then COLOR.Coin else nil)
		countButton.Text = if inRange
			then (if lane == 0 then "Lane: All" else `Lane: {lane}`)
			else `Count: {COUNTS[count]}`
	end
	armorButton.Activated:Connect(function()
		armor = armor % #ARMOR_SETS + 1
		refresh()
	end)
	auraButton.Activated:Connect(function()
		aura = aura % #auras + 1
		refresh()
	end)
	eliteButton.Activated:Connect(function()
		elite = not elite
		refresh()
	end)
	countButton.Activated:Connect(function()
		if inRange then
			lane = (lane + 1) % (laneCount + 1)
		else
			count = count % #COUNTS + 1
		end
		refresh()
	end)
	refresh()

	local enemiesTitle = Ui.line(panel, "EnemiesTitle", y, 16, "ENEMIES", "Small")
	enemiesTitle.TextColor3 = COLOR.Brass
	y += 20
	for i, kind in kinds do
		local button = Ui.rowButton(panel, kind, WIDTH, (i - 1) % 2 + 1, 2, y + (i - 1) // 2 * (ROW + Ui.GAP), ROW)
		button.Text = kind
		button.Activated:Connect(function()
			if inRange then
				setDummy:FireServer(lane, kind, ARMOR_SETS[armor].pieces, auras[aura], elite, "Full")
			else
				spawn:FireServer(kind, ARMOR_SETS[armor].pieces, auras[aura], elite, COUNTS[count], "Full")
			end
		end)
	end
	y += math.ceil(#kinds / 2) * (ROW + Ui.GAP)
	if inRange then
		local clear = Ui.rowButton(panel, "Clear", WIDTH, 1, 1, y, ROW)
		clear.Text = "Clear lane"
		clear.Activated:Connect(function()
			setDummy:FireServer(lane, "", {}, "", false, "Full")
		end)
		y += ROW + Ui.GAP
	end
	y += 4

	local bossTitle = Ui.line(panel, "BossTitle", y, 16, "BOSSES", "Small")
	bossTitle.TextColor3 = COLOR.Brass
	y += 20
	for _, id: Types.BossId in bosses do
		local name = Ui.line(panel, `{id}Name`, y, 16, Config.BOSSES[id].displayName)
		name.TextXAlignment = Enum.TextXAlignment.Left
		y += 18
		for column, size in { "Mini", "Full" } do
			local button = Ui.rowButton(panel, `{id}{size}`, WIDTH, column, 2, y, ROW)
			button.Text = size
			button.Activated:Connect(function()
				if inRange then
					setDummy:FireServer(lane, id, {}, "", false, size)
				else
					spawn:FireServer(id, {}, "", false, 1, size)
				end
			end)
		end
		y += ROW + Ui.GAP
	end
	panel.Size = UDim2.fromOffset(WIDTH, y + Ui.PAD)

	screen.Parent = player:WaitForChild("PlayerGui")
	RunService.Heartbeat:Connect(function()
		screen.Enabled = state:GetAttribute(MatchRules.ATTR.Sandbox) == true and LoadoutMenu.isOpen()
	end)
end

return SandboxSpawner
