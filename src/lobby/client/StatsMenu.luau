--!strict
-- Lobby: the stats menu, two tabs drawn by StatsPanel. Lifetime: your best Competitive and Casual scores, runs, wins,
-- best run and every form's stats over all your runs. Last Match: the stats screen of your previous match as it ended (or as you left it), the
-- whole team's table included. Asks the server for your saved stats each time it opens (RequestLifetimeStats).
-- Phone-first: the tabs in the header row left of the X, as tall as the screen allows (Ui.fitHeight). LobbyHud
-- opens and closes it (`new`).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LeaderboardRules = require(ReplicatedStorage.Shared.LeaderboardRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StatsPanel = require(ReplicatedStorage.Shared.StatsPanel)
local StatsRules = require(ReplicatedStorage.Shared.StatsRules)
local Icons = require(ReplicatedStorage.Shared.Icons)
local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
local WIDTH = 620
local MAX_HEIGHT = Ui.MENU_HEIGHT
local TAB_WIDTH = 150
local RESULTS = { Won = "Victory", Lost = "Defeat", Left = "Left early" }

export type Menu = {
	menu: Frame,
	close: TextButton,
	-- Call when it opens: asks for the stats and shows the Lifetime tab.
	opened: () -> (),
}

local StatsMenu = {}

-- "1 run", "3 runs".
local function plural(count: number, word: string): string
	-- Short (1.2K), so the Lifetime summary's tags fit the menu.
	return `{StatsRules.short(count)} {word}{if count == 1 then "" else "s"}`
end

-- Builds the menu (hidden) in `gui`.
function StatsMenu.new(gui: ScreenGui): Menu
	local player = Players.LocalPlayer
	local remote = Remotes.get("RequestLifetimeStats")

	local menu = Ui.menu(gui, "Stats", "STATS")
	Icons.menuIcon(menu, "Chart")
	menu.Visible = false
	Ui.belowTop(menu)
	Ui.scaled(menu)
	local close = Ui.closeButton(menu)
	local lifetimeTab = Ui.button(menu, "Lifetime", "Lifetime")
	lifetimeTab.Position = UDim2.fromOffset(Ui.PAD, Ui.TAB_Y)
	lifetimeTab.Size = UDim2.fromOffset(TAB_WIDTH, Ui.TOUCH)
	local lastTab = Ui.button(menu, "LastMatch", "Last Match")
	lastTab.Position = UDim2.fromOffset(Ui.PAD + TAB_WIDTH + Ui.GAP, Ui.TAB_Y)
	lastTab.Size = UDim2.fromOffset(TAB_WIDTH, Ui.TOUCH)
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(0, Ui.TAB_HEADER)
	body.Size = UDim2.new(1, 0, 1, -Ui.TAB_HEADER)
	body.Parent = menu
	local stats = StatsPanel.new(body)

	local saved: LeaderboardRules.Saved? = nil
	local tab = "Lifetime"

	local function render()
		Ui.highlight(lifetimeTab, tab == "Lifetime")
		Ui.highlight(lastTab, tab == "LastMatch")
		if not saved then
			stats.render({
				summary = {},
				players = {},
				team = false,
				userId = player.UserId,
				formsTitle = "",
				empty = "Loading…",
			})
			return
		end
		if tab == "Lifetime" then
			local wins, kills = saved.counters.wins or 0, saved.counters.kills or 0
			local kindBest = saved.kindBest or {}
			local function bestOf(kind: string): string
				local best = kindBest[kind]
				return StatsRules.short(if best then best.score else 0)
			end
			stats.render({
				summary = {
					-- The best score of each run kind (the board sections' Best Run Score), in gold by the kind's icon.
					{ icon = "Competitive", text = bestOf("Competitive"), color = COLOR.Coin },
					{ icon = "Casual", text = bestOf("Casual"), color = COLOR.Coin },
					{
						icon = "Wave",
						text = `{plural(saved.runs, "run")} · {plural(wins, "win")} · best {plural(
							saved.best.waves,
							"wave"
						)}`,
					},
					{ icon = "Skull", text = `{StatsRules.short(kills)} defeated` },
				},
				players = { { userId = player.UserId, name = player.DisplayName, record = saved.lifetime } },
				team = false,
				userId = player.UserId,
				formsTitle = "Your forms, every run",
				empty = "Play a match to start your lifetime stats.",
			})
			return
		end
		local run = saved.lastRun
		local result = RESULTS[run.result]
		if not result then
			stats.render({
				summary = {},
				players = {},
				team = false,
				userId = player.UserId,
				formsTitle = "",
				empty = "No match yet. Your last match's stats show here.",
			})
			return
		end
		local team = run.snapshot.team
		stats.render({
			summary = {
				{
					icon = "Wave",
					text = `{result} · Wave {run.wave}/{run.waves}`,
					color = if run.result == "Won" then COLOR.Health else COLOR.Warn,
				},
				{ icon = "Trophy", text = tostring(run.score), color = COLOR.Coin },
				{ icon = "Clock", text = StatsRules.clock(StatsRules.elapsed(team, team.endedAt)) },
				{ icon = "Core", text = `{StatsRules.short(team.coreDamage)} Core damage taken` },
			},
			players = run.snapshot.players,
			team = true,
			userId = player.UserId,
			formsTitle = "Your forms",
			empty = "You didn't use any forms that match.",
		})
	end

	remote.OnClientEvent:Connect(function(reply: LeaderboardRules.Saved)
		saved = reply
		render()
	end)
	lifetimeTab.Activated:Connect(function()
		tab = "Lifetime"
		stats.scrollTop()
		render()
	end)
	lastTab.Activated:Connect(function()
		tab = "LastMatch"
		stats.scrollTop()
		render()
	end)

	local function fit()
		menu.Size = UDim2.fromOffset(WIDTH, math.min(MAX_HEIGHT, Ui.fitHeight()))
	end
	fit()
	Ui.onScale(fit)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	return {
		menu = menu,
		close = close,
		opened = function()
			tab = "Lifetime"
			stats.scrollTop()
			fit()
			render()
			remote:FireServer()
		end,
	}
end

return StatsMenu
