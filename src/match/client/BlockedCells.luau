--!strict
-- The cells of the standing blocking defenses (BuildRules.blockedCells), for knocked enemies to bounce off: built
-- on the frame's first ask and shared by every enemy knocked that frame.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)

local BlockedCells = {}

local cached: { [number]: true }? = nil
RunService.Heartbeat:Connect(function()
	cached = nil
end)

function BlockedCells.get(): { [number]: true }
	if cached then
		return cached
	end
	local defenses = workspace:FindFirstChild(BuildRules.DEFENSES_FOLDER)
	local list = {}
	local children: { Instance } = if defenses then defenses:GetChildren() else {}
	for _, defense in children do
		table.insert(list, defense:GetAttributes())
	end
	local blocked = BuildRules.blockedCells(list)
	cached = blocked
	return blocked
end

return BlockedCells
