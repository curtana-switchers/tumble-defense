--!strict
-- Client only, both places: a red CHEATS tag at the left of the top right bar while the local player plays on a
-- throwaway copy (ProfileRules.ATTR.Unsaved: a tester's cheat mode, or a match a tester cheated in), so it's clear
-- why nothing they do counts. Text only: it takes no touches.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProfileRules = require(ReplicatedStorage.Shared.ProfileRules)
local Ui = require(ReplicatedStorage.Shared.Ui)

local WIDTH = 96

local CheatTag = {}

function CheatTag.start()
	local player = Players.LocalPlayer
	local tag: TextLabel? = nil
	local function refresh()
		local on = player:GetAttribute(ProfileRules.ATTR.Unsaved) == true
		if on and not tag then
			local made = Ui.label(Ui.topRight(), "CheatTag", "CHEATS", "Body")
			made.LayoutOrder = -1
			made.Size = UDim2.fromOffset(WIDTH, Ui.TOUCH)
			made.BackgroundColor3 = Ui.COLOR.Bad
			made.BackgroundTransparency = 0
			made.TextColor3 = Ui.COLOR.Cream
			made.Active = false
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 8)
			corner.Parent = made
			tag = made
		end
		if tag then
			tag.Visible = on
		end
	end
	player:GetAttributeChangedSignal(ProfileRules.ATTR.Unsaved):Connect(refresh)
	refresh()
end

return CheatTag
