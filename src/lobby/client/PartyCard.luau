--!strict
-- Lobby: the party card (phone-first), shown while the player stands on a queue pad (PartyRules.ATTR.Pad). Not in
-- a party: the pad's open parties they may join (leader's headshot, name, players, Join; at most MAX_JOIN, the
-- fullest first) and Create Party; its X hides the card until they step off. In a party: its members' headshots
-- (the leader's rimmed in gold; hold or hover one for their display name and @username) and Leave. Leading it: tap a member's headshot to kick them (ConfirmBox), the size
-- (- and +), Friends only, Cancel and Start (ConfirmBox first when the party isn't full). Every choice goes to the
-- server as RequestParty, which mirrors the pad's parties in PartyRules.ATTR.Parties. A pad whose mode needs a pass
-- (the Sandbox: Products.modePass) says so to a player without it, with a Robux button to buy it
-- (RequestBuyPass); a party with no owner of it in it can't start, so its Start is that button too.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage.Shared.Config)
local ConfirmBox = require(ReplicatedStorage.Shared.ConfirmBox)
local IconTips = require(ReplicatedStorage.Shared.IconTips)
local PartyRules = require(ReplicatedStorage.Shared.PartyRules)
local Products = require(ReplicatedStorage.Shared.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
local ATTR = PartyRules.ATTR
local WIDTH = 340
local HEAD = 48
local HEADER_HEIGHT = Ui.TOUCH
local LINE_HEIGHT = 22
local JOIN_WIDTH = 96
local MAX_JOIN = 2
local STEP_WIDTH = Ui.TOUCH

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
	-- Whether a party of `party` may start: no pass needed, or a member owns it.
	local function mayStart(party: PartyRules.Party): boolean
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
	-- A line at `y` saying who needs the pass; returns the next y.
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
		local y = 0
		for index = 1, math.min(#open, MAX_JOIN) do
			local party = open[index]
			local leader = PartyRules.leader(party)
			local head = headshot(body, leader, Ui.TOUCH, true)
			head.Position = UDim2.fromOffset(0, y)
			local name = Ui.label(body, "Party", `{nameOf(leader)}\n{#party.members}/{party.size} players`, "Body")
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
			y = passLine(`Needs the {Config.PASSES[pass].name} pass, or join a party with someone who has it`, y)
			passButton(pass, y, 0, inner)
			y += Ui.TOUCH + Ui.GAP
		end
		button("Create", "Create Party", COLOR.Good, y, 0, inner).Activated:Connect(function()
			send("Create")
		end)
		return y + Ui.TOUCH
	end

	-- In a party, led by someone else: the members and Leave.
	local function member(party: PartyRules.Party): number
		local y = members(party, 0, false)
		local waiting = Ui.label(body, "Waiting", "Waiting for the leader to start", "Body")
		waiting.Position = UDim2.fromOffset(0, y)
		waiting.Size = UDim2.fromOffset(inner, LINE_HEIGHT)
		y += LINE_HEIGHT + Ui.GAP
		if pass and not mayStart(party) then
			y = passLine(`Someone in the party needs the {Config.PASSES[pass].name} pass to start`, y)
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
		local less = button("Smaller", "-", nil, y, 0, STEP_WIDTH)
		Ui.paint(less, nil, party.size > math.max(PartyRules.MIN_SIZE, #party.members))
		less.Activated:Connect(function()
			send("Size", party.size - 1)
		end)
		local sizeWidth = inner - 2 * STEP_WIDTH - 2 * Ui.GAP
		local size = Ui.label(body, "Size", `Size {party.size}`, "Heading")
		size.Position = UDim2.fromOffset(STEP_WIDTH + Ui.GAP, y)
		size.Size = UDim2.fromOffset(sizeWidth, Ui.TOUCH)
		local more = button("Bigger", "+", nil, y, STEP_WIDTH + sizeWidth + 2 * Ui.GAP, STEP_WIDTH)
		Ui.paint(more, nil, party.size < PartyRules.MAX_SIZE)
		more.Activated:Connect(function()
			send("Size", party.size + 1)
		end)
		y += Ui.TOUCH + Ui.GAP
		local friends = Ui.check(body, "Friends", "Friends only")
		friends.set(party.friendsOnly)
		friends.button.Position = UDim2.fromOffset(0, y)
		friends.button.Size = UDim2.fromOffset(inner, Ui.TOUCH)
		friends.button.Activated:Connect(function()
			send("Friends", if party.friendsOnly then 0 else 1)
		end)
		y += Ui.TOUCH + Ui.GAP
		button("Cancel", "Cancel", COLOR.Bad, y, 0, half).Activated:Connect(function()
			send("Cancel")
		end)
		if pass and not mayStart(party) then
			passButton(pass, y, half + Ui.GAP, half)
			y += Ui.TOUCH + Ui.GAP
			return passLine(`Someone in the party needs the {Config.PASSES[pass].name} pass to start`, y) - Ui.GAP
		end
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
		local modeName = PartyRules.modeTitle(mode)
		pass = Products.modePass(tostring(mode))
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
	end
	Players.PlayerAdded:Connect(watchPasses)
	for _, other in Players:GetPlayers() do
		watchPasses(other)
	end
	task.spawn(function()
		while true do
			task.wait(1)
			if pass and card.Visible and Products.priceText("Pass", pass) ~= drawnPrice then
				refresh()
			end
		end
	end)
	player:GetAttributeChangedSignal(ATTR.Pad):Connect(padChanged)
	padChanged()

	gui.Parent = player:WaitForChild("PlayerGui")
end

return PartyCard
