--!strict
-- Keeps the lobby's walking goblins out of each other on this client (LobbyGoblinRules.spread). Each goblin's
-- component reports where its own rules put it every frame (`place`) and gets back the offset spreading it from
-- the others, worked out once a frame, before the components pose, from the goblins' latest reports (a frame
-- old). Goblins not reported lately (out of view) don't count.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local LobbyGoblinRules = require(ReplicatedStorage.Shared.LobbyGoblinRules)

local STALE = 0.5 -- seconds without a report before a goblin stops counting

type Entry = { at: Vector3, radius: number, stamp: number }

local GoblinCrowd = {}

local entries: { [Instance]: Entry } = {}
local offsets: { [Instance]: Vector3 } = {}

RunService:BindToRenderStep("GoblinCrowd", Enum.RenderPriority.First.Value, function()
	local now = os.clock()
	local list: { Instance } = {}
	for instance, entry in entries do
		if now - entry.stamp < STALE and instance.Parent then
			table.insert(list, instance)
		else
			entries[instance] = nil
		end
	end
	-- Same order everywhere, so pairs on one spot part the same way.
	table.sort(list, function(a, b)
		return a:GetFullName() < b:GetFullName()
	end)
	local points, radii = table.create(#list), table.create(#list)
	for i, instance in list do
		points[i] = entries[instance].at
		radii[i] = entries[instance].radius
	end
	table.clear(offsets)
	for i, offset in LobbyGoblinRules.spread(points, radii) do
		offsets[list[i]] = offset
	end
end)

-- Reports goblin `instance` (of `radius`) at ground point `at`; returns the flat offset that keeps it clear of the others.
function GoblinCrowd.place(instance: Instance, at: Vector3, radius: number): Vector3
	entries[instance] = { at = at, radius = radius, stamp = os.clock() }
	return offsets[instance] or Vector3.zero
end

return GoblinCrowd
