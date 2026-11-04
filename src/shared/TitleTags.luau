--!strict
-- Client only, used by both places: every player's equipped title (TitleRules.ATTR.Equipped, Common.Titles) over
-- their head, above Roblox's name, in brass outlined in ink, sized in studs (Config.TITLE_TAG). Redrawn when the
-- title or the character changes. Hidden with the Titles over heads setting off (PlayerSettings).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local TitleRules = require(ReplicatedStorage.Shared.TitleRules)
local Ui = require(ReplicatedStorage.Shared.Ui)

local TAG = Config.TITLE_TAG

local TitleTags = {}

local function watch(player: Player, folder: Folder)
	local gui: BillboardGui? = nil
	local function draw()
		if gui then
			gui:Destroy()
			gui = nil
		end
		local text = TitleRules.text(player:GetAttribute(TitleRules.ATTR.Equipped))
		local head = player.Character and player.Character:FindFirstChild("Head")
		if not text or not head or not head:IsA("BasePart") then
			return
		end
		local made = Instance.new("BillboardGui")
		made.Name = player.Name
		made.Adornee = head
		made.Size = UDim2.fromScale(TAG.width, TAG.tall)
		made.StudsOffsetWorldSpace = Vector3.new(0, TAG.height, 0)
		made.MaxDistance = TAG.range
		made.LightInfluence = 0
		made.ResetOnSpawn = false
		made.Enabled = PlayerSettings.get("Titles") == "On"
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Ui.FONT
		label.TextScaled = true
		label.TextColor3 = Ui.COLOR.Brass
		label.TextStrokeColor3 = Ui.COLOR.Ink
		label.TextStrokeTransparency = 0
		label.Text = text
		label.Parent = made
		made.Parent = folder
		gui = made
	end
	player:GetAttributeChangedSignal(TitleRules.ATTR.Equipped):Connect(draw)
	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("Head", 10)
		draw()
	end)
	player.AncestryChanged:Connect(function()
		if not player.Parent and gui then
			gui:Destroy()
		end
	end)
	draw()
end

function TitleTags.start()
	local folder = Instance.new("Folder")
	folder.Name = "TitleTags"
	folder.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	PlayerSettings.on("Titles", function(option)
		for _, gui in folder:GetChildren() do
			if gui:IsA("BillboardGui") then
				gui.Enabled = option == "On"
			end
		end
	end)
	Players.PlayerAdded:Connect(function(player)
		watch(player, folder)
	end)
	for _, player in Players:GetPlayers() do
		watch(player, folder)
	end
end

return TitleTags
