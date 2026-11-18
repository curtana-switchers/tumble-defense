--!strict
-- Lobby: the party card (phone-first), shown while the player stands on a queue pad (PartyRules.ATTR.Pad). Not in
-- a party: the pad's open parties they may join (leader's headshot, name, players, Join; at most MAX_JOIN, the
-- fullest first) and Create Party; its X hides the card until they step off. In a party: its members' headshots
-- (the leader's rimmed in gold; hold or hover one for their display name and @username), on a Survival pad its
-- stage, and Leave. Leading it: tap a member's headshot to kick them (ConfirmBox), the stage (Survival: - and +
-- through stages 1-10 on one row, so the card keeps a phone's height; hold the stage for its rounds and enemy HP), the size (- and +) beside Friends only, Cancel and
-- Start (ConfirmBox first when the party isn't full). Every choice goes to the
-- server as RequestParty, which mirrors the pad's parties in PartyRules.ATTR.Parties. On a Survival pad the
-- leader's map progress and bought maps (EmblemRules.ATTR, OWNED_ATTR) gate it as QueueService does: a map you don't
-- own shows its Cog price and Buy (ConfirmBox, RequestBuyMap; the first-buy tag when discounted) instead of Create
-- Party, and the leader's stages past their highest open one are locked. The tutorial
-- map's pad adds Play the Tutorial (solo) under Create Party (RequestParty "Tutorial"). A Challenge pad
-- (Mode "Daily" or "Weekly") shows today's or this week's run on top instead of a stage (ChallengeRules.roll): its
-- map and stage with the time left (hold it for the rest; a Weekly's name there too), the loadout everyone plays as
-- form tiles (hold one to read it), its Dares and whether the player's first win this day or week still pays the
-- bonus (ChallengeRules.claimedAttr).
-- In a party on a map or Challenge pad, the run's kind (Casual or Competitive, MatchRules.kindOf) sits
-- in the header beside the title: its icon and word, a switch the leader taps ("Kind"; a Challenge is always
-- Competitive), with its one line why (MatchRules.KINDS) under the members. The parties to join show their kind's icon
-- on the leader's headshot. The card has no room for another row on a 640x360 phone (user 2026-11-14 mock-up rule).
-- The VIP pad (Mode "Vip", PartyRules.VIP_PICKS) plays the mode its party picked, the card drawn as that mode's pad's:
-- its VIP leader's title is a button opening the picker (every map and the Challenges, two to a row;
-- the ones closed to them locked), and Invite takes the Friends only switch's place, opening a list of the lobby's
-- players to invite (RequestParty "Invite"). Only a VIP creates a party there.
-- In a party that isn't full, a "+" after the headshots invites Roblox friends to the game (SocialService, launch
-- data PartyRules.inviteData; QueueService offers an arriving friend the party). Hold it for the party bonus
-- (Config.PARTY_BONUS); reaching its size toasts it once per party.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local CollectionService = game:GetService("CollectionService")

local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local ChallengeRules = require(ReplicatedStorage.Shared.ChallengeRules)
local Config = require(ReplicatedStorage.Shared.Config)
local ConfirmBox = require(ReplicatedStorage.Shared.ConfirmBox)
local EmblemRules = require(ReplicatedStorage.Shared.EmblemRules)
local FormTile = require(ReplicatedStorage.Shared.FormTile)
local MapRules = require(ReplicatedStorage.Shared.MapRules)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local IconTips = require(ReplicatedStorage.Shared.IconTips)
local Icons = require(ReplicatedStorage.Shared.Icons)
local PartyRules = require(ReplicatedStorage.Shared.PartyRules)
local Products = require(ReplicatedStorage.Shared.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Types = require(ReplicatedStorage.Shared.Types)
local Ui = require(ReplicatedStorage.Shared.Ui)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)

local COLOR = Ui.COLOR
local ATTR = PartyRules.ATTR
local WIDTH = 340
local HEAD = 48
local HEADER_HEIGHT = Ui.TOUCH
local LINE_HEIGHT = 22
local JOIN_WIDTH = 96
local MAX_JOIN = 2
local STEP_WIDTH = Ui.TOUCH
local SIZE_WIDTH = 48
-- The header's run kind switch, and the kind icon on a joinable party's headshot.
local KIND_WIDTH = 140
local KIND_ICON = 20

-- A stage's colour: green for the first ones, then blue, then red.
local function stageColor(stage: number): Color3
	return if stage <= 3 then COLOR.Good elseif stage <= 6 then COLOR.Blue else COLOR.Bad
end

local PartyCard = {}

local headshots: { [number]: string } = {}
-- UserId -> the headshot images waiting for that user's fetch in flight.
local fetching: { [number]: { ImageButton } } = {}
-- Whether the local player is friends with each UserId, once known.
local friendWith: { [number]: boolean } = {}

local function nameOf(userId: number): string
	local member = Players:GetPlayerByUserId(userId)
	return if member then member.DisplayName else "Player"
end

-- The party bonus as "+5% Cogs and XP".
local function bonusText(): string
	local cogs = math.floor((Config.PARTY_BONUS.cogs - 1) * 100 + 0.5)
	local xp = math.floor((Config.PARTY_BONUS.xp - 1) * 100 + 0.5)
	return if cogs == xp then `+{cogs}% Cogs and XP` else `+{cogs}% Cogs and +{xp}% XP`
end

-- Opens Roblox's invite prompt for the local player's friends, the launch data naming them (PartyRules.inviteData).
local function inviteFriends()
	local player = Players.LocalPlayer
	task.spawn(function()
		local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
		if not ok or not can then
			Ui.toast("Invites can't be sent from this account right now")
			return
		end
		local options = Instance.new("ExperienceInviteOptions")
		options.PromptMessage = "Join my party!"
		options.LaunchData = PartyRules.inviteData(player.UserId)
		local sent, problem = pcall(SocialService.PromptGameInvite, SocialService, player, options)
		if not sent then
			warn(`[PartyCard] invite prompt failed: {problem}`)
		end
	end)
end

-- A round headshot of `userId`, `size` across, loaded in the background.
local function headshot(parent: Instance, userId: number, size: number, leader: boolean): ImageButton
	local image = Instance.new("ImageButton")
	image.Name = `Head{userId}`
	image.Size = UDim2.fromOffset(size, size)
	Ui.fill(image, COLOR.WoodDark)
	image.AutoButtonColor = false
	image.Image = headshots[userId] or ""
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = image
	local stroke = Instance.new("UIStroke")
	Ui.rim(stroke, if leader then COLOR.Coin else COLOR.BrassDark)
	stroke.Thickness = if leader then 3 else 2
	stroke.Parent = image
	image.Parent = parent
	-- A hold (or the resting mouse) names them; never a kick.
	IconTips.hold(image, function(): IconTips.Tip?
		local member = Players:GetPlayerByUserId(userId)
		if not member then
			return nil
		end
		return { icon = "Player", title = member.DisplayName, lines = { { text = `@{member.Name}` } } }
	end, true)
	if not headshots[userId] and fetching[userId] then
		table.insert(fetching[userId], image)
	elseif not headshots[userId] then
		-- One fetch per user at a time; every headshot made meanwhile gets its result.
		local waiting = { image }
		fetching[userId] = waiting
		task.spawn(function()
			local ok, content = pcall(function()
				local thumbnail =
					Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
				return thumbnail
			end)
			fetching[userId] = nil
			if ok then
				headshots[userId] = content
				for _, each in waiting do
					each.Image = content
				end
			end
		end)
	end
	return image
end

-- Calls `hidden(true)` while the card shows (the lobby HUD steps aside), `hidden(false)` once it's gone.
function PartyCard.start(hidden: (boolean) -> ())
	local player = Players.LocalPlayer
	local remote = Remotes.get("RequestParty")
	local buyMap = Remotes.get("RequestBuyMap")
	local gui = Ui.screen("PartyCard", 3)
	local card = Ui.panel(gui, "Card")
	card.Active = true
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Visible = false
	Ui.scaled(card)
	local title = Ui.label(card, "Title", "", "Title")
	title.Position = UDim2.fromOffset(Ui.PAD, Ui.PAD)
	title.Size = UDim2.new(1, -2 * Ui.PAD - Ui.TOUCH - Ui.GAP, 0, HEADER_HEIGHT)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = COLOR.Coin
	local close = Ui.closeButton(card)
	-- The run's kind (in a party on a pad with one): the leader's switch, a tag for the rest.
	local kindButton = Ui.button(card, "Kind", "", "Body")
	kindButton.AnchorPoint = Vector2.new(1, 0)
	kindButton.Position = UDim2.new(1, -Ui.PAD, 0, Ui.PAD)
	kindButton.Size = UDim2.fromOffset(KIND_WIDTH, Ui.TOUCH)
	kindButton.TextXAlignment = Enum.TextXAlignment.Right
	kindButton.Visible = false
	local kindIcon = Icons.make(kindButton, "Casual", 26)
	kindIcon.Position = UDim2.new(0, 15, 0.5, 0)
	-- What tapping it does now (nil: nothing, it's a tag).
	local onKind: (() -> ())? = nil
	kindButton.Activated:Connect(function()
		if IconTips.wasHold() then
			return
		elseif onKind then
			onKind()
		else
			Ui.toast("The party leader picks Casual or Competitive")
		end
	end)
	local openInvites: (PartyRules.Party) -> () = function(_party: PartyRules.Party) end
	-- The VIP leader's mode picker, over the title.
	local pickButton = Ui.button(card, "Pick", "", "Heading")
	pickButton.Position = title.Position
	pickButton.TextXAlignment = Enum.TextXAlignment.Left
	pickButton.TextTruncate = Enum.TextTruncate.AtEnd
	pickButton.Visible = false
	Ui.paint(pickButton, COLOR.Blue)
	-- A list over the card (the picker, the invites): a panel of buttons two to a row, and its X.
	local listPanel = Ui.panel(gui, "List")
	listPanel.Active = true
	listPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	listPanel.Position = UDim2.fromScale(0.5, 0.5)
	listPanel.Visible = false
	listPanel.ZIndex = 5
	Ui.scaled(listPanel)
	local listTitle = Ui.label(listPanel, "Title", "", "Heading")
	listTitle.Position = UDim2.fromOffset(Ui.PAD, Ui.PAD)
	listTitle.Size = UDim2.new(1, -2 * Ui.PAD - Ui.TOUCH - Ui.GAP, 0, Ui.TOUCH)
	listTitle.TextXAlignment = Enum.TextXAlignment.Left
	listTitle.TextColor3 = COLOR.Coin
	local listClose = Ui.closeButton(listPanel)
	local listBody = Ui.scroller(listPanel, "Items")
	listBody.Position = UDim2.fromOffset(Ui.PAD, Ui.PAD + Ui.TOUCH + Ui.GAP)
	listClose.Activated:Connect(function()
		listPanel.Visible = false
	end)
	-- Shows the list titled `heading` with `items` (text, colour, locked, what a tap does).
	local function showList(
		heading: string,
		items: { { text: string, color: Color3?, locked: boolean?, onPick: () -> () } },
		empty: string
	)
		listBody:ClearAllChildren()
		listTitle.Text = heading
		local listWidth = WIDTH
		local half = (listWidth - 2 * Ui.PAD - Ui.GAP) / 2
		local rows = math.max(math.ceil(#items / 2), 1)
		for index, item in items do
			local column, row = (index - 1) % 2, (index - 1) // 2
			local made = Ui.button(listBody, `Item{index}`, item.text, "Body")
			made.Position = UDim2.fromOffset(column * (half + Ui.GAP), row * (Ui.TOUCH + Ui.GAP))
			made.Size = UDim2.fromOffset(half, Ui.TOUCH)
			made.TextTruncate = Enum.TextTruncate.AtEnd
			Ui.paint(made, if item.locked then COLOR.Off else item.color)
			if item.locked then
				made.TextTransparency = 0.4
			end
			made.Activated:Connect(item.onPick)
		end
		if #items == 0 then
			local none = Ui.label(listBody, "None", empty, "Body")
			none.Size = UDim2.new(1, 0, 0, Ui.TOUCH)
		end
		local canvas = rows * (Ui.TOUCH + Ui.GAP) - Ui.GAP
		local shown = math.min(canvas, 4 * (Ui.TOUCH + Ui.GAP) - Ui.GAP)
		listBody.CanvasSize = UDim2.fromOffset(0, canvas)
		listBody.Size = UDim2.fromOffset(listWidth - 2 * Ui.PAD, shown)
		listPanel.Size = UDim2.fromOffset(listWidth, Ui.PAD + Ui.TOUCH + Ui.GAP + shown + Ui.PAD)
		listPanel.Visible = true
	end
	pickButton.Activated:Connect(function()
		local items = {}
		for index, pick in PartyRules.VIP_PICKS do
			local pickName = PartyRules.modeTitle(pick.mode, pick.map)
			local open = true
			local mine = Players.LocalPlayer
			local progress = EmblemRules.decode(mine:GetAttribute(EmblemRules.ATTR))
			local owned = EmblemRules.decodeOwned(mine:GetAttribute(EmblemRules.OWNED_ATTR))
			if pick.mode == "Survival" then
				open = EmblemRules.maxStage(progress, owned, tostring(pick.map)) > 0
			end
			table.insert(items, {
				text = pickName,
				locked = not open,
				onPick = function()
					if not open then
						Ui.toast(`{pickName} isn't yours yet: buy it on its pad`)
						return
					end
					listPanel.Visible = false
					remote:FireServer("Pick", index)
				end,
			})
		end
		showList("PLAY", items, "")
	end)
	-- The invite list: lobby players not in this party, by name.
	local function openInvitesFor(party: PartyRules.Party)
		local items = {}
		local others = Players:GetPlayers()
		table.sort(others, function(a, b)
			return a.DisplayName < b.DisplayName
		end)
		for _, other in others do
			if other ~= player and not table.find(party.members, other.UserId) then
				table.insert(items, {
					text = other.DisplayName,
					color = COLOR.Blue,
					onPick = function()
						remote:FireServer("Invite", other.UserId)
						Ui.toast(`Invited {other.DisplayName}`, COLOR.Good)
					end,
				})
			end
		end
		showList("INVITE", items, "Nobody else is in the lobby")
	end
	openInvites = openInvitesFor

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(Ui.PAD, Ui.PAD + HEADER_HEIGHT + Ui.GAP)
	body.Size = UDim2.new(1, -2 * Ui.PAD, 0, 0)
	body.Parent = card

	-- The pad the card is for, and whether its X hid the card there.
	local pad: BasePart? = nil
	local dismissed = false
	local shown = false
	-- The party (its leader) the bonus toast last showed for.
	local bonusToasted: number? = nil
	-- Members in your party at the last refresh (0 out of one).
	local partySize = 0
	-- Whether the pad is a Survival map's (parties there pick a stage), or a Challenge's (its kind).
	local survival = false
	local challengeKind: Types.ChallengeKind? = nil
	-- The VIP pad, and the map the card is for (the pad's, or the VIP party's pick's).
	local vipPad = false
	local currentMap: string? = nil
	-- The Challenge's time left as last drawn (redrawn when it changes).
	local drawnLeft = ""
	local refresh: () -> ()

	local function vipPadAt(at: BasePart?): boolean
		return at ~= nil and at:GetAttribute("Mode") == "Vip"
	end
	local function send(action: PartyRules.Action, value: number?)
		remote:FireServer(action, value)
	end
	local function button(name: string, text: string, color: Color3?, y: number, x: number, width: number): TextButton
		local made = Ui.button(body, name, text, "Heading")
		Ui.paint(made, color)
		made.Position = UDim2.fromOffset(x, y)
		made.Size = UDim2.fromOffset(width, Ui.TOUCH)
		return made
	end
	local inner = WIDTH - 2 * Ui.PAD
	local half = (inner - Ui.GAP) / 2

	-- Whether this pad's runs have a kind (a map's, a Challenge's), and `party`'s.
	local function kindOf(party: PartyRules.Party): Types.RunKind?
		local kind: Types.RunKind? = nil
		if challengeKind or (survival and party.competitive) then
			kind = "Competitive"
		elseif survival then
			kind = "Casual"
		end
		return kind
	end
	local function kindColor(kind: string): Color3
		return if kind == "Competitive" then COLOR.Coin else COLOR.Cream
	end
	-- The kind's why line at `y` (MatchRules.KINDS). Returns the next y.
	local function kindLine(kind: string, y: number): number
		local line = Ui.label(body, "KindLine", MatchRules.KINDS[kind].line, "Small")
		line.Position = UDim2.fromOffset(0, y)
		line.Size = UDim2.fromOffset(inner, LINE_HEIGHT)
		line.TextColor3 = kindColor(kind)
		return y + LINE_HEIGHT + Ui.GAP
	end

	-- The members' headshots in a row at `y`; the leader may tap the others to kick them.
	local function members(party: PartyRules.Party, y: number, leading: boolean): number
		for index, userId in party.members do
			local head = headshot(body, userId, HEAD, index == 1)
			head.Position = UDim2.fromOffset((index - 1) * (HEAD + Ui.GAP), y)
			if leading and userId ~= player.UserId then
				head.Activated:Connect(function()
					if IconTips.wasHold() then
						return
					end
					ConfirmBox.ask({
						icon = "Player",
						title = `Kick {nameOf(userId)}?`,
						text = `They can't rejoin this party for {Config.PARTY.kickBan // 60} minutes.`,
						action = "Kick",
						color = COLOR.Bad,
						onConfirm = function()
							send("Kick", userId)
						end,
					})
				end)
			end
		end
		-- The friend invite, in the next empty slot.
		if #party.members < party.size then
			local add = Instance.new("ImageButton")
			add.Name = "InviteFriends"
			add.Size = UDim2.fromOffset(HEAD, HEAD)
			add.Position = UDim2.fromOffset(#party.members * (HEAD + Ui.GAP), y)
			Ui.fill(add, COLOR.Blue)
			add.AutoButtonColor = true
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = add
			local stroke = Instance.new("UIStroke")
			Ui.rim(stroke, COLOR.BrassDark)
			stroke.Thickness = 2
			stroke.Parent = add
			local icon = Icons.make(add, "Player", 26)
			icon.Position = UDim2.fromScale(0.42, 0.5)
			local plus = Ui.label(add, "Plus", "+", "Title")
			plus.AnchorPoint = Vector2.new(1, 0)
			plus.Position = UDim2.new(1, -2, 0, -4)
			plus.Size = UDim2.fromOffset(18, 24)
			add.Parent = body
			IconTips.hold(add, function(): IconTips.Tip?
				return {
					icon = "Player",
					title = "Invite friends",
					lines = { { text = `Parties of {Config.PARTY_BONUS.players} or more earn {bonusText()}` } },
				}
			end, true)
			add.Activated:Connect(function()
				if not IconTips.wasHold() then
					inviteFriends()
				end
			end)
		end
		return y + HEAD + Ui.GAP
	end

	-- The highest stage `userId` may lead a party to on this pad (0: closed).
	local function topFor(userId: number): number
		local other = Players:GetPlayerByUserId(userId)
		local progress = EmblemRules.decode(other and other:GetAttribute(EmblemRules.ATTR))
		local owned = EmblemRules.decodeOwned(other and other:GetAttribute(EmblemRules.OWNED_ATTR))
		if vipPad and not (other and other:GetAttribute(Products.passAttr("Vip")) == true) then
			return 0
		end
		if not survival or not pad then
			return #Config.STAGES
		end
		return EmblemRules.maxStage(progress, owned, tostring(currentMap))
	end

	-- How many rounds every stage on this pad plays (its map's group, MatchRules.rounds).
	local function rounds(): number
		return MatchRules.rounds(currentMap)
	end

	-- A stage as players read it: "Stage 3/10 · 17 rounds".
	local function stageText(stage: number): string
		return `Stage {stage}/{#Config.STAGES} · {rounds()} rounds`
	end

	-- A stage's hold tip lines: its rounds and boss, enemy HP and numbers, its coin pay and its Dares always on.
	local function stageLines(stage: number, info: Types.StageInfo): { { text: string, color: Color3? } }
		local boss = Config.BOSSES[MatchRules.stageBoss(currentMap, stage)].displayName
		local lines: { { text: string, color: Color3? } } = {
			{ text = `{rounds()} rounds, the {boss} to end it` },
			{ text = `Enemy HP x{MatchRules.stageHp(currentMap, stage)} · numbers x{info.count}` },
			{ text = `Kill coins x{info.killPay} · wave clear coins x{info.clearPay}` },
		}
		if #info.dares > 0 then
			local names = {}
			for _, perk in info.dares do
				table.insert(names, Config.PERKS[perk].displayName)
			end
			table.insert(lines, { text = `Dares always on: {table.concat(names, ", ")}` })
		end
		return lines
	end

	-- The leader's stage picker in a row at `y`: - and + round the party's stage (hold it for its rounds and enemy
	-- HP); + past the leader's highest open stage shows a lock. Returns the next y.
	local function stagePicker(party: PartyRules.Party, y: number): number
		-- Never under the first: the server keeps the lead with someone the map is open to (QueueService.fixLeader).
		local top = math.max(1, topFor(player.UserId))
		local stage = party.stage
		local info = Config.STAGES[stage]
		local less = button("StageDown", "-", nil, y, 0, STEP_WIDTH)
		Ui.paint(less, nil, stage > 1)
		less.Activated:Connect(function()
			if stage > 1 then
				send("Stage", stage - 1)
			end
		end)
		local middle = button(
			"Stage",
			stageText(stage),
			stageColor(stage),
			y,
			STEP_WIDTH + Ui.GAP,
			inner - 2 * (STEP_WIDTH + Ui.GAP)
		)
		middle.AutoButtonColor = false
		IconTips.hold(middle, function(): IconTips.Tip?
			return {
				icon = "Wave",
				title = `Stage {stage}`,
				lines = stageLines(stage, info),
			}
		end, true)
		local nextLocked = stage < #Config.STAGES and stage + 1 > top
		local more = button("StageUp", "+", nil, y, inner - STEP_WIDTH, STEP_WIDTH)
		Ui.paint(more, if nextLocked then COLOR.Grey else nil, stage < #Config.STAGES)
		if nextLocked then
			more.TextTransparency = 0.4
			local lock = Icons.make(more, "Lock", Ui.TOUCH * 0.5)
			lock.Position = UDim2.new(1, -Ui.TOUCH * 0.25, 0, Ui.TOUCH * 0.25)
		end
		more.Activated:Connect(function()
			if stage >= #Config.STAGES then
				return
			elseif nextLocked then
				Ui.toast(`Clear stage {top} on this map to open stage {top + 1}`)
				return
			end
			send("Stage", stage + 1)
		end)
		return y + Ui.TOUCH + Ui.GAP
	end

	-- Today's Daily or this week's Weekly Challenge (`kind`) at `y`: its map, stage and time left on one line (hold
	-- it for its name, rounds, Dares, form level and bonus), then the loadout's tiles; `full` (browsing) adds its
	-- Dares and the bonus. Kept short in a party, where the card has its members and buttons too. Returns the next y.
	local function challengeBlock(kind: Types.ChallengeKind, y: number, full: boolean): number
		local period, left = ChallengeRules.period(kind, workspace:GetServerTimeNow())
		local info = ChallengeRules.roll(kind, period)
		local map = MapRules.get(info.map)
		local roundCount = MatchRules.rounds(info.map)
		drawnLeft = ChallengeRules.timeLeft(left)
		local dares = ChallengeRules.dareText(ChallengeRules.allDares(info))
		local claimed = player:GetAttribute(ChallengeRules.claimedAttr(kind))
		local due = ChallengeRules.bonusDue(if type(claimed) == "number" then claimed else nil, period)
		local bonus = Config.CHALLENGE.bonus[kind]
		local span = if kind == "Daily" then "today" else "this week"
		local heading = Ui.label(
			body,
			"Week",
			`{if map then map.title else info.map} · Stage {info.stage} · {drawnLeft} left`,
			"Heading"
		)
		heading.Position = UDim2.fromOffset(0, y)
		heading.Size = UDim2.fromOffset(inner, LINE_HEIGHT)
		heading.TextColor3 = stageColor(info.stage)
		heading.Active = true
		IconTips.hold(heading, function(): IconTips.Tip?
			return {
				icon = "Trophy",
				title = info.title or ChallengeRules.title(kind),
				lines = {
					{ text = `{roundCount} rounds on stage {info.stage}, the same for everyone {span}` },
					{ text = `Every form at level {Config.CHALLENGE.level}, owned or not; no swaps or rentals` },
					{ text = `Dares always on: {dares}` },
					{ text = "Ranked by score, solo and team boards apart" },
					{
						text = if due
							then `First win {span}: +{bonus.cogs} Cogs, +{bonus.xp} XP`
							else `Bonus won {span}`,
					},
					{ text = `Ends in {drawnLeft}` },
				},
			}
		end, true)
		y += LINE_HEIGHT + Ui.GAP
		local forms: { string } = { info.weapon }
		for _, trap in info.traps do
			table.insert(forms, trap)
		end
		local size = math.floor((inner - (#forms - 1) * Ui.GAP) / #forms)
		for index, form in forms do
			local tile = FormTile.new(body, `Form{index}`)
			tile.button.Position = UDim2.fromOffset((index - 1) * (size + Ui.GAP), y)
			tile.button.Size = UDim2.fromOffset(size, size)
			tile.set(form, { level = false, mark = "" })
		end
		y += size + Ui.GAP
		if not full then
			return y
		end
		local line = Ui.label(
			body,
			"Dares",
			`{dares} · {if due then `First win +{bonus.cogs} Cogs` else "Bonus won ✓"}`,
			"Small"
		)
		line.Position = UDim2.fromOffset(0, y)
		line.Size = UDim2.fromOffset(inner, LINE_HEIGHT)
		line.TextTruncate = Enum.TextTruncate.AtEnd
		line.TextColor3 = if due then COLOR.Coin else COLOR.Cream
		return y + LINE_HEIGHT + Ui.GAP
	end

	-- Browsing: the parties this player may join, then Create Party.
	local function browse(parties: { PartyRules.Party }): number
		local open = {}
		for _, party in parties do
			local leader = PartyRules.leader(party)
			if party.friendsOnly and friendWith[leader] == nil then
				friendWith[leader] = false
				task.spawn(function()
					local ok, result = pcall(player.IsFriendsWithAsync, player, leader)
					friendWith[leader] = ok and result == true
					refresh()
				end)
			end
			if PartyRules.problem(party, player.UserId, friendWith[leader] == true) == nil then
				table.insert(open, party)
			end
		end
		table.sort(open, function(a, b)
			return #a.members > #b.members
		end)
		local y = if challengeKind then challengeBlock(challengeKind, 0, true) else 0
		for index = 1, math.min(#open, MAX_JOIN) do
			local party = open[index]
			local leader = PartyRules.leader(party)
			local head = headshot(body, leader, Ui.TOUCH, true)
			head.Position = UDim2.fromOffset(0, y)
			local kind = kindOf(party)
			if kind then
				local badge = Icons.make(head, MatchRules.KINDS[kind].icon :: any, KIND_ICON)
				badge.Position = UDim2.new(1, -KIND_ICON / 2 + 4, 1, -KIND_ICON / 2 + 4)
				badge.ZIndex = head.ZIndex + 1
			end
			local players = `{#party.members}/{party.size} players`
			local line = if survival then `{players} · Stage {party.stage}` else players
			local name = Ui.label(body, "Party", `{nameOf(leader)}\n{line}`, "Body")
			name.Position = UDim2.fromOffset(Ui.TOUCH + Ui.GAP, y)
			name.Size = UDim2.fromOffset(inner - Ui.TOUCH - JOIN_WIDTH - 2 * Ui.GAP, Ui.TOUCH)
			name.TextXAlignment = Enum.TextXAlignment.Left
			name.TextTruncate = Enum.TextTruncate.AtEnd
			button("Join", "Join", COLOR.Blue, y, inner - JOIN_WIDTH, JOIN_WIDTH).Activated:Connect(function()
				send("Join", leader)
			end)
			y += Ui.TOUCH + Ui.GAP
		end
		local map = tostring(currentMap)
		-- The tutorial map's pad also plays the tutorial match, alone (owned or not): below `y`.
		local function tutorialButton(at: number): number
			if not pad or vipPad or pad:GetAttribute("Map") ~= Config.TUTORIAL_MATCH.map then
				return at
			end
			button("Tutorial", "Play the Tutorial (solo)", COLOR.Blue, at + Ui.TOUCH + Ui.GAP, 0, inner).Activated:Connect(
				function()
					send("Tutorial")
				end
			)
			return at + Ui.TOUCH + Ui.GAP
		end
		if survival and topFor(player.UserId) == 0 and MapRules.get(map) then
			-- A map you don't own: its price and Buy (ConfirmBox), no Create Party (you may still join).
			local owned = EmblemRules.decodeOwned(player:GetAttribute(EmblemRules.OWNED_ATTR))
			local price, discounted = EmblemRules.mapPrice(owned, map)
			local cogs = player:GetAttribute(AccountRules.ATTR.Cogs)
			local have = if type(cogs) == "number" then cogs else 0
			local mapTitle = (MapRules.get(map) :: Types.MapInfo).title
			local tag = if discounted then ` · {UnlockRules.firstBuyTag()}` else ""
			local buy = button(
				"Buy",
				if have >= price then `Buy · {price} Cogs{tag}` else `Need {price - have} more Cogs{tag}`,
				if have >= price then COLOR.Good else COLOR.Off,
				y,
				0,
				inner
			)
			buy.Activated:Connect(function()
				if have < price then
					Ui.toast(`Not enough Cogs · {mapTitle} costs {price}`)
					return
				end
				local first = if discounted then ` ({UnlockRules.firstBuyTag()}: your first map of this kind)` else ""
				ConfirmBox.ask({
					icon = "Cog",
					title = `Buy {mapTitle}?`,
					text = `{price} Cogs{first}. It's yours for good: lead parties here, stage 1 up.`,
					action = "Buy",
					onConfirm = function()
						buyMap:FireServer(map)
					end,
				})
			end)
			return tutorialButton(y) + Ui.TOUCH
		elseif topFor(player.UserId) == 0 then
			-- Closed to you: what opens it, no Create Party (you may still join).
			local text = if vipPad then "VIPs start parties here, and invite anyone in the lobby" else "Not open yet"
			local lock = Icons.make(body, "Lock", Ui.TOUCH)
			lock.Position = UDim2.fromOffset(Ui.TOUCH / 2, y + LINE_HEIGHT)
			local line = Ui.label(body, "Locked", text, "Body")
			line.Position = UDim2.fromOffset(Ui.TOUCH + Ui.GAP, y)
			line.Size = UDim2.fromOffset(inner - Ui.TOUCH - Ui.GAP, 2 * LINE_HEIGHT)
			line.TextWrapped = true
			line.TextXAlignment = Enum.TextXAlignment.Left
			line.TextColor3 = COLOR.Coin
			return y + 2 * LINE_HEIGHT
		end
		button("Create", "Create Party", COLOR.Good, y, 0, inner).Activated:Connect(function()
			send("Create")
		end)
		return tutorialButton(y) + Ui.TOUCH
	end

	-- In a party, led by someone else: the members and Leave.
	local function member(party: PartyRules.Party): number
		local y = members(party, 0, false)
		local waiting = Ui.label(body, "Waiting", "Waiting for the leader to start", "Body")
		waiting.Position = UDim2.fromOffset(0, y)
		waiting.Size = UDim2.fromOffset(inner, LINE_HEIGHT)
		y += LINE_HEIGHT + Ui.GAP
		local kind = kindOf(party)
		if kind then
			y = kindLine(kind, y)
		end
		if challengeKind then
			y = challengeBlock(challengeKind, y, false)
		elseif survival then
			local picked = Ui.label(body, "Stage", stageText(party.stage), "Heading")
			picked.Position = UDim2.fromOffset(0, y)
			picked.Size = UDim2.fromOffset(inner, LINE_HEIGHT)
			picked.TextColor3 = COLOR.Coin
			y += LINE_HEIGHT + Ui.GAP
		end
		button("Leave", "Leave", COLOR.Bad, y, 0, inner).Activated:Connect(function()
			send("Leave")
		end)
		return y + Ui.TOUCH
	end

	-- Leading a party: the members (tap to kick), size and Friends only, Cancel and Start.
	local function leader(party: PartyRules.Party): number
		local y = members(party, 0, true)
		-- On a pad with run kinds its why line takes the hint's place (no room for both on a phone; a tapped
		-- headshot still asks before a kick).
		local kind = kindOf(party)
		if kind then
			y = kindLine(kind, y)
		else
			local hint = Ui.label(
				body,
				"Hint",
				if #party.members > 1 then "Tap a player to kick them" else "Waiting for players to join",
				"Small"
			)
			hint.Position = UDim2.fromOffset(0, y)
			hint.Size = UDim2.fromOffset(inner, LINE_HEIGHT)
			y += LINE_HEIGHT + Ui.GAP
		end
		if challengeKind then
			y = challengeBlock(challengeKind, y, false)
		elseif survival then
			y = stagePicker(party, y)
		end
		-- The size (- and +) and Friends only share a row.
		local less = button("Smaller", "-", nil, y, 0, STEP_WIDTH)
		Ui.paint(less, nil, party.size > math.max(PartyRules.MIN_SIZE, #party.members))
		less.Activated:Connect(function()
			send("Size", party.size - 1)
		end)
		local size = Ui.label(body, "Size", tostring(party.size), "Title")
		size.Position = UDim2.fromOffset(STEP_WIDTH + Ui.GAP, y)
		size.Size = UDim2.fromOffset(SIZE_WIDTH, Ui.TOUCH)
		local more = button("Bigger", "+", nil, y, STEP_WIDTH + SIZE_WIDTH + 2 * Ui.GAP, STEP_WIDTH)
		Ui.paint(more, nil, party.size < PartyRules.MAX_SIZE)
		more.Activated:Connect(function()
			send("Size", party.size + 1)
		end)
		local friendsX = 2 * STEP_WIDTH + SIZE_WIDTH + 3 * Ui.GAP
		if vipPad then
			-- The VIP pad invites instead (its lounge is closed to the rest).
			local inviteButton = button("Invite", "Invite", COLOR.Blue, y, friendsX, inner - friendsX)
			inviteButton.Activated:Connect(function()
				openInvites(party)
			end)
		else
			local friends = Ui.check(body, "Friends", "Friends only", "Body")
			friends.set(party.friendsOnly)
			friends.button.Position = UDim2.fromOffset(friendsX, y)
			friends.button.Size = UDim2.fromOffset(inner - friendsX, Ui.TOUCH)
			friends.button.Activated:Connect(function()
				send("Friends", if party.friendsOnly then 0 else 1)
			end)
		end
		y += Ui.TOUCH + Ui.GAP
		button("Cancel", "Cancel", COLOR.Bad, y, 0, half).Activated:Connect(function()
			send("Cancel")
		end)
		button("Start", "Start", COLOR.Good, y, half + Ui.GAP, half).Activated:Connect(function()
			if #party.members >= party.size then
				send("Start")
				return
			end
			ConfirmBox.ask({
				icon = "Player",
				title = "Party not full",
				text = `{#party.members}/{party.size} players. Start anyway, or keep waiting?`,
				action = "Start",
				onConfirm = function()
					send("Start")
				end,
			})
		end)
		return y + Ui.TOUCH
	end

	function refresh()
		body:ClearAllChildren()
		local parties = if pad then PartyRules.decode(pad:GetAttribute(ATTR.Parties)) else {}
		local party = PartyRules.find(parties, player.UserId)
		-- A bloop when you join a party or someone joins yours.
		local count = if party then #party.members else 0
		if count > partySize then
			Sounds.play("PartyJoin")
		end
		-- An open box's text was written at the old count ("Party not full · 1/6"): ask again if it still applies.
		if count ~= partySize and ConfirmBox.isOpen() then
			ConfirmBox.cancel()
		end
		partySize = count
		local visible = pad ~= nil and (party ~= nil or not dismissed)
		card.Visible = visible
		if not visible or not vipPadAt(pad) or not party or PartyRules.leader(party) ~= player.UserId then
			listPanel.Visible = false
		end
		if visible ~= shown then
			shown = visible
			hidden(visible)
		end
		if not visible or not pad then
			return
		end
		local mode = pad:GetAttribute("Mode")
		vipPad = mode == "Vip"
		local pick = if vipPad and party then PartyRules.vipPick(party.pick) else nil
		local playing = if pick then pick.mode else mode
		currentMap = if pick then pick.map else pad:GetAttribute("Map") :: string?
		local modeName = PartyRules.modeTitle(playing, currentMap)
		survival = playing == "Survival"
		challengeKind = if ChallengeRules.isKind(playing) then playing :: Types.ChallengeKind else nil
		close.Visible = party == nil
		-- The party bonus starts: say so once for this party.
		local bonusOn = party ~= nil and #party.members >= Config.PARTY_BONUS.players
		local partyKey = if party then PartyRules.leader(party) else nil
		if bonusOn and bonusToasted ~= partyKey then
			bonusToasted = partyKey
			Ui.toast(`Party bonus: {bonusText()}`, COLOR.Good)
		elseif not party then
			bonusToasted = nil
		end
		-- The run's kind in the header, beside a shorter title (count first, the name cut short if need be).
		local kind = if party then kindOf(party) else nil
		kindButton.Visible = kind ~= nil
		onKind = nil
		if party and kind then
			local info = MatchRules.KINDS[kind]
			kindButton.Text = kind
			kindButton.TextColor3 = kindColor(kind)
			Icons.paint(kindIcon, info.icon :: any)
			local leads = PartyRules.leader(party) == player.UserId
			Ui.paint(kindButton, if leads and not challengeKind then COLOR.Blue else COLOR.WoodDark)
			if leads and not challengeKind then
				onKind = function()
					send("Kind", if party.competitive then 0 else 1)
				end
			end
		end
		local reserve = if kind then KIND_WIDTH + Ui.GAP elseif party then 0 else Ui.TOUCH + Ui.GAP
		title.Size = UDim2.new(1, -2 * Ui.PAD - reserve, 0, HEADER_HEIGHT)
		title.TextTruncate = Enum.TextTruncate.AtEnd
		local counted = if party then `{#party.members}/{party.size}` else ""
		local height
		pickButton.Visible = false
		if not party then
			title.Text = modeName
			height = browse(parties)
		elseif vipPad and PartyRules.leader(party) == player.UserId then
			-- The title is the mode picker.
			title.Text = ""
			pickButton.Visible = true
			pickButton.Size = title.Size
			pickButton.Text = `{modeName} ▾`
			height = leader(party)
		elseif PartyRules.leader(party) == player.UserId then
			title.Text = if kind then `{counted} · YOUR PARTY` else `YOUR PARTY · {counted}`
			height = leader(party)
		else
			local name = string.upper(nameOf(PartyRules.leader(party)))
			title.Text = if vipPad
				then `{modeName} · {name}`
				elseif kind then `{counted} · {name}'S PARTY`
				else `{name}'S PARTY · {counted}`
			height = member(party)
		end
		body.Size = UDim2.new(1, -2 * Ui.PAD, 0, height)
		card.Size = UDim2.fromOffset(WIDTH, Ui.PAD + HEADER_HEIGHT + Ui.GAP + height + Ui.PAD)
	end

	local watching: RBXScriptConnection? = nil
	local function padChanged()
		local id = player:GetAttribute(ATTR.Pad)
		local found: BasePart? = nil
		if type(id) == "number" and id > 0 then
			for _, tagged in CollectionService:GetTagged("QueuePad") do
				if tagged:IsA("BasePart") and tagged:GetAttribute(ATTR.PadId) == id then
					found = tagged
				end
			end
		end
		if found ~= pad then
			if pad and ConfirmBox.isOpen() then
				ConfirmBox.cancel()
			end
			pad = found
			dismissed = false
			if watching then
				watching:Disconnect()
				watching = nil
			end
			if found then
				watching = found:GetAttributeChangedSignal(ATTR.Parties):Connect(refresh)
			end
		end
		refresh()
	end
	close.Activated:Connect(function()
		dismissed = true
		refresh()
	end)
	local function watchPlayer(other: Player)
		-- Map progress opens maps and stages (a leader's gates the party).
		other:GetAttributeChangedSignal(EmblemRules.ATTR):Connect(refresh)
		other:GetAttributeChangedSignal(EmblemRules.OWNED_ATTR):Connect(refresh)
		for _, kind: Types.ChallengeKind in ChallengeRules.KINDS do
			other:GetAttributeChangedSignal(ChallengeRules.claimedAttr(kind)):Connect(refresh)
		end
		if other == player then
			-- The Buy button's price check, the VIP pad's lead (just bought VIP), and a toast for each map bought.
			other:GetAttributeChangedSignal(AccountRules.ATTR.Cogs):Connect(refresh)
			other:GetAttributeChangedSignal(Products.passAttr("Vip")):Connect(refresh)
			-- The profile's first mirror (it may land after this starts) is what they had, not new.
			local loaded = other:GetAttribute(EmblemRules.OWNED_ATTR) ~= nil
			local known = EmblemRules.decodeOwned(other:GetAttribute(EmblemRules.OWNED_ATTR))
			other:GetAttributeChangedSignal(EmblemRules.OWNED_ATTR):Connect(function()
				local owned = EmblemRules.decodeOwned(other:GetAttribute(EmblemRules.OWNED_ATTR))
				for _, id in (if loaded then owned else {}) :: { string } do
					local info = MapRules.get(id)
					if info and not table.find(known, id) then
						Ui.toast(`{info.title} is yours! Create a party to play it`, COLOR.Good)
						Sounds.play("Unlock")
					end
				end
				loaded = true
				known = owned
			end)
		end
	end
	Players.PlayerAdded:Connect(watchPlayer)
	for _, other in Players:GetPlayers() do
		watchPlayer(other)
	end
	task.spawn(function()
		while true do
			task.wait(1)
			local kind: Types.ChallengeKind? = challengeKind
			local left = kind
				and ChallengeRules.timeLeft(select(2, ChallengeRules.period(kind, workspace:GetServerTimeNow())))
			if card.Visible and kind and left ~= drawnLeft then
				refresh()
			end
		end
	end)
	player:GetAttributeChangedSignal(ATTR.Pad):Connect(padChanged)
	padChanged()

	gui.Parent = player:WaitForChild("PlayerGui")
end

return PartyCard
