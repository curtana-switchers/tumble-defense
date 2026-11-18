--!strict
-- Multi-kill callouts: the local player's kills (an enemy's Killer is them) each within WINDOW seconds of the last
-- make a chain; from the second kill on it shouts over the latest one ("Double!", "Triple!", then "x4!" and up),
-- with a chime pitched up per kill. Only the killer sees their own.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Effects = require(ReplicatedStorage.Shared.Effects)
local Sounds = require(ReplicatedStorage.Shared.Sounds)

local WINDOW = 1
local WORDS = { [2] = "Double!", [3] = "Triple!" }
local COLOR = Color3.fromRGB(255, 170, 40)
-- The chime's pitch goes up this much per kill past the second, to at most PITCH_MOST.
local PITCH_STEP = 0.07
local PITCH_MOST = 1.6

local MultiKill = {}

local chain, lastAt = 0, -math.huge

-- The text shown for a chain of `count` kills, or nil for a single one.
function MultiKill.word(count: number): string?
	if count < 2 then
		return nil
	end
	return WORDS[count] or `x{count}!`
end

-- An enemy defeated at `position` (its top) by `killer` (a UserId, or anything else for no player).
function MultiKill.note(position: Vector3, killer: unknown)
	if killer ~= Players.LocalPlayer.UserId then
		return
	end
	local now = os.clock()
	chain = if now - lastAt <= WINDOW then chain + 1 else 1
	lastAt = now
	local word = MultiKill.word(chain)
	if word then
		Effects.callout(position, word, COLOR)
		Sounds.play("MultiKill", nil, math.min(1 + (chain - 2) * PITCH_STEP, PITCH_MOST))
	end
end

return MultiKill
