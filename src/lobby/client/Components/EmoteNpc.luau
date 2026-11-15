--!strict
-- A lobby emote NPC (LobbyEmoters, EmoteNpcRules): plays its playlist's emotes on server time (WeaponAnimator.poseRig)
-- while the camera is within Config.EMOTE_NPCS.near, standing still further off (phones). Its title floats over it
-- (as TitleTags draws a player's, hidden with the Head tags setting off). Tapping or clicking it, or its prompt (E),
-- opens the Shop at the emote it's playing (or just played).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local EmoteNpcRules = require(ReplicatedStorage.Shared.EmoteNpcRules)
local LobbyHud = require(script.Parent.Parent.LobbyHud)
local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local TitleRules = require(ReplicatedStorage.Shared.TitleRules)
local Ui = require(ReplicatedStorage.Shared.Ui)
local WeaponAnimator = require(ReplicatedStorage.Shared.WeaponAnimator)

local SETTINGS = Config.EMOTE_NPCS
local TAG = Config.TITLE_TAG
-- Each NPC starts its playlist this many seconds per seed point along, so neighbours don't start together.
local PHASE = 7.3

return function(rig: Instance): () -> ()
	local seed = rig:GetAttribute(EmoteNpcRules.ATTR.Seed)
	local head = rig:FindFirstChild("Head")
	local root = rig:FindFirstChild("HumanoidRootPart")
	if
		not rig:IsA("Model")
		or typeof(seed) ~= "number"
		or not head
		or not head:IsA("BasePart")
		or not root
		or not root:IsA("BasePart")
	then
		warn(`[EmoteNpc] {rig:GetFullName()} needs an R15 rig with a Seed`)
		return function() end
	end
	local list = EmoteNpcRules.playlist(seed)
	local offset = seed * PHASE
	local function now(): (string?, number, number, string)
		return EmoteNpcRules.at(list, workspace:GetServerTimeNow() + offset)
	end

	local title = TitleRules.text(rig:GetAttribute(EmoteNpcRules.ATTR.Title))
	local tag: BillboardGui? = nil
	if title then
		local gui = Instance.new("BillboardGui")
		gui.Name = "TitleTag"
		gui.Adornee = head
		gui.Size = UDim2.fromScale(TAG.width, TAG.tall)
		gui.StudsOffsetWorldSpace = Vector3.new(0, TAG.height, 0)
		gui.MaxDistance = TAG.range
		gui.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Ui.FONT
		label.TextScaled = true
		label.TextColor3 = Ui.COLOR.Brass
		label.TextStrokeColor3 = Ui.COLOR.Ink
		label.TextStrokeTransparency = 0
		label.Text = title
		label.Parent = gui
		gui.Parent = head
		tag = gui
		PlayerSettings.on("Titles", function(option)
			gui.Enabled = option == "On"
		end)
	end

	local function openShop()
		local _, _, _, last = now()
		LobbyHud.openEmote(last)
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Shop"
	prompt.ObjectText = "Emote"
	prompt.MaxActivationDistance = SETTINGS.promptReach
	prompt.RequiresLineOfSight = false
	prompt.Parent = root
	local click = Instance.new("ClickDetector")
	click.MaxActivationDistance = SETTINGS.tapReach
	click.Parent = rig

	local posed = false
	local stepped = RunService.Stepped:Connect(function()
		local camera = workspace.CurrentCamera
		if not camera or (camera.CFrame.Position - root.Position).Magnitude > SETTINGS.near then
			return
		end
		local id, since, length = now()
		if id and WeaponAnimator.poseRig(rig, id, since, length) then
			posed = true
		elseif posed then
			WeaponAnimator.restRig(rig)
			posed = false
		end
	end)
	local triggered = prompt.Triggered:Connect(openShop)
	local clicked = click.MouseClick:Connect(openShop)

	return function()
		stepped:Disconnect()
		triggered:Disconnect()
		clicked:Disconnect()
		prompt:Destroy()
		click:Destroy()
		if tag then
			tag:Destroy()
		end
	end
end
