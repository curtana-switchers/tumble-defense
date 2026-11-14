--!strict
-- The maps built in code, by map id: each builds its Model (named that id, authored at the origin). The match
-- server builds them into ServerStorage.Maps at start, replacing any copy a project file once synced in. A map
-- without a builder is a file in maps/ (ROBLOX.md, Maps).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local CastleKeepMap = require(script.Parent.CastleKeepMap)
local CathedralGardensMap = require(script.Parent.CathedralGardensMap)
local MillbrookFarmMap = require(script.Parent.MillbrookFarmMap)
local NightMarketMap = require(script.Parent.NightMarketMap)
local PracticeMap = require(script.Parent.PracticeMap)
local SandboxMap = require(script.Parent.SandboxMap)
local TinkersKeepMap = require(script.Parent.TinkersKeepMap)

return {
	[Config.RANGE_MAP] = SandboxMap.build,
	[Config.PRACTICE_MAP] = PracticeMap.build,
	[CastleKeepMap.ID] = CastleKeepMap.build,
	[CathedralGardensMap.ID] = CathedralGardensMap.build,
	[MillbrookFarmMap.ID] = MillbrookFarmMap.build,
	[NightMarketMap.ID] = NightMarketMap.build,
	[TinkersKeepMap.ID] = TinkersKeepMap.build,
} :: { [string]: () -> Model }
