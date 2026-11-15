--!strict
-- Lobby: the rewards inbox (RewardRules.ATTR.Rewards), phone-first, opened from its Rewards tile (LobbyHud, a badge
-- with how many claims wait; user chose 2026-11-07, it no longer opens by itself). On top what the runs earned since
-- the player last looked (RewardsView, the fills playing as it opens; the XP already counts), under it every payout
-- waiting to be claimed (run Cogs, reward track levels' Cogs, titles and cosmetics), each with Claim, and Claim all
-- (RequestClaimRewards, which pays them: AccountLevel.claim). Closing it marks what it showed seen
-- (RequestAcceptRewards); unclaimed payouts stay saved.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Icons = require(ReplicatedStorage.Shared.Icons)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local RewardRules = require(ReplicatedStorage.Shared.RewardRules)
local RewardsView = require(ReplicatedStorage.Shared.RewardsView)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
local WIDTH = 440
local INFO_HEIGHT = Ui.TOUCH
local BODY_Y = Ui.HEADER
local FORM_ROWS = 4
local HEADING_HEIGHT = 18
-- Each claim row: ROW tall, its picture ICON across, its Claim button CLAIM_WIDTH wide.
local ROW = Ui.TOUCH + 8
local ICON = 34
local CLAIM_WIDTH = 104
-- Rows shown before the list scrolls.
local MAX_ROWS = 4

export type Panel = {
	menu: Frame,
	close: TextButton,
	-- The tile's badge: the claims waiting, true ("!") when only unseen rewards wait, else 0.
	badge: () -> number | boolean,
	-- Call when it opens and when it closes.
	opened: () -> (),
	closed: () -> (),
}

local RewardsPanel = {}

-- Builds the panel (hidden) in `gui`.
function RewardsPanel.new(gui: ScreenGui): Panel
	local player = Players.LocalPlayer
	local acceptRemote = Remotes.get("RequestAcceptRewards")
	local claimRemote = Remotes.get("RequestClaimRewards")

	local menu = Ui.menu(gui, "Rewards", "REWARDS")
	Icons.menuIcon(menu, "Chest")
	menu.Visible = false
	menu.Size = UDim2.fromOffset(WIDTH, 0)
	Ui.belowTop(menu)
	Ui.scaled(menu)
	local close = Ui.closeButton(menu)
	local info = Ui.label(menu, "Info", "", "Heading")
	info.Position = UDim2.fromOffset(Ui.PAD + 4, Ui.PAD)
	info.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD - Ui.TOUCH - 2 * Ui.GAP, INFO_HEIGHT)
	info.TextXAlignment = Enum.TextXAlignment.Left
	local view = RewardsView.new(menu, Ui.PAD, BODY_Y, WIDTH - 2 * Ui.PAD, FORM_ROWS)
	local claimHeading = Ui.label(menu, "ClaimHeading", "TO CLAIM", "Small")
	claimHeading.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD, HEADING_HEIGHT)
	claimHeading.TextXAlignment = Enum.TextXAlignment.Left
	claimHeading.TextColor3 = COLOR.Brass
	local list = Ui.scroller(menu, "Claims")
	local claimAll = Ui.button(menu, "ClaimAll", "Claim all", "Title")
	Ui.paint(claimAll, COLOR.Coin)

	local inbox = RewardRules.empty()
	-- Claims tapped, until the server takes them out (by id; `all` for Claim all).
	local claiming: { [number]: true } = {}
	local claimingAll = false
	local rows: { Frame } = {}

	local function waiting(): { RewardRules.Claim }
		local left = {}
		if not claimingAll then
			for _, claim in inbox.claims do
				if not claiming[claim.id] then
					table.insert(left, claim)
				end
			end
		end
		return left
	end

	local function claimRow(claim: RewardRules.Claim, index: number): Frame
		local row = Instance.new("Frame")
		row.Name = `Claim{claim.id}`
		Ui.fill(row, COLOR.WoodDark)
		row.BorderSizePixel = 0
		row.Position = UDim2.fromOffset(Ui.PAD, (index - 1) * (ROW + Ui.GAP))
		row.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD, ROW)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = row
		local stroke = Instance.new("UIStroke")
		Ui.rim(stroke, COLOR.BrassDark)
		stroke.Thickness = 2
		stroke.Parent = row
		local kind: Icons.Kind = if claim.title then "Medal" elseif claim.cosmetic then "Palette" else "Cog"
		local badge = Icons.badge(row, kind, ICON, if kind == "Cog" then COLOR.Coin else nil)
		badge.Position = UDim2.fromOffset(Ui.PAD + ICON / 2, ROW / 2)
		local heading, what = RewardRules.describe(claim)
		local textX = 2 * Ui.PAD + ICON
		local textWidth = WIDTH - 2 * Ui.PAD - textX - CLAIM_WIDTH - 2 * Ui.GAP
		local title = Ui.label(row, "Heading", heading, "Small")
		title.Position = UDim2.fromOffset(textX, 4)
		title.Size = UDim2.fromOffset(textWidth, 16)
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextColor3 = COLOR.Brass
		local body = Ui.label(row, "What", what, "Body")
		body.Position = UDim2.fromOffset(textX, 20)
		body.Size = UDim2.fromOffset(textWidth, ROW - 24)
		body.TextXAlignment = Enum.TextXAlignment.Left
		local button = Ui.button(row, "Claim", "Claim", "Heading")
		Ui.paint(button, COLOR.Good)
		button.AnchorPoint = Vector2.new(1, 0.5)
		button.Position = UDim2.new(1, -4, 0.5, 0)
		button.Size = UDim2.fromOffset(CLAIM_WIDTH, Ui.TOUCH)
		button.Activated:Connect(function()
			if not claiming[claim.id] and not claimingAll then
				claiming[claim.id] = true
				Sounds.play("PurchaseGranted")
				claimRemote:FireServer(claim.id)
				row.Visible = false
			end
		end)
		row.Parent = list
		return row
	end

	local function refresh(reveal: boolean)
		local claims = waiting()
		local shown = not RewardRules.isEmpty(inbox)
		info.Text = if not shown
			then (if #claims > 0 then "Waiting for you" else "Nothing new")
			elseif inbox.runs > 1 then `From your last {inbox.runs} runs`
			else "From your last run"
		local y = BODY_Y
		local height = if shown then view.show(inbox, reveal) else 0
		view.setVisible(height > 0)
		if height > 0 then
			y += height + Ui.GAP
		end
		for _, row in rows do
			row:Destroy()
		end
		table.clear(rows)
		for index, claim in claims do
			table.insert(rows, claimRow(claim, index))
		end
		claimHeading.Visible = #claims > 0
		list.Visible = #claims > 0
		claimAll.Visible = #claims > 0
		if #claims > 0 then
			claimHeading.Position = UDim2.fromOffset(Ui.PAD + 4, y)
			y += HEADING_HEIGHT + 2
			local canvas = #claims * (ROW + Ui.GAP) - Ui.GAP
			-- Room for the rows under the bars, at most MAX_ROWS, at least one, scrolling past it.
			local room = Ui.fitHeight() - y - 2 * Ui.GAP - Ui.TOUCH - Ui.PAD
			local listHeight = math.min(canvas, MAX_ROWS * (ROW + Ui.GAP) - Ui.GAP, math.max(room, ROW))
			list.Position = UDim2.fromOffset(0, y)
			list.Size = UDim2.fromOffset(WIDTH, listHeight)
			list.CanvasSize = UDim2.fromOffset(0, canvas)
			y += listHeight + Ui.GAP
			claimAll.Text = if #claims > 1 then `Claim all ({#claims})` else "Claim"
			claimAll.Position = UDim2.fromOffset(Ui.PAD, y)
			claimAll.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD, Ui.TOUCH)
			y += Ui.TOUCH
		elseif height == 0 then
			y = Ui.HEADER - Ui.GAP
		end
		menu.Size = UDim2.fromOffset(WIDTH, y + Ui.PAD)
	end
	claimAll.Activated:Connect(function()
		if not claimingAll and #waiting() > 0 then
			claimingAll = true
			Sounds.play("PurchaseGranted")
			claimRemote:FireServer()
			refresh(false)
		end
	end)
	player:GetAttributeChangedSignal(RewardRules.ATTR.Rewards):Connect(function()
		inbox = RewardRules.decode(player:GetAttribute(RewardRules.ATTR.Rewards))
		-- Taps the server answered: their claims are gone.
		local ids: { [number]: true } = {}
		for _, claim in inbox.claims do
			ids[claim.id] = true
		end
		for id in claiming do
			if not ids[id] then
				claiming[id] = nil
			end
		end
		if claimingAll and #inbox.claims == 0 then
			claimingAll = false
		end
		refresh(false)
	end)
	inbox = RewardRules.decode(player:GetAttribute(RewardRules.ATTR.Rewards))
	refresh(false)

	return {
		menu = menu,
		close = close,
		badge = function()
			local count = #waiting()
			return if count > 0 then count else not RewardRules.isEmpty(inbox)
		end,
		opened = function()
			refresh(true)
		end,
		closed = function()
			if not RewardRules.isEmpty(inbox) then
				acceptRemote:FireServer()
			end
		end,
	}
end

return RewardsPanel
