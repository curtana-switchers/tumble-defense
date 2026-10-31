--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Siblings may still be copying into PlayerScripts when Main starts.
script.Parent:WaitForChild("Effects")
script.Parent:WaitForChild("Sounds")
script.Parent:WaitForChild("Controllers"):WaitForChild("MatchHud")
script.Parent.Controllers:WaitForChild("EndScreen")
script.Parent.Controllers:WaitForChild("CameraController")
script.Parent.Controllers:WaitForChild("WeaponController")
script.Parent.Controllers:WaitForChild("WeaponAnimator")
script.Parent.Controllers:WaitForChild("SurfaceView")
script.Parent.Controllers:WaitForChild("BuildController")
script.Parent:WaitForChild("Components"):WaitForChild("Enemy")
script.Parent.Components:WaitForChild("Core")
script.Parent.Components:WaitForChild("Defense")

local Binder = require(ReplicatedStorage.Shared.Binder)
local BuildController = require(script.Parent.Controllers.BuildController)
local CameraController = require(script.Parent.Controllers.CameraController)
local EndScreen = require(script.Parent.Controllers.EndScreen)
local MatchHud = require(script.Parent.Controllers.MatchHud)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local SurfaceView = require(script.Parent.Controllers.SurfaceView)
local Version = require(ReplicatedStorage.Shared.Version)
local WeaponAnimator = require(script.Parent.Controllers.WeaponAnimator)
local WeaponController = require(script.Parent.Controllers.WeaponController)
local WeaponPicker = require(ReplicatedStorage.Shared.WeaponPicker)

local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)

MatchHud.start()
EndScreen.start()
CameraController.start()
WeaponController.start()
WeaponAnimator.start()
task.spawn(SurfaceView.start)
task.spawn(BuildController.start)
WeaponPicker.start(function()
	return Players.LocalPlayer:GetAttribute(MatchRules.ATTR.InMatch) == true
		and state:GetAttribute(MatchRules.ATTR.Phase) == "Build"
end, "Swap any build phase")
Binder.bindFolder(script.Parent.Components)

print(`[Client] Hello {Players.LocalPlayer.Name}, match version {Version}`)
