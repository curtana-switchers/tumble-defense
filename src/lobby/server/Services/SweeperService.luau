--!strict
-- The hub's goblin sweepers (SweeperRules; LobbyLife builds them). The server keeps each one's walk clock and
-- has a player punt it when their root comes within bumpReach of it (walking, or mid-tumble to knock it on): the
-- clock stops for the tumble, away from the player, hard if their last run was lost, and starts again after. Positions come from the clock, so no client says what was bumped.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local LobbyLife = require(script.Parent.Parent.LobbyLife)
local Profiles = require(ServerScriptService.Common.Profiles)
local SweeperRules = require(ReplicatedStorage.Shared.SweeperRules)

local CHECK_GAP = 0.1 -- seconds between bump checks

-- Shares of a punt's distance tried, longest first, for a landing whose arc is clear.
local SHARES = { 1, 0.75, 0.5, 0.25 }
-- Spots checked along an arc, and the box a sweeper needs there (over the floor, under head height).
local ARC_SAMPLES = 12
local CLEAR_SIZE = Vector3.new(3, 4, 3)
local CLEAR_Y = 3

local SweeperService = {}

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
overlap.RespectCanCollide = true

-- True when a sweeper can walk all of `path` without meeting anything solid in `lobby`.
local function arcClear(path: SweeperRules.Path, lobby: Instance): boolean
	if path.radius < Config.LOBBY_LIFE.puntedMinRadius then
		return false
	end
	overlap.FilterDescendantsInstances = { lobby }
	for i = 0, ARC_SAMPLES do
		local a = math.rad(path.from + (path.to - path.from) * i / ARC_SAMPLES)
		local at = Vector3.new(path.radius * math.sin(a), CLEAR_Y, -path.radius * math.cos(a))
		if #workspace:GetPartBoundsInBox(CFrame.new(at), CLEAR_SIZE, overlap) > 0 then
			return false
		end
	end
	return true
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function SweeperService.start()
	local ATTR = SweeperRules.ATTR
	local L = Config.LOBBY_LIFE
	local standHeight = LobbyLife.STAND * LobbyLife.RADIUS
	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since < CHECK_GAP then
			return
		end
		since = 0
		local now = workspace:GetServerTimeNow()
		for _, model in LobbyLife.sweepers do
			local walkFrom = model:GetAttribute(ATTR.WalkFrom) :: number
			local walkTau = model:GetAttribute(ATTR.WalkTau) :: number
			local tumbleAt = model:GetAttribute(ATTR.TumbleAt) :: number
			local lastPower = model:GetAttribute(ATTR.TumblePower) :: number? or 1
			local t = now - tumbleAt
			local tumbling = tumbleAt > 0 and t < SweeperRules.tumbleTime(lastPower)
			-- Only just bumped, or only just up again.
			if tumbling and t < L.juggleGap or not tumbling and tumbleAt > 0 and now < walkFrom + L.bumpGap then
				continue
			end
			local path = {
				radius = model:GetAttribute(ATTR.Radius) :: number,
				from = model:GetAttribute(ATTR.From) :: number,
				to = model:GetAttribute(ATTR.To) :: number,
			}
			-- The clock stands still while it tumbles.
			local tau = if tumbling then walkTau else SweeperRules.tau(walkFrom, walkTau, now)
			local home, facing = SweeperRules.walk(path, tau)
			local floor, height = home, 0
			if tumbling then
				floor, height = SweeperRules.tumble(
					model:GetAttribute(ATTR.TumbleFrom) :: Vector3,
					model:GetAttribute(ATTR.TumbleTo) :: Vector3,
					t,
					lastPower
				)
			end
			local middle = floor + Vector3.new(0, standHeight + height, 0)
			for _, player in Players:GetPlayers() do
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if not root or not root:IsA("BasePart") then
					continue
				end
				local offset = middle - root.Position
				local across = flat(offset)
				if across.Magnitude > L.bumpReach or math.abs(offset.Y) > L.bumpHeight then
					continue
				end
				local dir = if across.Magnitude > 0.05 then across.Unit else -facing
				local data = Profiles.get(player)
				local power = if data and data.lastRun.result == "Lost" then L.puntHard else L.puntLight
				-- Gets up where it lands and walks on from there: the longest punt whose new arc is clear of the hub's
				-- counters and toys, else it drops back on the spot it was knocked from.
				local landing, newPath, newTau = home, path, tau
				for _, share in SHARES do
					local spot = SweeperRules.landing(floor, dir, power * share, home)
					local moved, movedTau = SweeperRules.moved(path, tau, spot)
					if arcClear(moved, (model.Parent :: Instance).Parent :: Instance) then
						landing, newPath, newTau = spot, moved, movedTau
						break
					end
				end
				tau = newTau
				model:SetAttribute(ATTR.Radius, newPath.radius)
				model:SetAttribute(ATTR.From, newPath.from)
				model:SetAttribute(ATTR.To, newPath.to)
				model:SetAttribute(ATTR.PuntBy, player.UserId)
				model:SetAttribute(ATTR.WalkTau, tau)
				model:SetAttribute(ATTR.WalkFrom, now + SweeperRules.tumbleTime(power))
				model:SetAttribute(ATTR.TumbleDir, dir)
				model:SetAttribute(ATTR.TumbleFrom, floor)
				model:SetAttribute(ATTR.TumbleTo, landing)
				model:SetAttribute(ATTR.TumblePower, power)
				model:SetAttribute(ATTR.TumbleAt, now)
				break
			end
		end
	end)
end

return SweeperService
