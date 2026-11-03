--!strict
-- A lobby leaderboard board, built by the client in its marker volume (front, -Z, toward players): a wooden board
-- on two posts under a brass trim, with a SurfaceGui (in PlayerGui, so its buttons take clicks and taps). Tabs for
-- the categories (Config.LEADERBOARD_CATEGORIES), then for the boards in the picked one, then the picked board's
-- top entries (LeaderboardRules, read from the attributes on ReplicatedStorage's LeaderboardRules.FOLDER), your
-- own row in gold.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local LeaderboardRules = require(ReplicatedStorage.Shared.LeaderboardRules)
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
	local listY = 30 + 2 * Ui.PAD + 2 * (TAB_HEIGHT + Ui.GAP) + Ui.GAP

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

	local function current(): LeaderboardRules.Board?
		local boards = LeaderboardRules.inCategory(category)
		return LeaderboardRules.get(picked[category] or "") or boards[1]
	end

	local function refresh()
		for name, button in categoryButtons do
			Ui.highlight(button, name == category)
			Ui.paint(button, if name == category then COLOR.Good else COLOR.WoodLight)
		end
		local board = current()
		for _, button in boardButtons do
			local on = board ~= nil and button.Name == board.id
			Ui.highlight(button, on)
			Ui.paint(button, if on then COLOR.Good else COLOR.WoodLight)
		end
		local entries = if board and folder then LeaderboardRules.decode(folder:GetAttribute(board.id)) else {}
		for i, row in rows do
			local entry = entries[i]
			row.frame.Visible = entry ~= nil
			if entry then
				local you = entry.userId == player.UserId
				row.name.Text = entry.name
				row.value.Text = LeaderboardRules.format(entry.value)
				for _, label in { row.rank, row.name, row.value } do
					label.TextColor3 = if you then COLOR.Coin else COLOR.Cream
				end
			end
		end
		empty.Visible = #entries == 0
	end

	-- The picked category's board tabs.
	local function layoutBoards()
		for _, button in boardButtons do
			button:Destroy()
		end
		table.clear(boardButtons)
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

	return function()
		alive = false
		if connection then
			connection:Disconnect()
		end
		gui:Destroy()
		model:Destroy()
	end
end
