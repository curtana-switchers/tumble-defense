--!strict
-- Lobby: what the player's runs earned since they last looked (RewardRules.ATTR.Rewards), phone-first, where no timer
-- interrupts. The rewards are saved when a run banks, so Accept only says "seen" (user 2026-11-05: a notice, with
-- nothing lost on quitting): it shows them at once (RewardsView, the fills playing as it opens) and Accept empties the
-- inbox (RequestAcceptRewards) and closes it. It has no close button: LobbyHud opens it whenever rewards wait and no
-- other menu is open (`new`), before the level pick a level-up may bring.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local RewardRules = require(ReplicatedStorage.Shared.RewardRules)
local RewardsView = require(ReplicatedStorage.Shared.RewardsView)
local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
local WIDTH = 440
local INFO_Y = Ui.PAD + 4
local INFO_HEIGHT = 28
local BODY_Y = INFO_Y + INFO_HEIGHT + Ui.GAP
local FORM_ROWS = 4

export type Panel = {
	menu: Frame,
	-- Whether rewards wait to be seen.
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
	local view = RewardsView.new(menu, Ui.PAD, BODY_Y, WIDTH - 2 * Ui.PAD, FORM_ROWS)
	local button = Ui.button(menu, "Accept", "Accept", "Title")
	Ui.paint(button, COLOR.Coin)

	local inbox = RewardRules.empty()
	-- Accept tapped: hidden until the server empties the inbox (or a new run lands in it).
	local dismissed = false

	local function refresh(reveal: boolean)
		info.Text = if inbox.runs > 1 then `From your last {inbox.runs} runs` else "From your last run"
		local height = if RewardRules.isEmpty(inbox) then 0 else view.show(inbox, reveal)
		view.setVisible(height > 0)
		button.Position = UDim2.fromOffset(Ui.PAD, BODY_Y + height + Ui.GAP)
		button.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD, Ui.TOUCH)
		menu.Size = UDim2.fromOffset(WIDTH, BODY_Y + height + Ui.GAP + Ui.TOUCH + Ui.PAD)
	end
	button.Activated:Connect(function()
		if not dismissed and not RewardRules.isEmpty(inbox) then
			dismissed = true
			acceptRemote:FireServer()
		end
	end)
	player:GetAttributeChangedSignal(RewardRules.ATTR.Rewards):Connect(function()
		local before = inbox.runs
		inbox = RewardRules.decode(player:GetAttribute(RewardRules.ATTR.Rewards))
		if RewardRules.isEmpty(inbox) or inbox.runs > before then
			dismissed = false
		end
		refresh(false)
	end)
	inbox = RewardRules.decode(player:GetAttribute(RewardRules.ATTR.Rewards))
	refresh(false)

	return {
		menu = menu,
		waiting = function()
			return not dismissed and not RewardRules.isEmpty(inbox)
		end,
		opened = function()
			refresh(true)
		end,
	}
end

return RewardsPanel
