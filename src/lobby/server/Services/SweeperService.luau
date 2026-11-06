--!strict
-- The hub's goblin sweepers (SweeperRules; LobbyLife builds them). The server keeps each one's walk clock and
-- knocks it over when a player's root comes within bumpReach of it while it walks: the clock stops for the tumble,
-- away from the player, and starts again after. Positions come from the clock, so no client says what was bumped.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local LobbyLife = require(script.Parent.Parent.LobbyLife)
local SweeperRules = require(ReplicatedStorage.Shared.SweeperRules)

local CHECK_GAP = 0.1 -- seconds between bump checks

local SweeperService = {}

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function SweeperService.start()
	local ATTR = SweeperRules.ATTR
	local L = Config.LOBBY_LIFE
	local tumbleTime = SweeperRules.tumbleTime()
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
			-- Tumbling, or only just up again.
			if now < walkFrom + L.bumpGap and (model:GetAttribute(ATTR.TumbleAt) :: number) > 0 then
				continue
			end
			local path = {
				radius = model:GetAttribute(ATTR.Radius) :: number,
				from = model:GetAttribute(ATTR.From) :: number,
				to = model:GetAttribute(ATTR.To) :: number,
			}
			local tau = SweeperRules.tau(walkFrom, model:GetAttribute(ATTR.WalkTau) :: number, now)
			local floor, facing = SweeperRules.walk(path, tau)
			local middle = floor + Vector3.new(0, standHeight, 0)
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
				model:SetAttribute(ATTR.WalkTau, tau)
				model:SetAttribute(ATTR.WalkFrom, now + tumbleTime)
				model:SetAttribute(ATTR.TumbleDir, dir)
				model:SetAttribute(ATTR.TumbleAt, now)
				break
			end
		end
	end)
end

return SweeperService
