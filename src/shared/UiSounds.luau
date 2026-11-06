--!strict
-- Client only, used by both places: the sounds of using the UI. The mouse reaching a button plays a faint tick
-- (UiHover), pressing one a soft click (UiClick; none when the press opened or closed a menu, which plays its own:
-- Sounds.menu), and a press on drawn UI that isn't a button a fainter tap (UiTap). Nothing for a press on the world,
-- while the cursor is locked to the crosshair (combat aiming) or under a NoUiSound attribute (TouchControls).
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local CameraController = require(script.Parent.CameraController)
local Sounds = require(script.Parent.Sounds)

local HOVER_GAP = 0.06 -- seconds between hover ticks, so sweeping over a list doesn't buzz
local CLICK_GAP = 0.05
local TAP_GAP = 0.08
local DRAWN = 0.95 -- a frame with a background less transparent than this counts as drawn UI

local UiSounds = {}

local function quiet(object: Instance): boolean
	local at: Instance? = object
	while at do
		if at:GetAttribute("NoUiSound") then
			return true
		end
		at = at.Parent
	end
	return CameraController.isMouseLocked()
end

local function hook(button: GuiButton)
	button.MouseEnter:Connect(function()
		if
			button.Interactable
			and UserInputService:GetLastInputType() == Enum.UserInputType.MouseMovement
			and not quiet(button)
		then
			Sounds.playSpaced("UiHover", HOVER_GAP)
		end
	end)
	button.Activated:Connect(function()
		if quiet(button) then
			return
		end
		local pressed = os.clock()
		-- After the button's own handlers, which may open or close a menu.
		task.defer(function()
			if Sounds.menuAt() < pressed then
				Sounds.playSpaced("UiClick", CLICK_GAP)
			end
		end)
	end)
end

-- Whether `object` is on screen: GetGuiObjectsAtPosition also lists objects in disabled screens and hidden frames.
local function shown(object: GuiObject): boolean
	local at: Instance? = object
	while at do
		if at:IsA("GuiObject") and not at.Visible then
			return false
		elseif at:IsA("LayerCollector") then
			return at.Enabled
		end
		at = at.Parent
	end
	return false
end

local function drawn(object: GuiObject): boolean
	if not shown(object) then
		return false
	end
	if object.BackgroundTransparency < DRAWN then
		return true
	end
	if object:IsA("ImageLabel") or object:IsA("ImageButton") then
		return object.Image ~= "" and object.ImageTransparency < DRAWN
	end
	return false
end

-- A press at `point` on drawn UI with no button there.
local function onPress(playerGui: PlayerGui, point: Vector2)
	local hit: GuiObject? = nil
	for _, object in playerGui:GetGuiObjectsAtPosition(point.X, point.Y) do
		if object:IsA("GuiButton") and shown(object) then
			return
		end
		if not hit and drawn(object) then
			hit = object
		end
	end
	if hit and not quiet(hit) then
		Sounds.playSpaced("UiTap", TAP_GAP)
	end
end

-- Call once per place.
function UiSounds.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	for _, object in playerGui:GetDescendants() do
		if object:IsA("GuiButton") then
			hook(object)
		end
	end
	playerGui.DescendantAdded:Connect(function(object)
		if object:IsA("GuiButton") then
			hook(object)
		end
	end)
	UserInputService.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			onPress(playerGui, Vector2.new(input.Position.X, input.Position.Y))
		end
	end)
end

return UiSounds
