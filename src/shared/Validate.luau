--!strict
-- Checkers for remote arguments: type first, then range. Pure, so it can be tested through MCP.
local Types = require(script.Parent.Types)

type Checker = Types.Checker
type AnyTable = { [unknown]: unknown }

local Validate = {}

-- A plain table: no metatable, so no __index or __eq tricks.
local function asPlainTable(value: unknown): AnyTable?
	-- getmetatable's built-in type rejects unknown, hence the cast.
	if typeof(value) ~= "table" or getmetatable(value :: any) ~= nil then
		return nil
	end
	return value :: AnyTable
end

function Validate.isFinite(value: unknown): boolean
	return typeof(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function Validate.number(min: number, max: number): Checker
	return function(value)
		return Validate.isFinite(value) and (value :: number) >= min and (value :: number) <= max
	end
end

function Validate.integer(min: number, max: number): Checker
	return function(value)
		return Validate.isFinite(value)
			and (value :: number) % 1 == 0
			and (value :: number) >= min
			and (value :: number) <= max
	end
end

function Validate.boolean(): Checker
	return function(value)
		return typeof(value) == "boolean"
	end
end

-- Valid UTF-8 with a length in characters between `minLength` (default 0) and `maxLength`.
function Validate.string(maxLength: number, minLength: number?): Checker
	return function(value)
		if typeof(value) ~= "string" or #value > maxLength * 4 then
			return false
		end
		local length = utf8.len(value)
		return length ~= nil and length >= (minLength or 0) and length <= maxLength
	end
end

-- One of a fixed set of strings, such as item ids.
function Validate.oneOf(options: { string }): Checker
	local set: { [string]: true } = {}
	for _, option in options do
		set[option] = true
	end
	return function(value)
		return typeof(value) == "string" and set[value] == true
	end
end

-- A Vector3 with finite components and magnitude at most `maxMagnitude`.
function Validate.vector3(maxMagnitude: number): Checker
	return function(value)
		if typeof(value) ~= "Vector3" then
			return false
		end
		return Validate.isFinite(value.X)
			and Validate.isFinite(value.Y)
			and Validate.isFinite(value.Z)
			and value.Magnitude <= maxMagnitude
	end
end

-- A direction: a Vector3 with finite components and a length within 1% of 1.
function Validate.unitVector3(): Checker
	local inner = Validate.vector3(1.01)
	return function(value)
		return inner(value) and (value :: Vector3).Magnitude >= 0.99
	end
end

-- An instance of `className` (or a subclass), optionally inside `ancestor`.
function Validate.instance(className: string, ancestor: Instance?): Checker
	return function(value)
		if typeof(value) ~= "Instance" or not value:IsA(className) then
			return false
		end
		return ancestor == nil or value:IsDescendantOf(ancestor)
	end
end

-- nil, or whatever `checker` accepts.
function Validate.optional(checker: Checker): Checker
	return function(value)
		return value == nil or checker(value)
	end
end

-- A list of at most `maxLength` items with no gaps, each accepted by `checker`.
function Validate.array(checker: Checker, maxLength: number): Checker
	return function(value)
		local list = asPlainTable(value)
		if not list then
			return false
		end
		local count = 0
		for key, item in list do
			count += 1
			if count > maxLength or typeof(key) ~= "number" or not checker(item) then
				return false
			end
		end
		for index = 1, count do
			if list[index] == nil then
				return false
			end
		end
		return true
	end
end

-- A table with exactly these string keys (missing keys are nil). Extra keys are rejected.
function Validate.struct(fields: { [string]: Checker }): Checker
	return function(value)
		local struct = asPlainTable(value)
		if not struct then
			return false
		end
		for key in struct do
			if typeof(key) ~= "string" or fields[key] == nil then
				return false
			end
		end
		for key, checker in fields do
			if not checker(struct[key]) then
				return false
			end
		end
		return true
	end
end

-- A table of at most `maxCount` entries whose keys and values the checkers accept.
function Validate.map(keyChecker: Checker, valueChecker: Checker, maxCount: number): Checker
	return function(value)
		local map = asPlainTable(value)
		if not map then
			return false
		end
		local count = 0
		for key, item in map do
			count += 1
			if count > maxCount or not keyChecker(key) or not valueChecker(item) then
				return false
			end
		end
		return true
	end
end

-- Checks remote arguments against one checker each. More arguments than checkers is rejected.
function Validate.args(checkers: { Checker }, ...: unknown): boolean
	if select("#", ...) > #checkers then
		return false
	end
	for index, checker in checkers do
		if not checker((select(index, ...))) then
			return false
		end
	end
	return true
end

return Validate
