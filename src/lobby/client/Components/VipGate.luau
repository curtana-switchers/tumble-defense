--!strict
-- The VIP lounge's gate (LobbyMap): solid for this player until they own the VIP pass (Products.passAttr), then
-- they walk through it (CanCollide off here only; the lounge is just for show, so the server doesn't guard it). A
-- guest inside (moved onto the VIP pad by an invite, QueueService) walks out through it too: it's open while they
-- are further from the hub's centre than it. Bumping into it from the hub shows the pass's purchase prompt
-- (RequestBuyPass), at most every PROMPT_GAP seconds.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Products = require(ReplicatedStorage.Shared.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(ReplicatedStorage.Shared.Ui)

local PROMPT_GAP = 5
-- Studs past the gate on the hub's side a leaving guest walks before it closes again.
local LEAVE_CLEAR = 3

return function(gate: Instance): () -> ()
	if not gate:IsA("BasePart") then
		warn(`[VipGate] {gate:GetFullName()} is not a part`)
		return function() end
	end
	local player = Players.LocalPlayer
	local attr = Products.passAttr("Vip")
	local buyPass = Remotes.get("RequestBuyPass")
	local spoke = Vector2.new(gate.Position.X, gate.Position.Z)
	local gateOut = spoke.Magnitude
	local axis = spoke.Unit
	-- How far out along the lounge's spoke (studs from the hub's centre) the local player stands, or nil without a
	-- character. Along the spoke, not straight from the centre: the gate is a flat wall, so its ends are further
	-- from the centre than its middle, and a player pressed against an end would count as past it.
	local function distance(): number?
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			return nil
		end
		return Vector2.new(root.Position.X, root.Position.Z):Dot(axis)
	end
	-- Set while a guest is on the lounge's side, and kept until they're well clear on the hub's (so the gate
	-- doesn't close round them mid-step).
	local leaving = false
	local function inside(): boolean
		local at = distance()
		if at and at > gateOut then
			leaving = true
		elseif not at or at < gateOut - LEAVE_CLEAR then
			leaving = false
		end
		return leaving
	end
	local function refresh()
		gate.CanCollide = player:GetAttribute(attr) ~= true and not inside()
	end
	local changed = player:GetAttributeChangedSignal(attr):Connect(refresh)
	refresh()
	local stepped = RunService.Heartbeat:Connect(refresh)

	local lastPrompt = -math.huge
	local touched = gate.Touched:Connect(function(hit)
		local character = player.Character
		if not character or not hit:IsDescendantOf(character) or player:GetAttribute(attr) == true or inside() then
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
		stepped:Disconnect()
		touched:Disconnect()
	end
end
