--!strict
-- The tutorial map's spots (TutorialRules.SPOT_TAG markers in the arena, named by SPOT_ATTR): a step's one valid
-- tile and the hook's staged kill box and stand (TutorialService, TutorialHook).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local DefenseService = require(script.Parent.DefenseService)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)

local TutorialSpots = {}

-- Map spot `name`'s marker in the arena, or nil.
function TutorialSpots.spot(name: string): BasePart?
	local arenas = workspace:FindFirstChild("Arenas")
	if not arenas then
		return nil
	end
	for _, spot in CollectionService:GetTagged(TutorialRules.SPOT_TAG) do
		if
			spot:IsA("BasePart")
			and spot:GetAttribute(TutorialRules.SPOT_ATTR) == name
			and spot:IsDescendantOf(arenas)
		then
			return spot
		end
	end
	return nil
end

-- The `size` x `size` footprint (1 by default) centred nearest map spot `name`, on the build grid whose face it
-- sits on: its grid, first column and row, and the footprint's face middle (+Y off the surface). Nil when the map
-- has no such spot on a grid.
function TutorialSpots.tileOf(name: string, size: number?): (number?, number?, number?, CFrame?)
	local spot = TutorialSpots.spot(name)
	if not spot then
		return nil, nil, nil, nil
	end
	local grids = DefenseService.grids()
	local index = BuildRules.gridAt(grids, spot.Position)
	if not index then
		return nil, nil, nil, nil
	end
	local grid = grids[index]
	local x, z = BuildRules.snap(grid, spot.Position, size or 1)
	if not x or not z then
		return nil, nil, nil, nil
	end
	return index, x, z, BuildRules.footprintCFrame(grid, x, z, size or 1, 0)
end

return TutorialSpots
