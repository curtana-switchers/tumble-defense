--!strict
-- Match place: runs exactly one match, then sends everyone back to the lobby.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Binder = require(ReplicatedStorage.Shared.Binder)
local Config = require(ReplicatedStorage.Shared.Config)
local MapService = require(script.Parent.Services.MapService)
local MatchService = require(script.Parent.Services.MatchService)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local Types = require(ReplicatedStorage.Shared.Types)
local Version = require(ReplicatedStorage.Shared.Version)

-- No teleport data yet: every server runs a test match open to whoever joins.
-- Live teleport (0.1.19) reads the lobby's MatchSetup from the first arrival's teleport data.
local setup: Types.MatchSetup = { mode = "Survival", map = Config.SURVIVAL_MAP, party = nil }

RemoteService.start()
MapService.start()
MatchService.start(setup)

local components = script.Parent:FindFirstChild("Components")
if components then
	Binder.bindFolder(components)
end

print(`[Server] Tumble Defense match {Version} started ({setup.mode} on {setup.map})`)
