--!strict
-- Client only, used by both places: a rewards inbox (RewardRules) drawn as bars in a column of a panel: the account
-- XP (a title, a bar that fills up, and on a level-up a gold LEVEL UP! line with the reward track's payout and a
-- chime), the season (tier, XP into the next and gained, gold when a tier was reached), then the forms (each form's
-- bar, level and XP gained, most gained first; past the cap the bar fills toward the next mastery star; a chime when
-- one rose). The end screen and the lobby's rewards panel show it once the player taps Accept.
local Config = require(script.Parent.Config)
local Icons = require(script.Parent.Icons)
local LevelRules = require(script.Parent.LevelRules)
local AccountRules = require(script.Parent.AccountRules)
local RewardRules = require(script.Parent.RewardRules)
local SeasonRules = require(script.Parent.SeasonRules)
local Sounds = require(script.Parent.Sounds)
local StatsRules = require(script.Parent.StatsRules)
local TweenService = game:GetService("TweenService")
local Ui = require(script.Parent.Ui)

local COLOR = Ui.COLOR
local TITLE = 18
local BAR = 22
local GAP = 4
local REWARD = 34
-- How long the account bar takes to fill.
local FILL_TIME = 0.8

export type View = {
	-- Draws `inbox` (`formsTitle`: the forms' title, "FORMS" for nil); `reveal` plays the fills and chimes. Returns
	-- the height used.
	show: (inbox: RewardRules.Inbox, reveal: boolean, formsTitle: string?) -> number,
	setVisible: (on: boolean) -> (),
}

local RewardsView = {}

-- The totals shown before Accept: account XP, form XP and Cogs.
function RewardsView.totals(inbox: RewardRules.Inbox): { Icons.TagRow }
	local rows: { Icons.TagRow } = {}
	if inbox.accountGained > 0 then
		table.insert(rows, { icon = "Xp", text = `+{inbox.accountGained}` })
	end
	local forms = 0
	for _, gain in inbox.forms do
		forms += gain.gained
	end
	if forms > 0 then
		table.insert(rows, { icon = "Level", text = `+{forms} form XP` })
	end
	if inbox.cogs > 0 then
		table.insert(rows, { icon = "Cog", text = `+{inbox.cogs}`, color = COLOR.Coin })
	end
	if #rows == 0 then
		table.insert(rows, { icon = "Season", text = `+{inbox.seasonXp - inbox.seasonFrom}` })
	end
	return rows
end

-- Rows shown in a column of `parent` from (`x`, `y`), `width` wide, at most `formRows` form bars.
function RewardsView.new(parent: Instance, x: number, y: number, width: number, formRows: number): View
	local objects: { GuiObject } = {}
	local function tagAt(name: string): Icons.Tag
		local tag = Icons.tag(parent, name, "Small")
		tag.frame.AnchorPoint = Vector2.new(0.5, 0.5)
		tag.label.TextColor3 = COLOR.Brass
		return tag
	end
	local function bar(name: string): (Frame, Frame, Icons.TagList)
		local trough, fill = Ui.bar(parent, name)
		trough.Size = UDim2.fromOffset(width, BAR)
		return trough, fill, Icons.barTags(trough)
	end
	local accountTitle = tagAt("AccountTitle")
	accountTitle.set("Xp", "ACCOUNT")
	local accountTrough, accountFill, accountTags = bar("AccountXp")
	local rewardLabel = Ui.label(parent, "Rewards", "", "Small")
	rewardLabel.Size = UDim2.fromOffset(width, REWARD)
	rewardLabel.TextColor3 = COLOR.Coin
	local seasonTrough, seasonFill, seasonTags = bar("SeasonXp")
	local formsTitle = tagAt("XpTitle")
	local formBars = {}
	for i = 1, formRows do
		local trough, fill, tags = bar(`Xp{i}`)
		formBars[i] = { trough = trough, fill = fill, tags = tags }
	end
	objects = { accountTitle.frame, accountTrough, rewardLabel, seasonTrough, formsTitle.frame }
	for _, row in formBars do
		table.insert(objects, row.trough)
	end
	local visible = true
	-- What each object shows when the view is visible.
	local shown: { [GuiObject]: boolean } = {}
	local function place(object: GuiObject, at: number, on: boolean)
		object.Position = UDim2.fromOffset(x, at)
		shown[object] = on
		object.Visible = visible and on
	end
	local function placeTag(tag: Icons.Tag, at: number, on: boolean)
		place(tag.frame, at + TITLE / 2, on)
		tag.frame.Position = UDim2.fromOffset(x + width / 2, at + TITLE / 2)
	end

	local function show(inbox: RewardRules.Inbox, reveal: boolean, title: string?): number
		local at = y
		-- The account.
		local gain = RewardRules.accountGain(inbox)
		local rewarded = false
		placeTag(accountTitle, at, gain ~= nil)
		if gain then
			local before, intoBefore, needBefore = AccountRules.level(gain.xp - gain.gained)
			local after, into, need = AccountRules.level(gain.xp)
			rewarded = after > before or #gain.rewards > 0
			local tags: { Icons.TagRow } = if after > before
				then { { icon = "Level", text = `{before} → {after}` } }
				else { { icon = "Level", text = tostring(after) }, { text = `{into}/{need}` } }
			table.insert(tags, { icon = "Xp", text = `+{gain.gained}` })
			if gain.cogs > 0 then
				table.insert(tags, { icon = "Cog", text = `+{gain.cogs}` })
			end
			accountTags.set(tags)
			accountFill.BackgroundColor3 = if rewarded then COLOR.Coin else COLOR.Build
			local payout = AccountRules.describe(gain.rewards)
			local levelText = if payout ~= "" then `LEVEL UP! {payout}` else "LEVEL UP!"
			if reveal then
				accountFill.Size = UDim2.fromScale(intoBefore / needBefore, 1)
				local info = TweenInfo.new(FILL_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
				if after > before then
					local top = TweenService:Create(accountFill, info, { Size = UDim2.fromScale(1, 1) })
					top.Completed:Connect(function()
						accountFill.Size = UDim2.fromScale(0, 1)
						TweenService:Create(accountFill, info, { Size = UDim2.fromScale(into / need, 1) }):Play()
						rewardLabel.Text = levelText
						rewardLabel.Rotation = 4
						TweenService:Create(rewardLabel, TweenInfo.new(0.5, Enum.EasingStyle.Elastic), { Rotation = 0 })
							:Play()
						Sounds.play("LevelUp")
					end)
					rewardLabel.Text = ""
					top:Play()
				else
					rewardLabel.Text = levelText
					TweenService:Create(accountFill, info, { Size = UDim2.fromScale(into / need, 1) }):Play()
				end
			else
				accountFill.Size = UDim2.fromScale(into / need, 1)
				rewardLabel.Text = levelText
			end
			place(accountTrough, at + TITLE, true)
			at += TITLE + BAR + GAP
			place(rewardLabel, at, rewarded)
			if rewarded then
				at += REWARD
			end
		else
			place(accountTrough, at, false)
			place(rewardLabel, at, false)
		end
		-- The season.
		local seasonOn = Config.SEASONS[inbox.season] ~= nil and inbox.seasonXp > inbox.seasonFrom
		place(seasonTrough, at, seasonOn)
		if seasonOn then
			local before = SeasonRules.tier(inbox.seasonFrom)
			local tier, into, need = SeasonRules.tier(inbox.seasonXp)
			local rose = tier > before
			seasonTags.set({
				{ icon = "Season", text = if rose then `{before} → {tier}` else tostring(tier) },
				{ text = `{into}/{need}` },
				{ icon = "Xp", text = `+{inbox.seasonXp - inbox.seasonFrom}` },
			})
			seasonFill.BackgroundColor3 = if rose then COLOR.Coin else COLOR.Build
			seasonFill.Size = UDim2.fromScale(if need > 0 then into / need else 1, 1)
			at += BAR + GAP
		end
		-- The forms.
		local gains = RewardRules.formGains(inbox)
		local rows = math.min(#gains, formRows)
		formsTitle.set("Xp", title or "FORMS")
		placeTag(formsTitle, at, rows > 0)
		if rows > 0 then
			at += TITLE
		end
		local anyRaised = false
		for i, row in formBars do
			local formGain = gains[i]
			place(row.trough, at, i <= rows)
			if formGain and i <= rows then
				local before = LevelRules.level(formGain.xp - formGain.gained)
				local after, into, need = LevelRules.level(formGain.xp)
				local levels = if after > before then `{before} → {after}` else tostring(after)
				local starsBefore = LevelRules.stars(formGain.xp - formGain.gained)
				local stars, starInto, starNeed = LevelRules.stars(formGain.xp)
				local tags: { Icons.TagRow } =
					{ { text = StatsRules.formName(formGain.form) }, { icon = "Level", text = levels } }
				-- Past the cap the bar fills toward the next mastery star instead.
				local raised = after > before
				if need == 0 then
					into, need = starInto, starNeed
					raised = raised or stars > starsBefore
					local mark = if stars > starsBefore then `{starsBefore} → {stars}` else tostring(stars)
					table.insert(tags, { icon = "Star", text = mark .. if starNeed == 0 then " MAX" else "" })
				end
				table.insert(tags, { icon = "Xp", text = `+{formGain.gained}` })
				row.tags.set(tags)
				row.fill.Size = UDim2.fromScale(if need == 0 then 1 else into / need, 1)
				row.fill.BackgroundColor3 = if raised then COLOR.Coin else COLOR.Build
				anyRaised = anyRaised or raised
				at += BAR + GAP
			end
		end
		if reveal and anyRaised then
			Sounds.play("FormLevelUp")
		end
		return at - y
	end

	local function setVisible(on: boolean)
		visible = on
		for _, object in objects do
			object.Visible = on and shown[object] == true
		end
	end
	setVisible(false)

	return { show = show, setVisible = setVisible }
end

return RewardsView
