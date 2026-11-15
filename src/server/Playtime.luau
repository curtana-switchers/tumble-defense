--!strict
-- Playtime rewards (user 2026-11-15; PlaytimeRules, Config.PLAYTIME): each player's clock of active play, saved in
-- the profile (`playtime`) so it carries across teleports and rejoins, and the gifts it reaches, claimed with
-- RequestClaimPlaytime: goods into the stock (Common.Stock) and the Playtime Boost (`playBoostUntil`, read by
-- ProgressService through `boostUntil`). A second counts while the client reported input (RequestPlaytimeActive)
-- in the last Config.PLAYTIME.idle seconds. A clock out of the game longer than Config.PLAYTIME.away starts over as
-- it loads, its unclaimed gifts paid first. Mirrored as the player attributes PlaytimeRules.ATTR. Both places start
-- this, after Profiles and Stock.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BoostRules = require(ReplicatedStorage.Shared.BoostRules)
local Config = require(ReplicatedStorage.Shared.Config)
local PlaytimeRules = require(ReplicatedStorage.Shared.PlaytimeRules)
local ProfileSchema = require(script.Parent.ProfileSchema)
local Profiles = require(script.Parent.Profiles)
local RemoteService = require(script.Parent.RemoteService)
local Stock = require(script.Parent.Stock)

local ATTR = PlaytimeRules.ATTR
-- The longest gap one tick counts (a server hitch counts no more than this).
local MAX_TICK = 5

local Playtime = {}

local random = Random.new()
-- os.clock() of each player's last reported input, and whether their clock ran at the last tick.
local activeAt: { [Player]: number } = {}
local running: { [Player]: boolean } = {}

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

local function mirror(player: Player, data: ProfileSchema.Data)
	local clock = data.playtime
	local view: PlaytimeRules.View = {
		ready = PlaytimeRules.ready(clock),
		left = PlaytimeRules.left(clock),
		at = if running[player] then serverNow() else 0,
	}
	player:SetAttribute(ATTR.Playtime, PlaytimeRules.encode(view))
	player:SetAttribute(ATTR.PlayBoostUntil, if data.playBoostUntil > serverNow() then data.playBoostUntil else nil)
end

-- Pays gift `n` into `data`: its goods into the stock, its boost onto the Playtime Boost.
local function pay(player: Player, data: ProfileSchema.Data, gift: PlaytimeRules.Gift)
	for id, amount in gift.goods do
		Stock.add(player, id, amount)
	end
	if gift.boost > 0 then
		data.playBoostUntil = BoostRules.extend(data.playBoostUntil, serverNow(), gift.boost)
	end
end

-- When `player`'s Playtime Boost ends (server time; 0 for none, or while their profile isn't loaded).
function Playtime.boostUntil(player: Player): number
	local data = Profiles.get(player)
	return if data then data.playBoostUntil else 0
end

local function claim(player: Player)
	local data = Profiles.get(player)
	if not data or PlaytimeRules.ready(data.playtime) < 1 then
		return
	end
	local clock = data.playtime
	clock.claimed += 1
	local gift = PlaytimeRules.gift(clock.claimed, random)
	pay(player, data, gift)
	mirror(player, data)
	player:SetAttribute(ATTR.PlaytimeGift, PlaytimeRules.encodeGift(clock.claimed, gift))
end

local function tick(dt: number)
	local now, wall = os.clock(), os.time()
	for _, player in Players:GetPlayers() do
		local data = Profiles.get(player)
		if not data then
			continue
		end
		local clock = data.playtime
		local active = now - (activeAt[player] or -math.huge) < Config.PLAYTIME.idle
		local ready = PlaytimeRules.ready(clock)
		if active then
			clock.seconds += dt
		end
		clock.last = wall
		if active ~= (running[player] == true) or PlaytimeRules.ready(clock) ~= ready then
			running[player] = active
			mirror(player, data)
		end
	end
end

-- Call once per place, after Profiles.start and Stock.start.
function Playtime.start()
	Profiles.onLoaded(function(player, data)
		local clock = PlaytimeRules.clean(data.playtime)
		local wall = os.time()
		if PlaytimeRules.expired(clock.last, wall) then
			-- Out of the game too long: gifts reached but never claimed are paid, then the clock starts over.
			for n = clock.claimed + 1, PlaytimeRules.reached(clock.seconds) do
				pay(player, data, PlaytimeRules.gift(n, random))
			end
			clock = PlaytimeRules.newClock()
		end
		clock.last = wall
		data.playtime = clock
		if type(data.playBoostUntil) ~= "number" then
			data.playBoostUntil = 0
		end
		-- Joining counts as input: a teleport's arrival keeps the clock running.
		activeAt[player] = os.clock()
		running[player] = true
		mirror(player, data)
	end)
	Profiles.onLeaving(function(_, data)
		data.playtime.last = os.time()
	end)
	Players.PlayerRemoving:Connect(function(player)
		activeAt[player] = nil
		running[player] = nil
	end)
	RemoteService.listen("RequestPlaytimeActive", {}, function(player)
		activeAt[player] = os.clock()
		local data = Profiles.get(player)
		if data and not running[player] then
			running[player] = true
			mirror(player, data)
		end
	end)
	RemoteService.listen("RequestClaimPlaytime", {}, claim)
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(1)
			local now = os.clock()
			-- Studio: Workspace TestPlaytimeSpeed (a number) runs the clock that many times faster (STUDIO_STATE).
			local speed = if RunService:IsStudio() then workspace:GetAttribute("TestPlaytimeSpeed") else nil
			tick(math.min(now - last, MAX_TICK) * (if type(speed) == "number" and speed > 0 then speed else 1))
			last = now
		end
	end)
end

return Playtime
