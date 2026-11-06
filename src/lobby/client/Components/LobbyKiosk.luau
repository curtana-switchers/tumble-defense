--!strict
-- A lobby kiosk (LobbyMap): its prompt (E) opens the lobby menu named by its `Menu` attribute (LobbyHud.open:
-- "Unlocks", "Daily", "Season", "Cosmetics" or "Shop"), the same menu as that tile. A gnome Shopkeeper of its own
-- (KEEPERS) works behind its counter and waves when the player opens it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LobbyHud = require(script.Parent.Parent.LobbyHud)
local Shopkeeper = require(ReplicatedStorage.Shared.Shopkeeper)

local PROMPT_DISTANCE = 10
local ACTIONS: { [string]: string } =
	{ Unlocks = "Unlocks", Daily = "Daily goals", Season = "Season pass", Cosmetics = "Style", Shop = "Shop" }
-- The Shop's is the match shop's Tinker (user 2026-11-06: each kiosk its own gnome).
local KEEPERS: { [string]: Shopkeeper.Variant } =
	{ Unlocks = "Scholar", Daily = "Clerk", Season = "Jester", Cosmetics = "Dandy", Shop = "Tinker" }

return function(kiosk: Instance): () -> ()
	local menu = kiosk:GetAttribute("Menu")
	if not kiosk:IsA("BasePart") or type(menu) ~= "string" or not ACTIONS[menu] then
		warn(`[LobbyKiosk] {kiosk:GetFullName()} needs a part with a known Menu attribute`)
		return function() end
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = ACTIONS[menu]
	prompt.ObjectText = "Kiosk"
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = kiosk
	local keeper, removeKeeper = Shopkeeper.atCounter(kiosk, KEEPERS[menu])

	local triggered = prompt.Triggered:Connect(function()
		LobbyHud.open(menu)
		keeper.react("Wave")
	end)
	return function()
		triggered:Disconnect()
		removeKeeper()
		prompt:Destroy()
	end
end
