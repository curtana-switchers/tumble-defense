--!strict
-- The tutorial's win on screen (storyboard beat 6; only in the tutorial match): as the match ends won, before the
-- end screen (which waits for `showing`), confetti bursts out of the Core, a trophy pops up, and under it Tinker's
-- Keep's emblem is built up piece by piece (its outline, then each metal piece, then its details: a bronze shield,
-- the stage 1 emblem, EmblemRules) and held. No words. The server keeps the end phase Config.TUTORIAL_MATCH.boss.show
-- seconds longer for it.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Effects = require(ReplicatedStorage.Shared.Effects)
local Icons = require(ReplicatedStorage.Shared.Icons)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)
local Ui = require(ReplicatedStorage.Shared.Ui)

local ATTR = MatchRules.ATTR
-- The emblem shown: Tinker's Keep's stage 1 clear (a bronze shield, no crown).
local EMBLEM_TIER = 1
-- Sizes in pixels at scale 1: the trophy, the emblem, and the gap between them.
local TROPHY = 110
local EMBLEM = 200
local GAP = 16
-- Confetti: how many bursts out of the Core, how far apart in seconds, and their flake size (studs).
local BURSTS = 4
local BURST_GAP = 0.35
local FLAKE = 0.8
-- When the trophy pops (seconds from the win), when the emblem starts building and the time between its pieces;
-- the whole show lasts Config.TUTORIAL_MATCH.boss.show, less `FADE` at the end.
local TROPHY_AT = 0.2
local EMBLEM_AT = 1.2
local PIECE_GAP = 0.16
local FADE = 0.4
local POP = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
-- Over the HUD and the end screen (10).
local ORDER = 11

local TutorialWin = {}

local shown = false
local showing = false

-- Whether the celebration is on screen now (the end screen waits for it).
function TutorialWin.showing(): boolean
	return showing
end

function TutorialWin.start()
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	if state:GetAttribute(TutorialRules.MATCH_ATTR) ~= true then
		return
	end
	local gui = Ui.screen("TutorialWin", ORDER)
	gui.IgnoreGuiInset = true
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	local column = Instance.new("Frame")
	column.Name = "Show"
	column.AnchorPoint = Vector2.new(0.5, 0.5)
	column.Position = UDim2.fromScale(0.5, 0.5)
	column.Size = UDim2.fromOffset(EMBLEM, TROPHY + GAP + EMBLEM)
	column.BackgroundTransparency = 1
	column.Parent = gui
	Ui.scaled(column)

	local function play()
		shown, showing = true, true
		gui.Enabled = true
		local core = nil
		for _, tagged in CollectionService:GetTagged("Core") do
			if tagged:IsA("BasePart") then
				core = tagged
			end
		end
		task.spawn(function()
			for _ = 1, BURSTS do
				if core then
					Effects.confetti(core.Position + Vector3.new(0, core.Size.Y / 2, 0), player.UserId, FLAKE)
				end
				task.wait(BURST_GAP)
			end
		end)
		task.delay(TROPHY_AT, function()
			local holder = Instance.new("Frame")
			holder.Name = "Trophy"
			holder.AnchorPoint = Vector2.new(0.5, 0)
			holder.Position = UDim2.fromScale(0.5, 0)
			holder.Size = UDim2.fromOffset(TROPHY, TROPHY)
			holder.BackgroundTransparency = 1
			holder.Parent = column
			local scale = Instance.new("UIScale")
			scale.Scale = 0
			scale.Parent = holder
			Icons.make(holder, "Trophy", TROPHY).Position = UDim2.fromScale(0.5, 0.5)
			TweenService:Create(scale, POP, { Scale = 1 }):Play()
			Sounds.play("UiClick")
		end)
		task.delay(EMBLEM_AT, function()
			local emblem = Icons.make(column, "EmblemBronze", EMBLEM)
			emblem.Name = "Emblem"
			emblem.AnchorPoint = Vector2.new(0.5, 1)
			emblem.Position = UDim2.fromScale(0.5, 1)
			Icons.paintEmblem(emblem, EMBLEM_TIER, 0)
			-- Painted outline first, then the metal, then the details: shown in that order, a piece at a time.
			local pieces = {}
			for _, child in emblem:GetChildren() do
				if child:IsA("GuiObject") then
					child.Visible = false
					table.insert(pieces, child)
				end
			end
			for _, piece in pieces do
				piece.Visible = true
				Sounds.play("UiClick")
				task.wait(PIECE_GAP)
			end
		end)
		task.delay(Config.TUTORIAL_MATCH.boss.show - FADE, function()
			for _, child in column:GetChildren() do
				child:Destroy()
			end
			gui.Enabled = false
			showing = false
		end)
	end

	local function check()
		local won = state:GetAttribute(ATTR.Phase) == "Ended" and state:GetAttribute(ATTR.Result) == "Won"
		if won and not shown then
			play()
		end
	end
	state:GetAttributeChangedSignal(ATTR.Phase):Connect(check)
	state:GetAttributeChangedSignal(ATTR.Result):Connect(check)
	check()
end

return TutorialWin
