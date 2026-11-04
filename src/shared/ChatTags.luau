--!strict
-- Client only, used by both places: a gold [VIP] before the name of every chat message from a VIP pass owner
-- (Products.passAttr), through TextChatService.OnIncomingMessage (nothing else may set that callback).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Products = require(ReplicatedStorage.Shared.Products)
local Ui = require(ReplicatedStorage.Shared.Ui)

local VIP_ATTR = Products.passAttr("Vip")
local TAG = `<font color="#{Ui.COLOR.Vip:ToHex()}">[VIP]</font> `

local ChatTags = {}

function ChatTags.start()
	TextChatService.OnIncomingMessage = function(message: TextChatMessage): TextChatMessageProperties?
		local source = message.TextSource
		local player = source and Players:GetPlayerByUserId(source.UserId)
		if not player or player:GetAttribute(VIP_ATTR) ~= true then
			return nil
		end
		local properties = Instance.new("TextChatMessageProperties")
		properties.PrefixText = TAG .. message.PrefixText
		return properties
	end
end

return ChatTags
