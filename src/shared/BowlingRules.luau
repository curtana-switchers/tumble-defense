--!strict
-- Goblin Bowling in the lobby hub (LobbyPlay builds it, BowlingService runs it), pure logic. A game is
-- Config.LOBBY_PLAY.bowlRolls rolls by one bowler; each roll scores the straw goblins it knocks into the pit, the
-- goblins stand again for the next. The server keeps every score; the client only asks to roll (RequestBowl) with
-- the way its camera looks, which the server turns into an aim no more than bowlAim degrees off the lane.
local Config = require(script.Parent.Config)

local BowlingRules = {}

-- Attributes the server sets on the rack (the tagged BowlingRack part), for its prompt.
BowlingRules.ATTR = table.freeze({
	-- UserId of the player whose game is on (0: none).
	Bowler = "BowlerId",
	-- A ball is rolling or the goblins are settling.
	Rolling = "Rolling",
	-- Goblins in the pit on the latest roll, and a count bumped each roll (the client plays its sound).
	LastRoll = "LastRoll",
	Rolls = "RollCount",
})

-- The ball's direction from the camera's `look`, along the lane `along` (both flat unit vectors in use; `look`
-- may be any vector): turned no more than `maxDegrees` off the lane. A look back up the lane rolls straight.
function BowlingRules.aim(look: Vector3, along: Vector3, maxDegrees: number): Vector3
	local flat = Vector3.new(look.X, 0, look.Z)
	local lane = Vector3.new(along.X, 0, along.Z).Unit
	if flat.Magnitude < 1e-4 or flat.Unit:Dot(lane) <= 0 then
		return lane
	end
	local right = lane:Cross(Vector3.yAxis)
	local angle = math.atan2(flat:Dot(right), flat:Dot(lane))
	local limit = math.rad(maxDegrees)
	angle = math.clamp(angle, -limit, limit)
	return lane * math.cos(angle) + right * math.sin(angle)
end

-- The game board's line: the bowler and each roll's goblins, then the total, e.g. "Sam: 7 + 10 = 17".
function BowlingRules.gameNote(name: string, rolls: { number }): string
	if #rolls == 0 then
		return `{name}: first roll`
	end
	local total = 0
	for _, goblins in rolls do
		total += goblins
	end
	if #rolls == 1 then
		return `{name}: {total}`
	end
	return `{name}: {table.concat(rolls, " + ")} = {total}`
end

-- The best game's line on the big sign.
function BowlingRules.bestNote(best: { name: string, score: number }?): string
	if not best then
		return `Best: none yet (out of {Config.LOBBY_PLAY.bowlRolls * Config.LOBBY_PLAY.bowlGoblins})`
	end
	return `Best: {best.score} by {best.name}`
end

-- Whether `total` beats `best` (a tie keeps the first to reach it).
function BowlingRules.beats(total: number, best: { name: string, score: number }?): boolean
	return best == nil or total > best.score
end

return table.freeze(BowlingRules)
