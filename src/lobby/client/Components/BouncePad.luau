--!strict
-- A bounce corner Spring Pad's trigger box (LobbyPlay). A player whose middle comes into it makes the pad pop (seen
-- by everyone, each client watching every character); the local player is thrown at its `Launch` velocity. Only
-- the client moves its own character, so nothing goes to the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local CourseRules = require(ReplicatedStorage.Shared.CourseRules)
local DefenseModel = require(ReplicatedStorage.Shared.DefenseModel)
local Sounds = require(ReplicatedStorage.Shared.Sounds)

local POP = 0.8 -- studs the pad springs up
local FLIGHT_MAX = 2 -- seconds a throw's sideways speed is held at most
local TAKEOFF = 0.15 -- seconds after a throw before landing counts
local THROWN_ATTR = "BounceThrownAt" -- on the local root part: when its latest throw began (os.clock)

return function(trigger: Instance): () -> ()
	local pad = trigger.Parent
	local launch = trigger:GetAttribute("Launch")
	if not trigger:IsA("BasePart") or not pad or not pad:IsA("Model") or typeof(launch) ~= "Vector3" then
		warn(`[BouncePad] {trigger:GetFullName()} needs a part in a pad model with a Launch attribute`)
		return function() end
	end
	local tune = Config.LOBBY_PLAY
	local player = Players.LocalPlayer
	local half = trigger.Size / 2
	local lastLaunch = -math.huge
	local popAt = -math.huge
	local padIndex = trigger:GetAttribute("Pad")
	local padClock: number? = nil
	local posed = 0
	-- While thrown: Roblox's air control brakes a player's sideways speed, so it's held at the throw's until they
	-- land (or FLIGHT_MAX seconds pass).
	local flying: { humanoid: Humanoid, root: BasePart, since: number }? = nil
	-- Characters inside the box last frame, so a pop fires once per arrival.
	local inside: { [Model]: true? } = {}

	local function within(position: Vector3): boolean
		local at = trigger.CFrame:PointToObjectSpace(position)
		return math.abs(at.X) <= half.X and math.abs(at.Z) <= half.Z and math.abs(at.Y) <= half.Y
	end

	local stepped = RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for _, other in Players:GetPlayers() do
			local character = other.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if not character or not root or not root:IsA("BasePart") then
				continue
			end
			local isIn = within(root.Position)
			if isIn and not inside[character] then
				popAt = now
				Sounds.play("SpringBoing", trigger.Position)
			end
			inside[character] = isIn or nil
			if isIn and other == player and now - lastLaunch >= tune.padGap then
				lastLaunch = now
				root.AssemblyLinearVelocity = launch
				local humanoid = character:FindFirstChildOfClass("Humanoid")
				if humanoid then
					humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
					flying = { humanoid = humanoid, root = root, since = now }
					-- A newer throw (another pad's) takes over.
					root:SetAttribute(THROWN_ATTR, now)
				end
			end
		end
		local flight = flying
		if flight then
			local landed = now - flight.since > TAKEOFF and flight.humanoid.FloorMaterial ~= Enum.Material.Air
			if
				landed
				or now - flight.since > FLIGHT_MAX
				or not flight.root.Parent
				or flight.root:GetAttribute(THROWN_ATTR) ~= flight.since
			then
				flying = nil
			else
				flight.root.AssemblyLinearVelocity =
					Vector3.new(launch.X, flight.root.AssemblyLinearVelocity.Y, launch.Z)
			end
		end
		for character in inside do
			if not character.Parent then
				inside[character] = nil
			end
		end
		-- A course goblin bouncing off this pad (CourseRules: one comes round every SHARE seconds).
		local padTime = if type(padIndex) == "number" then CourseRules.PAD_TIMES[padIndex] else nil
		if padTime then
			local t = workspace:GetServerTimeNow() % CourseRules.SHARE
			local last = padClock
			padClock = t
			if last and CourseRules.crossed(last, t, padTime, CourseRules.SHARE) then
				popAt = now
				local camera = workspace.CurrentCamera
				if camera and (camera.CFrame.Position - trigger.Position).Magnitude < Config.LOBBY_LIFE.soundReach then
					Sounds.play("SpringBoing", trigger.Position)
				end
			end
		end
		-- Springs up fast, then eases back down.
		local t = (now - popAt) / tune.padPop
		local out = if t < 0 or t >= 1 then 0 elseif t < 0.25 then POP * t / 0.25 else POP * (1 - (t - 0.25) / 0.75) ^ 2
		if out ~= posed then
			posed = out
			DefenseModel.poseStrike(pad, out)
		end
	end)

	return function()
		stepped:Disconnect()
	end
end
