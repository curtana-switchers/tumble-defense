--!strict
-- Client only, used by both places: a rewards inbox (RewardRules) drawn as bars in a column of a panel: the account
-- XP (a title, a bar that fills up, and on a level-up a gold LEVEL UP! line with the reward track's payout and a
-- chime), the Tumble Pass (tier, XP into the next and gained, gold when a tier was reached), then the forms (each form's
-- bar, level and XP gained, most gained first; past the cap the bar fills toward the next mastery star; a chime when
-- one rose). The match end screen and the lobby's rewards panel show it. A reveal tallies the XP gained, then the
-- Cogs (UiJuice.tally), then fills the bar; a level-up bursts confetti from its LEVEL UP! line.
local Icons = require(script.Parent.Icons)
local LevelRules = require(script.Parent.LevelRules)
local AccountRules = require(script.Parent.AccountRules)
local RewardRules = require(script.Parent.RewardRules)
local Sounds = require(script.Parent.Sounds)
local StatsRules = require(script.Parent.StatsRules)
local TumblePassRules = require(script.Parent.TumblePassRules)
local TweenService = game:GetService("TweenService")
local Ui = require(script.Parent.Ui)
local UiJuice = require(script.Parent.UiJuice)

local COLOR = Ui.COLOR
local TITLE = 18
local BAR = 22
local GAP = 4
local REWARD = 34
-- How long the account bar takes to fill.
local FILL_TIME = 0.8
-- How long the XP and the Cogs each take to tally.
local TALLY_TIME = 0.6

export type View = {
	-- Draws `inbox` (`formsTitle`: the forms' title, "FORMS" for nil); `reveal` plays the tallies, fills and chimes,
	-- `pause` seconds from now (the end screen's score tallies first). Returns the height used.
	show: (inbox: RewardRules.Inbox, reveal: boolean, formsTitle: string?, pause: number?) -> number,
	setVisible: (on: boolean) -> (),
}

local RewardsView = {}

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
	local passTrough, passFill, passTags = bar("PassXp")
	local formsTitle = tagAt("XpTitle")
	local formBars = {}
	for i = 1, formRows do
		local trough, fill, tags = bar(`Xp{i}`)
		formBars[i] = { trough = trough, fill = fill, tags = tags }
	end
	objects = { accountTitle.frame, accountTrough, rewardLabel, passTrough, formsTitle.frame }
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

	-- The running reveal (a newer show stops the old one's steps).
	local running: {}? = nil
	-- The account bar's fill tweens the running reveal started: a newer show cancels them, or one still going would
	-- overwrite the bar it sets (a level-up's fill to full).
	local fills: { Tween } = {}
	local function show(inbox: RewardRules.Inbox, reveal: boolean, title: string?, pause: number?): number
		local at = y
		local token = {}
		running = token
		for _, tween in fills do
			tween:Cancel()
		end
		table.clear(fills)
		local function live(): boolean
			return running == token
		end
		-- The forms' chime waits for the account's tally when there is one.
		local formChime: (() -> ())? = nil
		local accountRevealed = false
		-- The account.
		local gain = RewardRules.accountGain(inbox)
		local rewarded = false
		placeTag(accountTitle, at, gain ~= nil)
		if gain then
			local before, intoBefore, needBefore = AccountRules.level(gain.xp - gain.gained)
			local after, into, need = AccountRules.level(gain.xp)
			rewarded = after > before or #gain.rewards > 0
			-- The tags with the XP and Cogs shown so far.
			local function setTags(xp: number, cogs: number)
				local tags: { Icons.TagRow } = if after > before
					then { { icon = "Level", text = `{before} → {after}` } }
					else { { icon = "Level", text = tostring(after) }, { text = `{into}/{need}` } }
				table.insert(tags, { icon = "Xp", text = `+{xp}` })
				if gain.cogs > 0 then
					table.insert(tags, { icon = "Cog", text = `+{cogs}` })
				end
				accountTags.set(tags)
			end
			setTags(gain.gained, gain.cogs)
			accountFill.BackgroundColor3 = if rewarded then COLOR.Coin else COLOR.Build
			local payout = AccountRules.describe(gain.rewards)
			local levelText = if payout ~= "" then `LEVEL UP! {payout}` else "LEVEL UP!"
			if reveal then
				accountRevealed = true
				accountFill.Size = UDim2.fromScale(intoBefore / needBefore, 1)
				rewardLabel.Text = if after > before then "" else levelText
				setTags(0, 0)
				local info = TweenInfo.new(FILL_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
				local function fill()
					if not live() then
						return
					end
					if formChime then
						formChime()
					end
					if after > before then
						local top = TweenService:Create(accountFill, info, { Size = UDim2.fromScale(1, 1) })
						top.Completed:Connect(function()
							if not live() then
								return
							end
							accountFill.Size = UDim2.fromScale(0, 1)
							local rest =
								TweenService:Create(accountFill, info, { Size = UDim2.fromScale(into / need, 1) })
							table.insert(fills, rest)
							rest:Play()
							rewardLabel.Text = levelText
							rewardLabel.Rotation = 4
							TweenService
								:Create(rewardLabel, TweenInfo.new(0.5, Enum.EasingStyle.Elastic), { Rotation = 0 })
								:Play()
							Sounds.play("LevelUp")
							if UiJuice.shown(rewardLabel) then
								UiJuice.confetti(rewardLabel)
								UiJuice.pulse(accountTrough)
							end
						end)
						table.insert(fills, top)
						top:Play()
					else
						local rest = TweenService:Create(accountFill, info, { Size = UDim2.fromScale(into / need, 1) })
						table.insert(fills, rest)
						rest:Play()
					end
				end
				task.delay(pause or 0, function()
					if not live() then
						return
					end
					UiJuice.tally(gain.gained, TALLY_TIME, function(xp)
						if live() then
							setTags(xp, 0)
						end
					end, function()
						if not live() then
							return
						end
						UiJuice.tally(gain.cogs, TALLY_TIME, function(cogs)
							if live() then
								setTags(gain.gained, cogs)
							end
						end, fill, live)
					end, live)
				end)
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
		-- The Tumble Pass.
		local passOn = inbox.passXp > inbox.passFrom
		place(passTrough, at, passOn)
		if passOn then
			local before = TumblePassRules.tier(inbox.passFrom)
			local tier, into, need = TumblePassRules.tier(inbox.passXp)
			local rose = tier > before
			passTags.set({
				{ icon = "Pass", text = if rose then `{before} → {tier}` else tostring(tier) },
				{ text = `{into}/{need}` },
				{ icon = "Xp", text = `+{inbox.passXp - inbox.passFrom}` },
			})
			passFill.BackgroundColor3 = if rose then COLOR.Coin else COLOR.Build
			passFill.Size = UDim2.fromScale(if need > 0 then into / need else 1, 1)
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
			if accountRevealed then
				formChime = function()
					Sounds.play("FormLevelUp")
				end
			else
				Sounds.play("FormLevelUp")
			end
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
