--!strict
-- A bot that plays the tutorial match through, timing each step (Studio: Workspace TestTutorial on, Play, then
-- paste into MCP execute_luau on the Client right away). It acts as a player would, through the remotes and the
-- character's own walking (hum:Move along a path; the server snaps teleports back): walks to each spot, places on
-- the step's tile, buys at the stall, readies, attacks the nearest enemy in reach, picks the glyph's perk card,
-- upgrades, sells, patches, sidesteps the troll's log. THINK seconds pass before each step's first action (a new
-- player's look at the cue; 0 for the floor). It runs in the background: poll the LocalPlayer's TutorialRun
-- attribute (progress, then the timing table; also printed).
local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)
local TutorialBeats = require(ReplicatedStorage.Shared.TutorialBeats)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

local THINK = 1.5
-- Studs within which the bot swings at an enemy, and seconds between swings.
local REACH, SWING = 11, 0.4
local GIVE_UP = 25 * 60

local player = Players.LocalPlayer
local ATTR = TutorialRules.ATTR
local remotes = ReplicatedStorage:WaitForChild("Remotes")

local function fire(name: string, ...: any)
	(remotes:FindFirstChild(name) :: RemoteEvent):FireServer(...)
end

-- The LocalPlayer's TutorialRunStop attribute (true) stops the bot.
local function step(): string?
	if player:GetAttribute("TutorialRunStop") then
		return "Stopped"
	end
	return player:GetAttribute(ATTR.Step) :: string?
end

local function root(): BasePart?
	local character = player.Character
	return if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

local function spot(name: string): Vector3?
	for _, part in CollectionService:GetTagged(TutorialRules.SPOT_TAG) do
		if part:GetAttribute(TutorialRules.SPOT_ATTR) == name and part:IsA("BasePart") then
			return part.Position
		end
	end
	return nil
end

