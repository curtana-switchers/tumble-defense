--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Siblings may still be copying into PlayerScripts when Main starts.
script.Parent:WaitForChild("Controllers"):WaitForChild("MatchHud")
script.Parent.Controllers:WaitForChild("EndScreen")
script.Parent.Controllers:WaitForChild("SurfaceView")
script.Parent.Controllers:WaitForChild("BuildController")
script.Parent.Controllers:WaitForChild("ShopMenu")
script.Parent.Controllers:WaitForChild("PerkMenu")
script.Parent.Controllers:WaitForChild("PerksView")
script.Parent.Controllers:WaitForChild("StatsView")
script.Parent.Controllers:WaitForChild("OfferBadge")
script.Parent.Controllers:WaitForChild("ShopPreview")
script.Parent.Controllers:WaitForChild("ContractCard")
script.Parent.Controllers:WaitForChild("RouteGhosts")
script.Parent.Controllers:WaitForChild("SandboxMenu")
script.Parent.Controllers:WaitForChild("RangeLanes")
script.Parent.Controllers:WaitForChild("PracticeMenu")
script.Parent.Controllers:WaitForChild("TutorialHints")
script.Parent.Controllers:WaitForChild("TutorialGuide")
script.Parent.Controllers:WaitForChild("TutorialRewind")
script.Parent.Controllers:WaitForChild("TutorialWin")
script.Parent.Controllers:WaitForChild("SlowMotionView")
script.Parent.Controllers:WaitForChild("WeatherView")
script.Parent:WaitForChild("Components"):WaitForChild("Enemy")
script.Parent.Components:WaitForChild("Core")
script.Parent.Components:WaitForChild("Defense")
script.Parent.Components:WaitForChild("ShopStall")
script.Parent.Components:WaitForChild("Gnome")
script.Parent.Components:WaitForChild("CheckpointGate")
script.Parent.Components:WaitForChild("SubCore")
script.Parent.Components:WaitForChild("StageBanner")
script.Parent.Components:WaitForChild("StageTrim")
script.Parent.Components:WaitForChild("EnemyPortal")

local AchievementToasts = require(ReplicatedStorage.Shared.AchievementToasts)
local AdAvailability = require(ReplicatedStorage.Shared.AdAvailability)
local Binder = require(ReplicatedStorage.Shared.Binder)
local CoinFlight = require(script.Parent.CoinFlight)
local ContractCard = require(script.Parent.Controllers.ContractCard)
local DailyToasts = require(ReplicatedStorage.Shared.DailyToasts)
local Effects = require(ReplicatedStorage.Shared.Effects)
local Elevator = require(ReplicatedStorage.Shared.Elevator)
local EmoteWheel = require(ReplicatedStorage.Shared.EmoteWheel)
local IconTips = require(ReplicatedStorage.Shared.IconTips)
local UiSounds = require(ReplicatedStorage.Shared.UiSounds)
local CheatTag = require(ReplicatedStorage.Shared.CheatTag)
local FpsReadout = require(ReplicatedStorage.Shared.FpsReadout)
local LowLighting = require(ReplicatedStorage.Shared.LowLighting)
local MapRules = require(ReplicatedStorage.Shared.MapRules)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local Music = require(ReplicatedStorage.Shared.Music)
local MusicRules = require(ReplicatedStorage.Shared.MusicRules)
local Scenery = require(ReplicatedStorage.Shared.Scenery)
local SeasonLook = require(ReplicatedStorage.Shared.SeasonLook)
local VariantRules = require(ReplicatedStorage.Shared.VariantRules)
local TumblePassToasts = require(ReplicatedStorage.Shared.TumblePassToasts)
local SettingsMenu = require(ReplicatedStorage.Shared.SettingsMenu)
local TitleTags = require(ReplicatedStorage.Shared.TitleTags)
local ChatTags = require(ReplicatedStorage.Shared.ChatTags)
local BuildController = require(script.Parent.Controllers.BuildController)
local CameraController = require(ReplicatedStorage.Shared.CameraController)
local EndScreen = require(script.Parent.Controllers.EndScreen)
local MatchHud = require(script.Parent.Controllers.MatchHud)
local OfferBadge = require(script.Parent.Controllers.OfferBadge)
local ShopPreview = require(script.Parent.Controllers.ShopPreview)
local PerkMenu = require(script.Parent.Controllers.PerkMenu)
local PerksView = require(script.Parent.Controllers.PerksView)
local PlaytimeChip = require(ReplicatedStorage.Shared.PlaytimeChip)
local PracticeRules = require(ReplicatedStorage.Shared.PracticeRules)
local RangeLanes = require(script.Parent.Controllers.RangeLanes)
local PracticeMenu = require(script.Parent.Controllers.PracticeMenu)
local RouteGhosts = require(script.Parent.Controllers.RouteGhosts)
local SandboxMenu = require(script.Parent.Controllers.SandboxMenu)
local ShopMenu = require(script.Parent.Controllers.ShopMenu)
local SlowMotionView = require(script.Parent.Controllers.SlowMotionView)
local StatsView = require(script.Parent.Controllers.StatsView)
local SurfaceView = require(script.Parent.Controllers.SurfaceView)
local TutorialGuide = require(script.Parent.Controllers.TutorialGuide)
local TutorialRewind = require(script.Parent.Controllers.TutorialRewind)
local TutorialWin = require(script.Parent.Controllers.TutorialWin)
local WeatherView = require(script.Parent.Controllers.WeatherView)
local TutorialHints = require(script.Parent.Controllers.TutorialHints)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)
local Ui = require(ReplicatedStorage.Shared.Ui)
local Version = require(ReplicatedStorage.Shared.Version)
local WeaponAnimator = require(ReplicatedStorage.Shared.WeaponAnimator)
local WeaponController = require(ReplicatedStorage.Shared.WeaponController)

