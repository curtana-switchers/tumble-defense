--!strict
-- Live Cog prices (CogPrices): reads experience config CogPrices.CONFIG_KEY (ConfigService, set on the Creator
-- Dashboard) and publishes its valid price keys as ReplicatedStorage attribute CogPrices.ATTR, again whenever the
-- configs change while the server runs. An unknown key or a value out of bounds is warned about and keeps the file's
-- value; configs that fail to load leave every price at the files' values. Both places start this first.
local ConfigService = game:GetService("ConfigService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CogPrices = require(ReplicatedStorage.Shared.CogPrices)

local LivePrices = {}

local started = false

-- The config's overrides as a table: a JSON object comes as a table, a string is decoded; anything else is none.
local function overrides(snapshot: ConfigSnapshot): { [unknown]: unknown }
	local ok, value = pcall(snapshot.GetValue, snapshot, CogPrices.CONFIG_KEY)
	if ok and type(value) == "string" then
		ok, value = pcall(HttpService.JSONDecode, HttpService, value)
	end
	if not ok or (value ~= nil and type(value) ~= "table") then
		warn(`LivePrices: config {CogPrices.CONFIG_KEY} isn't a JSON object, file prices kept`)
		return {}
	end
	return value or {}
end

local function publish(snapshot: ConfigSnapshot)
	local values, rejected = CogPrices.clean(overrides(snapshot))
	if #rejected > 0 then
		warn(`LivePrices: unknown or out of bounds, file values kept: {table.concat(rejected, ", ")}`)
	end
	ReplicatedStorage:SetAttribute(CogPrices.ATTR, HttpService:JSONEncode(values))
	-- Applied now too, so this server's next charge doesn't wait for the attribute's deferred signal.
	CogPrices.set(values)
end

function LivePrices.start()
	if started then
		return
	end
	started = true
	task.spawn(function()
		local ok, snapshot = pcall(ConfigService.GetConfigAsync, ConfigService)
		if not ok then
			warn(`LivePrices: configs didn't load, file prices kept: {snapshot}`)
			return
		end
		if snapshot.Error ~= Enum.ConfigSnapshotErrorState.None then
			warn(`LivePrices: configs snapshot {snapshot.Error.Name}, file prices kept until it updates`)
		end
		publish(snapshot)
		snapshot.UpdateAvailable:Connect(function()
			snapshot:Refresh()
			publish(snapshot)
		end)
	end)
end

return LivePrices
