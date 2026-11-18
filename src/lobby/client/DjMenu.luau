--!strict
-- Lobby: the DJ booth's menu (user 2026-11-11; Config.DJ, DjRules, DjService), opened at the VIP lounge's booth
-- (DjBooth) as one of LobbyHud's menus ("Dj"), phone-first: what's playing and who picked it, then the tracks two
-- to a row, the playing one rimmed. A VIP's tap puts one on for everyone (RequestDj; the booth rests
-- Config.DJ.cooldown seconds between picks); a guest gets the VIP pass instead (RequestBuyPass).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DjRules = require(ReplicatedStorage.Shared.DjRules)
local Icons = require(ReplicatedStorage.Shared.Icons)
local Products = require(ReplicatedStorage.Shared.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
local WIDTH = 480
-- Picks per row.
local COLUMNS = 3
local LINE = 24

export type Menu = { menu: Frame, close: TextButton, opened: () -> () }

local DjMenu = {}

function DjMenu.new(gui: ScreenGui): Menu
	local player = Players.LocalPlayer
	local pick = Remotes.get("RequestDj")
	local buyPass = Remotes.get("RequestBuyPass")
	local inner = WIDTH - 2 * Ui.PAD
	local cell = (inner - (COLUMNS - 1) * Ui.GAP) / COLUMNS

	local menu = Ui.menu(gui, "Dj", "DJ BOOTH")
	Icons.menuIcon(menu, "Music")
	menu.Visible = false
	Ui.belowTop(menu)
	Ui.scaled(menu)
	local close = Ui.closeButton(menu)
	local playing = Icons.tag(menu, "Playing", "Body")
	playing.frame.Position = UDim2.fromOffset(Ui.PAD + 2, Ui.HEADER)
	playing.label.TextColor3 = COLOR.Coin
	local y = Ui.HEADER + LINE + Ui.GAP
	local buttons: { TextButton } = {}
	for index, track in Config.DJ.tracks do
		local column, row = (index - 1) % COLUMNS, (index - 1) // COLUMNS
		local button = Ui.button(menu, `Track{index}`, track.name, "Body")
		button.Position = UDim2.fromOffset(Ui.PAD + column * (cell + Ui.GAP), y + row * (Ui.TOUCH + Ui.GAP))
		button.Size = UDim2.fromOffset(cell, Ui.TOUCH)
		button.Activated:Connect(function()
			if player:GetAttribute(Products.passAttr("Vip")) ~= true then
				buyPass:FireServer("Vip")
				return
			end
			local wait = DjRules.wait(workspace:GetAttribute(DjRules.ATTR.At), workspace:GetServerTimeNow())
			if DjRules.track(workspace:GetAttribute(DjRules.ATTR.Track)) == track then
				Ui.toast(`{track.name} is playing`)
			elseif wait > 0 then
				Ui.toast(`The decks are warming up · {math.ceil(wait)} s`, COLOR.Blue)
			else
				pick:FireServer(index)
			end
		end)
		buttons[index] = button
	end
	local rows = math.ceil(#Config.DJ.tracks / COLUMNS)
	y += rows * (Ui.TOUCH + Ui.GAP)
	local note = Ui.label(menu, "Note", "", "Small")
	note.Position = UDim2.fromOffset(Ui.PAD, y)
	note.Size = UDim2.fromOffset(inner, LINE)
	y += LINE
	menu.Size = UDim2.fromOffset(WIDTH, y + Ui.PAD)

	local function refresh()
		local current = DjRules.track(workspace:GetAttribute(DjRules.ATTR.Track))
		local by = workspace:GetAttribute(DjRules.ATTR.By)
		playing.set("Music", if type(by) == "string" then `{current.name} · picked by {by}` else current.name)
		for index, button in buttons do
			local on = Config.DJ.tracks[index] == current
			Ui.select(button, on)
		end
		local vip = player:GetAttribute(Products.passAttr("Vip")) == true
		note.Text = if vip
			then "Your pick plays for everyone in the lobby"
			else `VIPs pick the lobby's music · VIP {Products.priceText("Pass", "Vip")}`
		note.TextColor3 = if vip then COLOR.Cream else COLOR.Vip
	end
	for _, attribute in { DjRules.ATTR.Track, DjRules.ATTR.By } do
		workspace:GetAttributeChangedSignal(attribute):Connect(function()
			if menu.Visible then
				refresh()
			end
		end)
	end

	return { menu = menu, close = close, opened = refresh }
end

return DjMenu