-- News toasts (achievements, Codex finds) just over the loadout bar's stack, clear of its text and of the
-- hints and the perk pick's bar (2026-11-13 checkpoint: mid-screen they blocked the fight).
Ui.setNewsAnchor(function()
	local top, middle = BuildController.barTop()
	if not top then
		middle = workspace.CurrentCamera.ViewportSize.X / 2
	end
	for _, other in { PerkMenu.barTop() or math.huge, TutorialHints.top() or math.huge } do
		top = math.min(top or math.huge, other)
	end
	return if top == math.huge then nil else top, middle
end)
AdAvailability.start()
MatchHud.start()
CoinFlight.start()
EndScreen.start()
AchievementToasts.start()
DailyToasts.start()
TumblePassToasts.start()
TitleTags.start()
ChatTags.start()
SettingsMenu.start()
PlaytimeChip.start()
IconTips.start()
UiSounds.start()
Elevator.start(PracticeRules.ATTR.Leaving)
local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
-- No playtime gift in the tutorial (no text, every input guided); its clock still runs.
local function tutorialChip()
	PlaytimeChip.setHidden(state:GetAttribute(TutorialRules.MATCH_ATTR) == true)
end
tutorialChip()
state:GetAttributeChangedSignal(TutorialRules.MATCH_ATTR):Connect(tutorialChip)
local function phase(): unknown
	return state:GetAttribute(MatchRules.ATTR.Phase)
