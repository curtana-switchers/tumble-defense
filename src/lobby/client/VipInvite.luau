--!strict
-- Lobby: a party invite waiting for the local player (PartyRules.ATTR.Invite, QueueService: from the VIP pad's
-- leader, or the party of the friend whose Roblox invite they came through) asks them with a
-- ConfirmBox: Join takes it (RequestAcceptInvite: the server moves them onto the VIP pad into the party). The box
-- closes by itself when the invite runs out or is withdrawn.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfirmBox = require(ReplicatedStorage.Shared.ConfirmBox)
local PartyRules = require(ReplicatedStorage.Shared.PartyRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sounds = require(ReplicatedStorage.Shared.Sounds)

local VipInvite = {}

-- The leader and expiry (server time) in an invite value, or nil.
local function decode(value: unknown): (number?, number?)
	if type(value) ~= "string" then
		return nil, nil
	end
	local parts = string.split(value, ",")
	return tonumber(parts[1]), tonumber(parts[2])
end

function VipInvite.start()
	local player = Players.LocalPlayer
	local accept = Remotes.get("RequestAcceptInvite")
	-- The invite the open box is for (its value), nil while none is.
	local asking: string? = nil
	-- Set while an invite waits for another question to close.
	local waiting = false
	local function changed()
		local value = player:GetAttribute(PartyRules.ATTR.Invite)
		if asking and value ~= asking and ConfirmBox.isOpen() then
			ConfirmBox.cancel()
		end
		asking = nil
		local leaderId, expires = decode(value)
		local leader = leaderId and Players:GetPlayerByUserId(leaderId)
		if not leader or not expires or expires <= workspace:GetServerTimeNow() then
			return
		end
		if ConfirmBox.isOpen() then
			-- Another question is up: don't cover it; ask once it closes (the invite stays until it runs out).
			if not waiting then
				waiting = true
				task.spawn(function()
					while ConfirmBox.isOpen() and player:GetAttribute(PartyRules.ATTR.Invite) == value do
						task.wait(0.5)
					end
					waiting = false
					changed()
				end)
			end
			return
		end
		asking = value :: string
		Sounds.play("PartyJoin")
		ConfirmBox.ask({
			icon = "Player",
			title = `{leader.DisplayName}'s party`,
			text = `{leader.DisplayName}'s party invites you to play with them. Join to step onto their pad.`,
			action = "Join",
			onConfirm = function()
				asking = nil
				accept:FireServer()
			end,
			onCancel = function()
				asking = nil
			end,
		})
	end
	player:GetAttributeChangedSignal(PartyRules.ATTR.Invite):Connect(changed)
	changed()
end

return VipInvite
