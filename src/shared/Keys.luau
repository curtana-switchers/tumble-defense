--!strict
-- Every keyboard action in both places and its key: the one list the controllers, the key hints ([X]) and the
-- tutorial's keycaps read (key redo, user 2026-11-18: keys as other games use them, Roblox tower defense first).
-- The gamepad task (After launch) maps the same actions. Mouse buttons (left: place, attack; right: aim) and
-- Roblox's own keys (WASD, Space, Esc, E on ProximityPrompts) are not listed.

local Keys = {}

export type Action =
	-- Match: building.
	"Build" -- the build menu (loadout)
	| "Barricade"
	| "Tray" -- show or hide the tray
	| "Turn" -- Shift turns the other way; with no defense picked it repairs (Repair)
	| "Repair"
	| "Upgrade"
	| "Sell"
	| "Cancel" -- drop the picked defense
	-- Match: other.
	| "Ready"
	| "Stats"
	| "Perks" -- held: the perks list; while perk cards wait, it shows or hides them
	| "VoteYes"
	| "VoteNo"
	| "Buy" -- the end screen's Cogs or stock button (Robux buttons are clicked only)
	| "Decline"
	| "Interact"
	-- Both places.
	| "Emotes"
	| "FreeCursor"
	| "Inspect" -- Studio only

Keys.KEYS = {
	Build = Enum.KeyCode.B,
	Barricade = Enum.KeyCode.G,
	Tray = Enum.KeyCode.I,
	Turn = Enum.KeyCode.R,
	Repair = Enum.KeyCode.R,
	Upgrade = Enum.KeyCode.E,
	Sell = Enum.KeyCode.X,
	Cancel = Enum.KeyCode.Q,
	Ready = Enum.KeyCode.F,
	Stats = Enum.KeyCode.Tab,
	Perks = Enum.KeyCode.C,
	VoteYes = Enum.KeyCode.Y,
	VoteNo = Enum.KeyCode.N,
	Buy = Enum.KeyCode.Y,
	Decline = Enum.KeyCode.N,
	Interact = Enum.KeyCode.E,
	Emotes = Enum.KeyCode.Period,
	FreeCursor = Enum.KeyCode.LeftControl,
	Inspect = Enum.KeyCode.F2,
} :: { [Action]: Enum.KeyCode }

local NUMBERS = {
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
	Enum.KeyCode.Five,
	Enum.KeyCode.Six,
	Enum.KeyCode.Seven,
	Enum.KeyCode.Eight,
	Enum.KeyCode.Nine,
	Enum.KeyCode.Zero,
}
-- The trap slots, in bar order (the Barricade has its own key).
Keys.SLOTS = table.move(NUMBERS, 1, 6, 1, {})
-- The tray's slots, after the trap slots.
Keys.TRAY = table.move(NUMBERS, 7, 10, 1, {})
-- The perk cards, left to right.
Keys.CARDS = table.move(NUMBERS, 1, 3, 1, {})
-- The lobby's menu tiles, in tile order.
Keys.TILES = table.move(NUMBERS, 1, 9, 1, {})

local LABELS: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.Period] = ".",
	[Enum.KeyCode.LeftControl] = "Ctrl",
}
for index, key in NUMBERS do
	LABELS[key] = tostring(index % 10)
end

-- What a key hint shows for `key`: "1" for One, "." for Period, else the key's name.
function Keys.labelOf(key: Enum.KeyCode): string
	return LABELS[key] or key.Name
end

-- `action`'s key.
function Keys.code(action: Action): Enum.KeyCode
	return Keys.KEYS[action]
end

-- What a key hint shows for `action`'s key.
function Keys.label(action: Action): string
	return Keys.labelOf(Keys.KEYS[action])
end

return Keys
