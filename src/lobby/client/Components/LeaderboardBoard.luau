--!strict
-- A lobby leaderboard board, built by the client in its marker volume (front, -Z, toward players): a wooden board
-- on two posts under a brass trim, with a SurfaceGui (in PlayerGui, so its buttons take clicks and taps). Tabs for
-- the categories (Config.LEADERBOARD_CATEGORIES), then for the boards in the picked one, then the picked board's
-- top entries (LeaderboardRules, read from the attributes on ReplicatedStorage's LeaderboardRules.FOLDER), your
-- own row in gold. The "Maps" category instead picks a campaign map (tap it for the next), a stage (- and +) and a
-- Config.MAP_BOARDS board on two rows, asks the server to read it (RequestMapBoard, again every MAP_POLL seconds
-- while shown) and shows its attribute (LeaderboardRules.mapKey). The "Weekly" category shows this week's Weekly
-- Challenge board, Solo or Team (RequestChallengeBoard the same way; ChallengeRules.boardKey), scores; the "Endless"
-- category the Endless boards the same way (RequestEndlessBoard; EndlessRules.boardKey), waves cleared.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ChallengeRules = require(ReplicatedStorage.Shared.ChallengeRules)
local Config = require(ReplicatedStorage.Shared.Config)
local EndlessRules = require(ReplicatedStorage.Shared.EndlessRules)
local LeaderboardRules = require(ReplicatedStorage.Shared.LeaderboardRules)
local MapRules = require(ReplicatedStorage.Shared.MapRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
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
local MAPS = "Maps"
local WEEKLY = "Weekly"
local ENDLESS = "Endless"
local WEEKLY_TABS = { { id = "Solo", team = false }, { id = "Team", team = true } }
local MAP_POLL = 30
-- The Maps tab's map button's share of its row (the stage picker has the rest).
local MAP_SHARE = 0.4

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
	local face = part(model, "Board", size, origin, COLOR.WoodLight, Enum.Material.Wood)
	local postHeight = size.Y + LIFT + TRIM / 2
	for _, side in { -1, 1 } do
		local x = side * (size.X / 2 + POST / 2)
		local y = size.Y / 2 + TRIM / 2 - postHeight / 2
		part(
			model,
			"Post",
			Vector3.new(POST, postHeight, size.Z + 0.2),
			origin * CFrame.new(x, y, 0),
			COLOR.Wood,
			Enum.Material.Wood
		)
	end
	part(
		model,
		"Trim",
		Vector3.new(size.X + 2 * POST + 0.4, TRIM, size.Z + 0.4),
		origin * CFrame.new(0, size.Y / 2 + TRIM / 2, 0),
		COLOR.Brass,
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

	local title = Ui.label(gui, "Title", "LEADERBOARDS", "Title")
	title.Position = UDim2.fromOffset(0, Ui.PAD)
	title.Size = UDim2.fromOffset(width, 30)
	title.TextColor3 = COLOR.Brass

	local categoryRow = Instance.new("Frame")
	categoryRow.Name = "Categories"
	categoryRow.BackgroundTransparency = 1
	categoryRow.Position = UDim2.fromOffset(Ui.PAD, 30 + 2 * Ui.PAD)
	categoryRow.Size = UDim2.fromOffset(width - 2 * Ui.PAD, TAB_HEIGHT)
	categoryRow.Parent = gui
	local boardRow = categoryRow:Clone()
	boardRow.Name = "Boards"
	boardRow.Position = UDim2.fromOffset(Ui.PAD, 30 + 2 * Ui.PAD + TAB_HEIGHT + Ui.GAP)
	boardRow.Parent = gui
	-- The Maps tab's stat tabs, under its map and stage row.
	local statRow = categoryRow:Clone()
	statRow.Name = "MapBoards"
	statRow.Position = UDim2.fromOffset(Ui.PAD, 30 + 2 * Ui.PAD + 2 * (TAB_HEIGHT + Ui.GAP))
	statRow.Parent = gui
	local listY = 30 + 2 * Ui.PAD + 2 * (TAB_HEIGHT + Ui.GAP) + Ui.GAP
	local mapListY = listY + TAB_HEIGHT + Ui.GAP

	type Row = { frame: Frame, rank: TextLabel, name: TextLabel, value: TextLabel }
	local rows: { Row } = {}
	for i = 1, Config.LEADERBOARD.size do
		local frame = Instance.new("Frame")
		frame.Name = `Row{i}`
		frame.Position = UDim2.fromOffset(Ui.PAD, listY + (i - 1) * ROW_HEIGHT)
		frame.Size = UDim2.fromOffset(width - 2 * Ui.PAD, ROW_HEIGHT - 2)
		frame.BackgroundColor3 = COLOR.WoodDark
		frame.BackgroundTransparency = if i % 2 == 0 then 0.6 else 0.8
		frame.BorderSizePixel = 0
		frame.Parent = gui
		local rank = Ui.label(frame, "Rank", `{i}.`, "Small")
		rank.Size = UDim2.new(0, RANK_WIDTH, 1, 0)
		rank.TextXAlignment = Enum.TextXAlignment.Right
		local name = Ui.label(frame, "Name", "", "Small")
		name.Position = UDim2.fromOffset(RANK_WIDTH + Ui.PAD, 0)
		name.Size = UDim2.new(1, -RANK_WIDTH - VALUE_WIDTH - 2 * Ui.PAD, 1, 0)
		name.TextXAlignment = Enum.TextXAlignment.Left
		local value = Ui.label(frame, "Value", "", "Small")
		value.AnchorPoint = Vector2.new(1, 0)
		value.Position = UDim2.new(1, -Ui.PAD, 0, 0)
		value.Size = UDim2.new(0, VALUE_WIDTH, 1, 0)
		value.TextXAlignment = Enum.TextXAlignment.Right
		rows[i] = { frame = frame, rank = rank, name = name, value = value }
	end
	local empty = Ui.label(gui, "Empty", "No entries yet. Play a match to get on the board!", "Body")
	empty.Position = UDim2.fromOffset(0, listY)
	empty.Size = UDim2.fromOffset(width, 40)
	local footer = Ui.label(gui, "Footer", `Updates every {Config.LEADERBOARD.refresh // 60} minutes`, "Small")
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
	local weeklyRemote = Remotes.get("RequestChallengeBoard")
	local endlessRemote = Remotes.get("RequestEndlessBoard")
	-- The Weekly and Endless tabs' pick: the team board, else solo.
	local weeklyTeam = false
	-- Whether the category is one with Solo and Team boards (Weekly, Endless).
	local function teamTabs(): boolean
		return category == WEEKLY or category == ENDLESS
	end

	-- The Maps tab's shown key (nil off it or with no campaign maps), and asks the server to read it.
	local function mapKey(): string?
		local info = campaign[mapIndex]
		if category ~= MAPS or not info then
			return nil
		end
		return LeaderboardRules.mapKey(info.id, stage, mapBoard.id)
	end
	local function askMap()
		local info = campaign[mapIndex]
		if category == MAPS and info then
			remote:FireServer(info.id, stage, mapBoard.id)
		elseif category == WEEKLY then
			weeklyRemote:FireServer(weeklyTeam)
		elseif category == ENDLESS then
			endlessRemote:FireServer(weeklyTeam)
		end
	end
	-- The Weekly tab's shown key: this week's board (nil off the tab).
	local function weeklyKey(): string?
		if category == ENDLESS then
			return EndlessRules.boardKey(weeklyTeam)
		elseif category ~= WEEKLY then
			return nil
		end
		return ChallengeRules.boardKey(ChallengeRules.week(workspace:GetServerTimeNow()), weeklyTeam)
	end

	local function current(): LeaderboardRules.Board?
		local boards = LeaderboardRules.inCategory(category)
		return LeaderboardRules.get(picked[category] or "") or boards[1]
	end

	local function refresh()
		for name, button in categoryButtons do
			Ui.highlight(button, name == category)
			Ui.paint(button, if name == category then COLOR.Good else COLOR.WoodLight)
		end
		local board = if category == MAPS or teamTabs() then nil else current()
		local key = mapKey() or weeklyKey()
		for _, button in boardButtons do
			-- The map and stage are picks, not tabs: always blue, never rimmed.
			local pick = category == MAPS and (button.Name == "Map" or button.Name == "Stage")
			local on = if category == MAPS
				then button.Name == mapBoard.id
				elseif teamTabs() then button.Name == (if weeklyTeam then "Team" else "Solo")
				else board ~= nil and button.Name == board.id
			Ui.highlight(button, on)
			Ui.paint(button, if pick then COLOR.Blue elseif on then COLOR.Good else COLOR.WoodLight)
		end
		local shown = key or (board and board.id)
		local entries = if shown and folder then LeaderboardRules.decode(folder:GetAttribute(shown)) else {}
		local top = if category == MAPS then mapListY else listY
		for i, row in rows do
			local entry = entries[i]
			row.frame.Visible = entry ~= nil
			row.frame.Position = UDim2.fromOffset(Ui.PAD, top + (i - 1) * ROW_HEIGHT)
			if entry then
				local you = entry.userId == player.UserId
				row.name.Text = entry.name
				row.value.Text = if category == MAPS
					then LeaderboardRules.formatMap(mapBoard, entry.value)
					elseif category == ENDLESS then `{LeaderboardRules.format(entry.value)} waves`
					else LeaderboardRules.format(entry.value)
				for _, label in { row.rank, row.name, row.value } do
					label.TextColor3 = if you then COLOR.Coin else COLOR.Cream
				end
			end
		end
		empty.Visible = #entries == 0
		empty.Position = UDim2.fromOffset(0, top)
		empty.Text = if category == MAPS and #campaign == 0
			then "No maps yet"
			elseif category == WEEKLY then "No scores this week yet. Play the Weekly Challenge!"
			elseif category == ENDLESS then "No runs yet. Play Endless!"
			elseif key then "No entries yet. Clear this map to get on the board!"
			else "No entries yet. Play a match to get on the board!"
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
			local rowWidth = width - 2 * Ui.PAD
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
					askMap()
					refresh()
				end)
				table.insert(boardButtons, button)
			end
			askMap()
			refresh()
			return
		end
		if teamTabs() then
			-- This week's score boards or the Endless boards, solo and team.
			for i, tab in WEEKLY_TABS do
				local button = Ui.button(boardRow, tab.id, tab.id, "Small")
				Ui.placeInRow(button, width - 2 * Ui.PAD, i, #WEEKLY_TABS, 0, TAB_HEIGHT)
				button.Activated:Connect(function()
					weeklyTeam = tab.team
					askMap()
					refresh()
				end)
				table.insert(boardButtons, button)
			end
			askMap()
			refresh()
			return
		end
		local boards = LeaderboardRules.inCategory(category)
		for i, board in boards do
			local button = Ui.button(boardRow, board.id, board.name, "Small")
			Ui.placeInRow(button, width - 2 * Ui.PAD, i, #boards, 0, TAB_HEIGHT)
			button.Activated:Connect(function()
				picked[category] = board.id
				refresh()
			end)
			table.insert(boardButtons, button)
		end
		refresh()
	end

	local categories = Config.LEADERBOARD_CATEGORIES
	for i, name in categories do
		local button = Ui.button(categoryRow, name, name, "Body")
		Ui.placeInRow(button, width - 2 * Ui.PAD, i, #categories, 0, TAB_HEIGHT)
		button.Activated:Connect(function()
			category = name
			layoutBoards()
		end)
		categoryButtons[name] = button
	end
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
	-- A shown map board is read again now and then (the server reads it at most once per refresh).
	task.spawn(function()
		while alive do
			task.wait(MAP_POLL)
			if alive and gui.Enabled then
				askMap()
			end
		end
	end)

	return function()
		alive = false
		if connection then
			connection:Disconnect()
		end
		gui:Destroy()
		model:Destroy()
	end
end
