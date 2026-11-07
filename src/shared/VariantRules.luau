--!strict
-- Map variants (Config.MAP_VARIANTS, 0.5.14.2): a Survival match's time of day and weather, rolled by weight, and the
-- season, from the calendar. Look only (lighting, ground colours, weather, ambience); the waves never change. Pure,
-- for both sides: the server picks and applies (MapService.applyVariant), clients read Workspace's MapTime,
-- MapWeather and MapSeason attributes (`read`).
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local V = Config.MAP_VARIANTS

local VariantRules = {}

local TIMES: { Types.MapTime } = { "Morning", "Afternoon", "Dusk", "Night" }
local WEATHERS: { Types.MapWeather } = { "Clear", "Rain", "Fog", "Snow" }
local SEASONS: { Types.MapSeason } = { "Summer", "Autumn", "Winter" }
VariantRules.TIMES = TIMES
VariantRules.WEATHERS = WEATHERS
VariantRules.SEASONS = SEASONS
-- What a match with no variant (the tutorial, the range) looks like: the place's own light.
local PLAIN: Types.MapVariant = { time = "Afternoon", weather = "Clear", season = "Summer" }
VariantRules.PLAIN = table.freeze(PLAIN)

local function has(list: { any }, value: unknown): boolean
	return table.find(list, value :: any) ~= nil
end

-- The season for UTC month `month` (1-12), unless Config forces one.
function VariantRules.season(month: number): Types.MapSeason
	return V.season or V.months[month] or "Summer"
end

-- One of `names`, by their `weight`s, by `rng`.
local function roll(names: { any }, weight: (any) -> number, rng: Random): any
	local total = 0
	for _, name in names do
		total += weight(name)
	end
	local r = rng:NextNumber() * total
	for _, name in names do
		r -= weight(name)
		if r < 0 and weight(name) > 0 then
			return name
		end
	end
	return names[1]
end

-- A variant for a match on `map` in `season`: its fixed time or a rolled one, and a weather that season allows.
-- `force` (Studio's TestTime/TestWeather/TestSeason) overrides any part.
function VariantRules.pick(
	map: Types.MapInfo?,
	season: Types.MapSeason,
	rng: Random,
	force: { time: unknown, weather: unknown, season: unknown }?
): Types.MapVariant
	local wanted = force or { time = nil, weather = nil, season = nil }
	local s: Types.MapSeason = if has(VariantRules.SEASONS, wanted.season) then wanted.season :: any else season
	local time: Types.MapTime = if map and map.time
		then map.time
		elseif has(VariantRules.TIMES, wanted.time) then wanted.time :: any
		else roll(VariantRules.TIMES, function(t)
			return V.times[t].weight
		end, rng)
	local weather: Types.MapWeather = if has(VariantRules.WEATHERS, wanted.weather)
		then wanted.weather :: any
		else roll(VariantRules.WEATHERS, function(w)
			return V.weathers[w].weights[s]
		end, rng)
	return { time = time, weather = weather, season = s }
end

-- The looks to lay over the place's own Lighting, in order: the time (none when the map's own attributes set it),
-- the season, the weather.
function VariantRules.looks(variant: Types.MapVariant, map: Types.MapInfo?): { Types.VariantLook }
	local looks = {}
	if not (map and map.time) then
		table.insert(looks, V.times[variant.time].look)
	end
	table.insert(looks, V.seasons[variant.season])
	table.insert(looks, V.weathers[variant.weather].look)
	return looks
end

-- The Config.MUSIC track that plays all match in place of the plain breeze and birds.
function VariantRules.ambience(variant: Types.MapVariant): string
	if variant.weather == "Rain" then
		return "RainAmbience"
	elseif variant.weather == "Snow" then
		return "SnowAmbience"
	elseif variant.time == "Night" then
		return "NightAmbience"
	elseif variant.weather == "Fog" then
		return "FogAmbience"
	elseif variant.season == "Winter" then
		return "WinterAmbience"
	elseif variant.season == "Autumn" or variant.time == "Dusk" then
		return "EveningAmbience"
	end
	return "MatchAmbience"
end

VariantRules.ATTR = table.freeze({ time = "MapTime", weather = "MapWeather", season = "MapSeason" })

-- The variant `holder`'s attributes name (PLAIN where one is missing or wrong).
function VariantRules.read(holder: Instance): Types.MapVariant
	local time = holder:GetAttribute(VariantRules.ATTR.time)
	local weather = holder:GetAttribute(VariantRules.ATTR.weather)
	local season = holder:GetAttribute(VariantRules.ATTR.season)
	return {
		time = if has(VariantRules.TIMES, time) then time :: any else VariantRules.PLAIN.time,
		weather = if has(VariantRules.WEATHERS, weather) then weather :: any else VariantRules.PLAIN.weather,
		season = if has(VariantRules.SEASONS, season) then season :: any else VariantRules.PLAIN.season,
	}
end

function VariantRules.write(holder: Instance, variant: Types.MapVariant)
	holder:SetAttribute(VariantRules.ATTR.time, variant.time)
	holder:SetAttribute(VariantRules.ATTR.weather, variant.weather)
	holder:SetAttribute(VariantRules.ATTR.season, variant.season)
end

return VariantRules
