--!strict
-- A lobby leaderboard board, built by the client in its marker volume (front, -Z, toward players): a wooden board
-- on two posts under a brass trim, with a SurfaceGui (in PlayerGui, so its buttons take clicks and taps). The title
-- row holds two switches (DESIGN: Board sections and friends): the section (Competitive, the default, or Casual:
-- LeaderboardRules.SECTIONS) and the view (Global or Friends); the last picks stay for the session. Then tabs for the
-- categories (Config.LEADERBOARD_CATEGORIES), then for the boards in the picked one, then the picked board's top
-- entries (LeaderboardRules, read from the attributes on ReplicatedStorage's LeaderboardRules.FOLDER, by board key:
-- LeaderboardRules.boardKey, sectionKey), your own row in gold, friends in light blue with a friend icon. The
-- "Maps" category instead picks a campaign map (tap it for the next), a stage (- and +) and a Config.MAP_BOARDS
-- board on two rows, asks the server to read it (RequestMapBoard, again every POLL seconds while shown) and shows
-- its attribute (LeaderboardRules.mapKey). The "Challenges" category shows today's Daily or this week's Weekly
-- Challenge board, Solo or Team (four tabs; RequestChallengeBoard the same way; ChallengeRules.boardKey), scores;
-- Competitive only, so in Casual it says so with a button to switch. `allRuns` boards count every run, the same in both sections (the footer says so).
-- Every shown board also asks RequestFriendBests (with the friends this client sees online): the server answers
-- with the board's numbers for you and up to Config.LEADERBOARD.friends friends. The Friends view ranks those; the
-- Global view uses them to mark friends and to pin your own best under the top entries when you're not among them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ChallengeRules = require(ReplicatedStorage.Shared.ChallengeRules)
local Config = require(ReplicatedStorage.Shared.Config)
local Icons = require(ReplicatedStorage.Shared.Icons)
local LeaderboardRules = require(ReplicatedStorage.Shared.LeaderboardRules)
local MapRules = require(ReplicatedStorage.Shared.MapRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
-- A friend's name on a row.
local FRIEND = Color3.fromRGB(159, 211, 255)
local PIXELS_PER_STUD = 30
local POST = 0.6
-- How high the marker's bottom sits above the floor.
local LIFT = 2
local TRIM = 0.6
local TAB_HEIGHT = 26
local ROW_HEIGHT = 18
local RANK_WIDTH = 36
local VALUE_WIDTH = 110
local MAX_DISTANCE = 60
-- The title row's switches: each section button (icon and word) and each view button.
local SECTION_WIDTH = 78
local VIEW_WIDTH = 64
local SWITCH_TEXT = 12
local SWITCH_ICON = 14
local FRIEND_ICON = 12
local MAPS = "Maps"
local CHALLENGES = "Challenges"
-- Letters of room each category tab gets besides its name's (its padding).
local CATEGORY_ROOM = 3
-- The Challenges tab's boards: each kind's (ChallengeRules.KINDS) solo and team.
local CHALLENGE_TABS: { { id: string, name: string, kind: Types.ChallengeKind, team: boolean } } = {}
for _, kind: Types.ChallengeKind in ChallengeRules.KINDS do
	for _, team in { false, true } do
		local side = if team then "Team" else "Solo"
		table.insert(CHALLENGE_TABS, { id = `{kind}{side}`, name = `{kind} {side}`, kind = kind, team = team })
	end
end
local VIEWS = { "Global", "Friends" }
-- The section buttons' words (short, to fit the title row) and icons (MatchRules.KINDS).
local SECTION_TEXT = { Competitive = "Compet.", Casual = "Casual" }
local POLL = 30
-- The Maps tab's map button's share of its row (the stage picker has the rest).
local MAP_SHARE = 0.4

-- The picks that stay for the session, across rebuilds: the section and whether the Friends view is on.
local remembered = { section = LeaderboardRules.SECTIONS[1], friends = false }

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local piece = Instance.new("Part")
	piece.Name = name
	piece.Anchored = true
	piece.Size = size
	piece.CFrame = cframe
	piece.Color = color
	piece.Material = material
	piece.TopSurface = Enum.SurfaceType.Smooth
	piece.BottomSurface = Enum.SurfaceType.Smooth
	piece.Parent = parent
	return piece
end

return function(marker: Instance): () -> ()
	if not marker:IsA("BasePart") then
		warn(`[LeaderboardBoard] {marker:GetFullName()} is not a part`)
		return function() end
	end
	local player = Players.LocalPlayer
	local size, origin = marker.Size, marker.CFrame

	-- The board fills the marker (which sits LIFT studs above the floor); the posts stand outside its sides down to
	-- the floor, and the trim covers the posts' tops, wider and deeper than both so no faces meet in a plane.
	local model = Instance.new("Model")
	model.Name = "LeaderboardBoardModel"
	local face = part(model, "Board", size, origin, Ui.WORLD.WoodLight, Enum.Material.Wood)
	local postHeight = size.Y + LIFT + TRIM / 2
	for _, side in { -1, 1 } do
		local x = side * (size.X / 2 + POST / 2)
		local y = size.Y / 2 + TRIM / 2 - postHeight / 2
		part(
			model,
			"Post",
			Vector3.new(POST, postHeight, size.Z + 0.2),
			origin * CFrame.new(x, y, 0),
			Ui.WORLD.Wood,
			Enum.Material.Wood
		)
	end
	part(
		model,
		"Trim",
		Vector3.new(size.X + 2 * POST + 0.4, TRIM, size.Z + 0.4),
		origin * CFrame.new(0, size.Y / 2 + TRIM / 2, 0),
		Ui.WORLD.Brass,
		Enum.Material.Metal
	)
	model.Parent = marker

	local gui = Instance.new("SurfaceGui")
	gui.Name = "LeaderboardBoard"
	gui.Adornee = face
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS_PER_STUD
	gui.MaxDistance = MAX_DISTANCE
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local width, height = size.X * PIXELS_PER_STUD, size.Y * PIXELS_PER_STUD
	local rowWidth = width - 2 * Ui.PAD

	-- The title row: the section switch on the left, the view switch on the right, the title between.
	local titleRow = Instance.new("Frame")
	titleRow.Name = "TitleRow"
	titleRow.BackgroundTransparency = 1
	titleRow.Position = UDim2.fromOffset(Ui.PAD, Ui.PAD)
	titleRow.Size = UDim2.fromOffset(rowWidth, TAB_HEIGHT)
	titleRow.Parent = gui
	local sectionButtons: { [string]: TextButton } = {}
	local viewButtons: { [string]: TextButton } = {}
	local function switch(name: string, text: string, x: number, each: number, icon: string?): TextButton
		local button = Ui.button(titleRow, name, text, "Small")
		button.TextSize = SWITCH_TEXT
		button.Position = UDim2.fromOffset(x, 0)
		button.Size = UDim2.fromOffset(each, TAB_HEIGHT)
		if icon then
			local mark = Icons.make(button, icon :: any, SWITCH_ICON)
			-- The button's padding is 6 each side: the icon sits in the left one, the text right of it.
			mark.Position = UDim2.new(0, SWITCH_ICON / 2 - 2, 0.5, 0)
			local padding = button:FindFirstChildOfClass("UIPadding")
			if padding then
				padding.PaddingLeft = UDim.new(0, SWITCH_ICON + 4)
			end
		end
		return button
	end
	for i, section in LeaderboardRules.SECTIONS do
		local x = Ui.PAD + (i - 1) * (SECTION_WIDTH + Ui.GAP)
		sectionButtons[section] = switch(section, SECTION_TEXT[section] or section, x, SECTION_WIDTH, section)
	end
	for i, view in VIEWS do
		local x = rowWidth - Ui.PAD - (#VIEWS - i + 1) * VIEW_WIDTH - (#VIEWS - i) * Ui.GAP
		viewButtons[view] = switch(view, view, x, VIEW_WIDTH)
	end
	local titleLeft = Ui.PAD + #LeaderboardRules.SECTIONS * (SECTION_WIDTH + Ui.GAP)
	local titleRight = rowWidth - Ui.PAD - #VIEWS * (VIEW_WIDTH + Ui.GAP)
	local title = Ui.label(titleRow, "Title", "LEADERBOARDS", "Heading")
	title.Position = UDim2.fromOffset(titleLeft, 0)
	title.Size = UDim2.fromOffset(titleRight - titleLeft, TAB_HEIGHT)
	title.TextScaled = true
	title.TextWrapped = false
	title.TextColor3 = COLOR.Brass
	local titleLimit = Instance.new("UITextSizeConstraint")
	titleLimit.MaxTextSize = Ui.TEXT.Heading
	titleLimit.Parent = title

	local tabTop = Ui.PAD + TAB_HEIGHT + Ui.GAP
	local categoryRow = titleRow:Clone()
	categoryRow:ClearAllChildren()
	categoryRow.Name = "Categories"
	categoryRow.Position = UDim2.fromOffset(Ui.PAD, tabTop)
	categoryRow.Parent = gui
	local boardRow = categoryRow:Clone()
	boardRow.Name = "Boards"
	boardRow.Position = UDim2.fromOffset(Ui.PAD, tabTop + TAB_HEIGHT + Ui.GAP)
	boardRow.Parent = gui
	-- The Maps tab's stat tabs, under its map and stage row.
	local statRow = categoryRow:Clone()
	statRow.Name = "MapBoards"
	statRow.Position = UDim2.fromOffset(Ui.PAD, tabTop + 2 * (TAB_HEIGHT + Ui.GAP))
	statRow.Parent = gui
	local listY = tabTop + 2 * (TAB_HEIGHT + Ui.GAP)
	local mapListY = listY + TAB_HEIGHT + Ui.GAP

	type Row = { frame: Frame, rank: TextLabel, name: TextLabel, value: TextLabel, friend: Frame }
	local function makeRow(name: string): Row
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.Size = UDim2.fromOffset(rowWidth, ROW_HEIGHT - 2)
		Ui.fill(frame, COLOR.WoodDark)
		frame.BorderSizePixel = 0
		frame.Parent = gui
		local rank = Ui.label(frame, "Rank", "", "Small")
		rank.Size = UDim2.new(0, RANK_WIDTH, 1, 0)
		rank.TextXAlignment = Enum.TextXAlignment.Right
		local friend = Icons.make(frame, "Player", FRIEND_ICON)
		friend.Position = UDim2.new(0, RANK_WIDTH + Ui.PAD + FRIEND_ICON / 2, 0.5, 0)
		local label = Ui.label(frame, "Name", "", "Small")
		label.Position = UDim2.fromOffset(RANK_WIDTH + Ui.PAD + FRIEND_ICON + 4, 0)
		label.Size = UDim2.new(1, -RANK_WIDTH - VALUE_WIDTH - 2 * Ui.PAD - FRIEND_ICON - 4, 1, 0)
		label.TextXAlignment = Enum.TextXAlignment.Left
		local value = Ui.label(frame, "Value", "", "Small")
		value.AnchorPoint = Vector2.new(1, 0)
		value.Position = UDim2.new(1, -Ui.PAD, 0, 0)
		value.Size = UDim2.new(0, VALUE_WIDTH, 1, 0)
		value.TextXAlignment = Enum.TextXAlignment.Right
		return { frame = frame, rank = rank, name = label, value = value, friend = friend }
	end
	local rows: { Row } = {}
	for i = 1, Config.LEADERBOARD.size do
		local row = makeRow(`Row{i}`)
		row.frame.BackgroundTransparency = if i % 2 == 0 then 0.6 else 0.8
		rows[i] = row
	end
	-- Your best, under the list when you're not in it.
	local pinned = makeRow("Pinned")
	Ui.fill(pinned.frame, COLOR.Brass)
	pinned.frame.BackgroundTransparency = 0.6
	local empty = Ui.label(gui, "Empty", "", "Body")
	empty.Size = UDim2.fromOffset(width, 40)
	-- In Casual, the Challenges tab's way to its Competitive boards.
	local toCompetitive = Ui.button(gui, "ToCompetitive", "Show Competitive", "Small")
	toCompetitive.AnchorPoint = Vector2.new(0.5, 0)
	toCompetitive.Size = UDim2.fromOffset(160, TAB_HEIGHT)
	Ui.paint(toCompetitive, COLOR.Good)
	local footer = Ui.label(gui, "Footer", "", "Small")
	footer.Position = UDim2.fromOffset(0, height - 18 - Ui.PAD / 2)
	footer.Size = UDim2.fromOffset(width, 18)
	footer.TextColor3 = COLOR.Brass

	local category = Config.LEADERBOARD_CATEGORIES[1]
	local picked: { [string]: string } = {}
	local folder: Instance? = nil
	local categoryButtons: { [string]: TextButton } = {}
	local boardButtons: { TextButton } = {}
	-- The Maps tab's picks: the campaign map (by index), the stage and the board.
	local campaign = MapRules.campaign()
	local mapIndex = 1
	local stage = Config.DEFAULT_STAGE
	local mapBoard = Config.MAP_BOARDS[1]
	local remote = Remotes.get("RequestMapBoard")
	local challengeRemote = Remotes.get("RequestChallengeBoard")
	local friendRemote = Remotes.get("RequestFriendBests")
	-- The Challenges tab's pick (CHALLENGE_TABS).
	local challengeTab = CHALLENGE_TABS[1]
	-- The friends this client sees online (sent with each RequestFriendBests), the server's answers by board key,
	-- the friends it read, and the key last asked about.
	local online: { number } = {}
	local friendRows: { [string]: { entries: { LeaderboardRules.Entry }, loading: boolean } } = {}
	local friendIds: { [number]: boolean } = {}
	local askedKey: string? = nil
	-- Whether the category is the Challenges' (Solo and Team boards per kind).
	local function teamTabs(): boolean
		return category == CHALLENGES
	end
	-- The Challenges tab in Casual: no board, a note and a switch instead.
	local function challengeCasual(): boolean
		return category == CHALLENGES and remembered.section ~= "Competitive"
	end

	local function current(): LeaderboardRules.Board?
		local boards = LeaderboardRules.inCategory(category)
		return LeaderboardRules.get(picked[category] or "") or boards[1]
	end

	-- The shown board's key (its folder attribute and bests key), or nil (no campaign maps, a Challenge in Casual).
	local function shownKey(): string?
		local section = remembered.section
		if category == MAPS then
			local info = campaign[mapIndex]
			return if info
				then LeaderboardRules.sectionKey(LeaderboardRules.mapKey(info.id, stage, mapBoard.id), section)
				else nil
		elseif category == CHALLENGES then
			local kind: Types.ChallengeKind = challengeTab.kind
			return if challengeCasual()
				then nil
				else ChallengeRules.boardKey(
					kind,
					(ChallengeRules.period(kind, workspace:GetServerTimeNow())),
					challengeTab.team
				)
		end
		local board = current()
		return if board then LeaderboardRules.boardKey(board, section) else nil
	end

	-- Asks the server to read the shown on-demand board, and for its numbers for you and your friends.
	local function ask()
		local info = campaign[mapIndex]
		if category == MAPS and info then
			remote:FireServer(info.id, stage, mapBoard.id, remembered.section)
		elseif category == CHALLENGES and not challengeCasual() then
			challengeRemote:FireServer(challengeTab.kind, challengeTab.team)
		end
		local key = shownKey()
		askedKey = key
		if key then
			friendRemote:FireServer(key, online)
		end
	end

	-- `value` as the shown board writes it.
	local function format(value: number): string
		if category == MAPS then
			return LeaderboardRules.formatMap(mapBoard, value)
		end
		return LeaderboardRules.format(value)
	end

	local function paintRow(row: Row, rank: string, entry: LeaderboardRules.Entry)
		local you = entry.userId == player.UserId
		local friend = not you and friendIds[entry.userId] == true
		row.rank.Text = rank
		row.name.Text = entry.name
		row.value.Text = format(entry.value)
		row.friend.Visible = friend
		local color = if you then COLOR.Coin elseif friend then FRIEND else COLOR.Cream
		for _, label in { row.rank, row.name, row.value } do
			label.TextColor3 = color
		end
	end

	local function refresh()
		for name, button in categoryButtons do
			Ui.select(button, name == category)
		end
		for section, button in sectionButtons do
			local on = section == remembered.section
			Ui.select(button, on)
		end
		for view, button in viewButtons do
			local on = (view == "Friends") == remembered.friends
			Ui.select(button, on)
		end
		local board = if category == MAPS or teamTabs() then nil else current()
		for _, button in boardButtons do
			-- The map and stage are picks, not tabs: always blue, never rimmed.
			local pick = category == MAPS and (button.Name == "Map" or button.Name == "Stage")
			local on = if category == MAPS
				then button.Name == mapBoard.id
				elseif teamTabs() then button.Name == challengeTab.id
				else board ~= nil and button.Name == board.id
			Ui.select(button, on and not pick)
			if pick then
				Ui.paint(button, COLOR.Blue)
			end
		end

		local key = shownKey()
		if key ~= askedKey then
			ask()
		end
		local friendly = if key then friendRows[key] else nil
		-- Every friend row of this board, best first (ties by id, as the stores sort), and the top ones shown.
		local lowest = category == MAPS and mapBoard.lowest == true
		local ranked: { LeaderboardRules.Entry } = if friendly then table.clone(friendly.entries) else {}
		table.sort(ranked, function(a: LeaderboardRules.Entry, b: LeaderboardRules.Entry): boolean
			if a.value ~= b.value then
				return if lowest then a.value < b.value else a.value > b.value
			end
			return a.userId < b.userId
		end)
		local entries: { LeaderboardRules.Entry } = if remembered.friends
			then { table.unpack(ranked, 1, math.min(#ranked, Config.LEADERBOARD.size)) }
			elseif key and folder then LeaderboardRules.decode(folder:GetAttribute(key))
			else {}
		local top = if category == MAPS then mapListY else listY
		local shownYou = false
		for i, row in rows do
			local entry = entries[i]
			row.frame.Visible = entry ~= nil
			row.frame.Position = UDim2.fromOffset(Ui.PAD, top + (i - 1) * ROW_HEIGHT)
			if entry then
				paintRow(row, `{i}.`, entry)
				shownYou = shownYou or entry.userId == player.UserId
			end
		end
		-- Your best under the list: ranked among your friends in the Friends view; the global rank isn't known.
		local yours: LeaderboardRules.Entry? = nil
		local yourRank = 0
		for i, entry in ranked do
			if entry.userId == player.UserId then
				yours, yourRank = entry, i
			end
		end
		pinned.frame.Visible = yours ~= nil and not shownYou
		if yours and not shownYou then
			pinned.frame.Position = UDim2.fromOffset(Ui.PAD, top + #entries * ROW_HEIGHT + 4)
			paintRow(pinned, if remembered.friends then `{yourRank}.` else "-", yours)
		end

		local casualChallenge = challengeCasual()
		empty.Visible = #entries == 0
		empty.Position = UDim2.fromOffset(0, top)
		toCompetitive.Visible = casualChallenge
		toCompetitive.Position = UDim2.fromOffset(width / 2, top + 44)
		empty.Text = if casualChallenge
			then "Challenges are Competitive only"
			elseif category == MAPS and #campaign == 0 then "No maps yet"
			elseif remembered.friends and friendly and friendly.loading then "Reading your friends' bests…"
			elseif remembered.friends and not friendly then "Loading…"
			elseif remembered.friends then "No one you know on this board yet"
			elseif category == CHALLENGES then `No scores {if challengeTab.kind == "Daily"
				then "today"
				else "this week"} yet. Play the {ChallengeRules.title(challengeTab.kind)}!`
			elseif category == MAPS then "No entries yet. Clear this map to get on the board!"
			else "No entries yet. Play a match to get on the board!"
		local runs = if board and board.allRuns
			then "All runs"
			elseif category == CHALLENGES then "Competitive runs only"
			else `{remembered.section} runs only`
		footer.Text = if remembered.friends
			then `You and up to {Config.LEADERBOARD.friends} friends · {runs}`
			else `{runs} · updates every {Config.LEADERBOARD.refresh // 60} minutes`
	end

	-- The picked category's board tabs.
	local layoutBoards: () -> ()
	function layoutBoards()
		for _, button in boardButtons do
			button:Destroy()
		end
		table.clear(boardButtons)
		if category == MAPS then
			-- The map (tap for the next) and the stage (- and +) on one row, the boards on the next.
			local mapWidth = math.floor(rowWidth * MAP_SHARE)
			local info = campaign[mapIndex]
			local mapButton = Ui.button(boardRow, "Map", if info then info.title else "-", "Small")
			mapButton.Position = UDim2.fromOffset(Ui.PAD, 0)
			mapButton.Size = UDim2.fromOffset(mapWidth, TAB_HEIGHT)
			mapButton.Activated:Connect(function()
				if #campaign > 1 then
					mapIndex = mapIndex % #campaign + 1
					layoutBoards()
				end
			end)
			table.insert(boardButtons, mapButton)
			local rest = rowWidth - mapWidth - Ui.GAP
			local steps: { { name: string, text: string, change: number } } = {
				{ name = "StageDown", text = "-", change = -1 },
				{ name = "Stage", text = `Stage {stage}`, change = 0 },
				{ name = "StageUp", text = "+", change = 1 },
			}
			local stepWidth = TAB_HEIGHT * 1.5
			-- Lined up with the stat tabs below (Ui.placeInRow's padding).
			local x = Ui.PAD + mapWidth + Ui.GAP
			for _, step in steps do
				local name, text, change = step.name, step.text, step.change
				local each = if change == 0 then rest - 2 * Ui.PAD - 2 * (stepWidth + Ui.GAP) else stepWidth
				local button = Ui.button(boardRow, name, text, "Small")
				button.Position = UDim2.fromOffset(x, 0)
				button.Size = UDim2.fromOffset(each, TAB_HEIGHT)
				x += each + Ui.GAP
				button.Activated:Connect(function()
					local wanted = math.clamp(stage + change, 1, #Config.STAGES)
					if wanted ~= stage then
						stage = wanted
						layoutBoards()
					end
				end)
				table.insert(boardButtons, button)
			end
			for i, board in Config.MAP_BOARDS do
				local button = Ui.button(statRow, board.id, board.name, "Small")
				Ui.placeInRow(button, rowWidth, i, #Config.MAP_BOARDS, 0, TAB_HEIGHT)
				button.Activated:Connect(function()
					mapBoard = board
					refresh()
				end)
				table.insert(boardButtons, button)
			end
			refresh()
			return
		end
		if teamTabs() then
			-- Today's Daily and this week's Weekly score boards, solo and team.
			for i, tab in CHALLENGE_TABS do
				local button = Ui.button(boardRow, tab.id, tab.name, "Small")
				Ui.placeInRow(button, rowWidth, i, #CHALLENGE_TABS, 0, TAB_HEIGHT)
				button.Activated:Connect(function()
					challengeTab = tab
					refresh()
				end)
				table.insert(boardButtons, button)
			end
			refresh()
			return
		end
		local boards = LeaderboardRules.inCategory(category)
		for i, board in boards do
			local button = Ui.button(boardRow, board.id, board.name, "Small")
			Ui.placeInRow(button, rowWidth, i, #boards, 0, TAB_HEIGHT)
			button.Activated:Connect(function()
				picked[category] = board.id
				refresh()
			end)
			table.insert(boardButtons, button)
		end
		refresh()
	end

	-- The category tabs share their row by their names' lengths (plus CATEGORY_ROOM letters each), so a long name
	-- such as "Challenges" isn't cut short.
	local categories = Config.LEADERBOARD_CATEGORIES
	local letters = 0
	for _, name in categories do
		letters += #name + CATEGORY_ROOM
	end
	local free = rowWidth - 2 * Ui.PAD - (#categories - 1) * Ui.GAP
	local x = Ui.PAD
	for _, name in categories do
		local button = Ui.button(categoryRow, name, name, "Body")
		local each = free * (#name + CATEGORY_ROOM) / letters
		button.Position = UDim2.fromOffset(x, 0)
		button.Size = UDim2.fromOffset(each, TAB_HEIGHT)
		x += each + Ui.GAP
		button.Activated:Connect(function()
			category = name
			layoutBoards()
		end)
		categoryButtons[name] = button
	end
	for section, button in sectionButtons do
		button.Activated:Connect(function()
			remembered.section = section
			refresh()
		end)
	end
	for view, button in viewButtons do
		button.Activated:Connect(function()
			remembered.friends = view == "Friends"
			refresh()
		end)
	end
	toCompetitive.Activated:Connect(function()
		remembered.section = "Competitive"
		refresh()
	end)
	local answered = friendRemote.OnClientEvent:Connect(
		function(key: unknown, text: unknown, ids: unknown, loading: unknown)
			if type(key) ~= "string" then
				return
			end
			friendRows[key] = { entries = LeaderboardRules.decode(text), loading = loading == true }
			if type(ids) == "table" then
				for _, id in ids :: { any } do
					if type(id) == "number" then
						friendIds[id] = true
					end
				end
			end
			refresh()
		end
	)
	layoutBoards()
	gui.Parent = player:WaitForChild("PlayerGui")

	local connection: RBXScriptConnection? = nil
	local alive = true
	task.spawn(function()
		local found = ReplicatedStorage:WaitForChild(LeaderboardRules.FOLDER)
		if not alive then
			return
		end
		folder = found
		connection = found.AttributeChanged:Connect(refresh)
		refresh()
	end)
	-- The friends Roblox says are online go first in the Friends view (the server reads at most
	-- Config.LEADERBOARD.friends).
	task.spawn(function()
		local ok, list = pcall(function()
			return player:GetFriendsOnlineAsync(Config.LEADERBOARD.friends)
		end)
		if ok and alive then
			for _, item in list do
				local id = (item :: any).VisitorId
				if type(id) == "number" then
					table.insert(online, id)
				end
			end
			ask()
		end
	end)
	-- A shown board is asked about again now and then (the server reads it at most once per refresh).
	task.spawn(function()
		while alive do
			task.wait(POLL)
			if alive and gui.Enabled then
				ask()
			end
		end
	end)

	return function()
		alive = false
		answered:Disconnect()
		if connection then
			connection:Disconnect()
		end
		gui:Destroy()
		model:Destroy()
	end
end
