--!strict
-- Where enemies pop at 0 HP on this client (the Enemy component fires it as the body bursts), for presentation
-- that follows kills: the tutorial's coins flying into the purse (TutorialGuide).
local EnemyPops = {}

local listeners: { (center: Vector3) -> () } = {}

-- Calls `callback` with the middle of every enemy body that pops from now on.
function EnemyPops.listen(callback: (center: Vector3) -> ())
	table.insert(listeners, callback)
end

function EnemyPops.fire(center: Vector3)
	for _, callback in listeners do
		task.spawn(callback, center)
	end
end

return EnemyPops
