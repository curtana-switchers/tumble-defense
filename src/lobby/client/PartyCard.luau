--!strict
-- Lobby: the party card (phone-first), shown while the player stands on a queue pad (PartyRules.ATTR.Pad). Not in
-- a party: the pad's open parties they may join (leader's headshot, name, players, Join; at most MAX_JOIN, the
-- fullest first) and Create Party; its X hides the card until they step off. In a party: its members' headshots
-- (the leader's rimmed in gold; hold or hover one for their display name and @username), on a Survival pad its
-- stage, and Leave. Leading it: tap a member's headshot to kick them (ConfirmBox), the stage (Survival: - and +
-- through stages 1-10 on one row, so the card keeps a phone's height; hold the stage for its rounds and enemy HP), the size (- and +) beside Friends only, Cancel and
-- Start (ConfirmBox first when the party isn't full). Every choice goes to the
-- server as RequestParty, which mirrors the pad's parties in PartyRules.ATTR.Parties. A pad whose mode has a pass
-- (the Testing Range: Products.modePass) tells a party with no owner of it that it goes with only its own unlocks
-- (mode "Training", QueueService), with a Robux button to buy the pass (RequestBuyPass). On a Survival pad the
-- leader's map progress (EmblemRules.ATTR) gates it as QueueService does: a map you haven't opened shows what opens
-- it instead of Create Party, and the leader's stages past their highest open one are locked. The tutorial
-- map's pad adds Play the Tutorial (solo) under Create Party (RequestParty "Tutorial"). The Weekly Challenge pad
-- (Mode "Challenge") shows this week's run on top instead of a stage (ChallengeRules.roll): its map and stage with the
-- time left (hold it for the rest), the loadout everyone plays as form tiles (hold one to read it), its Dares and
-- whether the player's first win this week still pays the bonus (ChallengeRules.CLAIMED_ATTR). The Endless pad
-- (Mode "Endless") shows what a run is on top (hold it for more), gated like a map by the leader's progress: every map
-- open (EndlessRules.isOpen).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local ChallengeRules = require(ReplicatedStorage.Shared.ChallengeRules)
local Config = require(ReplicatedStorage.Shared.Config)
local ConfirmBox = require(ReplicatedStorage.Shared.ConfirmBox)
local EmblemRules = require(ReplicatedStorage.Shared.EmblemRules)
local EndlessRules = require(ReplicatedStorage.Shared.EndlessRules)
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

local COLOR = Ui.COLOR
local ATTR = PartyRules.ATTR
local WIDTH = 340
local HEAD = 48
local HEADER_HEIGHT = Ui.TOUCH
local LINE_HEIGHT = 22
local JOIN_WIDTH = 96
local MAX_JOIN = 2
-- A party without the pad's pass goes with its own unlocks only.
local UNLOCKS_ONLY = "Your own unlocks only. With the pass in the party: every trap and weapon, and a spawner"
local STEP_WIDTH = Ui.TOUCH
local SIZE_WIDTH = 48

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

-- Whether `userId` (in this server) owns pass `pass`.
local function owns(userId: number, pass: string): boolean
	local member = Players:GetPlayerByUserId(userId)
	return member ~= nil and member:GetAttribute(Products.passAttr(pass)) == true
end

local function nameOf(userId: number): string
	local member = Players:GetPlayerByUserId(userId)
	return if member then member.DisplayName else "Player"
end

-- A round headshot of `userId`, `size` across, loaded in the background.
local function headshot(parent: Instance, userId: number, size: number, leader: boolean): ImageButton
	local image = Instance.new("ImageButton")
	image.Name = `Head{userId}`
	image.Size = UDim2.fromOffset(size, size)
	image.BackgroundColor3 = COLOR.WoodDark
	image.AutoButtonColor = false
	image.Image = headshots[userId] or ""
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = image
	local stroke = Instance.new("UIStroke")
	stroke.Color = if leader then COLOR.Coin else COLOR.BrassDark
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
	local buyPass = Remotes.get("RequestBuyPass")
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
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(Ui.PAD, Ui.PAD + HEADER_HEIGHT + Ui.GAP)
	body.Size = UDim2.new(1, -2 * Ui.PAD, 0, 0)
	body.Parent = card

	-- The pad the card is for, and whether its X hid the card there.
	local pad: BasePart? = nil
	-- The pass the pad's mode needs here (Products.modePass), if any.
	local pass: string? = nil
	-- The price text last drawn on a pass button.
	local drawnPrice = ""
	local dismissed = false
	local shown = false
	-- Members in your party at the last refresh (0 out of one).
	local partySize = 0
	-- Whether the pad is a Survival map's (parties there pick a stage), or the Weekly Challenge's.
	local survival = false
	local weekly = false
	local endlessPad = false
	-- The Weekly Challenge's time left as last drawn (redrawn when it changes).
	local drawnLeft = ""
	local refresh: () -> ()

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

	-- The Robux button for `key` (held or hovered, IconTips says what it is and its price).
	local function passButton(key: string, y: number, x: number, width: number): TextButton
		drawnPrice = Products.priceText("Pass", key)
		local made = button("BuyPass", `{Config.PASSES[key].name} · {drawnPrice}`, COLOR.Robux, y, x, width)
		made:SetAttribute("Product", key)
		made.Activated:Connect(function()
			if IconTips.wasHold() then
				return
			end
			local problem = Products.unavailable("Pass", key)
			if problem then
				Ui.toast(problem)
			else
				buyPass:FireServer(key)
			end
		end)
		return made
	end
	-- Whether a party of `party` gets the full mode: no pass needed, or a member owns it.
	local function hasPass(party: PartyRules.Party): boolean
		if not pass then
			return true
		end
		for _, userId in party.members do
			if owns(userId, pass) then
				return true
			end
		end
		return false
	end
	-- A line at `y` saying what the pass adds; returns the next y.
	local function passLine(text: string, y: number): number
		local line = Ui.label(body, "PassNeeded", text, "Small")
		line.Position = UDim2.fromOffset(0, y)
		line.Size = UDim2.fromOffset(inner, 2 * LINE_HEIGHT)
		line.TextWrapped = true
		line.TextColor3 = COLOR.Coin
		return y + 2 * LINE_HEIGHT + Ui.GAP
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
		return y + HEAD + Ui.GAP
	end

	-- The highest stage `userId` may lead a party to on this pad (0: closed).
	local function topFor(userId: number): number
		local other = Players:GetPlayerByUserId(userId)
		if endlessPad then
			local progress = EmblemRules.decode(other and other:GetAttribute(EmblemRules.ATTR))
			return if EndlessRules.isOpen(progress) then #Config.STAGES else 0
		end
		if not survival or not pad then
			return #Config.STAGES
		end
		local progress = EmblemRules.decode(other and other:GetAttribute(EmblemRules.ATTR))
		return EmblemRules.maxStage(progress, tostring(pad:GetAttribute("Map")))
	end

	-- How many rounds every stage on this pad plays (its map's group, MatchRules.rounds).
	local function rounds(): number
		return MatchRules.rounds(pad and pad:GetAttribute("Map"))
	end

	-- A stage as players read it: "Stage 3/10 · 17 rounds".
	local function stageText(stage: number): string
		return `Stage {stage}/{#Config.STAGES} · {rounds()} rounds`
	end

	-- A stage's hold tip lines: its rounds and boss, enemy HP and numbers, its coin pay and its Dares always on.
	local function stageLines(stage: number, info: Types.StageInfo): { { text: string, color: Color3? } }
		local map = pad and pad:GetAttribute("Map")
		local boss = Config.BOSSES[MatchRules.stageBoss(map, stage)].displayName
		local lines: { { text: string, color: Color3? } } = {
			{ text = `{rounds()} rounds, the {boss} to end it` },
			{ text = `Enemy HP x{info.hp} · numbers x{info.count}` },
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

	-- This week's Weekly Challenge at `y`: its map, stage and time left on one line (hold it for its rounds, Dares,
	-- form level and bonus), then the loadout's tiles; `full` (browsing) adds its Dares and the bonus. Kept short in
	-- a party, where the card has its members and buttons too. Returns the next y.
	local function weekBlock(y: number, full: boolean): number
		local week, left = ChallengeRules.week(workspace:GetServerTimeNow())
		local info = ChallengeRules.roll(week)
		local map = MapRules.get(info.map)
		local roundCount = MatchRules.rounds(info.map)
		drawnLeft = ChallengeRules.timeLeft(left)
		local dares = ChallengeRules.dareText(ChallengeRules.allDares(info))
		local claimed = player:GetAttribute(ChallengeRules.CLAIMED_ATTR)
		local due = ChallengeRules.bonusDue(if type(claimed) == "number" then claimed else nil, week)
		local bonus = Config.CHALLENGE.bonus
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
				title = "This week",
				lines = {
					{ text = `{roundCount} rounds on stage {info.stage}, the same for everyone` },
					{ text = `Every form at level {Config.CHALLENGE.level}, owned or not; no swaps or rentals` },
					{ text = `Dares always on: {dares}` },
					{ text = "Ranked by score, solo and team boards apart" },
					{
						text = if due
							then `First win this week: +{bonus.cogs} Cogs, +{bonus.xp} XP`
							else "This week's bonus won",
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

	-- Endless at `y`: what a run is on one line (hold it for the rest). Returns the next y.
	local function endlessBlock(y: number): number
		local endless = Config.ENDLESS
		local heading = Ui.label(body, "Endless", `Every map in turn · {endless.legWaves} waves a map`, "Heading")
		heading.Position = UDim2.fromOffset(0, y)
		heading.Size = UDim2.fromOffset(inner, LINE_HEIGHT)
		heading.TextColor3 = COLOR.Coin
		heading.Active = true
		IconTips.hold(heading, function(): IconTips.Tip?
			return {
				icon = "Wave",
				title = "Endless",
				lines = {
					{ text = "The easy map first, then the others in turn, round and round until the Core falls" },
					{
						text = `Each map a stage harder, from stage {endless.firstStage}; past stage {#Config.STAGES}, tougher enemies`,
					},
					{ text = "Coins, threads and Dares carry on; traps are paid back in full at each new map" },
					{ text = "No Second Chance" },
					{ text = "Ranked by waves cleared, solo and team boards apart" },
				},
			}
		end, true)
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
		local y = if weekly then weekBlock(0, true) elseif endlessPad then endlessBlock(0) else 0
		for index = 1, math.min(#open, MAX_JOIN) do
			local party = open[index]
			local leader = PartyRules.leader(party)
			local head = headshot(body, leader, Ui.TOUCH, true)
			head.Position = UDim2.fromOffset(0, y)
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
		if pass and not owns(player.UserId, pass) then
			y = passLine(UNLOCKS_ONLY, y)
			passButton(pass, y, 0, inner)
			y += Ui.TOUCH + Ui.GAP
		end
		if topFor(player.UserId) == 0 then
			-- A map you haven't opened: what opens it, no Create Party (you may still join).
			local opener = MapRules.get(EmblemRules.opener(tostring(pad and pad:GetAttribute("Map"))))
			local text = if endlessPad
				then "Open every map to play Endless"
				elseif opener then `Clear {opener.title} stage 1 to open this map`
				else "Not open yet"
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
		-- The tutorial map's pad also plays the tutorial match, alone.
		if pad and pad:GetAttribute("Map") == Config.TUTORIAL_MATCH.map then
			y += Ui.TOUCH + Ui.GAP
			button("Tutorial", "Play the Tutorial (solo)", COLOR.Blue, y, 0, inner).Activated:Connect(function()
				send("Tutorial")
			end)
		end
		return y + Ui.TOUCH
	end

	-- In a party, led by someone else: the members and Leave.
	local function member(party: PartyRules.Party): number
		local y = members(party, 0, false)
		local waiting = Ui.label(body, "Waiting", "Waiting for the leader to start", "Body")
		waiting.Position = UDim2.fromOffset(0, y)
		waiting.Size = UDim2.fromOffset(inner, LINE_HEIGHT)
		y += LINE_HEIGHT + Ui.GAP
		if weekly then
			y = weekBlock(y, false)
		elseif endlessPad then
			y = endlessBlock(y)
		elseif survival then
			local picked = Ui.label(body, "Stage", stageText(party.stage), "Heading")
			picked.Position = UDim2.fromOffset(0, y)
			picked.Size = UDim2.fromOffset(inner, LINE_HEIGHT)
			picked.TextColor3 = COLOR.Coin
			y += LINE_HEIGHT + Ui.GAP
		end
		if pass and not hasPass(party) then
			y = passLine(UNLOCKS_ONLY, y)
			passButton(pass, y, 0, inner)
			y += Ui.TOUCH + Ui.GAP
		end
		button("Leave", "Leave", COLOR.Bad, y, 0, inner).Activated:Connect(function()
			send("Leave")
		end)
		return y + Ui.TOUCH
	end

	-- Leading a party: the members (tap to kick), size and Friends only, Cancel and Start.
	local function leader(party: PartyRules.Party): number
		local y = members(party, 0, true)
		local hint = Ui.label(
			body,
			"Hint",
			if #party.members > 1 then "Tap a player to kick them" else "Waiting for players to join",
			"Small"
		)
		hint.Position = UDim2.fromOffset(0, y)
		hint.Size = UDim2.fromOffset(inner, LINE_HEIGHT)
		y += LINE_HEIGHT + Ui.GAP
		if weekly then
			y = weekBlock(y, false)
		elseif endlessPad then
			y = endlessBlock(y)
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
		local friends = Ui.check(body, "Friends", "Friends only", "Body")
		friends.set(party.friendsOnly)
		friends.button.Position = UDim2.fromOffset(friendsX, y)
		friends.button.Size = UDim2.fromOffset(inner - friendsX, Ui.TOUCH)
		friends.button.Activated:Connect(function()
			send("Friends", if party.friendsOnly then 0 else 1)
		end)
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
		if pass and not hasPass(party) then
			y = passLine(UNLOCKS_ONLY, y + Ui.TOUCH + Ui.GAP)
			passButton(pass, y, 0, inner)
		end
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
		if visible ~= shown then
			shown = visible
			hidden(visible)
		end
		if not visible or not pad then
			return
		end
		local mode = pad:GetAttribute("Mode")
		local modeName = PartyRules.modeTitle(mode, pad:GetAttribute("Map"))
		pass = Products.modePass(tostring(mode))
		survival = mode == "Survival"
		weekly = mode == "Challenge"
		endlessPad = mode == "Endless"
		close.Visible = party == nil
		local height
		if not party then
			title.Text = modeName
			height = browse(parties)
		elseif PartyRules.leader(party) == player.UserId then
			title.Text = `YOUR PARTY · {#party.members}/{party.size}`
			height = leader(party)
		else
			title.Text = `{string.upper(nameOf(PartyRules.leader(party)))}'S PARTY · {#party.members}/{party.size}`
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
	-- Anyone buying a pass can let a party start; a price landing redraws the Robux buttons.
	local function watchPasses(other: Player)
		for key in Config.PASSES do
			other:GetAttributeChangedSignal(Products.passAttr(key)):Connect(refresh)
		end
		-- Map progress opens maps and stages (a leader's gates the party).
		other:GetAttributeChangedSignal(EmblemRules.ATTR):Connect(refresh)
		other:GetAttributeChangedSignal(ChallengeRules.CLAIMED_ATTR):Connect(refresh)
	end
	Players.PlayerAdded:Connect(watchPasses)
	for _, other in Players:GetPlayers() do
		watchPasses(other)
	end
	task.spawn(function()
		while true do
			task.wait(1)
			local priceChanged = pass ~= nil and Products.priceText("Pass", pass) ~= drawnPrice
			local weekLeft = weekly
				and ChallengeRules.timeLeft(select(2, ChallengeRules.week(workspace:GetServerTimeNow())))
			if card.Visible and (priceChanged or (weekly and weekLeft ~= drawnLeft)) then
				refresh()
			end
		end
	end)
	player:GetAttributeChangedSignal(ATTR.Pad):Connect(padChanged)
	padChanged()

	gui.Parent = player:WaitForChild("PlayerGui")
end

return PartyCard
