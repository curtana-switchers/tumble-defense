--!strict
-- Each player's Tumble Pass (TumblePassRules) from their profile (Profiles, `tumblePass`). Pass XP comes from every
-- account XP bank (AccountLevel.onBanked). Reaching a tier pays its free reward, and its paid one when the player
-- owns the pass (Marketplace); the pass showing as owned (bought, or its lookup landing) pays every paid tier
-- reached, and so does a profile loading (tiers appended since). Cogs go through AccountLevel, titles through
-- Titles, cosmetics through Cosmetics. Mirrored to clients in TumblePassRules.ATTR. In the lobby,
-- RequestBuyTumblePass prompts the pass. Studio: ServerStorage.DebugPassXp (player, xp) adds pass XP.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local AccountLevel = require(script.Parent.AccountLevel)
local Analytics = require(script.Parent.Analytics)
local Cosmetics = require(script.Parent.Cosmetics)
local Marketplace = require(script.Parent.Marketplace)
local Products = require(ReplicatedStorage.Shared.Products)
local Profiles = require(script.Parent.Profiles)
local ProfileSchema = require(script.Parent.ProfileSchema)
local RemoteService = require(script.Parent.RemoteService)
local Titles = require(script.Parent.Titles)
local TumblePassRules = require(ReplicatedStorage.Shared.TumblePassRules)

local KEY = TumblePassRules.KEY

local TumblePass = {}

-- Pays every tier reached and not yet paid (the paid track's when `player` owns the pass), then mirrors.
local function settle(player: Player, data: ProfileSchema.Data)
	local state = data.tumblePass
	local rewards, freePaid, paidPaid, bonusPaid = TumblePassRules.owed(
		state.xp,
		state.freePaid,
		state.paidPaid,
		state.bonusPaid,
		Marketplace.ownsPass(player, KEY)
	)
	state.freePaid, state.paidPaid, state.bonusPaid = freePaid, paidPaid, bonusPaid
	local titled, dressed = false, false
	for _, reward in rewards do
		if reward.cogs > 0 then
			AccountLevel.grantCogs(player, reward.cogs, `TumblePass:{reward.track}{reward.tier}`)
		end
		if reward.title and not table.find(data.titles, reward.title) then
			table.insert(data.titles, reward.title)
			titled = true
		end
		for _, id in reward.cosmetics do
			if not table.find(data.cosmetics, id) then
				table.insert(data.cosmetics, id)
				dressed = true
			end
		end
		Analytics.event(player, "PassTier", reward.tier, { tostring(reward.track) })
	end
	if titled then
		Titles.mirror(player, data)
	end
	if dressed then
		Cosmetics.mirror(player, data)
	end
	player:SetAttribute(TumblePassRules.ATTR.Xp, state.xp)
end

-- Pays what `player`'s pass owes and mirrors it.
function TumblePass.refresh(player: Player)
	local data = Profiles.get(player)
	if data then
		settle(player, data)
	end
end

-- Adds `xp` pass XP to `player`'s profile, paying the tiers it reaches.
function TumblePass.addXp(player: Player, xp: number)
	local data = Profiles.get(player)
	if not data or xp <= 0 then
		return
	end
	data.tumblePass.xp += math.floor(xp)
	settle(player, data)
end

local function follow(player: Player)
	player:GetAttributeChangedSignal(Products.passAttr(KEY)):Connect(function()
		TumblePass.refresh(player)
	end)
end

-- Call once per place, after Profiles, AccountLevel, Titles, Cosmetics and Marketplace start. `sells`: listen for
-- RequestBuyTumblePass (the lobby).
function TumblePass.start(sells: boolean)
	Profiles.onLoaded(function(player)
		TumblePass.refresh(player)
	end)
	AccountLevel.onBanked(TumblePass.addXp)
	Players.PlayerAdded:Connect(follow)
	for _, player in Players:GetPlayers() do
		follow(player)
	end
	if sells then
		RemoteService.listen("RequestBuyTumblePass", {}, function(player)
			Marketplace.promptPass(player, KEY)
		end)
	end
	if RunService:IsStudio() then
		local debugXp = Instance.new("BindableEvent")
		debugXp.Name = "DebugPassXp"
		debugXp.Event:Connect(function(player: unknown, xp: unknown)
			if typeof(player) == "Instance" and player:IsA("Player") and type(xp) == "number" and xp == xp then
				TumblePass.addXp(player, xp)
			end
		end)
		debugXp.Parent = ServerStorage
	end
end

return TumblePass
