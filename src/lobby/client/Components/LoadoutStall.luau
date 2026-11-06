--!strict
-- A lobby loadout stall: its prompt (E) opens the loadout menu (LoadoutMenu), which closes again once the player
-- walks Config.LOADOUT_STALL_RANGE studs away. The prompt hides while the menu is open. A gnome Shopkeeper (the
-- Armorer) sharpens a sword behind its counter and waves when the player opens it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local LoadoutMenu = require(ReplicatedStorage.Shared.LoadoutMenu)
local Shopkeeper = require(ReplicatedStorage.Shared.Shopkeeper)

local PROMPT_DISTANCE = 10

return function(stall: Instance): () -> ()
	if not stall:IsA("BasePart") then
		warn(`[LoadoutStall] {stall:GetFullName()} is not a part`)
		return function() end
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Loadout"
	prompt.ObjectText = "Loadout stall"
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = stall
	local keeper, removeKeeper = Shopkeeper.atCounter(stall, "Armorer")

	local watch: RBXScriptConnection? = nil
	local function stopWatching()
		if watch then
			watch:Disconnect()
			watch = nil
		end
		prompt.Enabled = true
	end

	local triggered = prompt.Triggered:Connect(function()
		stopWatching()
		LoadoutMenu.setOpen(true)
		keeper.react("Wave")
		prompt.Enabled = false
		watch = RunService.Heartbeat:Connect(function()
			local character = Players.LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local near = root ~= nil
				and root:IsA("BasePart")
				and (root.Position - stall.Position).Magnitude <= Config.LOADOUT_STALL_RANGE
			if not near then
				LoadoutMenu.setOpen(false)
			end
			if not LoadoutMenu.isOpen() then
				stopWatching()
			end
		end)
	end)

	return function()
		triggered:Disconnect()
		removeKeeper()
		stopWatching()
		prompt:Destroy()
	end
end