end
-- The map variant's ambience (VariantRules) the whole match, with the map's songs over it (MusicRules: the tune soft
-- in the build phase, the beat in combat, a boss song while a boss lives; the Practice Yard the lobby's mix); a map
-- with no songs ready has the old cheerful track in combat.
local bossAlive = false
local function updateMusic()
	local ambience = VariantRules.ambience(VariantRules.read(workspace))
	local pick = MusicRules.match(state:GetAttribute(MatchRules.ATTR.Map), phase(), bossAlive)
	if pick then
		Music.play({ ambience })
		Music.songs(pick.songs, pick.levels)
	else
		Music.play(if phase() == "Combat" then { ambience, "CombatMusic" } else { ambience })
		Music.songs({}, {})
	end
end
updateMusic()
state:GetAttributeChangedSignal(MatchRules.ATTR.Phase):Connect(updateMusic)
state:GetAttributeChangedSignal(MatchRules.ATTR.Map):Connect(updateMusic)
workspace:GetAttributeChangedSignal(VariantRules.ATTR.weather):Connect(updateMusic)
-- A boss alive (an enemy with the Boss attribute and HP left), looked for once a second.
task.spawn(function()
	while true do
		task.wait(1)
		local alive = false
		local enemies = ReplicatedStorage:FindFirstChild(EnemyRules.FOLDER)
		if enemies then
			for _, enemy in enemies:GetChildren() do
				local hp = enemy:GetAttribute(EnemyRules.ATTR.Hp)
				if enemy:GetAttribute(EnemyRules.ATTR.Boss) and type(hp) == "number" and hp > 0 then
					alive = true
					break
				end
			end
		end
		if alive ~= bossAlive then
			bossAlive = alive
			updateMusic()
		end
	end
end)
-- Trees, birds and leaves around each arena, with a grass field under its walls, in the variant's season and the
-- map's scenery style (Cathedral Gardens' spooky wood).
local arenas = workspace:WaitForChild("Arenas")
-- Low detail: no sun shadows.
LowLighting.start()
FpsReadout.start()
CheatTag.start()
local function decorate(arena: Instance)
	if arena:IsA("Model") then
		task.defer(function()
			local info = MapRules.get(arena.Name)
			local style = if info then info.scenery else nil
			SeasonLook.apply(
				Scenery.around(arena, { field = true, style = style }),
				VariantRules.read(workspace).season
			)
		end)
	end
end
arenas.ChildAdded:Connect(decorate)
for _, arena in arenas:GetChildren() do
	decorate(arena)
end
-- The Perk phase too: the team builds while the thread pick waits.
local function fighting(): boolean
	return MatchRules.isBuildTime(phase()) or phase() == "Combat"
end
local player = Players.LocalPlayer
CameraController.start({
	-- The Perk phase too (in `fighting`), so the cursor goes back to how the player had it when the pick menu closes.
	lockable = fighting,
	-- Not while placing: Turn takes Aim's touch slot then, and taps move the preview.
	aimable = function()
		return phase() == "Combat" and not BuildController.isPlacing()
	end,
	ghost = true,
})
WeaponController.start({
	-- Not while the tutorial locks attacking.
	fighting = function()
		return fighting() and TutorialRules.isLive(player:GetAttributes(), "Attack")
	end,
	blocked = function()
		return BuildController.isPlacing()
			or BuildController.isCursorOnDefense()
			or CameraController.isMenuOpen("Shop")
			or CameraController.isMenuOpen("Perk")
	end,
	showCrosshair = function()
		return phase() ~= "Ended" and phase() ~= "BuyIn"
	end,
	onAttack = BuildController.noteAttack,
	healthSpot = MatchHud.healthSpot(),
})
WeaponAnimator.start()
Effects.listenBlasts()
EmoteWheel.start({
	-- The wheel counts as a menu itself, so another menu only blocks it while it's shut.
	blocked = function()
		return phase() == "Ended"
			or phase() == "BuyIn"
			or BuildController.isPlacing()
			or (CameraController.isAnyMenuOpen() and not EmoteWheel.isOpen())
	end,
})
task.spawn(SurfaceView.start)
task.spawn(BuildController.start)
task.spawn(ShopMenu.start)
task.spawn(PerkMenu.start)
task.spawn(PerksView.start)
task.spawn(StatsView.start)
task.spawn(OfferBadge.start)
task.spawn(ShopPreview.start)
task.spawn(ContractCard.start)
task.spawn(RouteGhosts.start)
task.spawn(SandboxMenu.start)
task.spawn(RangeLanes.start)
task.spawn(PracticeMenu.start)
task.spawn(TutorialHints.start)
task.spawn(TutorialGuide.start)
task.spawn(TutorialRewind.start)
task.spawn(TutorialWin.start)
task.spawn(SlowMotionView.start)
WeatherView.start()
Binder.bindFolder(script.Parent.Components)

print(`[Client] Hello {Players.LocalPlayer.Name}, match version {Version}`)
