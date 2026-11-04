--!strict
-- The VIP lounge's gate (LobbyMap): solid for this player until they own the VIP pass (Products.passAttr), then
-- they walk through it (CanCollide off here only; the lounge is just for show, so the server doesn't guard it).
-- Bumping into it shows the pass's purchase prompt (RequestBuyPass), at most every PROMPT_GAP seconds.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Products = require(ReplicatedStorage.Shared.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(ReplicatedStorage.Shared.Ui)

local PROMPT_GAP = 5

return function(gate: Instance): () -> ()
	if not gate:IsA("BasePart") then
		warn(`[VipGate] {gate:GetFullName()} is not a part`)
		return function() end
	end
	local player = Players.LocalPlayer
	local attr = Products.passAttr("Vip")
	local buyPass = Remotes.get("RequestBuyPass")
	local function refresh()
		gate.CanCollide = player:GetAttribute(attr) ~= true
	end
	local changed = player:GetAttributeChangedSignal(attr):Connect(refresh)
	refresh()

	local lastPrompt = -math.huge
	local touched = gate.Touched:Connect(function(hit)
		local character = player.Character
		if not character or not hit:IsDescendantOf(character) or player:GetAttribute(attr) == true then
			return
		end
		if os.clock() - lastPrompt < PROMPT_GAP then
			return
		end
		lastPrompt = os.clock()
		local unavailable = Products.unavailable("Pass", "Vip")
		if unavailable then
			Ui.toast(`VIP lounge · {unavailable}`)
		else
			buyPass:FireServer("Vip")
		end
	end)

	return function()
		changed:Disconnect()
		touched:Disconnect()
	end
end
