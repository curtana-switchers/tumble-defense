--!strict
-- The card that opens when the local player places a Gnome Hut: one button per Contract (RequestSetContract). It
-- frees the cursor while open (CameraController.setMenuOpen; closing puts it back as the player had it), and goes
-- when one is picked, the Hut goes or the server picks Brawlers (Config.SUMMON.contractWait). Placing another Hut
-- moves the card to it; the earlier one becomes Brawlers.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local CameraController = require(ReplicatedStorage.Shared.CameraController)
local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Ui = require(ReplicatedStorage.Shared.Ui)

local ATTR = BuildRules.ATTR
local WIDTH = 320
local HEADER = 30

local ContractCard = {}

function ContractCard.start()
	local remote = Remotes.get("RequestSetContract")
	local gui = Ui.screen("ContractCard", 8)
	local panel = Ui.panel(gui, "Card")
	local ids = Config.SUMMON.contractIds
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(WIDTH, HEADER + Ui.PAD * (#ids + 2) + Ui.TOUCH * #ids)
	panel.Visible = false
	Ui.scaled(panel)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local title = Ui.label(panel, "Title", "Pick a Contract", "Heading")
	title.Position = UDim2.fromOffset(Ui.PAD, Ui.PAD)
	title.Size = UDim2.fromOffset(WIDTH - Ui.PAD * 2, HEADER)

	local hut: Model? = nil
	local watch: RBXScriptConnection? = nil

	local function close()
		hut = nil
		panel.Visible = false
		CameraController.setMenuOpen("Contract", false)
		if watch then
			watch:Disconnect()
			watch = nil
		end
	end

	for index, id in ids do
		local contract = Config.CONTRACTS[id]
		local button = Ui.button(panel, id, `{contract.displayName} · {contract.line}`, "Body")
		button.Position = UDim2.fromOffset(Ui.PAD, HEADER + Ui.PAD * (index + 1) + Ui.TOUCH * (index - 1))
		button.Size = UDim2.fromOffset(WIDTH - Ui.PAD * 2, Ui.TOUCH)
		button.Activated:Connect(function()
			if hut then
				remote:FireServer(hut, id)
				Sounds.menu(true)
			end
			close()
		end)
	end

	local function open(model: Model)
		close()
		hut = model
		panel.Visible = true
		CameraController.setMenuOpen("Contract", true)
		watch = model:GetAttributeChangedSignal(ATTR.Contract):Connect(close)
		local placed = model
		model.Destroying:Once(function()
			if hut == placed then
				close()
			end
		end)
	end

	local folder = workspace:WaitForChild(BuildRules.DEFENSES_FOLDER)
	folder.ChildAdded:Connect(function(child: Instance)
		if not child:IsA("Model") or child:GetAttribute(ATTR.Owner) ~= Players.LocalPlayer.UserId then
			return
		end
		local stats = Config.DEFENSES[child:GetAttribute(ATTR.Defense) :: any]
		if stats and stats.contracts and child:GetAttribute(ATTR.Contract) == nil then
			open(child)
		end
	end)
end

return ContractCard
