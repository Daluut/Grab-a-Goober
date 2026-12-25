--[[
	NAME TAG  (StarterPlayerScripts.Duels.NameTag)   the gold [OG] in front of a player's name (who gets it: server Duels.OG)
	NameTag.Is(player | userId)        do they have it (their OG attribute)
	NameTag.Set(label, name, og, short)   writes the name, with the tag when og (short: other words for the tag)
	NameTag.Words(name, og)            the same as RichText words (a label with RichText = true)
	NameTag.Chat()                     the tag in front of their name in the chat too
]]
local Players = game:GetService("Players")
local Kit = require(script.Parent:WaitForChild("UIKit"))

local NameTag = { Tag = "[OG]" }
local g = Kit.C.Gold
local OPEN = string.format('<font color="#%02X%02X%02X">', math.floor(g.R * 255 + 0.5), math.floor(g.G * 255 + 0.5), math.floor(g.B * 255 + 0.5))

function NameTag.Is(who)
	if type(who) == "number" then
		who = Players:GetPlayerByUserId(who)
	end
	return who ~= nil and who:GetAttribute("OG") ~= nil
end

function NameTag.Words(name, og, short)
	name = tostring(name):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
	return og and OPEN .. (short or NameTag.Tag) .. "</font> " .. name or name
end

function NameTag.Set(label, name, og, short)
	label.RichText = og == true
	label.Text = og and NameTag.Words(name, true, short) or tostring(name)
end

function NameTag.Chat()
	pcall(function()
		game:GetService("TextChatService").OnIncomingMessage = function(message)
			local from = message.TextSource
			if not (from and NameTag.Is(from.UserId)) then
				return nil
			end
			local look = Instance.new("TextChatMessageProperties")
			look.PrefixText = OPEN .. NameTag.Tag .. "</font> " .. (message.PrefixText or "")
			return look
		end
	end)
end

return NameTag