local function flat(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- Walks toward `goal` until within `within` studs (flat), the step changes, or `most` seconds pass.
local function walkTo(goal: Vector3, within: number, most: number?)
	local id = step()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local here = root()
	if not humanoid or not here then
		return
	end
	local points = { goal }
	local path = PathfindingService:CreatePath({ AgentRadius = 1.5, AgentCanJump = true, WaypointSpacing = 6 })
	local ok = pcall(function()
		path:ComputeAsync(here.Position, goal)
	end)
	if ok and path.Status == Enum.PathStatus.Success then
		points = {}
		for _, waypoint in path:GetWaypoints() do
			table.insert(points, waypoint.Position)
		end
		table.insert(points, goal)
	end
	local index, started, lastMove, lastAt = 1, os.clock(), here.Position, os.clock()
	local connection = RunService.RenderStepped:Connect(function()
		local at = root()
		if not at then
			return
		end
		while index < #points and flat(points[index], at.Position) < 2 do
			index += 1
		end
		local offset = points[index] - at.Position
		local dir = Vector3.new(offset.X, 0, offset.Z)
		if dir.Magnitude > 0.1 then
			humanoid:Move(dir.Unit, false)
		end
		if points[index].Y > at.Position.Y + 1.5 and dir.Magnitude < 6 then
			humanoid.Jump = true
		end
		if os.clock() - lastAt > 0.6 then
			if (at.Position - lastMove).Magnitude < 1 then
				humanoid.Jump = true
			end
			lastMove, lastAt = at.Position, os.clock()
		end
	end)
	while step() == id and os.clock() - started < (most or 30) do
		local at = root()
		if at and flat(at.Position, goal) <= within then
			break
		end
		task.wait(0.1)
	end
	connection:Disconnect()
	humanoid:Move(Vector3.zero, false)
end

-- The enemies' Root parts (EnemyVisuals), with their data folders.
local function enemies(): { { part: BasePart, data: Instance? } }
	local list = {}
	local visuals = workspace:FindFirstChild("EnemyVisuals")
	local data = ReplicatedStorage:FindFirstChild("Enemies")
	if visuals then
		for _, model in visuals:GetChildren() do
			local part = model:FindFirstChild("Root")
			if part and part:IsA("BasePart") then
				table.insert(list, { part = part, data = data and data:FindFirstChild(model.Name) })
			end
		end
	end
	return list
end

local function nearest(): (BasePart?, number)
	local at = root()
	local best, bestGap = nil, math.huge
	if at then
		for _, enemy in enemies() do
			local gap = (enemy.part.Position - at.Position).Magnitude
			if gap < bestGap then
				best, bestGap = enemy.part, gap
			end
		end
	end
	return best, bestGap
end

local lastSwing = 0
local swings = 0
-- One swing at the nearest enemy within REACH (or at `any`: straight ahead when none is).
local function swing(any: boolean?)
	if os.clock() - lastSwing < SWING then
		return
	end
	local at = root()
	if not at then
		return
	end
	local enemy, gap = nearest()
	local aim: Vector3
	if enemy and gap <= REACH then
		aim = (enemy.Position - at.Position).Unit
	elseif any then
		aim = at.CFrame.LookVector
	else
		return
	end
	lastSwing = os.clock()
	swings += 1
	fire("RequestAttack", aim, WeaponRules.aimOrigin(at.Position))
end

local function defenses(form: string?): { Model }
	local list = {}
	local folder = workspace:FindFirstChild(BuildRules.DEFENSES_FOLDER)
	if folder then
		for _, model in folder:GetChildren() do
			if
				model:IsA("Model")
				and model:GetAttribute(BuildRules.ATTR.Owner) == player.UserId
				and (form == nil or model:GetAttribute(BuildRules.ATTR.Defense) == form)
			then
				table.insert(list, model)
			end
		end
	end
	return list
end

local function grid(index: number): any
	local state = ReplicatedStorage:FindFirstChild(BuildRules.FOLDER)
	local cframe = state and state:GetAttribute(BuildRules.gridAttr(index))
	local size = state and state:GetAttribute(BuildRules.gridSizeAttr(index))
	if typeof(cframe) ~= "CFrame" or typeof(size) ~= "Vector3" then
		return nil
	end
	return BuildRules.newGrid(cframe, size)
end

-- A spot on the ground in front of the shop stall (its marker is solid, so a path can't end inside it).
local function stall(): Vector3?
	local part = CollectionService:GetTagged("ShopStall")[1]
	if not part or not part:IsA("BasePart") then
		return nil
	end
	local front = part.Position + part.CFrame.LookVector * (part.Size.Z / 2 + 3)
	return Vector3.new(front.X, part.Position.Y - part.Size.Y / 2 + 3, front.Z)
end

-- Places the step's form on its tile (a line for Barricade steps).
local function place()
	local attributes = player:GetAttributes()
	local form = attributes[ATTR.Form]
	local index, cells = TutorialRules.tileCells(attributes)
	local tileAt = attributes[ATTR.TileAt]
	if typeof(tileAt) == "CFrame" then
		walkTo(tileAt.Position, 14, 20)
	end
	if type(form) ~= "string" or not index or #cells == 0 then
		return
	end
	if form == "Barricade" then
		local a, b = cells[1], cells[#cells]
		fire("RequestPlaceLine", form, index, a[1], a[2], b[1], b[2])
		return
	end
	local x, z = math.huge, math.huge
	for _, cell in cells do
		x, z = math.min(x, cell[1]), math.min(z, cell[2])
	end
	local stats = Config.DEFENSES[form]
	local rotation = 0
	local face = attributes[ATTR.Face]
	local g = grid(index)
	if typeof(face) == "Vector3" and stats and g then
		rotation = BuildRules.facing(g, x, z, stats.size, face)
	end
	fire("RequestPlaceDefense", form, index, x, z, rotation)
end

local function walkToSpot(name: string, within: number)
	local at = spot(name)
	if at then
		walkTo(at, within, 40)
	end
end

local function fightFor(id: string, hold: string?)
	if hold then
		walkToSpot(hold, 4)
	end
	while step() == id do
		swing()
		task.wait(0.05)
	end
end

local function chaseFight(id: string)
	while step() == id do
		local enemy, gap = nearest()
		local at = root()
		if enemy and at and gap > REACH - 2 and gap < 80 then
			walkTo(enemy.Position, REACH - 3, 1)
		end
		swing()
		task.wait(0.05)
	end
end

local function dodge(id: string)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local side = 1
	while step() == id and humanoid do
		local at = root()
		local boss: BasePart? = nil
		for _, enemy in enemies() do
			if enemy.data and enemy.data:GetAttribute("Boss") ~= nil then
				boss = enemy.part
			end
		end
		if at and boss then
			local toward = Vector3.new(boss.Position.X - at.Position.X, 0, boss.Position.Z - at.Position.Z)
			if toward.Magnitude > 0.1 then
				local across = Vector3.new(-toward.Z, 0, toward.X).Unit * side
				local t = os.clock()
				while os.clock() - t < 0.9 and step() == id do
					humanoid:Move(across, false)
					task.wait()
				end
				side = -side
			end
		end
		task.wait(0.1)
	end
	if humanoid then
		humanoid:Move(Vector3.zero, false)
	end
end

local ACT: { [string]: (id: string) -> () } = {}
ACT.Horde = function(id)
	while step() == id do
		swing(true)
		task.wait(0.05)
	end
end
ACT.Walk = function(id)
	walkToSpot("Mouth", 6)
end
ACT.BuyFlail = function(id)
	local at = stall()
	if at then
		walkTo(at, 3, 40)
	end
	fire("RequestBuyUnlock", "Flail")
end
ACT.BuySpring = function(id)
	local at = stall()
	if at then
		walkTo(at, 3, 40)
	end
	fire("RequestBuyUnlock", "SpringPad")
end
ACT.HallDoor = function()
	walkToSpot(Config.TUTORIAL_MATCH.funnel.door, 3)
end
ACT.HallWest = function()
	walkToSpot(Config.TUTORIAL_MATCH.funnel.hall, 3)
end
ACT.Hop = function()
	walkToSpot(Config.TUTORIAL_MATCH.funnel.ring, 3)
end
ACT.ToBox = function()
	walkToSpot(Config.TUTORIAL_MATCH.killBox.stand, 3)
end
ACT.Perk4 = function(id)
	while step() == id do
		fire("RequestPickPerk", Config.TUTORIAL_MATCH.killBox.card, false)
		task.wait(1)
	end
end
ACT.Upgrade = function()
	for _, model in defenses() do
		-- A trap: not the Barricade line or a mount (the Canopy), which have no upgrades.
		local stats = Config.DEFENSES[model:GetAttribute(BuildRules.ATTR.Defense)]
		if stats and not stats.line and not stats.mount then
			walkTo(model:GetPivot().Position, 10, 20)
			fire("RequestUpgradeDefense", model)
			return
		end
	end
end
ACT.Short = function()
	local tileAt = player:GetAttribute(ATTR.TileAt)
	if typeof(tileAt) == "CFrame" then
		walkTo(tileAt.Position, 14, 20)
	end
	fire("RequestTutorial", "Short")
end
ACT.Sell = function()
	local model = defenses(Config.TUTORIAL_MATCH.counters.sell)[1]
	if model then
		walkTo(model:GetPivot().Position, 10, 30)
		fire("RequestSellDefense", model)
	end
end
ACT.Patch = function()
	local at = stall()
	if at then
		walkTo(at, 3, 40)
	end
	fire("RequestBuyGood", 1)
end
ACT.Wave7 = chaseFight
ACT.Win = chaseFight
ACT.Dodge = dodge

-- One go at the current step `id`.
local function act(id: string)
	local stepData = TutorialBeats.step(id)
	local live = player:GetAttribute(ATTR.Live)
	local special = ACT[id]
	if special then
		special(id)
	elseif stepData and stepData.check and stepData.check.kind == "Ready" then
		if stepData.hold then
			walkToSpot(stepData.hold, 4)
		end
		fire("RequestSetReady", true)
	elseif stepData and (stepData.check.kind == "Placed" or stepData.check.kind == "Lined") then
		place()
	elseif stepData and stepData.check.kind == "Cleared" then
		fightFor(id, stepData.hold)
	elseif type(live) == "string" and live:find("Attack") then
		fightFor(id, stepData and stepData.hold)
	end
end

local rows: { { id: string, at: number } } = {}
local function table_(): string
	local lines = { "| Step | Seconds | From start |", "|---|---|---|" }
	local first = rows[1] and rows[1].at or 0
	for i, row in rows do
		local nextAt = if rows[i + 1] then rows[i + 1].at else workspace:GetServerTimeNow()
		table.insert(lines, string.format("| %s | %.1f | %.0f |", row.id, nextAt - row.at, row.at - first))
	end
	return table.concat(lines, "\n")
end

local function track()
	local id = player:GetAttribute(ATTR.Step)
	if type(id) == "string" and (#rows == 0 or rows[#rows].id ~= id) then
		-- Not ATTR.StepAt: it may still hold the last step's time when Step changes.
		table.insert(rows, { id = id, at = workspace:GetServerTimeNow() })
		player:SetAttribute("TutorialRun", `{id} ({#rows})`)
	end
end
player:GetAttributeChangedSignal(ATTR.Step):Connect(track)
track()

task.spawn(function()
	local started = os.clock()
	local seen: { [string]: number } = {}
	while os.clock() - started < GIVE_UP do
		local id = step()
		if id == "Stopped" then
			break
		elseif not id then
			if #rows > 0 then
				break
			end
			task.wait(0.5)
			continue
		end
		local tries = seen[id] or 0
		seen[id] = tries + 1
		if tries == 0 then
			task.wait(THINK)
		end
		if step() == id then
			local ok, err = pcall(act, id)
			if not ok then
				warn(`[TutorialRun] {id}: {err}`)
			end
		end
		if step() == id then
			task.wait(1)
		end
	end
	-- DONE only once the script ran out (no step up after some); else where it stopped or gave up.
	local last = step()
	local verdict = if not last and #rows > 0 then "DONE" else `NOT DONE (at {last or "start"})`
	local done = `{table_()}\nswings {swings}, {math.floor(os.clock() - started)} s`
	player:SetAttribute("TutorialRun", `{verdict}\n` .. done)
	print(`[TutorialRun] {verdict}\n` .. done)
end)
return "started"
