--!strict
-- Client only, used by both places: every player's account level (AccountRules.ATTR.Xp, Common.AccountLevel) over
-- their head, above Roblox's name, with their equipped title (TitleRules.ATTR.Equipped, Common.Titles) in brass
-- above it, outlined in ink (or in their worn title effect, TitleLook: CosmeticRules.TITLE slot), sized in studs
-- (Config.TITLE_TAG), and a gold VIP line above that for a VIP pass owner (Products.passAttr). Redrawn when the
-- level, the title, its effect, the pass or the character changes. Hidden with the Head
-- tags setting off (PlayerSettings, `Titles`).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local Config = require(ReplicatedStorage.Shared.Config)
local CosmeticRules = require(ReplicatedStorage.Shared.CosmeticRules)
local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local Products = require(ReplicatedStorage.Shared.Products)
local TitleLook = require(ReplicatedStorage.Shared.TitleLook)
local TitleRules = require(ReplicatedStorage.Shared.TitleRules)
local Ui = require(ReplicatedStorage.Shared.Ui)

local TAG = Config.TITLE_TAG
local VIP_ATTR = Products.passAttr("Vip")

local TitleTags = {}

-- `player`'s account level, nil before their profile loads.
local function levelOf(player: Player): number?
	local xp = player:GetAttribute(AccountRules.ATTR.Xp)
	return if typeof(xp) == "number" then (AccountRules.level(xp)) else nil
end

local function watch(player: Player, folder: Folder)
	local gui: BillboardGui? = nil
	local level = levelOf(player)
	local function draw()
		if gui then
			gui:Destroy()
			gui = nil
		end
		-- Lines top to bottom: the VIP line, the title, then the level; the bottom one sits at TAG.height.
		local lines: { { text: string, color: Color3, look: string? } } = {}
		if player:GetAttribute(VIP_ATTR) == true then
			table.insert(lines, { text = "VIP", color = Ui.COLOR.Vip })
		end
		local text = TitleRules.text(player:GetAttribute(TitleRules.ATTR.Equipped))
		if text then
			local look = CosmeticRules.equippedIn(player:GetAttribute(CosmeticRules.ATTR.Equipped), CosmeticRules.TITLE)
			table.insert(lines, { text = text, color = Ui.COLOR.Brass, look = look or "" })
		end
		if level then
			table.insert(lines, { text = `Lv{level}`, color = Ui.COLOR.Cream })
		end
		local head = player.Character and player.Character:FindFirstChild("Head")
		if #lines == 0 or not head or not head:IsA("BasePart") then
			return
		end
		local made = Instance.new("BillboardGui")
		made.Name = player.Name
		made.Adornee = head
		made.Size = UDim2.fromScale(TAG.width, TAG.tall * #lines)
		made.StudsOffsetWorldSpace = Vector3.new(0, TAG.height + TAG.tall * (#lines - 1) / 2, 0)
		made.MaxDistance = TAG.range
		made.LightInfluence = 0
		made.ResetOnSpawn = false
		made.Enabled = PlayerSettings.get("Titles") == "On"
		for index, line in lines do
			local label = Instance.new("TextLabel")
			label.Name = `Line{index}`
			label.Size = UDim2.fromScale(1, 1 / #lines)
			label.Position = UDim2.fromScale(0, (index - 1) / #lines)
			label.BackgroundTransparency = 1
			label.Font = Ui.FONT
			label.TextScaled = true
			label.TextColor3 = line.color
			label.TextStrokeColor3 = Ui.COLOR.Ink
			label.TextStrokeTransparency = 0
			label.Text = line.text
			label.Parent = made
			if line.look then
				TitleLook.apply(label, line.look)
			end
		end
		made.Parent = folder
		gui = made
	end
	player:GetAttributeChangedSignal(TitleRules.ATTR.Equipped):Connect(draw)
	player:GetAttributeChangedSignal(VIP_ATTR):Connect(draw)
	local look = CosmeticRules.equippedIn(player:GetAttribute(CosmeticRules.ATTR.Equipped), CosmeticRules.TITLE)
	player:GetAttributeChangedSignal(CosmeticRules.ATTR.Equipped):Connect(function()
		local now = CosmeticRules.equippedIn(player:GetAttribute(CosmeticRules.ATTR.Equipped), CosmeticRules.TITLE)
		if now ~= look then
			look = now
			draw()
		end
	end)
	player:GetAttributeChangedSignal(AccountRules.ATTR.Xp):Connect(function()
		local now = levelOf(player)
		if now ~= level then
			level = now
			draw()
		end
	end)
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
