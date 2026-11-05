--!strict
-- Lobby: rewards from runs not accepted on the end screen (RewardRules.ATTR.Rewards; the player left early or the
-- end screen's timer ran out), phone-first, where no timer interrupts (playtest 2026-11-05). Their totals and an
-- Accept button; Accept empties the inbox (RequestAcceptRewards) and reveals them (RewardsView), then Nice! closes it.
-- It has no close button: LobbyHud opens it whenever rewards wait and no other menu is open (`new`), before the
-- level pick a level-up may bring.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Icons = require(ReplicatedStorage.Shared.Icons)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local RewardRules = require(ReplicatedStorage.Shared.RewardRules)
local RewardsView = require(ReplicatedStorage.Shared.RewardsView)
local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
local WIDTH = 440
local INFO_Y = Ui.PAD + 4
local INFO_HEIGHT = 28
local BODY_Y = INFO_Y + INFO_HEIGHT + Ui.GAP
local TOTALS_HEIGHT = 30
local FORM_ROWS = 4

export type Panel = {
	menu: Frame,
	-- Whether rewards wait, or accepted ones still show.
	waiting: () -> boolean,
	-- Call when it opens.
	opened: () -> (),
}

local RewardsPanel = {}

-- Builds the panel (hidden) in `gui`.
function RewardsPanel.new(gui: ScreenGui): Panel
	local player = Players.LocalPlayer
	local acceptRemote = Remotes.get("RequestAcceptRewards")

	local menu = Ui.menu(gui, "Rewards", "REWARDS")
	menu.Visible = false
	menu.Size = UDim2.fromOffset(WIDTH, 0)
	Ui.belowTop(menu)
	Ui.scaled(menu)
	local info = Ui.label(menu, "Info", "", "Body")
	info.Position = UDim2.fromOffset(Ui.PAD, INFO_Y)
	info.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD, INFO_HEIGHT)
	local totals = Icons.tagList(menu, "Totals", "Title", true)
	totals.frame.Position = UDim2.fromOffset(Ui.PAD, BODY_Y)
	totals.frame.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD, TOTALS_HEIGHT)
	local list = totals.frame:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	local view = RewardsView.new(menu, Ui.PAD, BODY_Y, WIDTH - 2 * Ui.PAD, FORM_ROWS)
	local button = Ui.button(menu, "Accept", nil, "Title")

	local inbox = RewardRules.empty()
	-- Accepted and still showing.
	local shown: RewardRules.Inbox? = nil

	local function layout(height: number)
		button.Position = UDim2.fromOffset(Ui.PAD, BODY_Y + height + Ui.GAP)
		button.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD, Ui.TOUCH)
		menu.Size = UDim2.fromOffset(WIDTH, BODY_Y + height + Ui.GAP + Ui.TOUCH + Ui.PAD)
	end
	local function refresh(reveal: boolean)
		local showing = shown
		local runs = if showing then showing.runs else inbox.runs
		info.Text = if runs > 1 then `From your last {runs} runs` else "From your last run"
		totals.frame.Visible = showing == nil
		view.setVisible(showing ~= nil)
		if showing then
			layout(view.show(showing, reveal))
			button.Text = "Nice!"
			Ui.paint(button, COLOR.Good)
			return
		end
		totals.set(RewardsView.totals(inbox))
		layout(TOTALS_HEIGHT)
		button.Text = "Accept"
		Ui.paint(button, COLOR.Coin)
	end
	button.Activated:Connect(function()
		if shown then
			shown = nil
			refresh(false)
		elseif not RewardRules.isEmpty(inbox) then
			shown = inbox
			acceptRemote:FireServer()
			refresh(true)
		end
	end)
	player:GetAttributeChangedSignal(RewardRules.ATTR.Rewards):Connect(function()
		inbox = RewardRules.decode(player:GetAttribute(RewardRules.ATTR.Rewards))
		if not shown then
			refresh(false)
		end
	end)
	inbox = RewardRules.decode(player:GetAttribute(RewardRules.ATTR.Rewards))
	refresh(false)

	return {
		menu = menu,
		waiting = function()
			return shown ~= nil or not RewardRules.isEmpty(inbox)
		end,
		opened = function()
			if not shown then
				refresh(false)
			end
		end,
	}
end

return RewardsPanel
