--!strict
-- The match stats overlay (StatsRules, from StatsService): shown while Tab is held, or toggled by the HUD's Stats
-- button (MatchHud) and the end screen's (EndScreen), closed the same way or on its Close button. While it shows
-- it asks the server for the stats every StatsRules.REFRESH seconds (RequestStats).
-- Drawn by StatsPanel: on top the wave, score, run time and Core damage taken, then the team table (each player's
-- account level before their name) and your forms.
-- Opened by its button it frees the cursor (CameraController.setMenuOpen); held, it doesn't. Phone-first: the
-- shop's size (Ui.fullScreen, LoadoutMenu.SIZE) over a backdrop that hides the HUD, the X inside its corner, the
-- summary beside it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local CameraController = require(ReplicatedStorage.Shared.CameraController)
local Keys = require(ReplicatedStorage.Shared.Keys)
local LoadoutMenu = require(ReplicatedStorage.Shared.LoadoutMenu)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StatsPanel = require(ReplicatedStorage.Shared.StatsPanel)
local StatsRules = require(ReplicatedStorage.Shared.StatsRules)
local Icons = require(ReplicatedStorage.Shared.Icons)
local Ui = require(ReplicatedStorage.Shared.Ui)

local ATTR = MatchRules.ATTR
local COLOR = Ui.COLOR
local KEY = Keys.code("Stats")
local MENU = "Stats"
-- The body starts so its summary row sits at the X's bottom and its table under it.
local BODY_Y = Ui.PAD + Ui.TOUCH - 26

local StatsView = {}

local held = false
local toggled = false
local latest: StatsRules.Snapshot? = nil
local listeners: { (StatsRules.Snapshot) -> () } = {}
local remote: RemoteEvent? = nil
local toggle: () -> () = function() end

function StatsView.isOpen(): boolean
	return held or toggled
end

-- Opens or closes it as its button does.
function StatsView.toggle()
	toggle()
end

-- `key` for the buttons' hints.
StatsView.KEY = KEY

-- Asks the server for the stats now; `onSnapshot` listeners get them.
function StatsView.request()
	if remote then
		remote:FireServer()
	end
end

-- The last stats the server sent, if any.
function StatsView.latest(): StatsRules.Snapshot?
	return latest
end

function StatsView.onSnapshot(listener: (StatsRules.Snapshot) -> ())
	table.insert(listeners, listener)
end

function StatsView.start()
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	local event = Remotes.get("RequestStats")
	remote = event

	-- Over the end screen and its Keep It pop-up (11), so Tab opens it on top.
	local gui = Ui.screen("StatsView", 12)
	gui.Enabled = false
	local panel = Ui.menu(gui, "Stats", "Match stats")
	Icons.menuIcon(panel, "Chart")
	Ui.scaled(panel)
	-- The body fills it at any size.
	Ui.fullScreen(panel, function() end, LoadoutMenu.SIZE)
	local close = Ui.closeButton(panel)

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.Position = UDim2.fromOffset(0, BODY_Y)
	body.Size = UDim2.new(1, 0, 1, -BODY_Y)
	body.BackgroundTransparency = 1
	body.Parent = panel
	local stats = StatsPanel.new(body)
	gui.Parent = player:WaitForChild("PlayerGui")

	-- `players` with each one still here named after their account level ("Lv12 Name").
	local function withLevels(players: { StatsRules.PlayerEntry }): { StatsRules.PlayerEntry }
		local named = {}
		for i, entry in players do
			local here = Players:GetPlayerByUserId(entry.userId)
			local xp = if here then here:GetAttribute(AccountRules.ATTR.Xp) else nil
			named[i] = if typeof(xp) == "number"
				then { userId = entry.userId, name = `Lv{AccountRules.level(xp)} {entry.name}`, record = entry.record }
				else entry
		end
		return named
	end

	local function render(snapshot: StatsRules.Snapshot)
		local team = snapshot.team
		local wave = state:GetAttribute(ATTR.Wave) :: number? or 0
		local waves = state:GetAttribute(ATTR.WaveCount) :: number? or 0
		stats.render({
			summary = {
				{ icon = "Wave", text = if waves > 0 then `Wave {wave}/{waves}` else `Wave {wave}` },
				{ icon = "Trophy", text = tostring(state:GetAttribute(ATTR.Score) or 0), color = COLOR.Coin },
				{ icon = "Clock", text = StatsRules.clock(StatsRules.elapsed(team, workspace:GetServerTimeNow())) },
				{ icon = "Core", text = `{StatsRules.short(team.coreDamage)} Core damage taken` },
			},
			players = withLevels(snapshot.players),
			team = true,
			userId = player.UserId,
			formsTitle = "Your forms",
			empty = "Nothing yet. Place a trap or swing your weapon.",
		})
	end

	event.OnClientEvent:Connect(function(snapshot: StatsRules.Snapshot)
		latest = snapshot
		if StatsView.isOpen() then
			render(snapshot)
		end
		for _, listener in listeners do
			task.spawn(listener, snapshot)
		end
	end)

	-- Where it may open: the HUD's phases, and the end screen's result.
	local function allowed(): boolean
		local phase = state:GetAttribute(ATTR.Phase)
		return player:GetAttribute(ATTR.InMatch) == true
			and (phase == "Build" or phase == "Combat" or phase == "Perk" or phase == "Ended")
	end

	local nextRequest = 0
	local function update()
		local open = StatsView.isOpen()
		if gui.Enabled ~= open then
			gui.Enabled = open
			if open then
				stats.scrollTop()
				nextRequest = 0
				if latest then
					render(latest)
				end
			end
		end
		CameraController.setMenuOpen(MENU, toggled)
	end
	toggle = function()
		toggled = not toggled and allowed()
		update()
	end

	close.Activated:Connect(function()
		held = false
		toggled = false
		update()
	end)
	UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == KEY and not UserInputService:GetFocusedTextBox() and allowed() then
			held = true
			update()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == KEY and held then
			held = false
			update()
		end
	end)
	RunService.Heartbeat:Connect(function()
		if StatsView.isOpen() and not allowed() then
			held = false
			toggled = false
			update()
		end
		if StatsView.isOpen() and os.clock() >= nextRequest then
			nextRequest = os.clock() + StatsRules.REFRESH
			event:FireServer()
		end
	end)
end

return StatsView
