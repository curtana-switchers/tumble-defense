--!strict
-- The VIP lounge's DJ booth (user 2026-11-11; Config.DJ, DjRules): RequestDj(index) from a VIP pass owner sets the
-- lobby's track for everyone (Workspace DjRules.ATTR), at most once every Config.DJ.cooldown seconds per server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local DjRules = require(ReplicatedStorage.Shared.DjRules)
local Marketplace = require(ServerScriptService.Common.Marketplace)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local Validate = require(ReplicatedStorage.Shared.Validate)

local DjService = {}

function DjService.start()
	RemoteService.listen("RequestDj", { Validate.integer(1, #Config.DJ.tracks) }, function(player, index)
		local now = workspace:GetServerTimeNow()
		if
			not Marketplace.ownsPass(player, "Vip")
			or DjRules.wait(workspace:GetAttribute(DjRules.ATTR.At), now) > 0
		then
			return
		elseif DjRules.track(workspace:GetAttribute(DjRules.ATTR.Track)) == DjRules.track(index) then
			return
		end
		-- Who and when first: clients toast the pick when the track changes.
		workspace:SetAttribute(DjRules.ATTR.At, now)
		workspace:SetAttribute(DjRules.ATTR.By, player.DisplayName)
		workspace:SetAttribute(DjRules.ATTR.Track, index)
	end)
end

return DjService
