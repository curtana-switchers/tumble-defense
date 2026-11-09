--!strict
-- Goblin Bowling in the lobby hub (BowlingRules; LobbyPlay builds the lane). A player at the foul line asks to roll
-- (RequestBowl, with their camera's look); the server checks they stand on the approach, aims the ball within
-- bowlAim degrees of the lane from where they stand and rolls it. The ball and goblins are the server's own physics
-- (network owner nil), and the server counts the goblins in the pit, so no score comes from a client. A game is
-- bowlRolls rolls by one player; others wait until it ends, its bowler leaves or bowlIdle seconds pass without a
-- roll. The best game is kept for this server only (user 2026-11-06), on the big sign.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BowlingRules = require(ReplicatedStorage.Shared.BowlingRules)
local Config = require(ReplicatedStorage.Shared.Config)
local LobbyPlay = require(script.Parent.Parent.LobbyPlay)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local Validate = require(ReplicatedStorage.Shared.Validate)

local BALL_SIZE = 2.2
local BALL_DENSITY = 4
-- How far the ball's start may sit off the lane's middle (the rails stand at BOWL.inner / 2).
local START_SIDE = 2.8
-- Studs past the lane's end that count as the ball being in the pit; under this speed it has stopped.
local PAST_END = 1
local STOPPED = 1.5

local BowlingService = {}

type Game = { player: Player, rolls: { number }, lastRoll: number }

function BowlingService.start()
	local lane = LobbyPlay.bowling
	if not lane then
		warn("[BowlingService] LobbyPlay built no bowling lane")
		return
	end
	local tune = Config.LOBBY_PLAY
	local BOWL = LobbyPlay.BOWL
	local ATTR = BowlingRules.ATTR
	local origin = lane.origin
	local rack = lane.rack

	-- Each goblin and where it stands.
	local goblins: { { model: Model, body: BasePart, home: CFrame } } = {}
	for _, model in lane.goblins:GetChildren() do
		if model:IsA("Model") and model.PrimaryPart then
			table.insert(goblins, { model = model, body = model.PrimaryPart, home = model:GetPivot() })
		end
	end

	local current: Game? = nil
	local best: { name: string, score: number }? = nil
	local rolling = false
	local rollCount = 0

	local function show()
		lane.best:SetAttribute("Note", BowlingRules.bestNote(best))
		local bowl = current
		if bowl then
			lane.game:SetAttribute("Note", BowlingRules.gameNote(bowl.player.DisplayName, bowl.rolls))
		elseif lane.game:GetAttribute("Note") == nil then
			lane.game:SetAttribute("Note", "Press E at the rack to bowl")
		end
		rack:SetAttribute(ATTR.Bowler, if bowl then bowl.player.UserId else 0)
		rack:SetAttribute(ATTR.Rolling, rolling)
	end

	local function standGoblins()
		for _, goblin in goblins do
			goblin.body.Anchored = true
			goblin.model:PivotTo(goblin.home)
			goblin.body.AssemblyLinearVelocity = Vector3.zero
			goblin.body.AssemblyAngularVelocity = Vector3.zero
		end
	end

	-- A point in the lane's frame: x right, y up from the deck's top, out along the lane.
	local function laneSpace(position: Vector3): Vector3
		local at = origin:PointToObjectSpace(position)
		return Vector3.new(at.X, at.Y, -at.Z)
	end

	local function inPit(position: Vector3): boolean
		local at = laneSpace(position)
		return at.Z > BOWL.to and at.Z < BOWL.pitBack and math.abs(at.X) < BOWL.width / 2 + 0.5 and at.Y < 0
	end

	-- Rolls one ball from `side` along `aim` and returns how many goblins land in the pit.
	local function roll(side: number, aim: Vector3): number
		for _, goblin in goblins do
			goblin.body.Anchored = false
			goblin.body:SetNetworkOwner(nil)
		end
		local ball = Instance.new("Part")
		ball.Name = "BowlingBall"
		ball.Shape = Enum.PartType.Ball
		ball.Size = Vector3.one * BALL_SIZE
		ball.Color = LobbyPlay.BALL_LOOK.color
		ball.Material = LobbyPlay.BALL_LOOK.material
		ball.CustomPhysicalProperties = PhysicalProperties.new(BALL_DENSITY, 0.4, 0.2)
		ball.CollisionGroup = LobbyPlay.PINS_GROUP
		ball.CFrame = origin * CFrame.new(side, BALL_SIZE / 2 + 0.05, -(BOWL.foul + BALL_SIZE / 2 + 0.3))
		ball.Parent = lane.lane
		ball:SetNetworkOwner(nil)
		ball:SetAttribute("Lane", origin)
		ball:SetAttribute("LaneHalf", BOWL.width / 2 + 0.5)
		ball:AddTag("BowlingBall")
		ball.AssemblyLinearVelocity = aim * tune.bowlSpeed
		-- Rolling, not sliding.
		ball.AssemblyAngularVelocity = Vector3.new(0, 1, 0):Cross(aim) * (tune.bowlSpeed / (BALL_SIZE / 2))

		local started = os.clock()
		while os.clock() - started < tune.bowlRollMax do
			task.wait(0.1)
			local at = laneSpace(ball.Position)
			local moving = ball.AssemblyLinearVelocity.Magnitude
			if at.Z > BOWL.to + PAST_END or (os.clock() - started > 0.5 and moving < STOPPED) then
				break
			end
		end
		task.wait(tune.bowlSettle)
		local count = 0
		for _, goblin in goblins do
			if inPit(goblin.body.Position) then
				count += 1
			end
		end
		ball:Destroy()
		return count
	end

	local function finish(bowl: Game)
		local total = 0
		for _, count in bowl.rolls do
			total += count
		end
		if #bowl.rolls >= tune.bowlRolls and BowlingRules.beats(total, best) then
			best = { name = bowl.player.DisplayName, score = total }
		end
		if current == bowl then
			current = nil
		end
	end

	RemoteService.listen("RequestBowl", { Validate.unitVector3() }, function(player, look)
		if rolling then
			return
		end
		local bowl = current
		local now = os.clock()
		if bowl and bowl.player ~= player then
			if bowl.player.Parent and now - bowl.lastRoll < tune.bowlIdle then
				return
			end
			-- Given up: the next player starts their own.
			current = nil
			bowl = nil
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			return
		end
		local at = laneSpace(root.Position)
		if at.Z < BOWL.approach - 1 or at.Z > BOWL.foul + 0.5 or math.abs(at.X) > BOWL.width / 2 + 0.5 or at.Y < -1 then
			return
		end
		if not bowl then
			bowl = { player = player, rolls = {}, lastRoll = now }
			current = bowl
		end
		local playing: Game = bowl :: Game
		local along = origin.LookVector
		local aim = BowlingRules.aim(look :: Vector3, along, tune.bowlAim)
		rolling = true
		playing.lastRoll = now
		show()
		-- A failed roll (it shouldn't) counts nothing rather than leaving the lane stuck rolling.
		local ok, rolled = pcall(roll, math.clamp(at.X, -START_SIDE, START_SIDE), aim)
		if not ok then
			warn(`[BowlingService] roll failed: {rolled}`)
		end
		local count = if ok then rolled else 0
		table.insert(playing.rolls, count)
		playing.lastRoll = os.clock()
		rollCount += 1
		rack:SetAttribute(ATTR.LastRoll, count)
		rack:SetAttribute(ATTR.Rolls, rollCount)
		if #playing.rolls >= tune.bowlRolls then
			finish(playing)
		end
		show()
		lane.game:SetAttribute("Note", BowlingRules.gameNote(playing.player.DisplayName, playing.rolls))
		standGoblins()
		rolling = false
		show()
	end)

	-- A game whose bowler left or stopped rolling is given up, so the next player may bowl.
	task.spawn(function()
		while true do
			task.wait(1)
			local bowl = current
			if bowl and not rolling and (not bowl.player.Parent or os.clock() - bowl.lastRoll >= tune.bowlIdle) then
				current = nil
				show()
			end
		end
	end)

	-- Players walk through the ball and goblins, so nobody on the lane can block a roll or change a score.
	local function groupPart(part: Instance)
		if part:IsA("BasePart") then
			part.CollisionGroup = LobbyPlay.PLAYERS_GROUP
		end
	end
	local function watchCharacter(character: Model)
		for _, part in character:GetDescendants() do
			groupPart(part)
		end
		character.DescendantAdded:Connect(groupPart)
	end
	local function watchPlayer(player: Player)
		player.CharacterAdded:Connect(watchCharacter)
		if player.Character then
			watchCharacter(player.Character)
		end
	end
	Players.PlayerAdded:Connect(watchPlayer)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end

	standGoblins()
	show()
end

return BowlingService
